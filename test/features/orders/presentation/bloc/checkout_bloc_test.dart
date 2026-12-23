import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shopmate/core/crash/crash_reporter.dart';
import 'package:shopmate/features/cart/domain/entities/cart_item.dart';
import 'package:shopmate/features/orders/domain/entities/shipping_address.dart';
import 'package:shopmate/features/orders/domain/repositories/order_repository.dart';
import 'package:shopmate/features/orders/presentation/bloc/checkout_bloc.dart';
import 'package:shopmate/features/orders/presentation/bloc/checkout_event.dart';
import 'package:shopmate/features/orders/presentation/bloc/checkout_state.dart';
import 'package:shopmate/features/payments/domain/entities/payment_method.dart';
import 'package:shopmate/features/payments/domain/entities/payment_request.dart';
import 'package:shopmate/features/payments/domain/entities/payment_result.dart';
import 'package:shopmate/features/payments/domain/repositories/payment_gateway.dart';

import '../../../../helpers/test_data.dart';

// Fakes
class MockOrderRepository extends Mock implements OrderRepository {}

class MockPaymentGateway extends Mock implements PaymentGateway {}

class FakePaymentRequest extends Fake implements PaymentRequest {}

// Test data
/// 2 × $10 = $20 → ₹1,700 → 170000 paise
CheckoutSubmitted makeEvent({
  PaymentMethod method = PaymentMethod.online,
  List<CartItem>? items,
}) {
  return CheckoutSubmitted(
    userId: 'user-1',
    customerEmail: 'test@example.com',
    items: items ?? [makeCartItem(price: 10.0, quantity: 2)],
    address: makeAddress(),
    paymentMethod: method,
  );
}

