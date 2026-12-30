import 'package:flutter_test/flutter_test.dart';
import 'package:shopmate/features/authentication/presentation/utils/auth_validators.dart';

void main() {
  group('AuthValidators.name', () {
    test('rejects empty, null and spaces-only names', () {
      expect(AuthValidators.name(null), 'Enter your name');
      expect(AuthValidators.name(''), 'Enter your name');
      expect(AuthValidators.name('   '), 'Enter your name');
    });

    test('accepts a real name', () {
      expect(AuthValidators.name('Nahashal'), isNull);
    });
  });

  group('AuthValidators.email', () {
    test('asks for an email when empty', () {
      expect(AuthValidators.email(null), 'Enter your email');
      expect(AuthValidators.email(''), 'Enter your email');
      expect(AuthValidators.email('   '), 'Enter your email');
    });

    // Each of these is missing a part an email needs.
    const badEmails = [
      'plainaddress', // no @
      'no-at-sign.com', // no @
      'missing@domain', // no dot after @
      'two@@at.com', // two @
      'spaces in@mail.com', // space inside
      '@nouser.com', // nothing before @
    ];

    for (final email in badEmails) {
      test('rejects "$email"', () {
        expect(AuthValidators.email(email), 'Enter a valid email');
      });
    }

    const goodEmails = [
      'test@example.com',
      'first.last@shop.co.in',
      '  test@example.com  ', // spaces around are trimmed
    ];

    for (final email in goodEmails) {
      test('accepts "$email"', () {
        expect(AuthValidators.email(email), isNull);
      });
    }
  });

  group('AuthValidators.required (login password)', () {
    test('asks for a password when empty', () {
      expect(AuthValidators.required(null), 'Enter your password');
      expect(AuthValidators.required(''), 'Enter your password');
    });

    test('does not trim: spaces can be part of a password', () {
      expect(AuthValidators.required('   '), isNull);
    });
  });

  group('AuthValidators.newPassword (register)', () {
    test('asks for a password when empty', () {
      expect(AuthValidators.newPassword(null), 'Create a password');
      expect(AuthValidators.newPassword(''), 'Create a password');
    });

    test('rejects 5 characters (one under the limit)', () {
      expect(AuthValidators.newPassword('12345'), 'Use at least 6 characters');
    });

    test('accepts exactly 6 characters (the limit)', () {
      expect(AuthValidators.newPassword('123456'), isNull);
    });
  });
}
