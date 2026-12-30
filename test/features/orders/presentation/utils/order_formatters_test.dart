import 'package:flutter_test/flutter_test.dart';
import 'package:shopmate/features/orders/domain/entities/order.dart';
import 'package:shopmate/features/orders/presentation/utils/order_formatters.dart';

void main() {
  group('formatOrderDate', () {
    test('afternoon', () {
      expect(
        formatOrderDate(DateTime(2026, 11, 20, 17, 19)),
        '20 Nov 2026, 5:19 PM',
      );
    });

    test('just after midnight shows 12, not 0', () {
      expect(
        formatOrderDate(DateTime(2026, 1, 5, 0, 7)),
        '5 Jan 2026, 12:07 AM',
      );
    });

    test('noon is 12 PM', () {
      expect(
        formatOrderDate(DateTime(2026, 12, 31, 12, 0)),
        '31 Dec 2026, 12:00 PM',
      );
    });

    test('minutes always have two digits', () {
      expect(
        formatOrderDate(DateTime(2026, 6, 9, 9, 5)),
        '9 Jun 2026, 9:05 AM',
      );
    });
  });

  group('shortOrderId', () {
    test('takes the first 8 characters in capitals', () {
      expect(shortOrderId('k3f9x2qaZZZZZZ'), 'K3F9X2QA');
    });

    test('a short id is kept whole', () {
      expect(shortOrderId('ab1'), 'AB1');
    });
  });

  group('orderStatusLabel', () {
    test('every status has its own label', () {
      final labels = OrderStatus.values.map(orderStatusLabel).toList();

      expect(labels, everyElement(isNotEmpty));
      expect(labels.toSet().length, OrderStatus.values.length);
    });

    // (status, label shown to the user)
    final cases = [
      (OrderStatus.placed, 'Placed'),
      (OrderStatus.returnRequested, 'Return requested'),
      (OrderStatus.exchangeRequested, 'Exchange requested'),
    ];

    for (final (status, label) in cases) {
      test('${status.name} → "$label"', () {
        expect(orderStatusLabel(status), label);
      });
    }
  });

  group('orderStatusColor', () {
    test('every status has a colour', () {
      for (final status in OrderStatus.values) {
        expect(orderStatusColor(status), isNotNull);
      }
    });
  });
}
