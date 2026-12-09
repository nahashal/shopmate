import 'package:flutter/material.dart';

import '../responsive/responsive.dart';
import '../theme/app_colors.dart';
import 'shopmate_bottom_nav.dart';

/// Side navigation for tablets and desktops.
/// Uses the same tabs, icons and cart badge as the phone's bottom bar.
class ShopMateNavigationRail extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;
  final int cartCount;

  const ShopMateNavigationRail({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    this.cartCount = 0,
  });

  /// Filled versions of the bottom bar's outlined icons, for the selected tab
  static const List<IconData> _selectedIcons = [
    Icons.home,
    Icons.shopping_cart,
    Icons.favorite,
    Icons.person,
  ];

  @override
  Widget build(BuildContext context) {
    // Desktop: wide rail with labels beside the icons
    final extended = context.isDesktop;

    return SafeArea(
      right: false,
      child: NavigationRail(
        selectedIndex: selectedIndex,
        onDestinationSelected: onItemSelected,
        extended: extended,
        minExtendedWidth: 220,
        // Labels under icons on tablet; none needed when extended
        labelType: extended
            ? NavigationRailLabelType.none
            : NavigationRailLabelType.all,
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primary,
        selectedIconTheme: const IconThemeData(color: AppColors.textPrimary),
        unselectedIconTheme: const IconThemeData(
          color: AppColors.textSecondary,
        ),
        selectedLabelTextStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
        unselectedLabelTextStyle: const TextStyle(
          color: AppColors.textSecondary,
        ),
        leading: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.cream,
                child: Icon(
                  Icons.shopping_bag_outlined,
                  color: AppColors.primaryDark,
                ),
              ),
              if (extended) ...[
                const SizedBox(width: 12),
                const Text(
                  'ShopMate',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ],
          ),
        ),
        destinations: [
          for (var i = 0; i < ShopMateBottomNav.icons.length; i++)
            NavigationRailDestination(
              icon: _withCartBadge(i, Icon(ShopMateBottomNav.icons[i])),
              selectedIcon: _withCartBadge(i, Icon(_selectedIcons[i])),
              label: Text(ShopMateBottomNav.labels[i]),
            ),
        ],
      ),
    );
  }

  /// Adds the item-count badge to the Cart icon only.
  Widget _withCartBadge(int index, Widget icon) {
    if (index != ShopMateBottomNav.cartIndex) return icon;

    return Badge(
      isLabelVisible: cartCount > 0,
      backgroundColor: AppColors.primaryDark,
      textColor: Colors.white,
      label: Text(cartCount > 99 ? '99+' : '$cartCount'),
      child: icon,
    );
  }
}
