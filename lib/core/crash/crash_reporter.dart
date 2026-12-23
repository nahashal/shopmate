import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// One place for all crash reporting in ShopMate.
/// Crashlytics only works on Android and iOS. On web and Windows every
/// method here quietly does nothing, so the rest of the app can call it
/// without checking the platform.
class CrashReporter {
  CrashReporter._(); // no instances: everything is static

  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Shows the test buttons in Settings. Off unless you build with
  /// --dart-define=SHOW_CRASH_TEST=true, so real users never see them.
  static const showCrashTest = bool.fromEnvironment('SHOW_CRASH_TEST');

  /// Crashlytics on supported platforms, null everywhere else.
  /// Tests run without Firebase. They call disableForTests() once,
  /// and every method below becomes a no-op.
  static bool _enabled = true;

  @visibleForTesting
  static void disableForTests() => _enabled = false;

  /// Crashlytics on supported platforms, null everywhere else.
  static FirebaseCrashlytics? get _crashlytics =>
      _enabled && isSupported ? FirebaseCrashlytics.instance : null;

  /// Call once in main(), after Firebase.initializeApp().
  static Future<void> init() async {
    final crashlytics = _crashlytics;
    if (crashlytics == null) return; // web / Windows: keep Flutter's defaults

    // Only send reports from release builds.
    await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);

    // errors of flutter widgets/gestures
    FlutterError.onError = crashlytics.recordFlutterFatalError;

    // errors realted to async
    PlatformDispatcher.instance.onError = (error, stack) {
      crashlytics.recordError(error, stack, fatal: true);
      return true;
    };
  }

  /// Report a caught error that didn't crash the app (a non-fatal).
  static Future<void> recordError(
    Object error,
    StackTrace? stack, {
    String? reason,
    bool fatal = false,
  }) async {
    final crashlytics = _crashlytics;
    if (crashlytics == null) {
      debugPrint('CrashReporter (not sent): $reason $error');
      return;
    }
    await crashlytics.recordError(error, stack, reason: reason, fatal: fatal);
  }

  /// A breadcrumb: a short line attached to the next report.
  static void log(String message) {
    _crashlytics?.log(message);
  }

  /// Tag reports with the signed-in user (empty string = signed out).
  static Future<void> setUser(String? uid) async {
    await _crashlytics?.setUserIdentifier(uid ?? '');
  }

  /// Extra context shown on each report, e.g. payment_method = online.
  static Future<void> setKey(String key, Object value) async {
    await _crashlytics?.setCustomKey(key, value);
  }

  /// Throws on purpose, to check that fatal crashes reach the console.
  static Never testCrash() {
    throw StateError('ShopMate test crash from Settings');
  }
}
