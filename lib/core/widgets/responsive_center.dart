import 'package:flutter/material.dart';

/// Centres its child and stops it growing wider than [maxWidth].
/// On a phone (narrower than maxWidth) it changes nothing.
class ResponsiveCenter extends StatelessWidget {
  final double maxWidth;
  final EdgeInsetsGeometry padding;
  final Widget child;

  const ResponsiveCenter({
    super.key,
    this.maxWidth = 600,
    this.padding = EdgeInsets.zero,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      // Take only the child's height, not all available height.
      // Needed when used inside bottomNavigationBar.
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
