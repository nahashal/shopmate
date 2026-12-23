import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopmate/core/widgets/responsive_center.dart';

/// Builds [child] in a fake app whose screen is [width] pixels wide.
Future<void> pumpAtWidth(
  WidgetTester tester,
  double width,
  Widget child,
) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(alignment: Alignment.topCenter, child: child),
      ),
    ),
  );
}

void main() {
  const childKey = Key('content');

  /// Fills as much width as it's allowed, and is 50 tall.
  const content = SizedBox(
    key: childKey,
    width: double.infinity,
    height: 50,
    child: Text('Hello'),
  );

  group('ResponsiveCenter', () {
    testWidgets('shows its child', (tester) async {
      await pumpAtWidth(tester, 400, const ResponsiveCenter(child: content));

      expect(find.text('Hello'), findsOneWidget);
    });

    testWidgets('on a phone, the child uses the full screen width', (
      tester,
    ) async {
      await pumpAtWidth(tester, 400, const ResponsiveCenter(child: content));
      expect(tester.getSize(find.byKey(childKey)).width, 400);
    });

    testWidgets('on desktop, the child is capped at maxWidth and centred', (
      tester,
    ) async {
      await pumpAtWidth(
        tester,
        1400,
        const ResponsiveCenter(maxWidth: 600, child: content),
      );

      final child = find.byKey(childKey);
      expect(tester.getSize(child).width, 600);
      // (1400 − 600) / 2 = 400 of space on each side
      expect(tester.getTopLeft(child).dx, 400);
    });

    testWidgets('padding goes inside the capped width', (tester) async {
      await pumpAtWidth(
        tester,
        1400,
        const ResponsiveCenter(
          maxWidth: 600,
          padding: EdgeInsets.symmetric(horizontal: 24),
          child: content,
        ),
      );

      final child = find.byKey(childKey);
      // 600 − 24 − 24 = 552 wide, starting at 400 + 24 = 424
      expect(tester.getSize(child).width, 552);
      expect(tester.getTopLeft(child).dx, 424);
    });

    testWidgets('is only as tall as its child (heightFactor: 1)', (
      tester,
    ) async {
      await pumpAtWidth(tester, 1400, const ResponsiveCenter(child: content));

      expect(tester.getSize(find.byType(ResponsiveCenter)).height, 50);
    });
  });
}
