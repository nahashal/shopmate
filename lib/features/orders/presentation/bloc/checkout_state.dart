import 'package:equatable/equatable.dart';

enum CheckoutStatus { idle, awaitingPayment, submitting, success, failure }

class CheckoutState extends Equatable {
  final CheckoutStatus status;
  final String? orderId;
  final String? errorMessage;

  /// A non-error message, e.g. "Payment cancelled".
  final String? infoMessage;

  /// Set once Razorpay confirms payment. Kept even if saving the order
  /// fails, so retrying doesn't charge the customer a second time.
  final String? paidPaymentId;

  const CheckoutState({
    this.status = CheckoutStatus.idle,
    this.orderId,
    this.errorMessage,
    this.infoMessage,
    this.paidPaymentId,
  });

  /// Razorpay is open OR the order is being saved.
  bool get isBusy =>
      status == CheckoutStatus.awaitingPayment ||
      status == CheckoutStatus.submitting;

  /// Messages are cleared unless passed again.
  CheckoutState copyWith({
    CheckoutStatus? status,
    String? orderId,
    String? errorMessage,
    String? infoMessage,
    String? paidPaymentId,
  }) {
    return CheckoutState(
      status: status ?? this.status,
      orderId: orderId ?? this.orderId,
      errorMessage: errorMessage,
      infoMessage: infoMessage,
      paidPaymentId: paidPaymentId ?? this.paidPaymentId,
    );
  }

  @override
  List<Object?> get props => [
    status,
    orderId,
    errorMessage,
    infoMessage,
    paidPaymentId,
  ];
}
