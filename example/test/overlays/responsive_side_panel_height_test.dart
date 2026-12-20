import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/example_test_fonts.dart';

void main() {
  setUpAll(loadExampleTestFonts);

  testWidgets('SidePanel size control fits its labels at phone width', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const StackflowSpaApp());
    await tester.pumpAndSettle();
    unawaited(
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .pushNamed<void>('/side-panel'),
    );
    await tester.pumpAndSettle();
    final medium = find.text('Medium');
    await tester.ensureVisible(medium);
    await tester.pumpAndSettle();
    final control = find.ancestor(
      of: medium,
      matching: find.byType(SeedSegmentedControl<String>),
    );
    // At 390dp the 85⅓dp tracks fit Wanted Sans on one line. With the
    // browser test font the 38dp text slots fit two 16dp glyphs per line.
    const labelHeight = kIsWeb ? 66.0 : 22.0;
    expect(tester.getSize(control).height, closeTo(labelHeight + 20, 1));
    for (final label in ['Small', 'Medium', 'Large']) {
      expect(tester.getSize(find.text(label)).height, closeTo(labelHeight, 1));
    }
    await tester.tap(find.text('Large'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<SeedSidePanel>(find.byType(SeedSidePanel)).size,
      SeedSidePanelSize.large,
    );
    expect(tester.takeException(), isNull);
  });

  for (final (scale, brightness) in [
    (1.0, Brightness.light),
    (2.0, Brightness.light),
    (2.0, Brightness.dark),
  ]) {
    testWidgets(
      'landscape ResponsiveSidePanel stays usable at $scale $brightness',
      (tester) async {
        final preferences = SharedPreferencesAsyncPlatform.instance;
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.empty();
        addTearDown(
          () => SharedPreferencesAsyncPlatform.instance = preferences,
        );
        tester.view.devicePixelRatio = 2.4375;
        tester.view.physicalSize = const Size(2364, 1080);
        const padding = FakeViewPadding(left: 152, top: 127, bottom: 59);
        tester.view.padding = padding;
        tester.view.viewPadding = padding;
        addTearDown(tester.view.reset);
        final dispatcher = tester.platformDispatcher;
        dispatcher.defaultRouteNameTestValue = '/404';
        dispatcher.platformBrightnessTestValue = brightness;
        dispatcher.textScaleFactorTestValue = scale;
        addTearDown(dispatcher.clearDefaultRouteNameTestValue);
        addTearDown(dispatcher.clearPlatformBrightnessTestValue);
        addTearDown(dispatcher.clearTextScaleFactorTestValue);

        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        final navigator = tester.state<NavigatorState>(
          find.byType(Navigator).first,
        );
        unawaited(navigator.pushNamed<void>('/responsive-side-panel'));
        await tester.pumpAndSettle();

        final panel = find.byType(SeedSidePanel);
        final small = find.text('Small');
        final bodyScroll = find
            .ancestor(of: small, matching: find.byType(Scrollable))
            .first;
        expect(
          tester.widget<SeedSidePanel>(panel).size,
          SeedSidePanelSize.medium,
        );
        expect(tester.getRect(panel).right, closeTo(2364 / 2.4375, .01));
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(small);
        await tester.pumpAndSettle();
        expect(small.hitTestable(), findsOneWidget);
        await tester.tap(small);
        await tester.pumpAndSettle();

        expect(
          tester.widget<SeedSidePanel>(panel).size,
          SeedSidePanelSize.small,
        );
        expect(tester.takeException(), isNull);
        final position = tester.state<ScrollableState>(bodyScroll).position;
        expect(position.viewportDimension, greaterThan(0));

        final title = find.descendant(
          of: panel,
          matching: find.text('Responsive Side Panel'),
        );
        final confirm = find.widgetWithText(SeedButton, '확인');
        final footerClose = find.widgetWithText(SeedButton, '닫기');
        final headerClose = find.descendant(
          of: panel,
          matching: find.byIcon(Icons.close),
        );
        expect(title.hitTestable(), findsOneWidget);
        expect(headerClose.hitTestable(), findsOneWidget);
        expect(confirm.hitTestable(), findsOneWidget);
        expect(footerClose.hitTestable(), findsOneWidget);
        final footerRect = tester.getRect(confirm);
        expect(footerRect.bottom, lessThanOrEqualTo((1080 - 59) / 2.4375));

        if (scale == 2) {
          final headerScroll = find.ancestor(
            of: title,
            matching: find.byType(Scrollable),
          );
          final headerPosition = tester
              .state<ScrollableState>(headerScroll)
              .position;
          final closeRect = tester.getRect(headerClose);
          await tester.drag(headerScroll, const Offset(0, -70));
          await tester.pumpAndSettle();
          expect(headerPosition.pixels, greaterThan(0));
          expect(tester.getRect(headerClose), closeRect);

          expect(position.maxScrollExtent, greaterThan(0));
          position.jumpTo(0);
          await tester.pumpAndSettle();
          await tester.drag(bodyScroll, const Offset(0, -50));
          await tester.pumpAndSettle();
          expect(position.pixels, greaterThan(0));
          expect(tester.getRect(confirm), footerRect);
        }
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(panel, findsOneWidget);
        await tester.tap(footerClose);
        await tester.pumpAndSettle();
        expect(panel, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
