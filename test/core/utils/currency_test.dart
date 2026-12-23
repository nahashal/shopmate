import 'package:flutter_test/flutter_test.dart';
import 'package:shopmate/core/utils/currency.dart';

void main() {
  group('Currency', () {
    group('usdToInr', () {
      test('multiplies USD by the exchange rate (85)', () {
        // Arrange + Act
        final result = Currency.usdToInr(10);

        // Assert
        expect(result, 850.0);
      });

      test('returns 0 for 0', () {
        expect(Currency.usdToInr(0), 0);
      });
    });

    group('usdToPaise', () {
      test('converts USD to whole paise for Razorpay', () {
        // $19.98 → ₹1698.30 → 169830 paise
        expect(Currency.usdToPaise(19.98), 169830);
      });

      test('rounds instead of cutting off decimals', () {
        // 0.03 × 85 × 100 = 254.99999999999997 in floating point.
        // .toInt() would give 254 (wrong). .round() gives 255 (right).
        expect(Currency.usdToPaise(0.03), 255);
      });
    });

    group('inr', () {
      test('formats with the rupee sign and 2 decimals', () {
        expect(Currency.inr(19.98), '₹1698.30');
      });

      test('formats zero as ₹0.00', () {
        expect(Currency.inr(0), '₹0.00');
      });
    });
  });
}
