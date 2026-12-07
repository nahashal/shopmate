import '../config/app_config.dart';

/// DummyJSON prices are in USD; Razorpay charges in INR.
class Currency {
  Currency._();

  static double usdToInr(double usd) => usd * AppConfig.inrPerUsd;

  /// Razorpay wants whole paise: ₹1,698.30 → 169830
  static int usdToPaise(double usd) => (usdToInr(usd) * 100).round();

  /// e.g. "₹1698.30"
  static String inr(double usd) => '₹${usdToInr(usd).toStringAsFixed(2)}';
}
