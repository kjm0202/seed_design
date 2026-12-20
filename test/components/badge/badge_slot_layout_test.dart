import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _host(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      home: Scaffold(
        body: Center(
          child: Directionality(textDirection: direction, child: child),
        ),
      ),
    );

void main() {
  const label = 'Long badge label';
  const prefixKey = ValueKey('badge prefix');
  const actionKey = ValueKey('badge action');

  testWidgets('the action focus ring follows changes to the badge radius', (
    tester,
  ) async {
    final action = SeedBadgeAction(
      onPressed: () {},
      semanticsLabel: 'More',
      child: const Icon(Icons.info),
    );
    for (final size in SeedBadgeSize.values) {
      await tester.pumpWidget(
        _host(SeedBadge(label: label, action: action, size: size)),
      );
      final pressable = tester.widget<SeedPressable>(
        find.byType(SeedPressable),
      );
      expect(pressable.focusBorderRadius, size.borderRadius);
      expect(pressable.focusRingInside, isTrue);
    }
  });

  for (final direction in TextDirection.values) {
    testWidgets(
      'a narrow badge allocates both slots and bounds action taps in $direction',
      (tester) async {
        final actionFocus = FocusNode();
        addTearDown(actionFocus.dispose);
        var presses = 0;
        const cases = [
          // Total width includes two 6dp padding insets.
          (width: 20.0, prefix: 0.0, action: 8.0, label: 0.0, max: true),
          (width: 32.0, prefix: 8.0, action: 12.0, label: 0.0, max: false),
          (width: 38.0, prefix: 12.0, action: 12.0, label: 0.0, max: false),
          (width: 80.0, prefix: 12.0, action: 12.0, label: 40.0, max: true),
          (width: 12.0, prefix: 0.0, action: 0.0, label: 0.0, max: false),
        ];

        for (final layout in cases) {
          final limit = layout.width;
          final badge = SeedBadge(
            label: label,
            maxWidth: layout.max ? limit : null,
            variant: direction == TextDirection.rtl
                ? SeedBadgeVariant.outline
                : SeedBadgeVariant.solid,
            prefix: const Row(key: prefixKey, children: [Icon(Icons.info)]),
            action: SeedBadgeAction(
              key: actionKey,
              semanticsLabel: 'Badge details',
              focusNode: actionFocus,
              onPressed: () => presses++,
              child: const Row(children: [Icon(Icons.more_horiz)]),
            ),
          );
          await tester.pumpWidget(
            _host(
              layout.max ? badge : SizedBox(width: limit, child: badge),
              direction: direction,
            ),
          );
          expect(tester.takeException(), isNull);

          final surface = tester.getRect(find.byType(SeedBadge));
          final prefix = tester.getRect(find.byKey(prefixKey));
          final action = tester.getRect(find.byKey(actionKey));
          final text = tester.getRect(find.text(label));
          expect(surface.width, limit);
          expect(prefix.size, const Size(12, 12));
          expect(action.size, const Size(12, 12));
          expect(text.width, layout.label);
          final rtl = direction == TextDirection.rtl;
          final actionLeft = rtl
              ? surface.left + 6
              : surface.right - 6 - layout.action;
          final actionRight = actionLeft + layout.action;
          expect(
            action.center.dx,
            closeTo((actionLeft + actionRight) / 2, 0.01),
          );
          expect(
            prefix.center.dx,
            rtl
                ? surface.right - 6 - layout.prefix / 2
                : surface.left + 6 + layout.prefix / 2,
          );

          final before = presses;
          await tester.tapAt(Offset(actionLeft - 1, action.center.dy));
          await tester.tapAt(Offset(actionRight + 1, action.center.dy));
          await tester.tapAt(Offset(action.center.dx, action.top - 1));
          expect(presses, before);
          await tester.tapAt(action.center);
          expect(presses, before + (layout.action == 0 ? 0 : 1));

          if (limit == 20) {
            await tester.tapAt(Offset(actionLeft + 0.5, action.center.dy));
            await tester.tapAt(Offset(actionRight - 0.5, action.center.dy));
            expect(presses, before + 3);
            expect(find.bySemanticsLabel('Badge details'), findsOneWidget);
            actionFocus.requestFocus();
            await tester.pump();
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            expect(presses, before + 4);
          }
        }
      },
    );
  }

  testWidgets('a narrow badge paints only the allocated portion of each slot', (
    tester,
  ) async {
    const boundaryKey = ValueKey('badge paint boundary');
    const actionColor = Color(0xFFFF0000);
    const prefixColor = Color(0xFF0000FF);
    await tester.pumpWidget(
      _host(
        const RepaintBoundary(
          key: boundaryKey,
          child: SeedBadge(
            label: label,
            maxWidth: 20,
            prefix: ColoredBox(color: prefixColor),
            action: ColoredBox(color: actionColor),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(boundaryKey),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      try {
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        final row = [
          for (var x = 0; x < image.width; x++)
            bytes.getUint32((10 * image.width + x) * 4),
        ];
        final red = 0xFF0000FF; // Raw RGBA byte order.
        final blue = 0x0000FFFF;
        expect(row.sublist(6, 14), everyElement(red));
        expect(row.take(6), isNot(contains(red)));
        expect(row.skip(14), isNot(contains(red)));
        expect(row, isNot(contains(blue)));
      } finally {
        image.dispose();
      }
    });
  });

  testWidgets('an unconstrained badge keeps natural slots and activation', (
    tester,
  ) async {
    var presses = 0;
    final badge = SeedBadge(
      label: label,
      prefix: const Icon(Icons.info, key: prefixKey),
      action: SeedBadgeAction(
        key: actionKey,
        semanticsLabel: 'Badge details',
        onPressed: () => presses++,
        child: const Icon(Icons.more_horiz),
      ),
    );
    for (final child in [badge, IntrinsicWidth(child: badge)]) {
      await tester.pumpWidget(
        _host(Row(mainAxisSize: MainAxisSize.min, children: [child])),
      );
      expect(tester.takeException(), isNull);
      final surface = tester.getRect(find.byType(SeedBadge));
      final prefix = tester.getRect(find.byKey(prefixKey));
      final action = tester.getRect(find.byKey(actionKey));
      final text = tester.getRect(find.text(label));
      expect(surface.width, greaterThan(80));
      expect(surface.width, closeTo(text.width + 40, 0.01));
      expect(prefix.size, const Size(12, 12));
      expect(action.size, const Size(12, 12));
      expect(text.left - prefix.right, closeTo(2, 0.01));
      expect(action.left - text.right, closeTo(2, 0.01));
      expect(find.bySemanticsLabel('Badge details'), findsOneWidget);
      await tester.tap(find.byKey(actionKey));
    }
    expect(presses, 2);
  });
}
