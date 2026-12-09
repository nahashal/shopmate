import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/responsive_center.dart';
import '../../../cart/presentation/bloc/cart_bloc.dart';
import '../../../cart/presentation/bloc/cart_event.dart';
import '../../../cart/presentation/bloc/cart_state.dart';
import '../../../favorites/presentation/bloc/favorites_bloc.dart';
import '../../../favorites/presentation/bloc/favorites_event.dart';
import '../../../favorites/presentation/bloc/favorites_state.dart';
import '../../domain/entities/product.dart';

class ProductDetailsPage extends StatefulWidget {
  final Product product;

  const ProductDetailsPage({super.key, required this.product});

  @override
  State<ProductDetailsPage> createState() => _ProductDetailsPageState();
}

class _ProductDetailsPageState extends State<ProductDetailsPage> {
  final _pageController = PageController();
  int _currentImage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  List<String> get _images => widget.product.images.isNotEmpty
      ? widget.product.images
      : [widget.product.thumbnail];

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final isWide = !context.isPhone; // tablet or desktop

    return Scaffold(
      appBar: AppBar(
        actions: [
          BlocSelector<FavoritesBloc, FavoritesState, bool>(
            selector: (state) => state.isFavorite(product.id),
            builder: (context, isFavorite) {
              return IconButton(
                onPressed: () =>
                    context.read<FavoritesBloc>().add(FavoriteToggled(product)),
                icon: Icon(
                  isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: isFavorite ? Colors.red : null,
                ),
              );
            },
          ),
        ],
      ),
      body: isWide ? _buildWideLayout(product) : _buildPhoneLayout(product),

      // Phones: button fixed at the bottom. Wide screens: it sits
      // under the product info instead (see _buildWideLayout).
      bottomNavigationBar: isWide
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: _buildCartButton(product),
              ),
            ),
    );
  }

  // ── Layouts ──────────────────────────────────────────────────────────

  /// Phone: image on top, info underneath.
  Widget _buildPhoneLayout(Product product) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _buildGallery(height: 320),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: _buildInfo(product),
          ),
        ],
      ),
    );
  }

  /// Tablet / desktop: image on the left, info + button on the right.
  Widget _buildWideLayout(Product product) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(context.pagePadding),
      child: ResponsiveCenter(
        maxWidth: 1100,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildGallery(
                height: context.responsive(
                  phone: 320.0,
                  tablet: 380.0,
                  desktop: 460.0,
                ),
              ),
            ),
            SizedBox(width: context.responsive(phone: 16.0, desktop: 40.0)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInfo(product),
                  const SizedBox(height: 28),
                  _buildCartButton(product),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Pieces shared by both layouts ────────────────────────────────────

  Widget _buildGallery({required double height}) {
    final images = _images;

    return Column(
      children: [
        Container(
          height: height,
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(22),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            // Let a mouse or trackpad drag the carousel too
            // (by default only touch can swipe a PageView).
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.trackpad,
                },
              ),
              child: PageView.builder(
                controller: _pageController,
                itemCount: images.length,
                onPageChanged: (index) {
                  setState(() => _currentImage = index);
                },
                itemBuilder: (context, index) {
                  return Image.network(
                    images[index],
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return const Icon(
                        Icons.image_not_supported_outlined,
                        size: 48,
                        color: AppColors.textSecondary,
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),

        // Dot indicators: tap one to jump to that image
        if (images.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(images.length, (index) {
                final isActive = index == _currentImage;

                return GestureDetector(
                  onTap: () => _pageController.animateToPage(
                    index,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: isActive ? 18 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: isActive
                          ? AppColors.primary
                          : AppColors.textSecondary.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }

  Widget _buildInfo(Product product) {
    final hasDiscount = product.discountPercentage > 0;
    final originalPrice = hasDiscount
        ? product.price / (1 - product.discountPercentage / 100)
        : product.price;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Category
        Text(
          product.category.replaceAll('-', ' ').toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
            color: AppColors.primaryDark,
          ),
        ),
        const SizedBox(height: 6),

        // Title: a little larger on big screens
        Text(
          product.title,
          style: TextStyle(
            fontSize: context.responsive(phone: 22.0, desktop: 28.0),
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),

        // Brand (only if the product has one)
        if (product.brand != null && product.brand!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'by ${product.brand}',
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        const SizedBox(height: 12),

        // Rating and stock
        Row(
          children: [
            const Icon(Icons.star, size: 18, color: Colors.amber),
            const SizedBox(width: 4),
            Text(
              product.rating.toStringAsFixed(1),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 16),
            Text(
              _stockLabel(product.stock),
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: product.stock > 10 ? AppColors.primaryDark : Colors.red,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Price
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '\$${product.price.toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            if (hasDiscount) ...[
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '\$${originalPrice.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 15,
                    color: AppColors.textSecondary,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.cream,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '-${product.discountPercentage.round()}%',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 24),

        // Description
        const Text(
          'Description',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          product.description,
          style: const TextStyle(
            fontSize: 14,
            height: 1.5,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildCartButton(Product product) {
    return BlocBuilder<CartBloc, CartState>(
      builder: (context, cartState) {
        final inCart = cartState.quantityOf(product.id);
        final reachedStock = inCart >= product.stock;

        String label;
        if (product.stock == 0) {
          label = 'Out of stock';
        } else if (reachedStock) {
          label = 'Max quantity in cart';
        } else if (inCart > 0) {
          label = 'Add another ($inCart in cart)';
        } else {
          label = 'Add to cart';
        }

        return SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton.icon(
            onPressed: reachedStock
                ? null
                : () {
                    context.read<CartBloc>().add(CartItemAdded(product));

                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text('${product.title} added to cart'),
                          duration: const Duration(seconds: 1),
                        ),
                      );
                  },
            icon: const Icon(Icons.shopping_bag_outlined),
            label: Text(label),
          ),
        );
      },
    );
  }

  String _stockLabel(int stock) {
    if (stock == 0) return 'Out of stock';
    if (stock <= 10) return 'Only $stock left';
    return 'In stock';
  }
}
