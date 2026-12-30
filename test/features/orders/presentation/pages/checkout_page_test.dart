import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shopmate/features/addresses/presentation/bloc/address_bloc.dart';
import 'package:shopmate/features/addresses/presentation/bloc/address_event.dart';
import 'package:shopmate/features/addresses/presentation/bloc/address_state.dart';
import 'package:shopmate/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shopmate/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shopmate/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shopmate/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:shopmate/features/cart/presentation/bloc/cart_event.dart';
import 'package:shopmate/features/cart/presentation/bloc/cart_state.dart';
import 'package:shopmate/features/orders/presentation/bloc/checkout_bloc.dart';
import 'package:shopmate/features/orders/presentation/bloc/checkout_event.dart';
import 'package:shopmate/features/orders/presentation/bloc/checkout_state.dart';
import 'package:shopmate/features/orders/presentation/pages/checkout_page.dart';
import 'package:shopmate/features/payments/domain/entities/payment_method.dart';
import 'package:shopmate/injection_container.dart';

import '../../../../helpers/test_data.dart';

class MockCheckoutBloc extends MockBloc<CheckoutEvent, CheckoutState>
    implements CheckoutBloc {}

class MockCartBloc extends MockBloc<CartEvent, CartState> implements CartBloc {}

class MockAddressBloc extends MockBloc<AddressEvent, AddressState>
    implements AddressBloc {}

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

class FakeCheckoutEvent extends Fake implements CheckoutEvent {}

class FakeCartEvent extends Fake implements CartEvent {}

class FakeAddressEvent extends Fake implements AddressEvent {}

class FakeAuthEvent extends Fake implements AuthEvent {}

void main() {
  late MockCheckoutBloc checkoutBloc;
  late MockCartBloc cartBloc;
  late MockAddressBloc addressBloc;
  late MockAuthBloc authBloc;

  // 2 × $10 = $20
  final cartItem = makeCartItem(title: 'Headphones', price: 10.0, quantity: 2);

  setUpAll(() {
    registerFallbackValue(FakeCheckoutEvent());
    registerFallbackValue(FakeCartEvent());
    registerFallbackValue(FakeAddressEvent());
    registerFallbackValue(FakeAuthEvent());
  });

  setUp(() {
    checkoutBloc = MockCheckoutBloc();
    cartBloc = MockCartBloc();
    addressBloc = MockAddressBloc();
    authBloc = MockAuthBloc();

    // Razorpay not available here (like web/desktop): cash on delivery only
    when(() => checkoutBloc.onlinePaymentAvailable).thenReturn(false);
    whenListen(
      checkoutBloc,
      const Stream<CheckoutState>.empty(),
      initialState: const CheckoutState(),
    );
    whenListen(
      cartBloc,
      const Stream<CartState>.empty(),
      initialState: CartState(items: [cartItem]),
    );
    whenListen(
      addressBloc,
      const Stream<AddressState>.empty(),
      initialState: AddressState(
        addresses: [makeSavedAddress(id: 'a1', isDefault: true)],
      ),
    );
    whenListen(
      authBloc,
      const Stream<AuthState>.empty(),
      initialState: AuthState(
        status: AuthStatus.authenticated,
        user: makeUser(),
      ),
    );

    // CheckoutPage asks get_it for its CheckoutBloc: hand it our fake
    getIt.registerFactory<CheckoutBloc>(() => checkoutBloc);
  });

  tearDown(() async {
    await getIt.reset();
  });

  Future<void> pumpCheckout(WidgetTester tester) async {
    // Tall enough that the whole form is built and visible
    tester.view.physicalSize = const Size(400, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<CartBloc>.value(value: cartBloc),
          BlocProvider<AddressBloc>.value(value: addressBloc),
          BlocProvider<AuthBloc>.value(value: authBloc),
        ],
        child: const MaterialApp(home: CheckoutPage()),
      ),
    );
  }

  String fieldText(WidgetTester tester, String label) {
    final field = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, label),
    );
    return field.controller!.text;
  }

  final placeOrderButton = find.widgetWithText(
    ElevatedButton,
    'Place order · \$20.00',
  );

  group('CheckoutPage', () {
    testWidgets('without Razorpay → cash on delivery, "Pay online" disabled', (
      tester,
    ) async {
      await pumpCheckout(tester);

      expect(find.text('Not available on this device'), findsOneWidget);
      expect(placeOrderButton, findsOneWidget);
      // The INR line only shows for online payment
      expect(find.text('You pay (INR)'), findsNothing);
    });

    testWidgets('pre-fills the form from the default saved address', (
      tester,
    ) async {
      await pumpCheckout(tester);

      expect(fieldText(tester, 'Full name'), 'Test User');
      expect(fieldText(tester, 'Phone number'), '9876543210');
      expect(fieldText(tester, 'House, street, area'), '12 Test Street');
      expect(fieldText(tester, 'City'), 'Kozhikode');
      expect(fieldText(tester, 'PIN'), '673001');
    });

    testWidgets('shows the cart items and total', (tester) async {
      await pumpCheckout(tester);

      expect(find.text('Headphones × 2'), findsOneWidget);
      expect(find.text('Free'), findsOneWidget);
    });

    testWidgets('empty form → every field error, nothing sent', (
      tester,
    ) async {
      // No saved address and no display name: the form starts empty
      whenListen(
        addressBloc,
        const Stream<AddressState>.empty(),
        initialState: const AddressState(),
      );
      whenListen(
        authBloc,
        const Stream<AuthState>.empty(),
        initialState: AuthState(
          status: AuthStatus.authenticated,
          user: makeUser(displayName: null),
        ),
      );
      await pumpCheckout(tester);

      await tester.tap(placeOrderButton);
      await tester.pump();

      expect(find.text('Enter your name'), findsOneWidget);
      expect(find.text('Enter a 10-digit phone number'), findsOneWidget);
      expect(find.text('Enter your address'), findsOneWidget);
      expect(find.text('Enter your city'), findsOneWidget);
      expect(find.text('Enter a 6-digit PIN'), findsOneWidget);
      verifyNever(() => checkoutBloc.add(any()));
    });

    testWidgets('valid form → sends the order as cash on delivery', (
      tester,
    ) async {
      await pumpCheckout(tester);

      await tester.tap(placeOrderButton);
      await tester.pump();

      final event =
          verify(() => checkoutBloc.add(captureAny())).captured.single
              as CheckoutSubmitted;
      expect(event.userId, 'user-1');
      expect(event.customerEmail, 'test@example.com');
      expect(event.items, [cartItem]);
      expect(event.address, makeAddress());
      expect(event.paymentMethod, PaymentMethod.cashOnDelivery);
    });

    testWidgets('while saving → spinner and a disabled button', (
      tester,
    ) async {
      whenListen(
        checkoutBloc,
        const Stream<CheckoutState>.empty(),
        initialState: const CheckoutState(status: CheckoutStatus.submitting),
      );
      await pumpCheckout(tester);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(button.onPressed, isNull);
    });

    testWidgets('an error from the bloc appears in a snackbar', (
      tester,
    ) async {
      whenListen(
        checkoutBloc,
        Stream.fromIterable([
          const CheckoutState(
            status: CheckoutStatus.failure,
            errorMessage: 'Could not place your order.',
          ),
        ]),
        initialState: const CheckoutState(),
      );
      await pumpCheckout(tester);

      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('Could not place your order.'), findsOneWidget);
    });
  });
}
