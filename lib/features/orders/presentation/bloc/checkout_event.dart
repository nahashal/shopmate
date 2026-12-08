import 'package:equatable/equatable.dart';

import '../../../cart/domain/entities/cart_item.dart';
import '../../../payments/domain/entities/payment_method.dart';
import '../../domain/entities/shipping_address.dart';

abstract class CheckoutEvent extends Equatable {
  const CheckoutEvent();

  @override
  List<Object?> get props => [];
}

class CheckoutSubmitted extends CheckoutEvent {
  final String userId;
  final String customerEmail;
  final List<CartItem> items;
  final ShippingAddress address;
  final PaymentMethod paymentMethod;

  const CheckoutSubmitted({
    required this.userId,
    required this.customerEmail,
    required this.items,
    required this.address,
    required this.paymentMethod,
  });

  @override
  List<Object?> get props => [
    userId,
    customerEmail,
    items,
    address,
    paymentMethod,
  ];
}
