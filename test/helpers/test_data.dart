import 'package:shopmate/features/cart/domain/entities/cart_item.dart';
import 'package:shopmate/features/orders/domain/entities/order.dart';
import 'package:shopmate/features/orders/domain/entities/shipping_address.dart';
import 'package:shopmate/features/products/domain/entities/product.dart';

/// A Product with harmless defaults. Override only what a test cares about.
Product makeProduct({
  int id = 1,
  double price = 10.0,
  String title = 'Test product',
}) {
  return Product(
    id: id,
    title: title,
    description: 'A product used in tests',
    category: 'test',
    price: price,
    discountPercentage: 0,
    rating: 4.5,
    stock: 10,
    thumbnail: 'https://example.com/thumb.png',
    images: const [],
  );
}

/// A CartItem built from makeProduct.
CartItem makeCartItem({int id = 1, double price = 10.0, int quantity = 1}) {
  return CartItem(
    product: makeProduct(id: id, price: price),
    quantity: quantity,
  );
}

/// A valid shipping address.
ShippingAddress makeAddress() {
  return const ShippingAddress(
    fullName: 'Test User',
    phone: '9876543210',
    addressLine: '12 Test Street',
    city: 'Kozhikode',
    pinCode: '673001',
  );
}

/// An order with sensible defaults: placed, cash on delivery, not refunded.
ShopOrder makeOrder({
  OrderStatus status = OrderStatus.placed,
  List<CartItem>? items,
  double subtotal = 10.0,
  double shippingFee = 0,
  String? paymentId,
  String? refundStatus,
}) {
  return ShopOrder(
    id: 'order-1',
    items: items ?? [makeCartItem()],
    address: makeAddress(),
    subtotal: subtotal,
    shippingFee: shippingFee,
    paymentMethod: paymentId == null
        ? 'Cash on delivery'
        : 'Paid online (Razorpay)',
    status: status,
    createdAt: DateTime(2026, 12, 1),
    paymentId: paymentId,
    refundStatus: refundStatus,
  );
}
