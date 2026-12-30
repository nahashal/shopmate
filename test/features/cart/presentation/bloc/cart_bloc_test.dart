import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shopmate/features/cart/domain/entities/cart_item.dart';
import 'package:shopmate/features/cart/domain/repositories/cart_repository.dart';
import 'package:shopmate/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:shopmate/features/cart/presentation/bloc/cart_event.dart';
import 'package:shopmate/features/cart/presentation/bloc/cart_state.dart';

import '../../../../helpers/test_data.dart';

class MockCartRepository extends Mock implements CartRepository {}

void main() {
  late MockCartRepository repository;

  const userId = 'user-1';
  const writeError = 'Could not update your cart. Check your connection.';

  setUpAll(() {
    registerFallbackValue(makeProduct());
  });

  setUp(() {
    repository = MockCartRepository();

    // Every write succeeds unless a test says otherwise.
    when(() => repository.addItem(any(), any())).thenAnswer((_) async {});
    when(
      () => repository.updateQuantity(any(), any(), any()),
    ).thenAnswer((_) async {});
    when(() => repository.removeItem(any(), any())).thenAnswer((_) async {});
    when(() => repository.clearCart(any())).thenAnswer((_) async {});
  });

  /// Firestore "sends" [items] as soon as the cart is watched.
  void cartInFirestore(List<CartItem> items) {
    when(
      () => repository.watchCart(userId),
    ).thenAnswer((_) => Stream.value(items));
  }

  /// Log in, then wait for Firestore's first update to arrive.
  Future<void> startCart(CartBloc bloc) async {
    bloc.add(const CartStarted(userId));
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }

  group('CartBloc', () {
    test('starts empty', () {
      expect(CartBloc(repository).state, const CartState());
    });

    group('watching the cart', () {
      final item = makeCartItem(quantity: 2);

      blocTest<CartBloc, CartState>(
        'CartStarted → loading, then the items from Firestore',
        setUp: () => cartInFirestore([item]),
        build: () => CartBloc(repository),
        act: (bloc) => bloc.add(const CartStarted(userId)),
        wait: const Duration(milliseconds: 50),
        expect: () => [
          const CartState(isLoading: true),
          CartState(items: [item]),
        ],
      );

      blocTest<CartBloc, CartState>(
        'a Firestore error shows an empty cart instead of spinning forever',
        setUp: () {
          when(
            () => repository.watchCart(userId),
          ).thenAnswer((_) => Stream.error(Exception('offline')));
        },
        build: () => CartBloc(repository),
        act: (bloc) => bloc.add(const CartStarted(userId)),
        wait: const Duration(milliseconds: 50),
        expect: () => [const CartState(isLoading: true), const CartState()],
      );

      blocTest<CartBloc, CartState>(
        'CartStopped (logout) empties the cart on screen',
        setUp: () => cartInFirestore([item]),
        build: () => CartBloc(repository),
        act: (bloc) async {
          await startCart(bloc);
          bloc.add(const CartStopped());
        },
        wait: const Duration(milliseconds: 50),
        expect: () => [
          const CartState(isLoading: true),
          CartState(items: [item]),
          const CartState(),
        ],
      );
    });

    blocTest<CartBloc, CartState>(
      'before login, cart events are ignored (no Firestore writes)',
      build: () => CartBloc(repository),
      act: (bloc) {
        bloc.add(CartItemAdded(makeProduct()));
        bloc.add(const CartItemRemoved(1));
        bloc.add(const CartCleared());
      },
      expect: () => <CartState>[],
      verify: (_) => verifyZeroInteractions(repository),
    );

    group('adding', () {
      blocTest<CartBloc, CartState>(
        'a new product → addItem',
        setUp: () => cartInFirestore([]),
        build: () => CartBloc(repository),
        act: (bloc) async {
          await startCart(bloc);
          bloc.add(CartItemAdded(makeProduct(id: 7)));
        },
        wait: const Duration(milliseconds: 50),
        verify: (_) {
          verify(
            () => repository.addItem(userId, makeProduct(id: 7)),
          ).called(1);
          verifyNever(() => repository.updateQuantity(any(), any(), any()));
        },
      );

      blocTest<CartBloc, CartState>(
        'a product already in the cart → quantity + 1',
        setUp: () => cartInFirestore([makeCartItem(id: 7, quantity: 2)]),
        build: () => CartBloc(repository),
        act: (bloc) async {
          await startCart(bloc);
          bloc.add(CartItemAdded(makeProduct(id: 7)));
        },
        wait: const Duration(milliseconds: 50),
        verify: (_) {
          verify(() => repository.updateQuantity(userId, 7, 3)).called(1);
          verifyNever(() => repository.addItem(any(), any()));
        },
      );

      blocTest<CartBloc, CartState>(
        'a product already at its stock limit → no write',
        setUp: () => cartInFirestore([
          makeCartItem(id: 7, quantity: 10, stock: 10),
        ]),
        build: () => CartBloc(repository),
        act: (bloc) async {
          await startCart(bloc);
          bloc.add(CartItemAdded(makeProduct(id: 7, stock: 10)));
        },
        wait: const Duration(milliseconds: 50),
        verify: (_) {
          verifyNever(() => repository.addItem(any(), any()));
          verifyNever(() => repository.updateQuantity(any(), any(), any()));
        },
      );
    });

    group('changing quantity', () {
      blocTest<CartBloc, CartState>(
        'a normal quantity → updateQuantity',
        setUp: () => cartInFirestore([makeCartItem(id: 7, quantity: 2)]),
        build: () => CartBloc(repository),
        act: (bloc) async {
          await startCart(bloc);
          bloc.add(const CartQuantityChanged(productId: 7, quantity: 4));
        },
        wait: const Duration(milliseconds: 50),
        verify: (_) {
          verify(() => repository.updateQuantity(userId, 7, 4)).called(1);
        },
      );

      blocTest<CartBloc, CartState>(
        'more than the stock → capped at the stock',
        setUp: () => cartInFirestore([
          makeCartItem(id: 7, quantity: 2, stock: 10),
        ]),
        build: () => CartBloc(repository),
        act: (bloc) async {
          await startCart(bloc);
          bloc.add(const CartQuantityChanged(productId: 7, quantity: 50));
        },
        wait: const Duration(milliseconds: 50),
        verify: (_) {
          verify(() => repository.updateQuantity(userId, 7, 10)).called(1);
        },
      );

      blocTest<CartBloc, CartState>(
        'quantity 0 → the item is removed',
        setUp: () => cartInFirestore([makeCartItem(id: 7, quantity: 1)]),
        build: () => CartBloc(repository),
        act: (bloc) async {
          await startCart(bloc);
          bloc.add(const CartQuantityChanged(productId: 7, quantity: 0));
        },
        wait: const Duration(milliseconds: 50),
        verify: (_) {
          verify(() => repository.removeItem(userId, 7)).called(1);
          verifyNever(() => repository.updateQuantity(any(), any(), any()));
        },
      );

      blocTest<CartBloc, CartState>(
        'a product not in the cart → nothing happens',
        setUp: () => cartInFirestore([makeCartItem(id: 7)]),
        build: () => CartBloc(repository),
        act: (bloc) async {
          await startCart(bloc);
          bloc.add(const CartQuantityChanged(productId: 99, quantity: 3));
        },
        wait: const Duration(milliseconds: 50),
        verify: (_) {
          verifyNever(() => repository.updateQuantity(any(), any(), any()));
        },
      );
    });

    blocTest<CartBloc, CartState>(
      'removing an item → removeItem',
      setUp: () => cartInFirestore([makeCartItem(id: 7)]),
      build: () => CartBloc(repository),
      act: (bloc) async {
        await startCart(bloc);
        bloc.add(const CartItemRemoved(7));
      },
      wait: const Duration(milliseconds: 50),
      verify: (_) => verify(() => repository.removeItem(userId, 7)).called(1),
    );

    blocTest<CartBloc, CartState>(
      'clearing → clearCart',
      setUp: () => cartInFirestore([makeCartItem(id: 7)]),
      build: () => CartBloc(repository),
      act: (bloc) async {
        await startCart(bloc);
        bloc.add(const CartCleared());
      },
      wait: const Duration(milliseconds: 50),
      verify: (_) => verify(() => repository.clearCart(userId)).called(1),
    );

    blocTest<CartBloc, CartState>(
      'a failed write shows a friendly error',
      setUp: () {
        cartInFirestore([]);
        when(
          () => repository.addItem(any(), any()),
        ).thenThrow(Exception('offline'));
      },
      build: () => CartBloc(repository),
      act: (bloc) async {
        await startCart(bloc);
        bloc.add(CartItemAdded(makeProduct()));
      },
      wait: const Duration(milliseconds: 50),
      expect: () => [
        const CartState(isLoading: true),
        const CartState(),
        const CartState(errorMessage: writeError),
      ],
    );
  });
}
