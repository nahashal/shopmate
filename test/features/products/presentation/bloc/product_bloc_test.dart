import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shopmate/features/products/domain/entities/product.dart';
import 'package:shopmate/features/products/domain/entities/product_page.dart';
import 'package:shopmate/features/products/domain/usecases/get_categories.dart';
import 'package:shopmate/features/products/domain/usecases/get_products.dart';
import 'package:shopmate/features/products/presentation/bloc/product_bloc.dart';
import 'package:shopmate/features/products/presentation/bloc/product_event.dart';
import 'package:shopmate/features/products/presentation/bloc/product_state.dart';

import '../../../../helpers/test_data.dart';

class MockGetProducts extends Mock implements GetProducts {}

class MockGetCategories extends Mock implements GetCategories {}

/// [count] products with ids starting at [firstId].
List<Product> productsList(int count, {int firstId = 1}) =>
    [for (var i = 0; i < count; i++) makeProduct(id: firstId + i)];

void main() {
  late MockGetProducts getProducts;
  late MockGetCategories getCategories;

  const categories = ['beauty', 'laptops'];
  const loadError = 'Could not load products. Check your connection.';

  setUp(() {
    getProducts = MockGetProducts();
    getCategories = MockGetCategories();
  });

  ProductBloc buildBloc() =>
      ProductBloc(getProducts: getProducts, getCategories: getCategories);

  /// Any call to getProducts returns [page].
  void productsReturn(ProductPage page) {
    when(
      () => getProducts(
        limit: any(named: 'limit'),
        skip: any(named: 'skip'),
        category: any(named: 'category'),
        query: any(named: 'query'),
      ),
    ).thenAnswer((_) async => page);
  }

  void productsFail() {
    when(
      () => getProducts(
        limit: any(named: 'limit'),
        skip: any(named: 'skip'),
        category: any(named: 'category'),
        query: any(named: 'query'),
      ),
    ).thenThrow(Exception('offline'));
  }

  group('ProductBloc', () {
    test('starts empty on "all"', () {
      expect(buildBloc().state, const ProductState());
    });

    group('first load', () {
      final firstPage = productsList(2);

      blocTest<ProductBloc, ProductState>(
        'loads categories, then the first page of products',
        setUp: () {
          when(() => getCategories()).thenAnswer((_) async => categories);
          productsReturn(ProductPage(products: firstPage, total: 2));
        },
        build: buildBloc,
        act: (bloc) => bloc.add(const ProductFetchRequested()),
        expect: () => [
          const ProductState(categories: categories),
          const ProductState(
            status: ProductStatus.loading,
            categories: categories,
          ),
          ProductState(
            status: ProductStatus.success,
            products: firstPage,
            categories: categories,
            hasReachedEnd: true, // 2 loaded of 2 total
          ),
        ],
        verify: (_) {
          verify(
            () => getProducts(
              limit: ProductBloc.pageSize,
              skip: 0,
              category: 'all',
              query: '',
            ),
          ).called(1);
        },
      );

      blocTest<ProductBloc, ProductState>(
        'categories failing does not stop products from loading',
        setUp: () {
          when(() => getCategories()).thenThrow(Exception('offline'));
          productsReturn(ProductPage(products: firstPage, total: 2));
        },
        build: buildBloc,
        act: (bloc) => bloc.add(const ProductFetchRequested()),
        expect: () => [
          const ProductState(status: ProductStatus.loading),
          ProductState(
            status: ProductStatus.success,
            products: firstPage,
            hasReachedEnd: true,
          ),
        ],
      );

      blocTest<ProductBloc, ProductState>(
        'more products than one page → not at the end yet',
        setUp: () {
          when(() => getCategories()).thenAnswer((_) async => categories);
          productsReturn(ProductPage(products: productsList(20), total: 194));
        },
        build: buildBloc,
        act: (bloc) => bloc.add(const ProductFetchRequested()),
        verify: (bloc) => expect(bloc.state.hasReachedEnd, isFalse),
      );

      blocTest<ProductBloc, ProductState>(
        'products failing → failure with a retry message',
        setUp: () {
          when(() => getCategories()).thenAnswer((_) async => categories);
          productsFail();
        },
        build: buildBloc,
        act: (bloc) => bloc.add(const ProductFetchRequested()),
        expect: () => [
          const ProductState(categories: categories),
          const ProductState(
            status: ProductStatus.loading,
            categories: categories,
          ),
          const ProductState(
            status: ProductStatus.failure,
            categories: categories,
            errorMessage: loadError,
          ),
        ],
      );

      blocTest<ProductBloc, ProductState>(
        'categories are only loaded once (Retry does not reload them)',
        setUp: () => productsReturn(ProductPage(products: firstPage, total: 2)),
        build: buildBloc,
        seed: () => const ProductState(categories: categories),
        act: (bloc) => bloc.add(const ProductFetchRequested()),
        verify: (_) => verifyNever(() => getCategories()),
      );
    });

    group('next page', () {
      final first20 = productsList(20);
      final next5 = productsList(5, firstId: 21);
      final loaded = ProductState(
        status: ProductStatus.success,
        products: first20,
      );

      blocTest<ProductBloc, ProductState>(
        'appends the next page and stops at the total',
        setUp: () => productsReturn(ProductPage(products: next5, total: 25)),
        build: buildBloc,
        seed: () => loaded,
        act: (bloc) => bloc.add(const ProductNextPageRequested()),
        expect: () => [
          loaded.copyWith(isLoadingMore: true),
          ProductState(
            status: ProductStatus.success,
            products: [...first20, ...next5],
            hasReachedEnd: true,
          ),
        ],
        verify: (_) {
          verify(
            () => getProducts(
              limit: ProductBloc.pageSize,
              skip: 20, // continues after the 20 already shown
              category: 'all',
              query: '',
            ),
          ).called(1);
        },
      );

      blocTest<ProductBloc, ProductState>(
        'a failed page shows "tap to retry" and keeps what was loaded',
        setUp: productsFail,
        build: buildBloc,
        seed: () => loaded,
        act: (bloc) => bloc.add(const ProductNextPageRequested()),
        expect: () => [
          loaded.copyWith(isLoadingMore: true),
          loaded.copyWith(loadMoreFailed: true),
        ],
      );

      for (final (why, start) in [
        ('already at the end', loaded.copyWith(hasReachedEnd: true)),
        ('a page is already loading', loaded.copyWith(isLoadingMore: true)),
        (
          'the first page has not loaded',
          const ProductState(status: ProductStatus.loading),
        ),
      ]) {
        blocTest<ProductBloc, ProductState>(
          'does nothing when $why',
          build: buildBloc,
          seed: () => start,
          act: (bloc) => bloc.add(const ProductNextPageRequested()),
          expect: () => <ProductState>[],
          verify: (_) => verifyZeroInteractions(getProducts),
        );
      }
    });

    group('category and search', () {
      final laptops = productsList(3, firstId: 50);

      blocTest<ProductBloc, ProductState>(
        'picking a category loads that category',
        setUp: () => productsReturn(ProductPage(products: laptops, total: 3)),
        build: buildBloc,
        act: (bloc) => bloc.add(const ProductCategorySelected('laptops')),
        expect: () => [
          const ProductState(selectedCategory: 'laptops'),
          const ProductState(
            status: ProductStatus.loading,
            selectedCategory: 'laptops',
          ),
          ProductState(
            status: ProductStatus.success,
            products: laptops,
            selectedCategory: 'laptops',
            hasReachedEnd: true,
          ),
        ],
        verify: (_) {
          verify(
            () => getProducts(
              limit: any(named: 'limit'),
              skip: 0,
              category: 'laptops',
              query: '',
            ),
          ).called(1);
        },
      );

      blocTest<ProductBloc, ProductState>(
        'picking the category already shown does nothing',
        build: buildBloc,
        seed: () => const ProductState(
          status: ProductStatus.success,
          selectedCategory: 'laptops',
        ),
        act: (bloc) => bloc.add(const ProductCategorySelected('laptops')),
        expect: () => <ProductState>[],
        verify: (_) => verifyZeroInteractions(getProducts),
      );

      blocTest<ProductBloc, ProductState>(
        'searching trims the text and searches all categories',
        setUp: () => productsReturn(ProductPage(products: laptops, total: 3)),
        build: buildBloc,
        seed: () => const ProductState(selectedCategory: 'laptops'),
        act: (bloc) => bloc.add(const ProductSearchChanged('  phone  ')),
        expect: () => [
          const ProductState(query: 'phone'),
          const ProductState(status: ProductStatus.loading, query: 'phone'),
          ProductState(
            status: ProductStatus.success,
            products: laptops,
            query: 'phone',
            hasReachedEnd: true,
          ),
        ],
        verify: (_) {
          verify(
            () => getProducts(
              limit: any(named: 'limit'),
              skip: 0,
              category: 'all',
              query: 'phone',
            ),
          ).called(1);
        },
      );

      blocTest<ProductBloc, ProductState>(
        'the same search again does nothing',
        build: buildBloc,
        seed: () => const ProductState(query: 'phone'),
        act: (bloc) => bloc.add(const ProductSearchChanged('phone ')),
        expect: () => <ProductState>[],
      );

      final beautyReply = Completer<ProductPage>();
      final beauty = productsList(2, firstId: 100);

      blocTest<ProductBloc, ProductState>(
        'a slow old reply cannot overwrite newer results',
        setUp: () {
          // "beauty" answers late; "laptops" answers at once.
          when(
            () => getProducts(
              limit: any(named: 'limit'),
              skip: any(named: 'skip'),
              category: 'beauty',
              query: any(named: 'query'),
            ),
          ).thenAnswer((_) => beautyReply.future);
          when(
            () => getProducts(
              limit: any(named: 'limit'),
              skip: any(named: 'skip'),
              category: 'laptops',
              query: any(named: 'query'),
            ),
          ).thenAnswer((_) async => ProductPage(products: laptops, total: 3));
        },
        build: buildBloc,
        act: (bloc) async {
          bloc.add(const ProductCategorySelected('beauty'));
          await Future<void>.delayed(Duration.zero);
          bloc.add(const ProductCategorySelected('laptops'));
          await Future<void>.delayed(const Duration(milliseconds: 10));
          // The old "beauty" reply finally arrives…
          beautyReply.complete(ProductPage(products: beauty, total: 2));
          await Future<void>.delayed(const Duration(milliseconds: 10));
        },
        verify: (bloc) {
          // …and is ignored: the screen still shows laptops.
          expect(bloc.state.selectedCategory, 'laptops');
          expect(bloc.state.products, laptops);
        },
      );
    });
  });
}
