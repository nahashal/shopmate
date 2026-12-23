import 'package:flutter_test/flutter_test.dart';
import 'package:shopmate/features/cart/presentation/bloc/cart_state.dart';

import '../../../../helpers/test_data.dart';

void main() {
  group('CartState', () {
    test('starts empty with nothing loading', () {
      const state = CartState();

      expect(state.isEmpty, isTrue);
      expect(state.itemCount, 0);
      expect(state.subtotal, 0);
      expect(state.isLoading, isFalse);
      expect(state.errorMessage, isNull);
    });

    group('itemCount', () {
      test('adds up quantities, not the number of rows', () {
        // 2 rows in the cart, but 5 things in total
        final state = CartState(
          items: [
            makeCartItem(id: 1, quantity: 2),
            makeCartItem(id: 2, quantity: 3),
          ],
        );

        expect(state.items.length, 2);
        expect(state.itemCount, 5);
      });
    });

    group('subtotal', () {
      test('adds price × quantity for every item', () {
        // (10.00 × 2) + (2.50 × 3) = 20.00 + 7.50 = 27.50
        final state = CartState(
          items: [
            makeCartItem(id: 1, price: 10.0, quantity: 2),
            makeCartItem(id: 2, price: 2.5, quantity: 3),
          ],
        );

        expect(state.subtotal, 27.5);
      });

      test('handles real-world prices with decimals', () {
        // 19.99 × 3 = 59.97, but a double may store 59.970000000000006
        final state = CartState(
          items: [makeCartItem(price: 19.99, quantity: 3)],
        );

        expect(state.subtotal, closeTo(59.97, 0.001));
      });
    });

    group('quantityOf', () {
      final state = CartState(
        items: [
          makeCartItem(id: 7, quantity: 4),
          makeCartItem(id: 9, quantity: 1),
        ],
      );

      test('returns the quantity of a product in the cart', () {
        expect(state.quantityOf(7), 4);
        expect(state.quantityOf(9), 1);
      });

      test('returns 0 for a product not in the cart', () {
        expect(state.quantityOf(42), 0);
      });
    });

    group('copyWith', () {
      test('keeps items and isLoading when they are not passed', () {
        final original = CartState(items: [makeCartItem()], isLoading: true);

        final copy = original.copyWith();

        expect(copy.items, original.items);
        expect(copy.isLoading, isTrue);
      });

      test('clears errorMessage unless a new one is passed', () {
        final withError = CartState(errorMessage: 'Could not update cart');

        // Any later change wipes the old error, so the snackbar
        // doesn't show the same message again.
        expect(withError.copyWith(isLoading: true).errorMessage, isNull);
        expect(
          withError.copyWith(errorMessage: 'New error').errorMessage,
          'New error',
        );
      });
    });

    test('two states with the same data are equal (Equatable)', () {
      final a = CartState(items: [makeCartItem(id: 1, quantity: 2)]);
      final b = CartState(items: [makeCartItem(id: 1, quantity: 2)]);

      expect(a, equals(b));
    });
  });
}
