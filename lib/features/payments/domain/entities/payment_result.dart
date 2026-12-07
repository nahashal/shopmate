/// The outcome of a payment attempt. Exactly one of three things happens.
sealed class PaymentResult {
  const PaymentResult();
}

/// Money was taken. paymentId looks like "pay_29QQoUBi66xm2f".
class PaymentSuccess extends PaymentResult {
  final String paymentId;

  const PaymentSuccess(this.paymentId);
}

/// The user closed the payment screen without paying.
class PaymentCancelled extends PaymentResult {
  const PaymentCancelled();
}

/// Something went wrong: declined card, network, bad config...
class PaymentFailed extends PaymentResult {
  final String message;

  const PaymentFailed(this.message);
}
