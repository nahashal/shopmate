import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shopmate/core/responsive/responsive.dart';

/// Builds a screen [width] pixels wide and returns a context inside it,
/// so the `context.isPhone`, `context.gridColumns()`... helpers can be asked.
Future<BuildContext> contextAtWidth(WidgetTester tester, double width) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  late BuildContext captured;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) {
          captured = context;
          return const SizedBox();
        },
      ),
    ),
  );
  return captured;
}

void main() {
  group('screenType and breakpoints', () {
    // (width, expected type): including both sides of each breakpoint
    final cases = [
      (360.0, ScreenType.phone),
      (599.0, ScreenType.phone),
      (600.0, ScreenType.tablet),
      (1023.0, ScreenType.tablet),
      (1024.0, ScreenType.desktop),
      (1920.0, ScreenType.desktop),
    ];

    for (final (width, expected) in cases) {
      testWidgets('${width.toInt()} px is ${expected.name}', (tester) async {
        final context = await contextAtWidth(tester, width);

        expect(context.screenType, expected);
      });
    }

    testWidgets('isPhone / isTablet / isDesktop agree with screenType', (
      tester,
    ) async {
      final context = await contextAtWidth(tester, 800);

      expect(context.isPhone, isFalse);
      expect(context.isTablet, isTrue);
      expect(context.isDesktop, isFalse);
    });
  });

  group('responsive<T>()', () {
    testWidgets('desktop without its own value falls back to tablet', (
      tester,
    ) async {
      final context = await contextAtWidth(tester, 1400);

      expect(context.responsive(phone: 1, tablet: 2), 2);
    });

    testWidgets('tablet without its own value falls back to phone', (
      tester,
    ) async {
      final context = await contextAtWidth(tester, 800);

      expect(context.responsive(phone: 1, desktop: 3), 1);
    });
  });

  group('padding', () {
    for (final (width, expected) in [
      (400.0, 16.0),
      (800.0, 24.0),
      (1400.0, 32.0),
    ]) {
      testWidgets('pagePadding is $expected at ${width.toInt()} px', (
        tester,
      ) async {
        final context = await contextAtWidth(tester, width);

        expect(context.pagePadding, expected);
      });
    }

    testWidgets('contentPadding on a phone is just the page padding', (
      tester,
    ) async {
      final context = await contextAtWidth(tester, 400);

      expect(context.contentPadding(), 16);
    });

    testWidgets('contentPadding centres content at 1200 on a wide screen', (
      tester,
    ) async {
      final context = await contextAtWidth(tester, 1600);

      // (1600 − 1200) / 2 = 200
      expect(context.contentPadding(), 200);
    });

    testWidgets('contentPadding never goes below the page padding', (
      tester,
    ) async {
      final context = await contextAtWidth(tester, 1250);

      // (1250 − 1200) / 2 = 25, but desktop pagePadding is 32
      expect(context.contentPadding(), 32);
    });

    testWidgets('centeredPadding keeps a 720 list centred at 1400 px', (
      tester,
    ) async {
      final context = await contextAtWidth(tester, 1400);

      // (1400 − 720) / 2 = 340 each side
      expect(
        context.centeredPadding(maxWidth: 720),
        const EdgeInsets.fromLTRB(340, 8, 340, 24),
      );
    });
  });

  group('gridColumns', () {
    testWidgets('never fewer than 2 columns on a small phone', (tester) async {
      final context = await contextAtWidth(tester, 360);

      expect(context.gridColumns(sidePadding: 16), 2);
    });

    testWidgets('5 columns at 1400 px with 100 px side padding', (
      tester,
    ) async {
      final context = await contextAtWidth(tester, 1400);

      // (1400 − 200) / 220 = 5.45 → 5
      expect(context.gridColumns(sidePadding: 100), 5);
    });

    testWidgets('never more than 6 columns on a huge screen', (tester) async {
      final context = await contextAtWidth(tester, 3000);

      expect(context.gridColumns(), 6);
    });
  });
}
