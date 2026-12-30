import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shopmate/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shopmate/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shopmate/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shopmate/features/authentication/presentation/pages/register_page.dart';

import '../../../../helpers/test_data.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

class FakeAuthEvent extends Fake implements AuthEvent {}

void main() {
  late MockAuthBloc authBloc;

  const signedOut = AuthState(status: AuthStatus.unauthenticated);

  setUpAll(() => registerFallbackValue(FakeAuthEvent()));

  setUp(() {
    authBloc = MockAuthBloc();
    whenListen(
      authBloc,
      const Stream<AuthState>.empty(),
      initialState: signedOut,
    );
  });

  void setScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  Future<void> pumpRegisterPage(WidgetTester tester) async {
    setScreen(tester);
    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: const MaterialApp(home: RegisterPage()),
      ),
    );
  }

  final nameField = find.widgetWithText(TextFormField, 'Full name');
  final emailField = find.widgetWithText(TextFormField, 'Email');
  final passwordField = find.widgetWithText(TextFormField, 'Password');
  final confirmField = find.widgetWithText(TextFormField, 'Confirm password');
  final createButton = find.widgetWithText(ElevatedButton, 'Create account');

  Future<void> fillForm(
    WidgetTester tester, {
    String name = 'Test User',
    String email = 'test@example.com',
    String password = 'secret123',
    String? confirm,
  }) async {
    await tester.enterText(nameField, name);
    await tester.enterText(emailField, email);
    await tester.enterText(passwordField, password);
    await tester.enterText(confirmField, confirm ?? password);
  }

  group('RegisterPage', () {
    testWidgets('shows the form', (tester) async {
      await pumpRegisterPage(tester);

      // The title and the button both say "Create account"
      expect(find.text('Create account'), findsNWidgets(2));
      expect(nameField, findsOneWidget);
      expect(emailField, findsOneWidget);
      expect(passwordField, findsOneWidget);
      expect(confirmField, findsOneWidget);
    });

    testWidgets('empty form → errors, and nothing is sent', (tester) async {
      await pumpRegisterPage(tester);

      await tester.tap(createButton);
      await tester.pump();

      expect(find.text('Enter your name'), findsOneWidget);
      expect(find.text('Enter your email'), findsOneWidget);
      expect(find.text('Create a password'), findsOneWidget);
      verifyNever(() => authBloc.add(any()));
    });

    testWidgets('password under 6 characters is rejected', (tester) async {
      await pumpRegisterPage(tester);

      await fillForm(tester, password: '12345');
      await tester.tap(createButton);
      await tester.pump();

      expect(find.text('Use at least 6 characters'), findsOneWidget);
      verifyNever(() => authBloc.add(any()));
    });

    testWidgets('passwords that don\'t match are rejected', (tester) async {
      await pumpRegisterPage(tester);

      await fillForm(tester, password: 'secret123', confirm: 'secret124');
      await tester.tap(createButton);
      await tester.pump();

      expect(find.text('Passwords do not match'), findsOneWidget);
      verifyNever(() => authBloc.add(any()));
    });

    testWidgets('valid form → sends AuthRegisterRequested', (tester) async {
      await pumpRegisterPage(tester);

      await fillForm(tester);
      await tester.tap(createButton);
      await tester.pump();

      verify(
        () => authBloc.add(
          const AuthRegisterRequested(
            name: 'Test User',
            email: 'test@example.com',
            password: 'secret123',
          ),
        ),
      ).called(1);
    });

    testWidgets('while submitting → spinner and a disabled button', (
      tester,
    ) async {
      whenListen(
        authBloc,
        const Stream<AuthState>.empty(),
        initialState: const AuthState(
          status: AuthStatus.unauthenticated,
          isSubmitting: true,
        ),
      );
      await pumpRegisterPage(tester);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(button.onPressed, isNull);
    });

    testWidgets('an error from the bloc appears in a snackbar', (tester) async {
      whenListen(
        authBloc,
        Stream.fromIterable([
          const AuthState(
            status: AuthStatus.unauthenticated,
            errorMessage: 'An account already exists with this email.',
          ),
        ]),
        initialState: signedOut,
      );
      await pumpRegisterPage(tester);

      await tester.pump();
      await tester.pumpAndSettle();

      expect(
        find.text('An account already exists with this email.'),
        findsOneWidget,
      );
    });

    testWidgets('once signed in, goes back to the first screen', (
      tester,
    ) async {
      final states = StreamController<AuthState>();
      addTearDown(states.close);
      whenListen(authBloc, states.stream, initialState: signedOut);

      final navigator = GlobalKey<NavigatorState>();
      setScreen(tester);
      await tester.pumpWidget(
        BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: MaterialApp(
            navigatorKey: navigator,
            home: const Scaffold(body: Text('First screen')),
          ),
        ),
      );

      // Open Register on top of the first screen, like from Login
      navigator.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const RegisterPage()),
      );
      await tester.pumpAndSettle();
      expect(find.text('First screen'), findsNothing);

      // Firebase says the new account is signed in
      states.add(AuthState(status: AuthStatus.authenticated, user: makeUser()));
      await tester.pumpAndSettle();

      expect(find.text('First screen'), findsOneWidget);
      expect(createButton, findsNothing);
    });
  });
}
