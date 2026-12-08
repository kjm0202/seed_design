import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

const _optionCount = 1000;

Finder _option(String label) => find.widgetWithText(MenuItemButton, label);

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

void _expectFocused(WidgetTester tester, String label) {
  final option = _option(label);
  expect(option.hitTestable(), findsOneWidget);
  expect(
    tester.widget<MenuItemButton>(option).focusNode!.hasPrimaryFocus,
    isTrue,
  );
}

class _CountedValue {
  const _CountedValue(this.index);

  final int index;
  static int hashes = 0;
  static int equalities = 0;

  static void reset() {
    hashes = 0;
    equalities = 0;
  }

  @override
  int get hashCode {
    hashes++;
    return index;
  }

  @override
  bool operator ==(Object other) {
    equalities++;
    return other is _CountedValue && index == other.index;
  }
}

void main() {
  testWidgets('large multiple selection shares one lookup projection', (
    tester,
  ) async {
    final options = [
      for (var i = 0; i < _optionCount; i++)
        SeedSelectItem(value: _CountedValue(i), label: 'Item $i'),
      const SeedSelectItem(value: _CountedValue(800), label: 'Duplicate'),
    ];
    final selection = [
      const _CountedValue(800),
      const _CountedValue(-1),
      for (var i = 999; i >= 500; i--)
        if (i != 800) _CountedValue(i),
    ];
    late List<SeedSelectSelectedItem<_CountedValue>> formatted;
    late List<SeedSelectItem<_CountedValue>> built;
    _CountedValue.reset();
    await tester.pumpWidget(
      seedAppSized(
        SeedSelect(
          multiple: true,
          groups: [SeedSelectGroup(items: options)],
          value: selection,
          formatSelectedValue: (entries) {
            formatted = entries;
            return '${entries.first.textValue}: ${entries.length}';
          },
          valueBuilder: (_, items) {
            built = items;
            return Text('Resolved: ${items.length}');
          },
        ),
      ),
    );

    final closedEqualities = _CountedValue.equalities;
    expect(closedEqualities, lessThan(4 * _optionCount));
    expect(formatted.map((entry) => entry.value), selection);
    expect(formatted[1].resolved, isFalse);
    expect(built.first, same(options[800]));
    expect(built.last, same(options[500]));
    final trigger = find.byType(SeedInputButton);
    expect(tester.widget<SeedInputButton>(trigger).value, 'Item 800: 501');
    expect(find.text('Resolved: 500'), findsOneWidget);

    _CountedValue.reset();
    await tester.tap(find.byType(SeedInputButton));
    await tester.pumpAndSettle();
    final openHashes = _CountedValue.hashes;
    expect(openHashes, lessThan(20 * _optionCount));
    expect(_option('Item 500').hitTestable(), findsOneWidget);
    // Counts include the normal trigger and overlay lifecycle.
    debugPrint(
      'Option lookup closedEqualities=$closedEqualities openHashes=$openHashes',
    );
  });

  testWidgets('closed allocation and bounded variable-height navigation', (
    tester,
  ) async {
    const lastLabel = 'Last custom row';
    final changes = <List<int>>[];
    final allocations = <FocusNode>[];
    void observe(ObjectEvent event) {
      if (event is ObjectCreated && event.object is FocusNode) {
        allocations.add(event.object as FocusNode);
      }
    }

    FlutterMemoryAllocations.instance.addListener(observe);
    try {
      await tester.pumpWidget(
        seedAppSized(
          SeedSelect<int>(
            maxMenuHeight: 230,
            groups: [
              SeedSelectGroup(
                label: 'Earlier choices',
                items: [
                  for (var i = 0; i < 500; i++)
                    SeedSelectItem(value: i, label: 'Option $i'),
                ],
              ),
              SeedSelectGroup(
                label: 'Later choices',
                items: [
                  for (var i = 500; i < _optionCount - 1; i++)
                    SeedSelectItem(
                      value: i,
                      label: 'Option $i',
                      typeaheadLabel: i == 800 ? 'Zebra' : null,
                      enabled: i != 801,
                      description: i.isEven ? 'Other details' : null,
                    ),
                  const SeedSelectItem(
                    value: _optionCount - 1,
                    label: 'Last fallback',
                    labelWidget: SizedBox(
                      height: 95,
                      child: Center(child: Text(lastLabel)),
                    ),
                  ),
                ],
              ),
            ],
            onValueChange: changes.add,
          ),
        ),
      );
      expect(find.byType(MenuItemButton), findsNothing);
      final closedFocusNodes = allocations.length;
      expect(closedFocusNodes, lessThan(30));
      allocations.clear();

      tester
          .widget<SeedInputButton>(find.byType(SeedInputButton))
          .focusNode!
          .requestFocus();
      await tester.pump();
      await _press(tester, LogicalKeyboardKey.arrowDown);
      _expectFocused(tester, 'Option 0');
      final mounted = find
          .byType(MenuItemButton, skipOffstage: false)
          .evaluate()
          .length;
      final viewport = tester
          .getSize(find.bySubtype<CustomScrollView>())
          .height;
      expect(viewport, 230);
      expect(mounted, lessThan(35));
      expect(allocations.length, lessThan(60));
      expect(_option('Option 800'), findsNothing);
      debugPrint(
        'Option navigation closedFocusNodes=$closedFocusNodes openRows=$mounted '
        'openFocusNodes=${allocations.length} viewport=$viewport',
      );

      await _press(tester, LogicalKeyboardKey.keyZ);
      _expectFocused(tester, 'Option 800');
      await _press(tester, LogicalKeyboardKey.arrowDown);
      _expectFocused(tester, 'Option 802');
      await _press(tester, LogicalKeyboardKey.end);
      _expectFocused(tester, lastLabel);
      await _press(tester, LogicalKeyboardKey.arrowDown);
      _expectFocused(tester, 'Option 0');
      await _press(tester, LogicalKeyboardKey.arrowUp);
      _expectFocused(tester, lastLabel);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await _press(tester, LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      final trigger = tester.widget<SeedInputButton>(
        find.byType(SeedInputButton),
      );
      expect(trigger.focusNode!.hasPrimaryFocus, isTrue);
      await _press(tester, LogicalKeyboardKey.home);
      expect(_option('Option 0').hitTestable(), findsOneWidget);
      expect(trigger.focusNode!.hasPrimaryFocus, isTrue);
      await _press(tester, LogicalKeyboardKey.tab);
      _expectFocused(tester, 'Option 0');
      await _press(tester, LogicalKeyboardKey.end);
      await _press(tester, LogicalKeyboardKey.enter);
      expect(changes, [
        [999],
      ]);
      expect(find.byType(MenuItemButton), findsNothing);
    } finally {
      FlutterMemoryAllocations.instance.removeListener(observe);
    }
  });

  testWidgets('accessibility scroll reaches unmounted grouped options', (
    tester,
  ) async {
    final changes = <List<int>>[];
    await tester.pumpWidget(
      seedAppSized(
        SeedSelect<int>(
          maxMenuHeight: 120,
          multiple: true,
          value: const [67],
          formatValue: (_) => 'One selected',
          groups: [
            for (var group = 0; group < 10; group++)
              SeedSelectGroup(
                label: 'Group $group',
                items: [
                  for (var i = group * 10; i < (group + 1) * 10; i++)
                    SeedSelectItem(
                      value: i,
                      label: 'Choice $i',
                      enabled: i != 71,
                    ),
                ],
              ),
          ],
          onValueChange: changes.add,
        ),
      ),
    );
    await tester.tap(find.byType(SeedInputButton));
    await tester.pumpAndSettle();
    expect(find.text('Choice 75', skipOffstage: false), findsNothing);

    final selected = tester.getSemantics(_option('Choice 67'));
    expect(selected.flagsCollection.isSelected, Tristate.isTrue);
    // The selection opened near the bottom of the viewport. Reveal the first
    // cached row below it, then page down through semantics into the next group.
    expect(_option('Choice 68').hitTestable(), findsNothing);
    final cached = tester.getSemantics(
      find.bySemanticsLabel('Choice 68', skipOffstage: false),
    );
    cached.owner!.performAction(cached.id, SemanticsAction.showOnScreen);
    await tester.pumpAndSettle();
    expect(_option('Choice 68').hitTestable(), findsOneWidget);
    final scrollable = find.semantics.scrollable();
    expect(scrollable.evaluate().single.scrollChildCount, 100);
    for (
      var attempt = 0;
      attempt < 6 && _option('Choice 71').hitTestable().evaluate().isEmpty;
      attempt++
    ) {
      tester.semantics.scrollUp(scrollable: scrollable);
      await tester.pumpAndSettle();
    }
    final heading = tester.getSemantics(find.bySemanticsLabel('Group 7'));
    expect(heading.flagsCollection.isHeader, isTrue);
    final disabled = tester.getSemantics(_option('Choice 71'));
    expect(disabled.flagsCollection.isEnabled, Tristate.isFalse);
    expect(disabled.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    for (
      var attempt = 0;
      attempt < 6 && _option('Choice 75').hitTestable().evaluate().isEmpty;
      attempt++
    ) {
      tester.semantics.scrollUp(scrollable: scrollable);
      await tester.pumpAndSettle();
    }
    expect(_option('Choice 75').hitTestable(), findsOneWidget);
    final unselected = tester.getSemantics(_option('Choice 75'));
    unselected.owner!.performAction(unselected.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(changes, [
      [67, 75],
    ]);
    expect(find.bySubtype<CustomScrollView>(), findsOneWidget);
  });

  testWidgets('legacy alignment defers rows and preserves intrinsic width', (
    tester,
  ) async {
    const legacyAlignment = Alignment.bottomLeft;
    final changes = <int>[];
    final options = [
      for (var i = 0; i < 80; i++)
        SeedSelectItem(value: i, label: 'Legacy option $i'),
      const SeedSelectItem(
        value: 80,
        label: 'Far label',
        labelWidget: SizedBox(width: 260, child: Text('Far label')),
      ),
    ];
    var closedFocusNodes = 0;
    void observe(ObjectEvent event) {
      if (event is ObjectCreated && event.object is FocusNode) {
        closedFocusNodes++;
      }
    }

    FlutterMemoryAllocations.instance.addListener(observe);
    try {
      await tester.pumpWidget(
        seedAppSized(
          SeedSelect<int>(
            menuAlignment: legacyAlignment,
            matchWidth: false,
            maxMenuHeight: 240,
            initialValues: const {80},
            onChanged: changes.add,
            groups: [SeedSelectGroup(items: options)],
          ),
          width: 140,
        ),
      );
    } finally {
      FlutterMemoryAllocations.instance.removeListener(observe);
    }
    expect(closedFocusNodes, lessThan(30));
    expect(find.byType(MenuItemButton), findsNothing);

    await tester.tap(find.byType(SeedInputButton));
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNWidgets(options.length));
    final last = _option('Far label');
    expect(tester.getSize(last).width, greaterThan(260));
    expect(
      tester.widget<MenuItemButton>(last).focusNode!.hasPrimaryFocus,
      isTrue,
    );
    await _press(tester, LogicalKeyboardKey.keyL);
    _expectFocused(tester, 'Legacy option 0');
    await _press(tester, LogicalKeyboardKey.enter);
    expect(changes, [0]);
  });
}
