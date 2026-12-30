import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopmate/features/orders/domain/entities/order.dart';
import 'package:shopmate/features/orders/presentation/bloc/orders_bloc.dart';
import 'package:shopmate/features/orders/presentation/bloc/orders_event.dart';
import 'package:shopmate/features/orders/presentation/bloc/orders_state.dart';
import 'package:shopmate/features/orders/presentation/pages/order_details_page.dart';

import '../../../../helpers/test_data.dart';

class MockOrdersBloc extends MockBloc<OrdersEvent, OrdersState>
    implements OrdersBloc {}

void main() {
  late MockOrdersBloc ordersBloc;

  setUp(() {
    ordersBloc = MockOrdersBloc();
    // By default Firestore has no newer copy, so the page uses the one passed in
    whenListen(
      ordersBloc,
      const Stream<OrdersState>.empty(),
      initialState: const OrdersState(status: OrdersStatus.loaded),
    );
  });

  Future<void> pumpDetails(WidgetTester tester, ShopOrder order) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      BlocProvider<OrdersBloc>.value(
        value: ordersBloc,
        child: MaterialApp(home: OrderDetailsPage(order: order)),
      ),
    );
  }

  group('OrderDetailsPage', () {
    testWidgets('shows the short order number in the title', (tester) async {
      await pumpDetails(tester, makeOrder(id: 'k3f9x2qa77'));

      expect(find.text('Order #K3F9X2QA'), findsOneWidget);
    });

    group('action buttons', () {
      testWidgets('placed → only "Cancel order"', (tester) async {
        await pumpDetails(tester, makeOrder(status: OrderStatus.placed));

        expect(find.text('Cancel order'), findsOneWidget);
        expect(find.text('Return'), findsNothing);
        expect(find.text('Exchange'), findsNothing);
      });

      testWidgets('delivered → "Return" and "Exchange", no cancel', (
        tester,
      ) async {
        await pumpDetails(tester, makeOrder(status: OrderStatus.delivered));

        expect(find.text('Return'), findsOneWidget);
        expect(find.text('Exchange'), findsOneWidget);
        expect(find.text('Cancel order'), findsNothing);
      });

      for (final status in [
        OrderStatus.shipped,
        OrderStatus.cancelled,
        OrderStatus.returned,
      ]) {
        testWidgets('${status.name} → no buttons', (tester) async {
          await pumpDetails(tester, makeOrder(status: status));

          expect(find.text('Cancel order'), findsNothing);
          expect(find.text('Return'), findsNothing);
          expect(find.text('Exchange'), findsNothing);
        });
      }

      testWidgets('uses the live copy from Firestore over the one passed in', (
        tester,
      ) async {
        // Opened as "placed", but Firestore now says "delivered"
        whenListen(
          ordersBloc,
          const Stream<OrdersState>.empty(),
          initialState: OrdersState(
            status: OrdersStatus.loaded,
            orders: [makeOrder(status: OrderStatus.delivered)],
          ),
        );
        await pumpDetails(tester, makeOrder(status: OrderStatus.placed));

        expect(find.text('Delivered'), findsOneWidget);
        expect(find.text('Return'), findsOneWidget);
        expect(find.text('Cancel order'), findsNothing);
      });
    });

    group('payment', () {
      testWidgets('cash on delivery → "Pay on delivery", no payment ID', (
        tester,
      ) async {
        await pumpDetails(tester, makeOrder());

        expect(find.text('Cash on delivery'), findsOneWidget);
        expect(find.text('Pay on delivery'), findsOneWidget);
        expect(find.text('Payment ID'), findsNothing);
      });

      testWidgets('paid online → "Paid" and the Razorpay payment ID', (
        tester,
      ) async {
        await pumpDetails(tester, makeOrder(paymentId: 'pay_abc123'));

        expect(find.text('Paid'), findsOneWidget);
        expect(find.text('Payment ID'), findsOneWidget);
        expect(find.text('pay_abc123'), findsOneWidget);
      });

      testWidgets('cancelled after paying → "Refund pending"', (tester) async {
        await pumpDetails(
          tester,
          makeOrder(
            status: OrderStatus.cancelled,
            paymentId: 'pay_abc123',
            refundStatus: 'pending',
          ),
        );

        expect(find.text('Refund pending'), findsOneWidget);
      });
    });

    testWidgets('a cancelled order shows its reason and comment', (
      tester,
    ) async {
      await pumpDetails(
        tester,
        makeOrder(
          status: OrderStatus.cancelled,
          request: makeRequest(
            reason: 'Ordered by mistake',
            comment: 'Wrong size',
          ),
        ),
      );

      expect(find.text('Cancellation'), findsOneWidget);
      expect(find.text('Ordered by mistake'), findsOneWidget);
      expect(find.text('Wrong size'), findsOneWidget);
    });

    testWidgets('shows free shipping and the total', (tester) async {
      await pumpDetails(
        tester,
        makeOrder(
          items: [makeCartItem(price: 10.0, quantity: 2)],
          subtotal: 20.0,
        ),
      );

      expect(find.text('Free'), findsOneWidget);
      // Line total, subtotal and total
      expect(find.text('\$20.00'), findsNWidgets(3));
    });
  });
}
