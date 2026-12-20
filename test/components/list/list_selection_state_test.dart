import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

// The 2.2.0 classes were const and subclassable with a non-null value getter.
class _LegacyCheckRow extends SeedCheckListItem {
  const _LegacyCheckRow({required super.value, super.onChanged})
    : super(title: 'Legacy check');

  bool get legacyValue => value;
}

class _LegacySwitchRow extends SeedSwitchListItem {
  const _LegacySwitchRow({required super.value, super.onChanged})
    : super(title: 'Legacy switch');

  bool get legacyValue => value;
}

void main() {
  testWidgets('legacy rows keep parent values and repeat the proposal', (
    tester,
  ) async {
    final checks = <bool>[];
    final switches = <bool>[];
    final checkRow = _LegacyCheckRow(value: false, onChanged: checks.add);
    final switchRow = _LegacySwitchRow(value: false, onChanged: switches.add);
    await tester.pumpWidget(_host(SeedList(children: [checkRow, switchRow])));

    for (final title in ['Legacy check', 'Legacy switch']) {
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
      }
    }
    expect(checkRow.legacyValue, isFalse);
    expect(switchRow.legacyValue, isFalse);
    expect(checks, [true, true]);
    expect(switches, [true, true]);
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Legacy check'))
          .flagsCollection
          .isChecked,
      CheckedState.isFalse,
    );
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Legacy switch'))
          .flagsCollection
          .isToggled,
      Tristate.isFalse,
    );
  });

  testWidgets('uncontrolled rows own state and expose one mixed check target', (
    tester,
  ) async {
    final checks = <bool>[];
    final switches = <bool>[];
    var defaultCheck = false;
    var indeterminate = true;
    late StateSetter update;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SeedList(
              children: [
                SeedCheckListItem(
                  title: 'Check item',
                  defaultChecked: defaultCheck,
                  indeterminate: indeterminate,
                  onCheckedChange: checks.add,
                ),
                SeedSwitchListItem(
                  title: 'Toggle item',
                  defaultChecked: true,
                  onCheckedChange: switches.add,
                ),
                const SeedCheckListItem(title: 'Local item'),
                const SeedSwitchListItem(
                  title: 'Disabled item',
                  enabled: false,
                ),
              ],
            );
          },
        ),
      ),
    );

    final check = find.bySemanticsLabel('Check item');
    final toggle = find.bySemanticsLabel('Toggle item');
    final local = find.bySemanticsLabel('Local item');
    expect(check, findsOneWidget);
    expect(toggle, findsOneWidget);
    expect(
      tester.getSemantics(check).flagsCollection.isChecked,
      CheckedState.mixed,
    );
    expect(
      tester.getSemantics(toggle).flagsCollection.isToggled,
      Tristate.isTrue,
    );

    // Use the row keyboard target for the mixed mark, and tap the whole switch row.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(checks, [true]);
    expect(
      tester.widget<SeedCheckmark>(find.byType(SeedCheckmark).first).value,
      isNull,
    );
    await tester.tap(find.text('Toggle item'));
    await tester.pumpAndSettle();
    expect(switches, [false]);

    update(() => indeterminate = false);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(check).flagsCollection.isChecked,
      CheckedState.isTrue,
    );
    expect(
      tester.getSemantics(toggle).flagsCollection.isToggled,
      Tristate.isFalse,
    );

    await tester.tap(find.text('Check item'));
    await tester.tap(find.text('Toggle item'));
    await tester.tap(find.text('Local item'));
    await tester.tap(find.text('Disabled item'));
    await tester.pumpAndSettle();
    update(() => defaultCheck = true);
    await tester.pumpAndSettle();
    expect(checks, [true, false]);
    expect(switches, [false, true]);
    expect(
      tester.getSemantics(check).flagsCollection.isChecked,
      CheckedState.isFalse,
    );
    expect(
      tester.getSemantics(local).flagsCollection.isChecked,
      CheckedState.isTrue,
    );
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Disabled item'))
          .flagsCollection
          .isToggled,
      Tristate.isFalse,
    );
  });

  testWidgets('switching to uncontrolled state keeps the last parent value', (
    tester,
  ) async {
    bool? checked = true;
    late StateSetter update;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SeedList(
              children: [
                SeedCheckListItem(title: 'Check item', checked: checked),
                SeedSwitchListItem(title: 'Toggle item', checked: checked),
              ],
            );
          },
        ),
      ),
    );

    final check = find.bySemanticsLabel('Check item');
    final toggle = find.bySemanticsLabel('Toggle item');
    await tester.tap(find.text('Check item'));
    await tester.tap(find.text('Toggle item'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(check).flagsCollection.isChecked,
      CheckedState.isTrue,
    );
    expect(
      tester.getSemantics(toggle).flagsCollection.isToggled,
      Tristate.isTrue,
    );

    update(() => checked = null);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(check).flagsCollection.isChecked,
      CheckedState.isTrue,
    );
    expect(
      tester.getSemantics(toggle).flagsCollection.isToggled,
      Tristate.isTrue,
    );
    await tester.tap(find.text('Check item'));
    await tester.tap(find.text('Toggle item'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(check).flagsCollection.isChecked,
      CheckedState.isFalse,
    );
    expect(
      tester.getSemantics(toggle).flagsCollection.isToggled,
      Tristate.isFalse,
    );
  });
}
