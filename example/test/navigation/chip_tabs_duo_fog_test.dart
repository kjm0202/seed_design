import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'the overflowing Duo chip tabs paint a right edge fade in ${brightness.name} mode',
      (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(951, 669);
        tester.view.padding = const FakeViewPadding(top: 26, right: 54);
        tester.platformDispatcher.defaultRouteNameTestValue =
            '/chip-tabs-scroll-fog';
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundaryKey,
            child: const StackflowSpaApp(
              debugBrowserUserAgentOverride: 'iPhone',
            ),
          ),
        );
        await tester.pumpAndSettle();

        final header = find.byType(SeedTabs);
        expect(Theme.of(tester.element(header)).brightness, brightness);
        final scroll = find.descendant(
          of: header,
          matching: find.byType(Scrollable),
        );
        final position = tester.state<ScrollableState>(scroll).position;
        final viewport = tester.getRect(scroll);
        expect(viewport.right, 951 - 54);
        expect(position.maxScrollExtent, greaterThan(0));
        final lastChip = find.ancestor(
          of: find.text('라벨10'),
          matching: find.byType(SeedPressable),
        );
        expect(tester.getRect(lastChip).right, greaterThan(viewport.right));
        position.jumpTo(tester.getRect(lastChip).left - viewport.right + 28);
        await tester.pumpAndSettle();
        final chip = tester.getRect(lastChip);
        expect(chip.left, closeTo(viewport.right - 28, 1));
        expect(chip.right, greaterThan(viewport.right));

        final fog = find.descendant(
          of: header,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is SeedScrollFog &&
                widget.placement == SeedScrollFogPlacement.right,
          ),
        );
        expect(tester.getRect(fog).right, viewport.right);
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(boundaryKey),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          try {
            final bytes = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!;
            final y = (chip.top + 6).round();
            int red(int x) => bytes.getUint8(4 * (y * image.width + x));
            final x = viewport.right.round();
            // The edge fades toward the surface color in each theme.
            final inner = red(x - 16);
            expect(
              red(x - 2),
              brightness == Brightness.light
                  ? greaterThan(inner)
                  : lessThan(inner),
            );
          } finally {
            image.dispose();
          }
        });

        await tester.drag(scroll, const Offset(-1000, 0));
        await tester.pumpAndSettle();
        expect(position.pixels, position.maxScrollExtent);
        expect(tester.getRect(lastChip).right, closeTo(viewport.right - 20, 1));
        expect(tester.takeException(), isNull);
      },
    );
  }
}