void main() {
  late MockOrderRepository repository;
  late MockPaymentGateway gateway;

  setUpAll(() {
    CrashReporter.disableForTests();
    registerFallbackValue(FakePaymentRequest());
    registerFallbackValue(<CartItem>[]);
    registerFallbackValue(makeAddress());
  });

  setUp(() {
    repository = MockOrderRepository();
    gateway = MockPaymentGateway();
  });

  /// placeOrder succeeds and returns 'order-123'.
  void stubPlaceOrderSuccess() {
    when(
      () => repository.placeOrder(
        userId: any(named: 'userId'),
        items: any(named: 'items'),
        address: any(named: 'address'),
        paymentMethod: any(named: 'paymentMethod'),
        paymentId: any(named: 'paymentId'),
      ),
    ).thenAnswer((_) async => 'order-123');
  }

  /// placeOrder fails, like Firestore being unreachable.
  void stubPlaceOrderFailure() {
    when(
      () => repository.placeOrder(
        userId: any(named: 'userId'),
        items: any(named: 'items'),
        address: any(named: 'address'),
        paymentMethod: any(named: 'paymentMethod'),
        paymentId: any(named: 'paymentId'),
      ),
    ).thenThrow(Exception('Firestore unavailable'));
  }

  group('CheckoutBloc', () {
    test('starts idle', () {
      expect(CheckoutBloc(repository, gateway).state, const CheckoutState());
    });

    blocTest<CheckoutBloc, CheckoutState>(
      'empty cart → failure, no payment, no order',
      build: () => CheckoutBloc(repository, gateway),
      act: (bloc) => bloc.add(makeEvent(items: [])),
      expect: () => [
        const CheckoutState(
          status: CheckoutStatus.failure,
          errorMessage: 'Your cart is empty.',
        ),
      ],
      verify: (_) {
        verifyNever(() => gateway.pay(any()));
        verifyZeroInteractions(repository);
      },
    );

    blocTest<CheckoutBloc, CheckoutState>(
      'cash on delivery → saves the order without opening Razorpay',
      setUp: stubPlaceOrderSuccess,
      build: () => CheckoutBloc(repository, gateway),
      act: (bloc) => bloc.add(makeEvent(method: PaymentMethod.cashOnDelivery)),
      expect: () => [
        const CheckoutState(status: CheckoutStatus.submitting),
        const CheckoutState(
          status: CheckoutStatus.success,
          orderId: 'order-123',
        ),
      ],
      verify: (_) {
        verifyNever(() => gateway.pay(any()));
        verify(
          () => repository.placeOrder(
            userId: 'user-1',
            items: any(named: 'items'),
            address: any(named: 'address'),
            paymentMethod: 'Cash on delivery',
            paymentId: null,
          ),
        ).called(1);
      },
    );

    blocTest<CheckoutBloc, CheckoutState>(
      'online payment success → charges the right amount, then saves with the payment ID',
      setUp: () {
        when(() => gateway.pay(any()))
            .thenAnswer((_) async => const PaymentSuccess('pay_abc'));
        stubPlaceOrderSuccess();
      },
      build: () => CheckoutBloc(repository, gateway),
      act: (bloc) => bloc.add(makeEvent()),
      expect: () => [
        const CheckoutState(status: CheckoutStatus.awaitingPayment),
        const CheckoutState(
          status: CheckoutStatus.submitting,
          paidPaymentId: 'pay_abc',
        ),
        const CheckoutState(
          status: CheckoutStatus.success,
          orderId: 'order-123',
          paidPaymentId: 'pay_abc',
        ),
      ],
      verify: (_) {
        final request =
            verify(() => gateway.pay(captureAny())).captured.single
                as PaymentRequest;
        expect(request.amountInPaise, 170000); // 2 × $10 = $20 = ₹1,700

        verify(
          () => repository.placeOrder(
            userId: 'user-1',
            items: any(named: 'items'),
            address: any(named: 'address'),
            paymentMethod: 'Paid online (Razorpay)',
            paymentId: 'pay_abc',
          ),
        ).called(1);
      },
    );

    blocTest<CheckoutBloc, CheckoutState>(
      'payment cancelled → back to idle, order NOT saved',
      setUp: () {
        when(() => gateway.pay(any()))
            .thenAnswer((_) async => const PaymentCancelled());
      },
      build: () => CheckoutBloc(repository, gateway),
      act: (bloc) => bloc.add(makeEvent()),
      expect: () => [
        const CheckoutState(status: CheckoutStatus.awaitingPayment),
        const CheckoutState(
          status: CheckoutStatus.idle,
          infoMessage: 'Payment cancelled. You have not been charged.',
        ),
      ],
      verify: (_) => verifyZeroInteractions(repository),
    );

    blocTest<CheckoutBloc, CheckoutState>(
      'payment failed → failure with the gateway message, order NOT saved',
      setUp: () {
        when(() => gateway.pay(any()))
            .thenAnswer((_) async => const PaymentFailed('Card declined'));
      },
      build: () => CheckoutBloc(repository, gateway),
      act: (bloc) => bloc.add(makeEvent()),
      expect: () => [
        const CheckoutState(status: CheckoutStatus.awaitingPayment),
        const CheckoutState(
          status: CheckoutStatus.failure,
          errorMessage: 'Card declined',
        ),
      ],
      verify: (_) => verifyZeroInteractions(repository),
    );

    blocTest<CheckoutBloc, CheckoutState>(
      'paid but save failed → keeps the payment ID so a retry won\'t charge again',
      setUp: () {
        when(() => gateway.pay(any()))
            .thenAnswer((_) async => const PaymentSuccess('pay_abc'));
        stubPlaceOrderFailure();
      },
      build: () => CheckoutBloc(repository, gateway),
      act: (bloc) => bloc.add(makeEvent()),
      expect: () => [
        const CheckoutState(status: CheckoutStatus.awaitingPayment),
        const CheckoutState(
          status: CheckoutStatus.submitting,
          paidPaymentId: 'pay_abc',
        ),
        isA<CheckoutState>()
            .having((s) => s.status, 'status', CheckoutStatus.failure)
            .having((s) => s.paidPaymentId, 'paidPaymentId', 'pay_abc')
            .having((s) => s.errorMessage, 'errorMessage', contains('pay_abc')),
      ],
    );

    blocTest<CheckoutBloc, CheckoutState>(
      'retry after a paid-but-unsaved order → saves WITHOUT charging again',
      setUp: stubPlaceOrderSuccess,
      build: () => CheckoutBloc(repository, gateway),
      seed: () => const CheckoutState(
        status: CheckoutStatus.failure,
        paidPaymentId: 'pay_abc',
      ),
      act: (bloc) => bloc.add(makeEvent()),
      expect: () => [
        const CheckoutState(
          status: CheckoutStatus.submitting,
          paidPaymentId: 'pay_abc',
        ),
        const CheckoutState(
          status: CheckoutStatus.success,
          orderId: 'order-123',
          paidPaymentId: 'pay_abc',
        ),
      ],
      verify: (_) {
        verifyNever(() => gateway.pay(any()));
        verify(
          () => repository.placeOrder(
            userId: any(named: 'userId'),
            items: any(named: 'items'),
            address: any(named: 'address'),
            paymentMethod: any(named: 'paymentMethod'),
            paymentId: 'pay_abc',
          ),
        ).called(1);
      },
    );

    blocTest<CheckoutBloc, CheckoutState>(
      'ignores a second tap while busy',
      build: () => CheckoutBloc(repository, gateway),
      seed: () => const CheckoutState(status: CheckoutStatus.awaitingPayment),
      act: (bloc) => bloc.add(makeEvent()),
      expect: () => <CheckoutState>[],
      verify: (_) {
        verifyNever(() => gateway.pay(any()));
        verifyZeroInteractions(repository);
      },
    );

    test('close() disposes the payment gateway', () async {
      final bloc = CheckoutBloc(repository, gateway);

      await bloc.close();

      verify(() => gateway.dispose()).called(1);
    });
  });
}
