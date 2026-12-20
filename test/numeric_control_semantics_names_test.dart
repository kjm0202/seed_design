import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import 'support/seed_test_host.dart';

SemanticsOwner _owner(WidgetTester tester) =>
    tester.binding.renderViews.single.owner!.semanticsOwner!;

Iterable<SemanticsNode> _nodes(WidgetTester tester) {
  final nodes = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    nodes.add(node);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(_owner(tester).rootSemanticsNode!);
  return nodes;
}

Iterable<SemanticsNode> _sliders(WidgetTester tester) =>
    _nodes(tester).where((node) => node.flagsCollection.isSlider);

SemanticsNode _named(WidgetTester tester, String name) =>
    _nodes(tester).singleWhere((node) => node.label == name);

String _priceThumbName(int index) =>
    index == 0 ? 'Minimum price' : 'Maximum price';

void main() {
  testWidgets('equal values have distinct names, values and actions', (
    tester,
  ) async {
    final changes = <List<double>>[];
    final commits = <List<double>>[];
    await tester.pumpWidget(
      seedAppSized(
        SeedRangeSlider(
          defaultValues: const RangeValues(40, 40),
          semanticsLabel: 'Price',
          thumbSemanticsLabelBuilder: _priceThumbName,
          semanticsValueFormatter: (value, index) =>
              'thumb $index ${value.toStringAsFixed(1)}',
          onValuesChange: changes.add,
          onValuesCommit: commits.add,
        ),
      ),
    );

    expect(
      _sliders(tester).map((node) => (node.label, node.value)),
      unorderedEquals([
        ('Minimum price', 'thumb 0 40.0'),
        ('Maximum price', 'thumb 1 40.0'),
      ]),
    );
    expect(find.bySemanticsLabel('Price'), findsNothing);
    final start = _named(tester, 'Minimum price');
    final end = _named(tester, 'Maximum price');
    expect(start.getSemanticsData().decreasedValue, 'thumb 0 39.0');
    expect(end.getSemanticsData().increasedValue, 'thumb 1 41.0');
    _owner(tester).performAction(end.id, SemanticsAction.increase);
    await tester.pump();
    _owner(tester).performAction(start.id, SemanticsAction.decrease);
    await tester.pumpAndSettle();
    expect(changes, [
      [40, 41],
      [39, 41],
    ]);
    expect(commits, changes);
    expect(_named(tester, 'Minimum price').value, 'thumb 0 39.0');
    expect(_named(tester, 'Maximum price').value, 'thumb 1 41.0');
  });

  testWidgets('names alone preserve indexed roles and keyboard input', (
    tester,
  ) async {
    final changes = <List<double>>[];
    await tester.pumpWidget(
      seedAppSized(
        Directionality(
          textDirection: TextDirection.rtl,
          child: SeedSlider(
            defaultValues: const [70, 30],
            fieldLabel: 'Price range',
            semanticsLabel: 'Price filter',
            thumbSemanticsLabelBuilder: (index) =>
                index == 0 ? 'Price floor' : null,
            onValuesChange: changes.add,
          ),
        ),
      ),
    );
    expect(
      _sliders(tester).map((node) => (node.label, node.value)),
      unorderedEquals([('Price floor', '30'), ('Price filter', '70')]),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      _named(tester, 'Price floor').flagsCollection.isFocused,
      Tristate.isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(changes.single, [20, 70]);
    expect(_named(tester, 'Price floor').value, '20');
  });

  testWidgets('name fallbacks preserve common and read-only semantics', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppSized(
        const SeedSlider.range(
          defaultValues: RangeValues(30, 70),
          semanticsLabel: 'Price',
        ),
      ),
    );
    expect(_sliders(tester).map((node) => node.label), ['', '']);
    expect(find.bySemanticsLabel('Price'), findsOneWidget);

    await tester.pumpWidget(
      seedAppSized(
        SeedSlider.range(
          defaultValues: const RangeValues(30, 70),
          fieldLabel: 'Price range',
          readOnly: true,
          thumbSemanticsLabelBuilder: (index) =>
              index == 0 ? null : 'Price cap',
        ),
      ),
    );
    expect(
      _sliders(tester).map((node) => node.label),
      unorderedEquals(['Price range', 'Price cap']),
    );
    for (final node in _sliders(tester)) {
      final data = node.getSemanticsData();
      expect(data.flagsCollection.isReadOnly, isTrue);
      expect(data.hasAction(SemanticsAction.increase), isFalse);
      expect(data.hasAction(SemanticsAction.decrease), isFalse);
    }

    await tester.pumpWidget(
      seedAppSized(
        const SeedSlider(
          defaultValues: [40],
          label: 'Displayed price',
          semanticsLabel: 'Price',
          thumbSemanticsLabelBuilder: _priceThumbName,
        ),
      ),
    );
    expect(_sliders(tester).single.label, 'Minimum price');
    expect(_sliders(tester).single.value, '40');
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text('Displayed price'), findsOneWidget);
  });

  testWidgets('quantity actions identify items with the same value', (
    tester,
  ) async {
    final apples = <int>[];
    final pears = <int>[];
    await tester.pumpWidget(
      seedAppCentered(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SeedQuantityPicker(
              value: 2,
              onValueChange: apples.add,
              decrementSemanticsLabel: 'Decrease apples',
              incrementSemanticsLabel: 'Increase apples',
            ),
            SeedQuantityPicker(
              value: 2,
              onValueChange: pears.add,
              decrementSemanticsLabel: 'Decrease pears',
              incrementSemanticsLabel: 'Increase pears',
            ),
          ],
        ),
      ),
    );
    for (final name in [
      'Decrease apples',
      'Increase apples',
      'Increase pears',
      'Decrease pears',
    ]) {
      final node = _named(tester, name);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      _owner(tester).performAction(node.id, SemanticsAction.tap);
    }
    await tester.pump();
    expect(apples, [1, 3]);
    expect(pears, [3, 1]);
    expect(find.text('2').hitTestable(), findsNWidgets(2));
  });

  testWidgets('localized fallback and removal survive name overrides', (
    tester,
  ) async {
    var removals = 0;
    await tester.pumpWidget(
      koreanAppCentered(
        SeedQuantityPicker(
          defaultValue: 2,
          removable: true,
          onRemove: () => removals++,
          decrementSemanticsLabel: '사과 줄이기',
          removeSemanticsLabel: '사과 삭제',
        ),
      ),
    );
    final decrement = _named(tester, '사과 줄이기');
    _owner(tester).performAction(decrement.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('사과 줄이기'), findsNothing);
    final remove = _named(tester, '사과 삭제');
    _owner(tester).performAction(remove.id, SemanticsAction.tap);
    expect(removals, 1);
    final increment = _named(tester, '수량 늘리기');
    _owner(tester).performAction(increment.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('사과 삭제'), findsNothing);
    expect(
      _named(
        tester,
        '사과 줄이기',
      ).getSemanticsData().hasAction(SemanticsAction.tap),
      isTrue,
    );

    await tester.pumpWidget(
      seedAppCentered(
        const SeedQuantityPicker(
          defaultValue: 2,
          incrementSemanticsLabel: 'Increase apples',
        ),
      ),
    );
    expect(_named(tester, 'Decrease quantity').label, 'Decrease quantity');
    expect(_named(tester, 'Increase apples').label, 'Increase apples');
  });
}
