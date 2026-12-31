import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../../core/config/app_config.dart';
import '../domain/entities/payment_request.dart';
import '../domain/entities/payment_result.dart';
import '../domain/repositories/payment_gateway.dart';

class RazorpayPaymentGateway implements PaymentGateway {
  Razorpay? _razorpay;

  /// Waits for Razorpay's callback and hands the result to pay().
  Completer<PaymentResult>? _completer;

  /// razorpay_flutter only works on Android and iOS.
  static bool get _platformSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  bool get isAvailable => _platformSupported && AppConfig.hasRazorpayKey;

  @override
  Future<PaymentResult> pay(PaymentRequest request) {
    if (!isAvailable) {
      return Future.value(
        const PaymentFailed('Online payment is not available on this device.'),
      );
    }

    // Only one payment at a time
    if (_completer != null && !_completer!.isCompleted) {
      return _completer!.future;
    }

    final razorpay = _razorpay ??= _createRazorpay();
    _completer = Completer<PaymentResult>();

    final options = {
      'key': AppConfig.razorpayKeyId,
      'amount': request.amountInPaise,
      'currency': request.currency,
      'name': 'ShopMate',
      'description': request.description,
      'prefill': {
        'name': request.customerName,
        'email': request.customerEmail,
        'contact': request.customerPhone,
      },
      'theme': {'color': '#849F35'}, // AppColors.primaryDark
    };

    try {
      razorpay.open(options); // Shows Razorpay's own payment screen
    } catch (error) {
      _finish(PaymentFailed('Could not open payment: $error'));
    }

    // pay() returns NOW, but this Future only completes when a
    // callback below calls _finish(...)
    return _completer!.future;
  }

  Razorpay _createRazorpay() {
    final razorpay = Razorpay();
    razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onSuccess);
    razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onError);
    razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);
    return razorpay;
  }

  void _onSuccess(PaymentSuccessResponse response) {
    final paymentId = response.paymentId;
    _finish(
      paymentId == null
          ? const PaymentFailed(
              'Payment succeeded but no payment ID was returned.',
            )
          : PaymentSuccess(paymentId),
    );
  }

  void _onError(PaymentFailureResponse response) {
    if (response.code == Razorpay.PAYMENT_CANCELLED) {
      _finish(const PaymentCancelled());
    } else {
      _finish(
        PaymentFailed(response.message ?? 'Payment failed. Please try again.'),
      );
    }
  }

  void _onExternalWallet(ExternalWalletResponse response) {
    // The user chose a wallet app (e.g. Paytm). Razorpay reports the
    // final result through success/error, so nothing to finish here.
    if (kDebugMode) {
      debugPrint('RAZORPAY external wallet: ${response.walletName}');
    }
  }

  void _finish(PaymentResult result) {
    final completer = _completer;
    if (completer != null && !completer.isCompleted) {
      completer.complete(result);
    }
  }

  @override
  void dispose() {
    _finish(const PaymentCancelled()); // Don't leave anyone waiting forever
    _razorpay?.clear(); // Removes all the listeners
    _razorpay = null;
  }
}
