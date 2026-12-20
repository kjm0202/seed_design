import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import 'support/seed_test_host.dart';

void main() {
  testWidgets('responsive pair defaults to zero gap and fills a tall row', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppCentered(
        const SizedBox(
          width: 200,
          height: 80,
          child: SeedResponsivePair(
            children: [
              SizedBox(key: Key('first'), width: 98, height: 40),
              SizedBox(key: Key('second'), width: 98, height: 40),
            ],
          ),
        ),
      ),
    );
    final first = tester.getRect(find.byKey(const Key('first')));
    final second = tester.getRect(find.byKey(const Key('second')));
    expect(first.size, const Size(100, 80));
    expect(second.topLeft, first.topRight);
    expect(second.size, first.size);
  });

  testWidgets('responsive pair reverses wrapped runs only when requested', (
    tester,
  ) async {
    for (final reverse in [true, false]) {
      await tester.pumpWidget(
        seedAppCentered(
          SizedBox(
            width: 100,
            height: 104,
            child: SeedResponsivePair(
              gap: 4,
              wrapReverse: reverse,
              children: const [
                SizedBox(key: Key('first'), width: 80, height: 40),
                SizedBox(key: Key('second'), width: 80, height: 20),
              ],
            ),
          ),
        ),
      );
      final first = tester.getRect(find.byKey(const Key('first')));
      final second = tester.getRect(find.byKey(const Key('second')));
      expect(first.height, 60);
      expect(second.height, 40);
      expect(first.top - second.top, reverse ? 44 : -64);
    }
  });

  testWidgets('Box hides by viewport while responsive slots use column width', (
    tester,
  ) async {
    for (final width in [767.0, 768.0, 1440.0, 767.0]) {
      await tester.pumpWidget(
        seedAppNarrow(
          MediaQuery(
            data: MediaQueryData(
              size: Size(width, 600),
              padding: const EdgeInsets.all(8),
            ),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SeedBox(
                  hideFrom: SeedBreakpoint.md,
                  safeArea: true,
                  height: 40,
                  child: Text('mobile'),
                ),
                SeedResponsive(small: Text('narrow'), medium: Text('wide')),
              ],
            ),
          ),
        ),
      );
      expect(find.text('narrow'), findsOneWidget);
      expect(find.text('mobile'), width < 768 ? findsOneWidget : findsNothing);
      expect(tester.getSize(find.byType(SeedBox)).height, width < 768 ? 56 : 0);
    }
  });

  testWidgets('responsive pair lays out constraint-dependent actions', (
    tester,
  ) async {
    const first = ValueKey('responsive action');
    const second = ValueKey('other action');
    final pair = find.byType(SeedResponsivePair);

    await tester.pumpWidget(
      seedAppCentered(
        SizedBox(
          width: 240,
          child: SeedResponsivePair(
            gap: 8,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  return const SeedResponsive(
                    key: first,
                    small: Text('S'),
                    medium: Text('M'),
                    mediumBreakpoint: 150,
                  );
                },
              ),
              const Text('OK', key: second),
            ],
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('S'), findsOneWidget);
    expect(find.text('M'), findsNothing);
    final topLeft = tester.getTopLeft(pair);
    final firstRect = tester.getRect(find.byKey(first));
    final secondRect = tester.getRect(find.byKey(second));
    expect(firstRect.topLeft, topLeft);
    expect(firstRect.width, 116);
    expect(secondRect.size, firstRect.size);
    expect(
      tester.getTopLeft(find.byKey(second)) - topLeft,
      const Offset(124, 0),
    );
  });

  testWidgets('responsive pair clips and hits the same action area', (
    tester,
  ) async {
    const surfaceKey = ValueKey('pair paint surface');
    var firstTaps = 0;
    var secondTaps = 0;

    Widget action(Color color, VoidCallback tap) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: tap,
      child: SizedBox(width: 100, height: 40, child: ColoredBox(color: color)),
    );

    Future<void> showPair(double height) => tester.pumpWidget(
      seedAppCentered(
        RepaintBoundary(
          key: surfaceKey,
          child: SizedBox(
            width: 160,
            height: 120,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 100,
                height: height,
                child: SeedResponsivePair(
                  gap: 8,
                  children: [
                    action(const Color(0xff00ff00), () => firstTaps++),
                    action(const Color(0xffff0000), () => secondTaps++),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final surface = find.byKey(surfaceKey);
    Future<int> pixel(int y) async {
      return (await tester.runAsync(() async {
        final boundary = tester.renderObject<RenderRepaintBoundary>(surface);
        final image = await boundary.toImage();
        try {
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          return bytes.getUint32((y * image.width + 50) * 4);
        } finally {
          image.dispose();
        }
      }))!;
    }

    Future<void> tapAt(double y) =>
        tester.tapAt(tester.getTopLeft(surface) + Offset(50, y));

    await showPair(88);
    expect(await pixel(68), 0x00ff00ff);
    await tapAt(68);
    expect(firstTaps, 1);

    await showPair(60);
    expect(await pixel(54), 0x00ff00ff);
    expect(await pixel(68), 0x00000000);
    await tapAt(54);
    await tapAt(68);
    expect(firstTaps, 2);

    await showPair(40);
    expect(await pixel(20), 0xff0000ff);
    expect(await pixel(68), 0x00000000);
    await tapAt(20);
    await tapAt(68);
    expect(firstTaps, 2);
    expect(secondTaps, 1);
  });

  testWidgets('responsive pair shrink-wraps equal slots in RTL', (
    tester,
  ) async {
    const firstKey = ValueKey('short action');
    const secondKey = ValueKey('tall action');
    await tester.pumpWidget(
      seedAppCentered(
        const Directionality(
          textDirection: TextDirection.rtl,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SeedResponsivePair(
                gap: 8,
                children: [
                  SizedBox(key: firstKey, width: 40, height: 20),
                  SizedBox(key: secondKey, width: 60, height: 32),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    final first = tester.getRect(find.byKey(firstKey));
    final second = tester.getRect(find.byKey(secondKey));
    expect(
      tester.getSize(find.byType(SeedResponsivePair)),
      const Size(128, 32),
    );
    expect(first.size, const Size(60, 32));
    expect(second.size, first.size);
    expect(first.top, second.top);
    expect(first.left - second.right, 8);
  });

  testWidgets('horizontal stack aligns mixed sizes on the default baseline', (
    tester,
  ) async {
    const labels = [
      Text('small', style: TextStyle(fontSize: 12)),
      Text('large', style: TextStyle(fontSize: 32)),
    ];
    double topDifference() =>
        tester.getTopLeft(find.text('small')).dy -
        tester.getTopLeft(find.text('large')).dy;

    await tester.pumpWidget(
      seedAppCentered(
        const SeedHStack(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          children: labels,
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    final defaultDifference = topDifference();
    expect(defaultDifference, greaterThan(0));

    await tester.pumpWidget(
      seedAppCentered(
        const Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: labels,
        ),
      ),
    );
    expect(defaultDifference, closeTo(topDifference(), 0.01));
  });

  testWidgets('horizontal stack forwards an explicit text baseline', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppCentered(
        const SeedHStack(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.ideographic,
          children: [Text('A'), Text('B')],
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    final flex = find.descendant(
      of: find.byType(SeedHStack),
      matching: find.byType(Flex),
    );
    expect(tester.widget<Flex>(flex).textBaseline, TextBaseline.ideographic);
  });

  testWidgets('responsive slots use the parent width at both breakpoints', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1600, 800);

    Future<void> expectSlot(
      double width,
      String expected, {
      bool withLarge = true,
    }) async {
      await tester.pumpWidget(
        seedAppCentered(
          SizedBox(
            width: width,
            child: SeedResponsive(
              small: const Text('small'),
              medium: const Text('medium'),
              large: withLarge ? const Text('large') : null,
            ),
          ),
        ),
      );
      final responsive = find.byType(SeedResponsive);
      expect(MediaQuery.sizeOf(tester.element(responsive)).width, 1600);
      expect(tester.getSize(responsive).width, width);
      final visible = find.descendant(
        of: responsive,
        matching: find.byType(Text),
      );
      expect(tester.widgetList<Text>(visible).map((text) => text.data), [
        expected,
      ]);
    }

    await expectSlot(767, 'small');
    await expectSlot(768, 'medium');
    await expectSlot(1279, 'medium');
    await expectSlot(1280, 'large');
    await expectSlot(1280, 'medium', withLarge: false);
  });
}
