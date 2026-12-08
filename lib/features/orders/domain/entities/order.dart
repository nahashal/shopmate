import 'package:equatable/equatable.dart';

import '../../../cart/domain/entities/cart_item.dart';
import 'order_request.dart';
import 'shipping_address.dart';

enum OrderStatus {
  placed,
  shipped,
  delivered,
  cancelled,
  returnRequested,
  returned,
  exchangeRequested,
  exchanged,
}

class ShopOrder extends Equatable {
  final String id;
  final List<CartItem> items;
  final ShippingAddress address;
  final double subtotal;
  final double shippingFee;
  final String paymentMethod;
  final OrderStatus status;
  final DateTime createdAt;

  /// The cancel / return / exchange request, if the user made one.
  final OrderRequest? request;

  /// Razorpay payment ID (e.g. "pay_29QQoUBi66xm2f"). Null for cash on delivery.
  final String? paymentId;

  /// For paid orders that were cancelled or returned:
  /// "pending" (refund owed) or "refunded" (shop has refunded it).
  final String? refundStatus;

  const ShopOrder({
    required this.id,
    required this.items,
    required this.address,
    required this.subtotal,
    required this.shippingFee,
    required this.paymentMethod,
    required this.status,
    required this.createdAt,
    this.request,
    this.paymentId,
    this.refundStatus,
  });

  double get total => subtotal + shippingFee;

  int get itemCount => items.fold<int>(0, (sum, item) => sum + item.quantity);

  /// Only orders that haven't shipped can be cancelled.
  bool get canCancel => status == OrderStatus.placed;

  /// Returns and exchanges need the order to have arrived.
  bool get canReturnOrExchange => status == OrderStatus.delivered;

  bool get isPaid => paymentId != null;
  bool get isRefundPending => refundStatus == 'pending';
  bool get isRefunded => refundStatus == 'refunded';

  /// What the customer should see about their money right now.
  String get paymentLabel {
    if (isRefunded) return 'Refunded';
    if (isRefundPending) return 'Refund pending';
    if (isPaid) return 'Paid';
    return 'Pay on delivery';
  }

  @override
  List<Object?> get props => [
    id,
    items,
    address,
    subtotal,
    shippingFee,
    paymentMethod,
    status,
    createdAt,
    request,
    request,
    paymentId,
    refundStatus,
  ];
}
