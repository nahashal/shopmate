import 'package:flutter_test/flutter_test.dart';
import 'package:shopmate/features/products/data/models/product_model.dart';
import 'package:shopmate/features/products/domain/entities/product.dart';

void main() {
  // Shaped like one product from https://dummyjson.com/products
  Map<String, dynamic> dummyJsonProduct() => {
    'id': 1,
    'title': 'Essence Mascara Lash Princess',
    'description': 'A popular mascara.',
    'category': 'beauty',
    'price': 9.99,
    'discountPercentage': 7.17,
    'rating': 4.94,
    'stock': 5,
    'brand': 'Essence',
    'thumbnail': 'https://cdn.dummyjson.com/thumb.png',
    'images': ['https://cdn.dummyjson.com/1.png', 'https://cdn.dummyjson.com/2.png'],
    // DummyJSON sends many more fields; the model must ignore them.
    'tags': ['beauty', 'mascara'],
    'sku': 'RCH45Q1A',
  };

  group('ProductModel.fromJson', () {
    test('reads every field from DummyJSON', () {
      final product = ProductModel.fromJson(dummyJsonProduct());

      expect(product.id, 1);
      expect(product.title, 'Essence Mascara Lash Princess');
      expect(product.category, 'beauty');
      expect(product.price, 9.99);
      expect(product.discountPercentage, 7.17);
      expect(product.rating, 4.94);
      expect(product.stock, 5);
      expect(product.brand, 'Essence');
      expect(product.thumbnail, 'https://cdn.dummyjson.com/thumb.png');
      expect(product.images, hasLength(2));
    });

    test('is a Product, so the rest of the app can use it', () {
      expect(ProductModel.fromJson(dummyJsonProduct()), isA<Product>());
    });

    test('turns whole-number prices and ratings into doubles', () {
      final json = dummyJsonProduct()
        ..['price'] = 10
        ..['rating'] = 4
        ..['discountPercentage'] = 0;

      final product = ProductModel.fromJson(json);

      expect(product.price, 10.0);
      expect(product.rating, 4.0);
      expect(product.discountPercentage, 0.0);
    });

    test('a missing brand is null (some DummyJSON products have none)', () {
      final json = dummyJsonProduct()..remove('brand');

      expect(ProductModel.fromJson(json).brand, isNull);
    });

    test('missing text, stock and images fall back to safe defaults', () {
      final json = dummyJsonProduct()
        ..remove('title')
        ..remove('description')
        ..remove('stock')
        ..remove('thumbnail')
        ..remove('images');

      final product = ProductModel.fromJson(json);

      expect(product.title, '');
      expect(product.description, '');
      expect(product.stock, 0);
      expect(product.thumbnail, '');
      expect(product.images, isEmpty);
    });

    test('a product without a price is rejected (throws)', () {
      final json = dummyJsonProduct()..remove('price');

      expect(() => ProductModel.fromJson(json), throwsA(isA<TypeError>()));
    });
  });

  group('ProductModel.toJson', () {
    test('round-trips: fromJson(toJson(product)) gives the same product', () {
      final original = ProductModel.fromJson(dummyJsonProduct());

      final copy = ProductModel.fromJson(original.toJson());

      expect(copy, equals(original));
    });
  });
}
