import 'package:flutter_test/flutter_test.dart';
import 'package:shopmate/features/orders/domain/entities/order.dart';

import '../../../../helpers/test_data.dart';

void main() {
  group('ShopOrder', () {
    group('totals', () {
      test('total is subtotal plus shipping', () {
        final order = makeOrder(subtotal: 20.0, shippingFee: 5.0);

        expect(order.total, 25.0);
      });

      test('itemCount adds up quantities', () {
        final order = makeOrder(
          items: [
            makeCartItem(id: 1, quantity: 2),
            makeCartItem(id: 2, quantity: 1),
          ],
        );

        expect(order.itemCount, 3);
      });
    });

    group('canCancel', () {
      for (final status in OrderStatus.values) {
        final expected = status == OrderStatus.placed;

        test('is $expected when status is ${status.name}', () {
          expect(makeOrder(status: status).canCancel, expected);
        });
      }
    });

    group('canReturnOrExchange', () {
      for (final status in OrderStatus.values) {
        final expected = status == OrderStatus.delivered;

        test('is $expected when status is ${status.name}', () {
          expect(makeOrder(status: status).canReturnOrExchange, expected);
        });
      }
    });

    group('paymentLabel', () {
      // (paymentId,  refundStatus,  expected label)
      final cases = [
        (null, null, 'Pay on delivery'),
        ('pay_123', null, 'Paid'),
        ('pay_123', 'pending', 'Refund pending'),
        ('pay_123', 'refunded', 'Refunded'),
        ('pay_123', 'something-unknown', 'Paid'),
      ];

      for (final (paymentId, refundStatus, expected) in cases) {
        test(
          'is "$expected" for paymentId=$paymentId, refund=$refundStatus',
          () {
            final order = makeOrder(
              paymentId: paymentId,
              refundStatus: refundStatus,
            );

            expect(order.paymentLabel, expected);
          },
        );
      }
    });
  });
}
