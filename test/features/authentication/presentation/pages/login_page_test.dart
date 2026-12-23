import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shopmate/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shopmate/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shopmate/features/authentication/presentation/bloc/auth_state.dart';
import 'package:shopmate/features/authentication/presentation/pages/login_page.dart';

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

  /// Shows LoginPage on a 400 × 900 phone screen, using our fake AuthBloc.
  Future<void> pumpLoginPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: const MaterialApp(home: LoginPage()),
      ),
    );
  }

  final emailField = find.widgetWithText(TextFormField, 'Email');
  final passwordField = find.widgetWithText(TextFormField, 'Password');
  final signInButton = find.widgetWithText(ElevatedButton, 'Sign in');

  group('LoginPage', () {
    testWidgets('shows the sign-in form', (tester) async {
      await pumpLoginPage(tester);

      expect(find.text('Welcome back'), findsOneWidget);
      expect(emailField, findsOneWidget);
      expect(passwordField, findsOneWidget);
      expect(signInButton, findsOneWidget);
    });

    testWidgets('empty form → shows both errors and does NOT sign in', (
      tester,
    ) async {
      await pumpLoginPage(tester);

      await tester.tap(signInButton);
      await tester.pump();

      expect(find.text('Enter your email'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget);
      verifyNever(() => authBloc.add(any()));
    });

    testWidgets('badly formed email → "Enter a valid email"', (tester) async {
      await pumpLoginPage(tester);

      await tester.enterText(emailField, 'not-an-email');
      await tester.enterText(passwordField, 'secret123');
      await tester.tap(signInButton);
      await tester.pump();

      expect(find.text('Enter a valid email'), findsOneWidget);
      verifyNever(() => authBloc.add(any()));
    });

    testWidgets('valid form → sends AuthSignInRequested with what was typed', (
      tester,
    ) async {
      await pumpLoginPage(tester);

      await tester.enterText(emailField, 'test@example.com');
      await tester.enterText(passwordField, 'secret123');
      await tester.tap(signInButton);
      await tester.pump();

      verify(
        () => authBloc.add(
          const AuthSignInRequested(
            email: 'test@example.com',
            password: 'secret123',
          ),
        ),
      ).called(1);
      expect(find.text('Enter your email'), findsNothing);
      expect(find.text('Enter your password'), findsNothing);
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
      await pumpLoginPage(tester);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Sign in'), findsNothing);

      final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(button.onPressed, isNull);
    });

    testWidgets('an error from the bloc appears in a snackbar', (tester) async {
      whenListen(
        authBloc,
        Stream.fromIterable([
          const AuthState(
            status: AuthStatus.unauthenticated,
            errorMessage: 'Incorrect email or password.',
          ),
        ]),
        initialState: signedOut,
      );
      await pumpLoginPage(tester);

      await tester.pump(); // deliver the new state to the BlocListener
      await tester.pumpAndSettle(); // let the snackbar slide in

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Incorrect email or password.'), findsOneWidget);
    });

    testWidgets('the eye icon shows and hides the password', (tester) async {
      await pumpLoginPage(tester);

      TextField passwordInput() => tester.widget<TextField>(
        find.descendant(of: passwordField, matching: find.byType(TextField)),
      );

      expect(passwordInput().obscureText, isTrue);

      await tester.tap(find.byIcon(Icons.visibility_outlined));
      await tester.pump();

      expect(passwordInput().obscureText, isFalse);
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
    });
  });
}
