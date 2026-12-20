import 'dart:ui' show CheckedState, SemanticsAction, Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  testWidgets('radio card activation is separate from arrow navigation', (
    tester,
  ) async {
    final events = <String>[];
    await tester.pumpWidget(
      seedAppNarrow(
        SeedSelectBoxGroup.radio(
          value: 1,
          onValueChange: (value) => events.add('select $value'),
          children: [
            for (var i = 1; i <= 3; i++)
              SeedSelectBox(
                title: 'Card $i',
                value: i,
                readOnly: i == 3,
                onPressed: () => events.add('press $i'),
              ),
          ],
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(events, ['select 2']);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.tap(find.text('Card 1'));
    await tester.tap(find.text('Card 3'));
    expect(events, ['select 2', 'press 2', 'select 2', 'press 1']);
  });

  testWidgets('check card calls the item action before the proposal', (
    tester,
  ) async {
    final events = <String>[];
    await tester.pumpWidget(
      seedAppNarrow(
        SeedSelectBox(
          title: 'Check',
          onPressed: () => events.add('press'),
          onCheckedChange: (value) => events.add('$value'),
        ),
      ),
    );
    await tester.tap(find.text('Check'));
    expect(events, ['press', 'true']);
  });

  testWidgets('controlled check card is operable without an observer', (
    tester,
  ) async {
    final card = find.byType(SeedSelectBox);

    await tester.pumpWidget(
      seedAppNarrow(const SeedSelectBox(title: 'Check card', checked: false)),
    );

    expect(
      tester.widget<SeedPressable>(find.byType(SeedPressable)).enabled,
      isTrue,
    );
    _expectOperableCard(tester, card, CheckedState.isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      tester.getSemantics(card).flagsCollection.isFocused,
      Tristate.isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.tap(find.text('Check card'));
    final node = tester.getSemantics(card);
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    _expectOperableCard(tester, card, CheckedState.isFalse);

    await tester.pumpWidget(
      seedAppNarrow(const SeedSelectBox(title: 'Check card', checked: true)),
    );
    _expectOperableCard(tester, card, CheckedState.isTrue);

    await tester.pumpWidget(
      seedAppNarrow(
        const SeedSelectBox(title: 'Check card', checked: true, enabled: false),
      ),
    );
    final disabled = tester.getSemantics(card).getSemanticsData();
    expect(disabled.flagsCollection.isEnabled, Tristate.isFalse);
    expect(disabled.hasAction(SemanticsAction.tap), isFalse);
  });

  testWidgets('controlled radio cards work without a group observer', (
    tester,
  ) async {
    final cards = find.byType(SeedSelectBox);

    Widget group(String value) => seedAppNarrow(
      SeedSelectBoxGroup.radio(
        value: value,
        children: const [
          SeedSelectBox(title: 'One', value: 'one'),
          SeedSelectBox(title: 'Two', value: 'two'),
        ],
      ),
    );

    await tester.pumpWidget(group('one'));
    _expectOperableCard(tester, cards.first, CheckedState.isTrue);
    _expectOperableCard(tester, cards.last, CheckedState.isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      tester.getSemantics(cards.first).flagsCollection.isFocused,
      Tristate.isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(
      tester.getSemantics(cards.last).flagsCollection.isFocused,
      Tristate.isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.tap(find.text('Two'));
    final node = tester.getSemantics(cards.last);
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    _expectOperableCard(tester, cards.first, CheckedState.isTrue);
    _expectOperableCard(tester, cards.last, CheckedState.isFalse);

    await tester.pumpWidget(group('two'));
    _expectOperableCard(tester, cards.first, CheckedState.isFalse);
    _expectOperableCard(tester, cards.last, CheckedState.isTrue);
  });

  testWidgets('D1 disables controlled steps but permits removal', (
    tester,
  ) async {
    var removals = 0;
    Widget picker(int value) => seedAppNarrow(
      SeedQuantityPicker(
        value: value,
        min: 1,
        max: 3,
        removable: true,
        onRemove: () => removals++,
      ),
    );
    final buttons = find.byType(SeedPressable);

    await tester.pumpWidget(picker(2));
    expect(tester.widgetList<SeedPressable>(buttons).map((b) => b.enabled), [
      false,
      false,
    ]);
    for (final button in [buttons.first, buttons.last]) {
      final data = tester.getSemantics(button).getSemanticsData();
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      expect(data.hasAction(SemanticsAction.tap), isFalse);
    }
    expect(find.text('2'), findsOneWidget);

    await tester.pumpWidget(picker(1));
    final remove = find.byIcon(Icons.delete_outline);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(removals, 1);
    expect(find.text('1'), findsOneWidget);
    expect(tester.widget<SeedPressable>(buttons.last).enabled, isFalse);
  });
}

void _expectOperableCard(
  WidgetTester tester,
  Finder card,
  CheckedState checked,
) {
  final data = tester.getSemantics(card).getSemanticsData();
  expect(data.flagsCollection.isEnabled, Tristate.isTrue);
  expect(data.flagsCollection.isChecked, checked);
  expect(data.hasAction(SemanticsAction.tap), isTrue);
}
