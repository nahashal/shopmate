import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shopmate/core/crash/crash_reporter.dart';
import 'package:shopmate/firebase_options.dart';
import 'package:shopmate/injection_container.dart';
import 'package:shopmate/main.dart';

/// From config/dev.json via --dart-define-from-file. Never hard-code these.
const testEmail = String.fromEnvironment('TEST_EMAIL');
const testPassword = String.fromEnvironment('TEST_PASSWORD');

/// Real Firebase and real network take real time. Keep drawing frames
/// until [finder] appears, or fail after [timeout].
Future<void> pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
  throw TestFailure('Waited ${timeout.inSeconds}s but never found: $finder');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    CrashReporter.disableForTests();
    setupDependencies();

    // Start every run signed out, whatever the phone was doing before.
    await FirebaseAuth.instance.signOut();
  });

  tearDownAll(() async {
    await FirebaseAuth.instance.signOut();
  });

  testWidgets('sign-in journey: splash → login → wrong password → sign in', (
    tester,
  ) async {
    final emailField = find.widgetWithText(TextFormField, 'Email');
    final passwordField = find.widgetWithText(TextFormField, 'Password');
    final signInButton = find.widgetWithText(ElevatedButton, 'Sign in');

    // ── 1. Launch: splash, then the login screen ────────────────────
    await tester.pumpWidget(const ShopMateApp());
    await pumpUntilFound(tester, find.text('Welcome back'));

    // ── 2. Wrong password: a real round trip to Firebase ────────────
    await tester.enterText(emailField, 'nobody.shopmate.test@example.com');
    await tester.enterText(passwordField, 'wrong-password-123');
    await tester.ensureVisible(signInButton);
    await tester.tap(signInButton);

    await pumpUntilFound(tester, find.text('Incorrect email or password.'));

    // ── 3. Real sign-in with your account ───────────────────────────
    if (testEmail.isEmpty || testPassword.isEmpty) {
      debugPrint('No TEST_EMAIL/TEST_PASSWORD given: skipping real sign-in.');
      return;
    }

    await tester.enterText(emailField, testEmail);
    await tester.enterText(passwordField, testPassword);
    await tester.ensureVisible(signInButton);
    await tester.tap(signInButton);

    await pumpUntilFound(tester, find.text('Search all products...'));
    expect(find.text('Welcome back'), findsNothing);
  });
}
