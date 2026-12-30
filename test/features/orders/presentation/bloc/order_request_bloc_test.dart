import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shopmate/features/orders/domain/failures/order_action_failure.dart';
import 'package:shopmate/features/orders/domain/repositories/order_repository.dart';
import 'package:shopmate/features/orders/presentation/bloc/order_request_bloc.dart';
import 'package:shopmate/features/orders/presentation/bloc/order_request_event.dart';
import 'package:shopmate/features/orders/presentation/bloc/order_request_state.dart';

import '../../../../helpers/test_data.dart';

class MockOrderRepository extends Mock implements OrderRepository {}

void main() {
  late MockOrderRepository repository;

  final request = makeRequest();
  final event = OrderRequestSubmitted(
    userId: 'user-1',
    orderId: 'order-1',
    request: request,
  );

  setUpAll(() {
    registerFallbackValue(makeRequest());
  });

  setUp(() {
    repository = MockOrderRepository();
  });

  void submitRequestAnswers(Future<void> Function() answer) {
    when(
      () => repository.submitRequest(
        userId: any(named: 'userId'),
        orderId: any(named: 'orderId'),
        request: any(named: 'request'),
      ),
    ).thenAnswer((_) => answer());
  }

  group('OrderRequestBloc', () {
    test('starts idle', () {
      expect(OrderRequestBloc(repository).state, const OrderRequestState());
    });

    blocTest<OrderRequestBloc, OrderRequestState>(
      'success → submitting, then success, with the right order and request',
      setUp: () => submitRequestAnswers(() async {}),
      build: () => OrderRequestBloc(repository),
      act: (bloc) => bloc.add(event),
      expect: () => [
        const OrderRequestState(status: OrderRequestStatus.submitting),
        const OrderRequestState(status: OrderRequestStatus.success),
      ],
      verify: (_) {
        verify(
          () => repository.submitRequest(
            userId: 'user-1',
            orderId: 'order-1',
            request: request,
          ),
        ).called(1);
      },
    );

    blocTest<OrderRequestBloc, OrderRequestState>(
      'not allowed (e.g. already shipped) → shows the repository message',
      setUp: () => submitRequestAnswers(
        () async => throw const OrderActionFailure(
          'This order can no longer be cancelled.',
        ),
      ),
      build: () => OrderRequestBloc(repository),
      act: (bloc) => bloc.add(event),
      expect: () => [
        const OrderRequestState(status: OrderRequestStatus.submitting),
        const OrderRequestState(
          status: OrderRequestStatus.failure,
          errorMessage: 'This order can no longer be cancelled.',
        ),
      ],
    );

    blocTest<OrderRequestBloc, OrderRequestState>(
      'network or other error → a generic message',
      setUp: () => submitRequestAnswers(() async => throw Exception('offline')),
      build: () => OrderRequestBloc(repository),
      act: (bloc) => bloc.add(event),
      expect: () => [
        const OrderRequestState(status: OrderRequestStatus.submitting),
        const OrderRequestState(
          status: OrderRequestStatus.failure,
          errorMessage:
              'Could not send your request. Check your connection and try again.',
        ),
      ],
    );

    blocTest<OrderRequestBloc, OrderRequestState>(
      'ignores a second tap while already submitting',
      build: () => OrderRequestBloc(repository),
      seed: () =>
          const OrderRequestState(status: OrderRequestStatus.submitting),
      act: (bloc) => bloc.add(event),
      expect: () => <OrderRequestState>[],
      verify: (_) => verifyZeroInteractions(repository),
    );

    blocTest<OrderRequestBloc, OrderRequestState>(
      'can try again after a failure',
      setUp: () => submitRequestAnswers(() async {}),
      build: () => OrderRequestBloc(repository),
      seed: () => const OrderRequestState(
        status: OrderRequestStatus.failure,
        errorMessage: 'Could not send your request.',
      ),
      act: (bloc) => bloc.add(event),
      expect: () => [
        const OrderRequestState(status: OrderRequestStatus.submitting),
        const OrderRequestState(status: OrderRequestStatus.success),
      ],
    );
  });
}
