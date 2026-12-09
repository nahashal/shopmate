import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../features/cart/presentation/bloc/cart_bloc.dart';
import '../../features/cart/presentation/bloc/cart_state.dart';
import '../../features/cart/presentation/pages/cart_page.dart';
import '../../features/favorites/presentation/bloc/favorites_bloc.dart';
import '../../features/favorites/presentation/bloc/favorites_state.dart';
import '../../features/favorites/presentation/pages/favorites_page.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../features/products/presentation/bloc/product_bloc.dart';
import '../../features/products/presentation/bloc/product_event.dart';
import '../../features/profile/presentation/pages/profile_page.dart';
import '../../injection_container.dart';
import '../responsive/responsive.dart';
import '../theme/app_colors.dart';
import '../widgets/shopmate_bottom_nav.dart';
import '../widgets/shopmate_navigation_rail.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;

  /// Keeps the tabs (and everything inside them) alive when the layout
  /// switches between bottom bar and rail, e.g. when rotating a tablet.
  final _pagesKey = GlobalKey();

  late final List<Widget> _screens = [
    BlocProvider(
      create: (_) => getIt<ProductBloc>()..add(const ProductFetchRequested()),
      child: const HomePage(),
    ),
    CartPage(onStartShopping: () => _onItemSelected(0)),
    FavoritesPage(onStartShopping: () => _onItemSelected(0)),
    const ProfilePage(),
  ];

  void _onItemSelected(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  void _showError(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// The four tabs. Only the selected one is visible; the others stay alive.
  Widget _buildPages() {
    return IndexedStack(
      key: _pagesKey,
      index: _selectedIndex,
      children: _screens,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Decided from the REAL screen width (MediaQuery)
    final useRail = !context.isPhone;

    return MultiBlocListener(
      listeners: [
        BlocListener<FavoritesBloc, FavoritesState>(
          listenWhen: (previous, current) =>
              current.errorMessage != null &&
              previous.errorMessage != current.errorMessage,
          listener: (context, state) =>
              _showError(context, state.errorMessage!),
        ),
        BlocListener<CartBloc, CartState>(
          listenWhen: (previous, current) =>
              current.errorMessage != null &&
              previous.errorMessage != current.errorMessage,
          listener: (context, state) =>
              _showError(context, state.errorMessage!),
        ),
      ],
      child: BlocSelector<CartBloc, CartState, int>(
        selector: (state) => state.itemCount,
        builder: (context, cartCount) {
          // ── Phone: content + floating bottom bar (unchanged) ─────────
          if (!useRail) {
            return Scaffold(
              body: _buildPages(),
              bottomNavigationBar: ShopMateBottomNav(
                selectedIndex: _selectedIndex,
                onItemSelected: _onItemSelected,
                cartCount: cartCount,
              ),
            );
          }

          // ── Tablet / desktop: rail on the left, content on the right ─
          return Scaffold(
            body: Row(
              children: [
                ShopMateNavigationRail(
                  selectedIndex: _selectedIndex,
                  onItemSelected: _onItemSelected,
                  cartCount: cartCount,
                ),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: AppColors.divider,
                ),
                Expanded(
                  // LayoutBuilder tells us how much space is left
                  // for the content after the rail.
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      // Make the pages see the CONTENT area as "the screen",
                      // so their MediaQuery-based layouts (grid columns,
                      // centring, two-column checkout) use the right width.
                      final contentMedia = MediaQuery.of(context)
                          .removePadding(removeLeft: true)
                          .copyWith(size: constraints.biggest);

                      return MediaQuery(
                        data: contentMedia,
                        child: _buildPages(),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
