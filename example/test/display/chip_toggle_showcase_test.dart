import 'dart:ui' show CheckedState;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

void main() {
  for (final toggle in [true, false]) {
    testWidgets('chip showcase text and icon roles (toggle=$toggle)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const StackflowSpaApp());
      await tester.pumpAndSettle();
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .pushNamed(toggle ? '/chip-toggle' : '/chip-button');
      await tester.pumpAndSettle();

      final chip = find.byType(SeedChip);
      for (final iconOnly in [false, true]) {
        if (iconOnly) {
          final layout = find.byWidgetPredicate(
            (widget) =>
                widget is DropdownButton<String> && widget.value == 'withText',
          );
          await tester.tap(layout);
          await tester.pumpAndSettle();
          await tester.tap(find.text('iconOnly').last);
          await tester.pumpAndSettle();
        }
        final named = find.bySemanticsLabel(iconOnly ? '추가' : '야옹');
        void expectRole(bool checked) {
          final flags = tester.getSemantics(named).flagsCollection;
          expect(flags.isButton, !toggle);
          expect(
            flags.isChecked,
            toggle
                ? (checked ? CheckedState.isTrue : CheckedState.isFalse)
                : CheckedState.none,
          );
        }

        expectRole(false);
        await tester.tap(chip);
        await tester.pumpAndSettle();
        expectRole(true);
        await tester.tap(chip);
        await tester.pumpAndSettle();
        expectRole(false);
      }
    });
  }
}
