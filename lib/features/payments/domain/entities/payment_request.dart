import 'package:equatable/equatable.dart';

/// Everything the gateway needs to open the payment screen.
class PaymentRequest extends Equatable {
  /// Amount in the SMALLEST currency unit: paise for INR (₹1 = 100 paise).
  final int amountInPaise;
  final String currency;
  final String description;
  final String customerName;
  final String customerEmail;
  final String customerPhone;

  const PaymentRequest({
    required this.amountInPaise,
    this.currency = 'INR',
    required this.description,
    required this.customerName,
    required this.customerEmail,
    required this.customerPhone,
  });

  @override
  List<Object?> get props => [
    amountInPaise,
    currency,
    description,
    customerName,
    customerEmail,
    customerPhone,
  ];
}
