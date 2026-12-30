import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shopmate/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:shopmate/features/cart/presentation/bloc/cart_event.dart';
import 'package:shopmate/features/cart/presentation/bloc/cart_state.dart';
import 'package:shopmate/features/cart/presentation/pages/cart_page.dart';

import '../../../../helpers/test_data.dart';

class MockCartBloc extends MockBloc<CartEvent, CartState> implements CartBloc {}

class FakeCartEvent extends Fake implements CartEvent {}

void main() {
  late MockCartBloc cartBloc;

  // (10.00 × 2) + (2.50 × 3) = 27.50, and 5 things in total
  final twoItems = CartState(
    items: [
      makeCartItem(id: 1, title: 'Headphones', price: 10.0, quantity: 2),
      makeCartItem(id: 2, title: 'Phone case', price: 2.5, quantity: 3),
    ],
  );

  setUpAll(() => registerFallbackValue(FakeCartEvent()));

  setUp(() => cartBloc = MockCartBloc());

  void cartIs(CartState state) {
    whenListen(cartBloc, const Stream<CartState>.empty(), initialState: state);
  }

  Future<void> pumpCartPage(
    WidgetTester tester, {
    VoidCallback? onStartShopping,
  }) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      BlocProvider<CartBloc>.value(
        value: cartBloc,
        child: MaterialApp(home: CartPage(onStartShopping: onStartShopping)),
      ),
    );
  }

  group('CartPage', () {
    testWidgets('empty cart → message and "Start shopping"', (tester) async {
      cartIs(const CartState());
      var tapped = false;
      await pumpCartPage(tester, onStartShopping: () => tapped = true);

      expect(find.text('My Cart'), findsOneWidget);
      expect(find.text('Your cart is empty'), findsOneWidget);
      expect(find.text('Checkout'), findsNothing);
      expect(find.text('Clear'), findsNothing);

      await tester.tap(find.text('Start shopping'));
      expect(tapped, isTrue);
    });

    testWidgets('loading → spinner, no summary', (tester) async {
      cartIs(const CartState(isLoading: true));
      await pumpCartPage(tester);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Checkout'), findsNothing);
    });

    testWidgets('with items → count in the title, items and the total', (
      tester,
    ) async {
      cartIs(twoItems);
      await pumpCartPage(tester);

      expect(find.text('My Cart (5)'), findsOneWidget);
      expect(find.text('Headphones'), findsOneWidget);
      expect(find.text('Phone case'), findsOneWidget);
      // Subtotal and Total rows both show $27.50
      expect(find.text('\$27.50'), findsNWidgets(2));
      expect(find.text('Checkout'), findsOneWidget);
    });

    testWidgets('the bin icon removes that item', (tester) async {
      cartIs(twoItems);
      await pumpCartPage(tester);

      await tester.tap(find.byIcon(Icons.delete_outline).first);

      verify(() => cartBloc.add(const CartItemRemoved(1))).called(1);
    });

    testWidgets('+ asks for one more', (tester) async {
      cartIs(twoItems);
      await pumpCartPage(tester);

      await tester.tap(find.byIcon(Icons.add).first);

      verify(
        () => cartBloc.add(
          const CartQuantityChanged(productId: 1, quantity: 3),
        ),
      ).called(1);
    });

    testWidgets('+ does nothing when the item is at its stock limit', (
      tester,
    ) async {
      cartIs(CartState(items: [makeCartItem(quantity: 10, stock: 10)]));
      await pumpCartPage(tester);

      await tester.tap(find.byIcon(Icons.add));

      verifyNever(() => cartBloc.add(any()));
    });

    testWidgets('Clear asks first, then clears the cart', (tester) async {
      cartIs(twoItems);
      await pumpCartPage(tester);

      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(find.text('Clear cart?'), findsOneWidget);

      // The dialog's "Clear" button (the AppBar one is underneath)
      await tester.tap(find.widgetWithText(TextButton, 'Clear').last);
      await tester.pumpAndSettle();

      verify(() => cartBloc.add(const CartCleared())).called(1);
    });

    testWidgets('cancelling the Clear dialog keeps the cart', (tester) async {
      cartIs(twoItems);
      await pumpCartPage(tester);

      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      verifyNever(() => cartBloc.add(any()));
    });
  });
}
