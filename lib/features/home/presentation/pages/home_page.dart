import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../assistant/presentation/pages/assistant_page.dart';
import '../../../products/presentation/bloc/product_bloc.dart';
import '../../../products/presentation/bloc/product_event.dart';
import '../../../products/presentation/bloc/product_state.dart';
import '../../../products/presentation/pages/product_details_page.dart';
import '../../../products/presentation/widgets/product_card.dart';
import '../widgets/category_selector.dart';
import '../widgets/promo_banner.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  /// Product cards aim for about this width, on any screen.
  static const double _targetCardWidth = 220;

  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// Ask for the next page when the user is close to the bottom.
  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 400) {
      context.read<ProductBloc>().add(const ProductNextPageRequested());
    }
  }

  /// Wait until the user stops typing for 400 ms before calling the API,
  /// instead of sending a request for every letter.
  void _onSearchChanged(String value) {
    setState(() {}); // Show or hide the clear (X) button
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      context.read<ProductBloc>().add(ProductSearchChanged(value));
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    context.read<ProductBloc>().add(const ProductSearchChanged(''));
  }

  void _onCategorySelected(String category) {
    // Picking a category clears the search box too
    _searchDebounce?.cancel();
    if (_searchController.text.isNotEmpty) {
      _searchController.clear();
      setState(() {});
    }
    context.read<ProductBloc>().add(ProductCategorySelected(category));
  }

  /// How many cards fit across, at about _targetCardWidth each.
  int _gridColumns(double availableWidth) {
    return (availableWidth / _targetCardWidth).floor().clamp(2, 6).toInt();
  }

  @override
  Widget build(BuildContext context) {
    // Reading MediaQuery here means this rebuilds whenever the window
    // is resized or the phone is rotated.
    final sidePadding = context.contentPadding();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'ShopMate',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.notifications_none),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const AssistantPage()));
        },
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textPrimary,
        icon: const Icon(Icons.auto_awesome),
        label: const Text('Ask AI'),
      ),
      body: BlocBuilder<ProductBloc, ProductState>(
        builder: (context, state) {
          // Very first load: one full-screen spinner
          if (state.status == ProductStatus.initial) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          return CustomScrollView(
            controller: _scrollController,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(child: _buildHeader(state, sidePadding)),
              ..._buildProductSlivers(state, sidePadding),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(ProductState state, double sidePadding) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(sidePadding, 12, sidePadding, 12),
          child: const Text(
            'Discover products',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: sidePadding),
          child: const PromoBanner(),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: sidePadding),
          child: TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search all products...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      onPressed: _clearSearch,
                      icon: const Icon(Icons.close),
                    )
                  : null,
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (state.categories.isNotEmpty) ...[
          CategorySelector(
            categories: ['all', ...state.categories],
            selectedCategory: state.selectedCategory,
            onCategorySelected: _onCategorySelected,
            horizontalPadding: sidePadding,
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }

  List<Widget> _buildProductSlivers(ProductState state, double sidePadding) {
    switch (state.status) {
      case ProductStatus.initial:
      case ProductStatus.loading:
        return [
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            ),
          ),
        ];

      case ProductStatus.failure:
        return [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 32),
              child: Column(
                children: [
                  Text(
                    state.errorMessage ?? 'Something went wrong.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => context.read<ProductBloc>().add(
                      const ProductFetchRequested(),
                    ),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
        ];

      case ProductStatus.success:
        if (state.products.isEmpty) {
          return [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: Text(
                    state.query.isNotEmpty
                        ? 'No products match "${state.query}"'
                        : 'No products found',
                  ),
                ),
              ),
            ),
          ];
        }

        // Width left for the grid after the side padding
        final gridWidth = context.screenWidth - sidePadding * 2;
        final columns = _gridColumns(gridWidth);

        return [
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: sidePadding),
            sliver: SliverGrid.builder(
              itemCount: state.products.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: context.responsive(
                  phone: 12.0,
                  desktop: 16.0,
                ),
                mainAxisSpacing: context.responsive(phone: 16.0, desktop: 20.0),
                childAspectRatio: 0.68,
              ),
              itemBuilder: (context, index) {
                final product = state.products[index];

                return GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ProductDetailsPage(product: product),
                      ),
                    );
                  },
                  child: ProductCard(product: product),
                );
              },
            ),
          ),
          SliverToBoxAdapter(child: _buildFooter(state)),
        ];
    }
  }

  /// What sits under the grid: a spinner, a retry button, or "the end".
  Widget _buildFooter(ProductState state) {
    Widget child;

    if (state.isLoadingMore) {
      child = const CircularProgressIndicator(color: AppColors.primary);
    } else if (state.loadMoreFailed) {
      child = TextButton.icon(
        onPressed: () =>
            context.read<ProductBloc>().add(const ProductNextPageRequested()),
        icon: const Icon(Icons.refresh),
        label: const Text('Couldn\'t load more. Tap to retry'),
      );
    } else if (state.hasReachedEnd &&
        state.products.length > ProductBloc.pageSize) {
      child = const Text(
        'You\'ve seen everything',
        style: TextStyle(color: AppColors.textSecondary),
      );
    } else {
      child = const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 88),
      child: Center(child: child),
    );
  }
}
