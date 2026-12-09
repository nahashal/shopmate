import 'package:flutter/widgets.dart';

enum ScreenType { phone, tablet, desktop }

/// Width limits between the three layouts (logical pixels).
class Breakpoints {
  Breakpoints._();

  static const double tablet = 600;
  static const double desktop = 1024;
}

/// Lets any widget ask "what screen am I on?" with `context.isPhone` etc.
extension ResponsiveContext on BuildContext {
  Size get screenSize => MediaQuery.sizeOf(this);
  double get screenWidth => screenSize.width;

  ScreenType get screenType {
    final width = screenWidth;
    if (width >= Breakpoints.desktop) return ScreenType.desktop;
    if (width >= Breakpoints.tablet) return ScreenType.tablet;
    return ScreenType.phone;
  }

  bool get isPhone => screenType == ScreenType.phone;
  bool get isTablet => screenType == ScreenType.tablet;
  bool get isDesktop => screenType == ScreenType.desktop;

  bool get isLandscape =>
      MediaQuery.orientationOf(this) == Orientation.landscape;

  /// Pick a value per screen type. Tablet and desktop fall back
  /// to the smaller size's value if you don't give one.
  T responsive<T>({required T phone, T? tablet, T? desktop}) {
    return switch (screenType) {
      ScreenType.phone => phone,
      ScreenType.tablet => tablet ?? phone,
      ScreenType.desktop => desktop ?? tablet ?? phone,
    };
  }

  /// Page side padding that grows on bigger screens.
  double get pagePadding =>
      responsive(phone: 16.0, tablet: 24.0, desktop: 32.0);

  /// Side padding that keeps content at most [maxContentWidth] wide
  /// and centred, but never less than [pagePadding].
  double contentPadding({double maxContentWidth = 1200}) {
    final extra = (screenWidth - maxContentWidth) / 2;
    return extra > pagePadding ? extra : pagePadding;
  }

  /// How many grid columns fit, aiming for cards about [itemWidth] wide.
  int gridColumns({
    double itemWidth = 220,
    double sidePadding = 0,
    int min = 2,
    int max = 6,
  }) {
    final available = screenWidth - sidePadding * 2;
    return (available / itemWidth).floor().clamp(min, max).toInt();
  }

  /// Padding for a list/page that centres its content at [maxWidth].
  /// On phones this is just normal 16-ish side padding.
  EdgeInsets centeredPadding({
    required double maxWidth,
    double top = 8,
    double bottom = 24,
  }) {
    final side = contentPadding(maxContentWidth: maxWidth);
    return EdgeInsets.fromLTRB(side, top, side, bottom);
  }
}
