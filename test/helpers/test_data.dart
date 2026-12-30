import 'package:shopmate/features/addresses/domain/entities/saved_address.dart';
import 'package:shopmate/features/authentication/domain/entities/app_user.dart';
import 'package:shopmate/features/cart/domain/entities/cart_item.dart';
import 'package:shopmate/features/orders/domain/entities/order.dart';
import 'package:shopmate/features/orders/domain/entities/order_request.dart';
import 'package:shopmate/features/orders/domain/entities/shipping_address.dart';
import 'package:shopmate/features/products/domain/entities/product.dart';

/// A Product with harmless defaults. Override only what a test cares about.
Product makeProduct({
  int id = 1,
  double price = 10.0,
  String title = 'Test product',
  int stock = 10,
}) {
  return Product(
    id: id,
    title: title,
    description: 'A product used in tests',
    category: 'test',
    price: price,
    discountPercentage: 0,
    rating: 4.5,
    stock: stock,
    thumbnail: 'https://example.com/thumb.png',
    images: const [],
  );
}

/// A CartItem built from makeProduct.
CartItem makeCartItem({
  int id = 1,
  double price = 10.0,
  int quantity = 1,
  String title = 'Test product',
  int stock = 10,
}) {
  return CartItem(
    product: makeProduct(id: id, price: price, title: title, stock: stock),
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

/// A saved address (address book entry).
SavedAddress makeSavedAddress({
  String id = '',
  String label = 'Home',
  bool isDefault = false,
}) {
  return SavedAddress(
    id: id,
    label: label,
    address: makeAddress(),
    isDefault: isDefault,
  );
}

/// A signed-in user.
AppUser makeUser({String? displayName = 'Test User'}) {
  return AppUser(
    id: 'user-1',
    email: 'test@example.com',
    displayName: displayName,
  );
}

/// A cancel / return / exchange request.
OrderRequest makeRequest({
  OrderRequestType type = OrderRequestType.cancel,
  String reason = 'Changed my mind',
  String comment = '',
}) {
  return OrderRequest(
    type: type,
    reason: reason,
    comment: comment,
    createdAt: DateTime(2026, 12, 2, 10, 30),
  );
}

/// An order with sensible defaults: placed, cash on delivery, not refunded.
ShopOrder makeOrder({
  String id = 'order-1',
  OrderStatus status = OrderStatus.placed,
  List<CartItem>? items,
  double subtotal = 10.0,
  double shippingFee = 0,
  String? paymentId,
  String? refundStatus,
  OrderRequest? request,
}) {
  return ShopOrder(
    id: id,
    items: items ?? [makeCartItem()],
    address: makeAddress(),
    subtotal: subtotal,
    shippingFee: shippingFee,
    paymentMethod: paymentId == null
        ? 'Cash on delivery'
        : 'Paid online (Razorpay)',
    status: status,
    createdAt: DateTime(2026, 12, 1),
    request: request,
    paymentId: paymentId,
    refundStatus: refundStatus,
  );
}
