import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

Finder _wheel([int column = 0]) => find.byType(ListWheelScrollView).at(column);

FixedExtentScrollController _controller(
  WidgetTester tester, [
  int column = 0,
]) =>
    tester.widget<ListWheelScrollView>(_wheel(column)).controller!
        as FixedExtentScrollController;

SemanticsNode _column(WidgetTester tester, [String label = 'Choice']) =>
    tester.getSemantics(find.bySemanticsLabel(label));

void _adjust(WidgetTester tester, SemanticsAction action) {
  final owner = tester.binding.renderViews.single.owner!.semanticsOwner!;
  owner.performAction(_column(tester).id, action);
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

abstract class _CustomColumn extends SeedWheelColumn {
  _CustomColumn(this.onChanged, {super.id});

  @override
  final ValueChanged<int> onChanged;
  @override
  int get itemCount => 3;
  @override
  int get initialIndex => 2;
  @override
  double get itemExtent => 44;
  @override
  int get flex => 1;
  @override
  String get semanticsLabel => 'Choice';

  @override
  Widget buildItem(BuildContext context, int index, bool isSelected) =>
      Text('Item ${index + 1}');
}

class _ProductColumn extends _CustomColumn {
  _ProductColumn(this.id, super.onChanged, {required String pickerId})
    : super(id: pickerId);

  final int id;
}

class _CanonicalLoopColumn extends _CustomColumn {
  _CanonicalLoopColumn(super.onChanged);

  @override
  bool get loop => true;
}

class _LegacyLoopColumn extends _CustomColumn {
  _LegacyLoopColumn(super.onChanged);

  @override
  bool get looping => true;
}

abstract class _AppColumnBase implements SeedWheelColumn {
  _AppColumnBase(this.onChanged, {this.index});

  @override
  final ValueChanged<int> onChanged;
  @override
  final int itemCount = 3, initialIndex = 2, flex = 1;
  @override
  final int? index;
  @override
  final bool enabled = true, readOnly = false, loop = false, looping = false;
  @override
  final String semanticsLabel = 'Choice';
  @override
  final double itemExtent = 44;
  @override
  final double? width = null;
  @override
  final AlignmentGeometry alignment = Alignment.center;
  @override
  final ValueChanged<int>? onIndexChanged = null;
  @override
  final void Function(int, int)? onStepChanged = null;
  @override
  double effectiveItemExtent(SeedWheelPickerSize size) => itemExtent;
  @override
  String semanticValue(int index) => '$index';
  @override
  Widget buildItem(BuildContext context, int index, bool isSelected) =>
      Text('Item ${index + 1}');
  @override
  Widget buildItemForSize(
    BuildContext context,
    int index,
    bool isSelected,
    SeedWheelPickerSize size,
  ) => buildItem(context, index, isSelected);
}

class _LegacyAppColumn extends _AppColumnBase {
  _LegacyAppColumn(super.onChanged, {required super.index});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AppColumn extends _AppColumnBase {
  _AppColumn(super.onChanged);

  @override
  final valueChangeBehavior = SeedWheelPickerValueChangeBehavior.auto;
}

void main() {
  testWidgets('one option never repeats or offers adjustments', (tester) async {
    final changes = <int>[];
    await tester.pumpWidget(
      seedAppSized(
        SeedWheelPicker(
          columns: [
            SeedWheelColumn.value(
              items: const ['Only'],
              loop: true,
              semanticsLabel: 'Choice',
              onIndexChange: (index, _) => changes.add(index),
            ),
          ],
        ),
      ),
    );
    expect(find.text('Only'), findsOneWidget);
    final data = _column(tester).getSemanticsData();
    expect(data.value, 'Only');
    expect(data.hasAction(SemanticsAction.increase), isFalse);
    expect(data.hasAction(SemanticsAction.decrease), isFalse);
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(changes, isEmpty);
    expect(_controller(tester).selectedItem, 0);
  });

  testWidgets('Home and End cross adjacent loop boundaries in one step', (
    tester,
  ) async {
    final changes = <(String, int)>[];
    await tester.pumpWidget(
      seedAppSized(
        SeedWheelPicker(
          columns: [
            SeedWheelColumn.value(
              items: const ['A', 'B', 'C', 'D', 'E'],
              loop: true,
              onValueChange: (value, details) =>
                  changes.add((value, details.stepDelta)),
            ),
          ],
        ),
      ),
    );
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.end);
    expect(_controller(tester).selectedItem, -1);
    await _press(tester, LogicalKeyboardKey.home);
    expect(changes, [('E', -1), ('A', 1)]);
    _controller(tester).jumpToItem(12);
    await tester.pumpAndSettle();
    await _press(tester, LogicalKeyboardKey.home);
    expect(changes.last, ('A', -2));
  });

  testWidgets('releasing control restores the local value across reordering', (
    tester,
  ) async {
    final changes = <String>[];
    Future<void> show(String? value, List<String> items) async {
      await tester.pumpWidget(
        seedAppSized(
          SeedWheelPicker(
            columns: [
              SeedWheelColumn.value(
                items: items,
                defaultValue: 'A',
                value: value,
                semanticsLabel: 'Choice',
                onValueChange: (v, _) => changes.add(v),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    const options = ['A', 'B', 'C'];
    await show(null, options);
    _controller(tester).jumpToItem(1);
    await tester.pumpAndSettle();
    await show('C', options);
    expect(_column(tester).value, 'C');
    _controller(tester).jumpToItem(0);
    await tester.pumpAndSettle();
    expect(_column(tester).value, 'C');
    await show(null, ['C', 'A', 'B']);
    expect(_column(tester).value, 'B');
    expect(changes, ['B', 'A']);
  });

  testWidgets('only the centered custom row inherits selected ink', (
    tester,
  ) async {
    Future<void> show(bool enabled) async {
      await tester.pumpWidget(
        seedAppSized(
          SeedWheelPicker(
            enabled: enabled,
            columns: [
              SeedWheelColumn.value(
                items: const ['A', 'B'],
                loop: true,
                itemBuilder: (_, item, selected) =>
                    Text(selected ? 'selected $item' : item),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Color? ink(Finder finder) =>
        DefaultTextStyle.of(tester.element(finder)).style.color;
    await show(true);
    final fg = tester.element(_wheel()).seedColor.fg;
    expect(find.text('selected A'), findsOneWidget);
    expect(ink(find.text('selected A')), fg.neutral);
    expect(ink(find.text('A').first), fg.disabled);
    _controller(tester).jumpToItem(-1);
    await tester.pumpAndSettle();
    expect(find.text('selected B'), findsOneWidget);
    expect(ink(find.text('selected B')), fg.neutral);
    await show(false);
    expect(find.textContaining('selected'), findsNothing);
    expect(ink(find.text('B').first), fg.disabled);
  });

  testWidgets('mouse drag transfers keyboard input to the dragged column', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppSized(
        SeedWheelPicker(
          columns: [
            for (final name in ['First', 'Second'])
              SeedWheelColumn.value(
                items: List.generate(20, (i) => i),
                semanticsLabel: name,
                loop: true,
              ),
          ],
        ),
      ),
    );
    await _press(tester, LogicalKeyboardKey.tab);
    final gesture = await tester.startGesture(
      tester.getCenter(_wheel(1)),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(0, -75));
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await tester.pumpAndSettle();
    final position = _controller(tester, 1).selectedItem;
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(_controller(tester).selectedItem, 0);
    expect(_controller(tester, 1).selectedItem, position + 1);
  });

  testWidgets(
    'controlled legacy columns synchronize without a transition getter',
    (tester) async {
      final changes = <int>[];
      Widget picker(int index) => seedAppSized(
        SeedWheelPicker(columns: [_LegacyAppColumn(changes.add, index: index)]),
      );
      await tester.pumpWidget(picker(1));
      expect(_controller(tester).selectedItem, 1);
      await tester.pumpWidget(picker(0));
      await tester.pumpAndSettle();
      expect(_controller(tester).selectedItem, 0);
      expect(changes, isEmpty);
      await _press(tester, LogicalKeyboardKey.tab);
      await _press(tester, LogicalKeyboardKey.arrowDown);
      expect(changes, [1]);
      expect(_controller(tester).selectedItem, 0);
    },
  );

  testWidgets('an implemented column keeps its selection on reorder', (
    tester,
  ) async {
    final changes = <int>[];
    final appColumn = _AppColumn(changes.add);
    final keyed = _ProductColumn(1, changes.add, pickerId: 'other');
    Widget picker(List<SeedWheelColumn> columns) =>
        seedAppSized(SeedWheelPicker(columns: columns));
    await tester.pumpWidget(picker([appColumn, keyed]));
    final selected = _controller(tester);
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.arrowUp);
    expect(changes, [1]);

    await tester.pumpWidget(picker([keyed, appColumn]));
    await tester.pumpAndSettle();
    expect(_controller(tester, 1), same(selected));
    expect(selected.selectedItem, 1);
    await _press(tester, LogicalKeyboardKey.arrowUp);
    expect(changes, [1, 0]);
  });

  testWidgets('custom numeric id coexists with picker reorder identity', (
    tester,
  ) async {
    final changes = <int>[];
    Widget picker(List<String> keys) => seedAppSized(
      SeedWheelPicker(
        columns: [
          for (final key in keys)
            _ProductColumn(42, changes.add, pickerId: key),
        ],
      ),
    );
    FixedExtentScrollController controllerAt(int index) =>
        tester
                .widget<ListWheelScrollView>(
                  find.byType(ListWheelScrollView).at(index),
                )
                .controller!
            as FixedExtentScrollController;

    await tester.pumpWidget(picker(['left', 'right']));
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.arrowUp);
    final selected = controllerAt(0);
    final other = controllerAt(1);

    await tester.pumpWidget(picker(['right', 'left']));
    await tester.pumpAndSettle();
    expect(controllerAt(0), same(other));
    expect(controllerAt(1), same(selected));
    expect(selected.selectedItem, 1);
    expect(changes, [1]);
    await _press(tester, LogicalKeyboardKey.arrowUp);
    expect(selected.selectedItem, 0);
    expect(other.selectedItem, 2);
  });

  for (final replaceSelection in [false, true]) {
    testWidgets('restores an absent value unless edited: $replaceSelection', (
      tester,
    ) async {
      final changes = <String>[];
      var options = const ['A', 'B', 'C'];
      late StateSetter update;
      await tester.pumpWidget(
        seedAppSized(
          StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return SeedWheelPicker(
                columns: [
                  SeedWheelColumn.value(
                    items: options,
                    onValueChange: (value, _) => changes.add(value),
                    semanticsLabel: 'Choice',
                  ),
                ],
              );
            },
          ),
        ),
      );
      await _press(tester, LogicalKeyboardKey.tab);
      await _press(tester, LogicalKeyboardKey.arrowDown);
      expect(_column(tester).value, 'B');
      update(() => options = const ['A', 'C']);
      await tester.pumpAndSettle();
      expect(_controller(tester).selectedItem, 0);
      expect(_column(tester).value, 'A');
      expect(changes, ['B']);

      if (replaceSelection) {
        await _press(tester, LogicalKeyboardKey.arrowDown);
        expect(_column(tester).value, 'C');
      }
      update(() => options = const ['A', 'B', 'C']);
      await tester.pumpAndSettle();
      expect(_controller(tester).selectedItem, replaceSelection ? 2 : 1);
      expect(_column(tester).value, replaceSelection ? 'C' : 'B');
      expect(changes, ['B', if (replaceSelection) 'C']);
    });
  }

  for (final increase in [true, false]) {
    testWidgets('accumulates three in-flight adjustments: $increase', (
      tester,
    ) async {
      final changes = <int>[], steps = <int>[];
      await tester.pumpWidget(
        seedAppSized(
          SeedWheelPicker(
            columns: [
              SeedWheelColumn.typed(
                items: const [0, 1, 2, 3, 4, 5],
                initialIndex: increase ? 0 : 5,
                semanticsLabel: 'Choice',
                onChanged: changes.add,
                onStepChanged: (index, delta) => steps.add(delta),
              ),
            ],
          ),
        ),
      );
      final action = increase
          ? SemanticsAction.increase
          : SemanticsAction.decrease;
      final initial = increase ? 0 : 5;
      for (var i = 0; i < 3; i++) {
        expect(_column(tester).value, '$initial');
        _adjust(tester, action);
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(changes, isEmpty);
      await tester.pumpAndSettle();
      expect(_controller(tester).selectedItem, increase ? 3 : 2);
      expect(_column(tester).value, increase ? '3' : '2');
      expect(changes, [increase ? 3 : 2]);
      expect(steps, [increase ? 3 : -3]);
    });
  }

  testWidgets('empty typed column is inert and Tab skips it', (tester) async {
    final before = FocusNode(), after = FocusNode();
    addTearDown(before.dispose);
    addTearDown(after.dispose);
    await tester.pumpWidget(
      seedAppSized(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              focusNode: before,
              onPressed: () {},
              child: const Text('Before'),
            ),
            SeedWheelPicker(
              columns: [
                SeedWheelColumn.typed<int>(
                  items: const [],
                  loop: true,
                  semanticsLabel: 'Choice',
                ),
              ],
            ),
            TextButton(
              focusNode: after,
              onPressed: () {},
              child: const Text('After'),
            ),
          ],
        ),
      ),
    );
    before.requestFocus();
    await tester.pump();
    await _press(tester, LogicalKeyboardKey.tab);
    final data = _column(tester).getSemanticsData();
    expect(after.hasPrimaryFocus, isTrue);
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    expect(data.flagsCollection.isFocused, Tristate.none);
    expect(data.flagsCollection.isSlider, isFalse);
    expect(data.hasAction(SemanticsAction.increase), isFalse);
    expect(data.hasAction(SemanticsAction.decrease), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('arrow follows a settled trackpad pan', (tester) async {
    final changes = <int>[];
    await tester.pumpWidget(
      seedAppSized(
        SeedWheelPicker(
          columns: [
            SeedWheelColumn.typed(
              items: List.generate(20, (index) => index),
              initialIndex: 2,
              onChanged: changes.add,
            ),
          ],
        ),
      ),
    );
    await _press(tester, LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 25));
    final trackpad = await tester.createGesture(
      kind: PointerDeviceKind.trackpad,
    );
    await trackpad.panZoomStart(tester.getCenter(_wheel()));
    await trackpad.panZoomUpdate(Offset.zero, pan: const Offset(0, -22));
    await tester.pump(const Duration(milliseconds: 100));
    await trackpad.panZoomUpdate(Offset.zero, pan: const Offset(0, -154));
    await tester.pump(const Duration(milliseconds: 100));
    await trackpad.panZoomEnd();
    await tester.pumpAndSettle();
    final settled = _controller(tester).selectedItem;
    expect(settled, inInclusiveRange(5, 18));
    expect(changes.last, settled);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(_controller(tester).selectedItem, settled + 1);
    expect(changes.last, settled + 1);
  });

  for (final legacy in [false, true]) {
    testWidgets('custom wraparound getter works: legacy=$legacy', (
      tester,
    ) async {
      final changes = <int>[];
      await tester.pumpWidget(
        seedAppSized(
          SeedWheelPicker(
            columns: [
              if (legacy)
                _LegacyLoopColumn(changes.add)
              else
                _CanonicalLoopColumn(changes.add),
            ],
          ),
        ),
      );
      await _press(tester, LogicalKeyboardKey.tab);
      await _press(tester, LogicalKeyboardKey.arrowDown);
      expect(_controller(tester).selectedItem, 3);
      expect(_column(tester).value, '0');
      _adjust(tester, SemanticsAction.decrease);
      await tester.pumpAndSettle();
      expect(_controller(tester).selectedItem, 2);
      expect(changes, [0, 2]);
    });
  }

  for (final useFormatter in [false, true]) {
    testWidgets('blank spoken values remain adjustable: $useFormatter', (
      tester,
    ) async {
      final changes = <int>[];
      await tester.pumpWidget(
        seedAppSized(
          SeedWheelPicker(
            columns: [
              SeedWheelColumn.typed<String>(
                items: useFormatter ? const ['Blank', 'A'] : const ['', 'A'],
                semanticsLabel: 'Choice',
                semanticsValueFormatter: useFormatter
                    ? (value) => value == 'Blank' ? '' : value
                    : null,
                onChanged: changes.add,
              ),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(_column(tester).value, 'Option 1');
      expect(_column(tester).getSemanticsData().increasedValue, 'A');
      _adjust(tester, SemanticsAction.increase);
      await tester.pumpAndSettle();
      expect(_column(tester).value, 'A');
      expect(_column(tester).getSemanticsData().decreasedValue, 'Option 1');
      _adjust(tester, SemanticsAction.decrease);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(changes, [1, 0]);
    });
  }

  for (final readOnly in [false, true]) {
    testWidgets('Alt arrows reach ancestor shortcuts: $readOnly', (
      tester,
    ) async {
      final shortcuts = <LogicalKeyboardKey>[], changes = <int>[];
      const left = LogicalKeyboardKey.arrowLeft;
      const right = LogicalKeyboardKey.arrowRight;
      await tester.pumpWidget(
        seedAppSized(
          CallbackShortcuts(
            bindings: {
              const SingleActivator(left, alt: true): () => shortcuts.add(left),
              const SingleActivator(right, alt: true): () =>
                  shortcuts.add(right),
            },
            child: SeedWheelPicker(
              readOnly: readOnly,
              columns: [
                SeedWheelColumn.typed(
                  items: const ['A', 'B', 'C'],
                  initialIndex: 1,
                  onChanged: changes.add,
                ),
              ],
            ),
          ),
        ),
      );
      await _press(tester, LogicalKeyboardKey.tab);
      final wheelFocus = FocusManager.instance.primaryFocus;
      await _press(tester, left);
      await _press(tester, right);
      expect(FocusManager.instance.primaryFocus, same(wheelFocus));
      expect(shortcuts, isEmpty);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await _press(tester, left);
      await _press(tester, right);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      expect(shortcuts, [left, right]);
      expect(changes, isEmpty);
      expect(FocusManager.instance.primaryFocus, same(wheelFocus));
      await _press(tester, LogicalKeyboardKey.arrowDown);
      expect(changes, readOnly ? isEmpty : [2]);
    });
  }

  testWidgets('both fog changes preserve the visible settled row', (
    tester,
  ) async {
    final changes = <String>[];
    final column = SeedWheelColumn.value(
      items: const ['A', 'B', 'C', 'D', 'E'],
      defaultValue: 'B',
      semanticsLabel: 'Choice',
      onValueChange: (value, _) => changes.add(value),
    );
    var showFog = true;
    late StateSetter update;
    await tester.pumpWidget(
      seedAppSized(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SeedWheelPicker(
              columns: [column],
              showFog: showFog,
              scrollFogSize: 24,
            );
          },
        ),
      ),
    );
    _controller(tester).jumpToItem(3);
    await tester.pumpAndSettle();
    final controller = _controller(tester);
    final offset = controller.offset;
    final scrollable = find.descendant(
      of: _wheel(),
      matching: find.bySubtype<Scrollable>(),
    );
    final scrollState = tester.state<ScrollableState>(scrollable);
    for (final fog in [false, true]) {
      update(() => showFog = fog);
      await tester.pumpAndSettle();
      expect(
        tester.widget<SeedScrollFogMask>(find.byType(SeedScrollFogMask)).size,
        fog ? 24 : 0,
      );
      expect(_controller(tester), same(controller));
      expect(controller.selectedItem, 3);
      expect(controller.offset, offset);
      expect(tester.state<ScrollableState>(scrollable), same(scrollState));
      expect(
        tester.getCenter(find.text('D')).dy,
        closeTo(tester.getCenter(_wheel()).dy, 0.1),
      );
      expect(_column(tester).value, 'D');
      expect(changes, ['D']);
    }

    _adjust(tester, SemanticsAction.increase);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(controller.position.isScrollingNotifier.value, isTrue);
    update(() => showFog = false);
    await tester.pumpAndSettle();
    expect(tester.state<ScrollableState>(scrollable), same(scrollState));
    expect(controller.selectedItem, 4);
    expect(_column(tester).value, 'E');
    expect(changes, ['D', 'E']);
  });

  testWidgets('a long default label has one ellipsized line', (tester) async {
    await tester.runAsync(loadSeedTestFonts);
    const label = '두 번째 아주 긴 휠 선택지입니다';
    await tester.pumpWidget(
      fontApp(
        SizedBox(
          width: 148,
          child: SeedWheelPicker(
            showFog: false,
            columns: [
              SeedWheelColumn.value(
                items: const ['첫 번째', label, '세 번째'],
                defaultValue: label,
              ),
            ],
          ),
        ),
      ),
    );
    final paragraph = tester.renderObject<RenderParagraph>(find.text(label));
    expect(
      paragraph
          .getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: label.length),
          )
          .map((box) => box.top)
          .toSet(),
      hasLength(1),
    );
    expect(paragraph.maxLines, 1);
    expect(paragraph.softWrap, isFalse);
    expect(paragraph.overflow, TextOverflow.ellipsis);

    await tester.pumpWidget(
      fontApp(
        const SeedTimePicker(
          locale: Locale('en'),
          defaultValue: TimeOfDay(hour: 8, minute: 0),
        ),
      ),
    );
    final timeLabels = tester.widgetList<Text>(
      find.descendant(
        of: find.byType(ListWheelScrollView),
        matching: find.byType(Text),
      ),
    );
    expect(timeLabels, isNotEmpty);
    for (final label in timeLabels) {
      expect(label.maxLines, 1);
      expect(label.softWrap, isFalse);
    }
  });

  testWidgets('reorders reused unkeyed columns with disjoint options', (
    tester,
  ) async {
    final changes = <String>[];
    final letters = SeedWheelColumn.value(
      items: const ['A', 'B', 'C'],
      semanticsLabel: 'Letters',
      onValueChange: (value, _) => changes.add(value),
    );
    final digits = SeedWheelColumn.value(
      items: const [1, 2, 3],
      defaultValue: 2,
      semanticsLabel: 'Digits',
    );
    final columns = [letters, digits];
    Widget build() => seedAppSized(SeedWheelPicker(columns: columns));
    await tester.pumpWidget(build());
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.end);
    expect(_column(tester, 'Letters').value, 'C');
    final letterController = _controller(tester);
    final digitController = _controller(tester, 1);
    final letterFocus = FocusManager.instance.primaryFocus;

    columns.setAll(0, [digits, letters]);
    await tester.pumpWidget(build());
    await tester.pumpAndSettle();
    expect(_controller(tester, 1).selectedItem, 2);
    expect(_controller(tester, 1), same(letterController));
    expect(_controller(tester), same(digitController));
    expect(_column(tester, 'Letters').value, 'C');
    expect(_column(tester, 'Digits').value, '2');
    expect(FocusManager.instance.primaryFocus, same(letterFocus));
    expect(changes, ['C']);
    await _press(tester, LogicalKeyboardKey.arrowUp);
    expect(changes, ['C', 'B']);
  });
}
