import 'package:flutter_test/flutter_test.dart';
import 'package:shopmate/features/orders/domain/entities/order_request.dart';

import '../../../../helpers/test_data.dart';

void main() {
  group('OrderRequestType', () {
    for (final type in OrderRequestType.values) {
      group(type.name, () {
        test('offers reasons, ending with "Other"', () {
          expect(type.reasons, isNotEmpty);
          expect(type.reasons.last, OrderRequest.otherReason);
        });

        test('has no duplicate reasons', () {
          expect(type.reasons.toSet().length, type.reasons.length);
        });

        test('has every text the request screen needs', () {
          expect(type.title, isNotEmpty);
          expect(type.question, isNotEmpty);
          expect(type.submitLabel, isNotEmpty);
          expect(type.heading, isNotEmpty);
          expect(type.note, isNotEmpty);
          expect(type.successMessage, isNotEmpty);
        });
      });
    }

    // (type, button label, heading on order details)
    final labels = [
      (OrderRequestType.cancel, 'Cancel order', 'Cancellation'),
      (OrderRequestType.returnOrder, 'Request return', 'Return request'),
      (OrderRequestType.exchange, 'Request exchange', 'Exchange request'),
    ];

    for (final (type, submitLabel, heading) in labels) {
      test('${type.name}: button "$submitLabel", heading "$heading"', () {
        expect(type.submitLabel, submitLabel);
        expect(type.heading, heading);
      });
    }
  });

  group('OrderRequest', () {
    test('two requests with the same data are equal', () {
      expect(makeRequest(), equals(makeRequest()));
    });

    test('a different reason makes a different request', () {
      expect(
        makeRequest(reason: 'Ordered by mistake'),
        isNot(equals(makeRequest(reason: 'Changed my mind'))),
      );
    });

    test('comment defaults to empty', () {
      final request = OrderRequest(
        type: OrderRequestType.cancel,
        reason: 'Changed my mind',
        createdAt: DateTime(2026, 12, 2),
      );

      expect(request.comment, '');
    });
  });
}
