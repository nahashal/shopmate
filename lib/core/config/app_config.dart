/// Settings injected at build time with:
///   flutter run --dart-define-from-file=config/dev.json
class AppConfig {
  AppConfig._();

  /// Razorpay public Key ID (rzp_test_... or rzp_live_...).
  /// Empty if the app was started without the config file.
  static const razorpayKeyId = String.fromEnvironment('RAZORPAY_KEY_ID');

  static bool get hasRazorpayKey => razorpayKeyId.isNotEmpty;

  /// DummyJSON prices are in US dollars, but Razorpay charges in rupees.
  /// Set this to the current exchange rate.
  static const inrPerUsd = 85.0;
}
