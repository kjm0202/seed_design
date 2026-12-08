import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

void main() {
  setUpAll(loadSeedTestFonts);

  testWidgets('public const constructor builds with 2 to 4 items', (
    tester,
  ) async {
    const first = SeedSegment(value: 0, label: 'One');
    const second = SeedSegment(value: 1, label: 'Two');
    const third = SeedSegment(value: 2, label: 'Three');
    const fourth = SeedSegment(value: 3, label: 'Four');
    const controls = [
      SeedSegmentedControl<int>(segments: [first, second]),
      SeedSegmentedControl<int>(segments: [first, second, third]),
      SeedSegmentedControl<int>(segments: [first, second, third, fourth]),
    ];

    for (final control in controls) {
      await tester.pumpWidget(seedAppSized(control, width: 400));
      expect(
        find.byType(SeedPressable),
        findsNWidgets(control.segments.length),
      );
      expect(tester.takeException(), isNull);
    }
  });

  for (final (scale, itemHeight) in [(1.3, 70.0), (2.0, 188.0)]) {
    testWidgets('taps the full short segment at text scale $scale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(402, 902);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final changes = <int>[];
      await tester.pumpWidget(
        scaledApp(
          SizedBox(
            width: 320,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SeedSegmentedControl<int>(
                  defaultValue: 1,
                  onValueChange: changes.add,
                  segments: const [
                    SeedSegment(value: 0, label: 'All'),
                    SeedSegment(value: 1, label: 'Unread notifications'),
                  ],
                ),
              ],
            ),
          ),
          scale: scale,
        ),
      );
      await tester.pumpAndSettle();

      final root = tester.getRect(find.byType(SeedSegmentedControl<int>));
      final cells = find.byType(SeedPressable);
      final short = tester.getRect(cells.at(0));
      final tall = tester.getRect(cells.at(1));
      final indicator = tester.getRect(find.byType(AnimatedPositioned));

      final topTap = Offset(short.center.dx, root.top + 8);
      if (scale == 2) {
        expect(topTap, const Offset(123, 361));
      }
      await tester.tapAt(topTap);
      await tester.pumpAndSettle();
      expect(changes, [0]);
      expect(root.height, itemHeight + 8);
      expect(short.height, itemHeight);
      expect(short.top, root.top + 4);
      expect(tall.height, itemHeight);
      expect(indicator, tall);

      await tester.tapAt(tall.center);
      await tester.pumpAndSettle();
      await tester.tapAt(Offset(short.center.dx, root.bottom - 8));
      await tester.pumpAndSettle();
      expect(changes, [0, 1, 0]);
      expect(tester.takeException(), isNull);
    });
  }

  for (final direction in TextDirection.values) {
    testWidgets('dot keeps 42dp height and text attachment in $direction', (
      tester,
    ) async {
      Widget control(double width, {required bool dot}) => scaledApp(
        Directionality(
          textDirection: direction,
          child: SizedBox(
            width: width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SeedSegmentedControl<String>(
                  value: 'c',
                  segments: [
                    const SeedSegment(value: 'a', label: '라벨'),
                    const SeedSegment(value: 'b', label: '라벨'),
                    SeedSegment(
                      value: 'c',
                      label: '라벨',
                      showNotificationDot: dot,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

      final root = find.byType(SeedSegmentedControl<String>);
      final label = find.text('라벨').last;
      final segment = find.byType(SeedPressable).last;
      for (final width in [266.0, 400.0]) {
        await tester.pumpWidget(control(width, dot: false));
        await tester.pumpAndSettle();
        final withoutDot = tester.getRect(label);
        expect(tester.getSize(root), Size(width, 42));

        await tester.pumpWidget(control(width, dot: true));
        await tester.pumpAndSettle();
        expect(tester.getSize(root), Size(width, 42));
        final withDot = tester.getRect(label);
        final dot = tester.getRect(find.byType(SeedNotificationBadge));
        expect(withDot, withoutDot);
        expect(withDot.height, 22);
        expect(withDot.center.dx, closeTo(tester.getCenter(segment).dx, 0.01));
        expect(dot.size, const Size.square(6));
        expect(dot.top, closeTo(withDot.top, 0.01));
        final gap = direction == TextDirection.ltr
            ? dot.left - withDot.right
            : withDot.left - dot.right;
        expect(gap, closeTo(2, 0.01));
        expect(tester.takeException(), isNull);
      }
    });
  }
}
