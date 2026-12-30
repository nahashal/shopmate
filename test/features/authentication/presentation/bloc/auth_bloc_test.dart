import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shopmate/core/crash/crash_reporter.dart';
import 'package:shopmate/features/authentication/domain/entities/app_user.dart';
import 'package:shopmate/features/authentication/domain/failures/auth_failure.dart';
import 'package:shopmate/features/authentication/domain/repositories/auth_repository.dart';
import 'package:shopmate/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shopmate/features/authentication/presentation/bloc/auth_event.dart';
import 'package:shopmate/features/authentication/presentation/bloc/auth_state.dart';

import '../../../../helpers/test_data.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late MockAuthRepository repository;

  final user = makeUser();
  const genericError = 'Something went wrong. Please try again.';

  setUpAll(() {
    // AuthBloc tags Crashlytics with the user ID; tests have no Firebase.
    CrashReporter.disableForTests();
  });

  setUp(() {
    repository = MockAuthRepository();
  });

  group('AuthBloc', () {
    test('starts with status unknown (the splash screen)', () {
      expect(AuthBloc(repository).state, const AuthState());
    });

    blocTest<AuthBloc, AuthState>(
      'AuthStarted follows Firebase: signed in, then signed out',
      setUp: () {
        when(
          () => repository.authStateChanges,
        ).thenAnswer((_) => Stream<AppUser?>.fromIterable([user, null]));
      },
      build: () => AuthBloc(repository),
      act: (bloc) => bloc.add(const AuthStarted()),
      expect: () => [
        AuthState(status: AuthStatus.authenticated, user: user),
        const AuthState(status: AuthStatus.unauthenticated),
      ],
    );

    group('sign in', () {
      const event = AuthSignInRequested(
        email: 'test@example.com',
        password: 'secret123',
      );

      blocTest<AuthBloc, AuthState>(
        'success → spinner, then signed in',
        setUp: () {
          when(
            () => repository.signIn(
              email: any(named: 'email'),
              password: any(named: 'password'),
            ),
          ).thenAnswer((_) async => user);
        },
        build: () => AuthBloc(repository),
        act: (bloc) => bloc.add(event),
        expect: () => [
          const AuthState(isSubmitting: true),
          AuthState(status: AuthStatus.authenticated, user: user),
        ],
        verify: (_) {
          verify(
            () => repository.signIn(
              email: 'test@example.com',
              password: 'secret123',
            ),
          ).called(1);
        },
      );

      blocTest<AuthBloc, AuthState>(
        'wrong password → the repository message is shown',
        setUp: () {
          when(
            () => repository.signIn(
              email: any(named: 'email'),
              password: any(named: 'password'),
            ),
          ).thenThrow(const AuthFailure('Incorrect email or password.'));
        },
        build: () => AuthBloc(repository),
        act: (bloc) => bloc.add(event),
        expect: () => [
          const AuthState(isSubmitting: true),
          const AuthState(errorMessage: 'Incorrect email or password.'),
        ],
      );

      blocTest<AuthBloc, AuthState>(
        'an unexpected error → a generic message, never a crash',
        setUp: () {
          when(
            () => repository.signIn(
              email: any(named: 'email'),
              password: any(named: 'password'),
            ),
          ).thenThrow(Exception('boom'));
        },
        build: () => AuthBloc(repository),
        act: (bloc) => bloc.add(event),
        expect: () => [
          const AuthState(isSubmitting: true),
          const AuthState(errorMessage: genericError),
        ],
      );
    });

    group('register', () {
      const event = AuthRegisterRequested(
        name: 'Test User',
        email: 'test@example.com',
        password: 'secret123',
      );

      blocTest<AuthBloc, AuthState>(
        'success → spinner, then signed in',
        setUp: () {
          when(
            () => repository.register(
              name: any(named: 'name'),
              email: any(named: 'email'),
              password: any(named: 'password'),
            ),
          ).thenAnswer((_) async => user);
        },
        build: () => AuthBloc(repository),
        act: (bloc) => bloc.add(event),
        expect: () => [
          const AuthState(isSubmitting: true),
          AuthState(status: AuthStatus.authenticated, user: user),
        ],
      );

      blocTest<AuthBloc, AuthState>(
        'email already used → the repository message is shown',
        setUp: () {
          when(
            () => repository.register(
              name: any(named: 'name'),
              email: any(named: 'email'),
              password: any(named: 'password'),
            ),
          ).thenThrow(
            const AuthFailure('An account already exists with this email.'),
          );
        },
        build: () => AuthBloc(repository),
        act: (bloc) => bloc.add(event),
        expect: () => [
          const AuthState(isSubmitting: true),
          const AuthState(
            errorMessage: 'An account already exists with this email.',
          ),
        ],
      );
    });

    blocTest<AuthBloc, AuthState>(
      'sign out → asks Firebase to sign out (the stream does the rest)',
      setUp: () {
        when(() => repository.signOut()).thenAnswer((_) async {});
      },
      build: () => AuthBloc(repository),
      seed: () => AuthState(status: AuthStatus.authenticated, user: user),
      act: (bloc) => bloc.add(const AuthSignOutRequested()),
      expect: () => <AuthState>[],
      verify: (_) => verify(() => repository.signOut()).called(1),
    );

    group('update name', () {
      final renamed = makeUser(displayName: 'New Name');

      blocTest<AuthBloc, AuthState>(
        'success → the new name and "Name updated"',
        setUp: () {
          when(
            () => repository.updateDisplayName(any()),
          ).thenAnswer((_) async => renamed);
        },
        build: () => AuthBloc(repository),
        seed: () => AuthState(status: AuthStatus.authenticated, user: user),
        act: (bloc) => bloc.add(const AuthDisplayNameUpdateRequested('New Name')),
        expect: () => [
          AuthState(
            status: AuthStatus.authenticated,
            user: user,
            isSubmitting: true,
          ),
          AuthState(
            status: AuthStatus.authenticated,
            user: renamed,
            infoMessage: 'Name updated',
          ),
        ],
      );

      blocTest<AuthBloc, AuthState>(
        'failure → stays signed in with an error',
        setUp: () {
          when(
            () => repository.updateDisplayName(any()),
          ).thenThrow(Exception('offline'));
        },
        build: () => AuthBloc(repository),
        seed: () => AuthState(status: AuthStatus.authenticated, user: user),
        act: (bloc) => bloc.add(const AuthDisplayNameUpdateRequested('New Name')),
        expect: () => [
          AuthState(
            status: AuthStatus.authenticated,
            user: user,
            isSubmitting: true,
          ),
          AuthState(
            status: AuthStatus.authenticated,
            user: user,
            errorMessage: genericError,
          ),
        ],
      );
    });

    group('password reset', () {
      blocTest<AuthBloc, AuthState>(
        'success → "link sent" message with the email',
        setUp: () {
          when(
            () => repository.sendPasswordResetEmail(any()),
          ).thenAnswer((_) async {});
        },
        build: () => AuthBloc(repository),
        act: (bloc) =>
            bloc.add(const AuthPasswordResetRequested('test@example.com')),
        expect: () => [
          const AuthState(isSubmitting: true),
          const AuthState(
            infoMessage: 'Password reset link sent to test@example.com',
          ),
        ],
      );

      blocTest<AuthBloc, AuthState>(
        'failure → the repository message is shown',
        setUp: () {
          when(
            () => repository.sendPasswordResetEmail(any()),
          ).thenThrow(const AuthFailure('That email address is not valid.'));
        },
        build: () => AuthBloc(repository),
        act: (bloc) => bloc.add(const AuthPasswordResetRequested('bad')),
        expect: () => [
          const AuthState(isSubmitting: true),
          const AuthState(errorMessage: 'That email address is not valid.'),
        ],
      );
    });
  });
}
