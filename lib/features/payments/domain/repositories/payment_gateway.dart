import '../entities/payment_request.dart';
import '../entities/payment_result.dart';

/// Takes payments. The app only knows this contract, not Razorpay.
abstract class PaymentGateway {
  /// False on platforms the gateway can't run on (web, desktop)
  /// or when it isn't configured.
  bool get isAvailable;

  /// Opens the payment screen and completes when the user
  /// pays, cancels or the payment fails.
  Future<PaymentResult> pay(PaymentRequest request);

  /// Releases resources. Call when the checkout screen closes.
  void dispose();
}
