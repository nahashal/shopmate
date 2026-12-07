enum PaymentMethod { online, cashOnDelivery }

extension PaymentMethodDetails on PaymentMethod {
  /// Shown on the checkout option
  String get title => switch (this) {
    PaymentMethod.online => 'Pay online',
    PaymentMethod.cashOnDelivery => 'Cash on delivery',
  };

  String get subtitle => switch (this) {
    PaymentMethod.online => 'UPI, cards, netbanking & wallets via Razorpay',
    PaymentMethod.cashOnDelivery => 'Pay when your order arrives',
  };

  /// Saved on the order in Firestore and shown in order details
  String get orderLabel => switch (this) {
    PaymentMethod.online => 'Paid online (Razorpay)',
    PaymentMethod.cashOnDelivery => 'Cash on delivery',
  };
}
