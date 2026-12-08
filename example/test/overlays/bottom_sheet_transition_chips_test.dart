import 'dart:ui' show CheckedState;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/spa_history.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

void main() {
  setUpAll(() async {
    await (FontLoader(
      'WantedSans',
    )..addFont(rootBundle.load('assets/fonts/WantedSansVariable.ttf'))).load();
  });

  for (final scale in [2.0, 3.0]) {
    testWidgets('bottom sheet transition options at ${scale}x', (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(320, 640);
      tester.platformDispatcher
        ..textScaleFactorTestValue = scale
        ..platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await tester.pumpWidget(const StackflowSpaApp());
      await tester.pumpAndSettle();
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .pushNamed('/bottom-sheet');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final group = find.byType(SeedChipRadioGroup<String>);
      final chips = find.descendant(of: group, matching: find.byType(SeedChip));
      final bounds = tester.getRect(group);
      expect(chips, findsNWidgets(3));
      for (final chip in chips.evaluate()) {
        final rect = tester.getRect(find.byWidget(chip.widget));
        expect(rect.left, greaterThanOrEqualTo(bounds.left));
        expect(rect.right, lessThanOrEqualTo(bounds.right));
      }
      const android = 'fadeFromBottomAndroid';
      final option = find.widgetWithText(SeedChip, android);
      await tester.ensureVisible(option);
      await tester.pumpAndSettle();
      final radio = find.bySemanticsLabel(android);
      expect(radio, findsOneWidget);
      expect(
        tester.getSemantics(radio).flagsCollection.isChecked,
        CheckedState.isFalse,
      );
      await tester.tap(option.hitTestable());
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(radio).flagsCollection.isChecked,
        CheckedState.isTrue,
      );

      final detail = find.widgetWithText(SeedButton, 'ActivityDetail');
      final history = SpaHistoryDelegate.of(tester.element(group));
      await tester.ensureVisible(detail);
      await tester.pumpAndSettle();
      await tester.tap(detail.hitTestable());
      await tester.pumpAndSettle();
      expect(
        history.currentConfiguration.activities.last.arguments,
        containsPair('transitionStyle', android),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
