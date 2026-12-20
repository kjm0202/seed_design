import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

const _fruit = [
  SeedSelectGroup(
    items: [
      SeedSelectItem(value: 'a', label: 'Alpha'),
      SeedSelectItem(value: 'b', label: 'Apple'),
      SeedSelectItem(value: 'c', label: 'Banana'),
    ],
  ),
];

FocusNode _optionFocus(WidgetTester tester, String label) => tester
    .widget<MenuItemButton>(find.widgetWithText(MenuItemButton, label))
    .focusNode!;

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

Future<void> _shiftTab(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await _press(tester, LogicalKeyboardKey.tab);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
}

void main() {
  testWidgets('controlled keyboard open focuses the selection on first show', (
    tester,
  ) async {
    final open = ValueNotifier(false);
    addTearDown(open.dispose);
    await tester.pumpWidget(
      seedAppSized(
        ValueListenableBuilder(
          valueListenable: open,
          builder: (_, value, _) => SeedSelect(
            groups: _fruit,
            value: const ['b'],
            open: value,
            onOpenChange: (next, _) => open.value = next,
          ),
        ),
      ),
    );
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(_optionFocus(tester, 'Apple').hasPrimaryFocus, isTrue);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(_optionFocus(tester, 'Banana').hasPrimaryFocus, isTrue);
  });

  testWidgets(
    'controlled Select proposes a single close on direct focus loss',
    (tester) async {
      final outside = FocusNode();
      addTearDown(outside.dispose);
      final requests = <(bool, SeedOverlayDismissReason)>[];
      await tester.pumpWidget(
        seedAppCentered(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 240,
                child: SeedSelect(
                  groups: _fruit,
                  open: true,
                  onOpenChange: (open, reason) => requests.add((open, reason)),
                ),
              ),
              TextButton(
                focusNode: outside,
                onPressed: () {},
                child: const Text('Outside'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final option = _optionFocus(tester, 'Alpha');
      expect(option.hasPrimaryFocus, isTrue);
      outside.requestFocus();
      await tester.pumpAndSettle();
      expect(requests, [(false, SeedOverlayDismissReason.focusOut)]);
      expect(outside.hasPrimaryFocus, isTrue);
      expect(find.byType(MenuItemButton), findsNWidgets(3));
      option.requestFocus();
      await tester.pumpAndSettle();
      await _press(tester, LogicalKeyboardKey.tab);
      expect(
        requests,
        List.filled(2, (false, SeedOverlayDismissReason.focusOut)),
      );
    },
  );

  testWidgets(
    'rejected keyboard closes leave the controlled list unhighlighted',
    (tester) async {
      final changes = <List<String>>[];
      final requests = <SeedOverlayDismissReason>[];
      await tester.pumpWidget(
        seedAppSized(
          SeedSelect(
            groups: _fruit,
            open: true,
            onValueChange: changes.add,
            onOpenChange: (_, reason) => requests.add(reason),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _press(tester, LogicalKeyboardKey.enter);
      await _press(tester, LogicalKeyboardKey.space);
      expect(changes, isEmpty);
      expect(requests, [
        SeedOverlayDismissReason.keyboardClose,
        SeedOverlayDismissReason.keyboardClose,
      ]);
      expect(find.byType(MenuItemButton), findsNWidgets(3));
    },
  );

  testWidgets('a rejected close keeps the disabled keyboard origin', (
    tester,
  ) async {
    final changes = <List<String>>[];
    final requests = <SeedOverlayDismissReason>[];
    await tester.pumpWidget(
      seedAppSized(
        SeedSelect(
          groups: const [
            SeedSelectGroup(
              items: [
                SeedSelectItem(value: 'a', label: 'Alpha'),
                SeedSelectItem(value: 'b', label: 'Apple', enabled: false),
                SeedSelectItem(value: 'c', label: 'Banana'),
              ],
            ),
          ],
          open: true,
          value: const ['b'],
          onValueChange: changes.add,
          onOpenChange: (_, reason) => requests.add(reason),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _press(tester, LogicalKeyboardKey.enter);
    expect(requests, [SeedOverlayDismissReason.keyboardClose]);
    expect(changes, isEmpty);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    await _press(tester, LogicalKeyboardKey.enter);
    expect(changes.single, ['c']);
  });

  testWidgets('a hidden error preserves open option focus and field scope', (
    tester,
  ) async {
    Future<void> mount(String? message) async {
      await tester.pumpWidget(
        seedAppSized(
          SeedField(
            invalid: true,
            child: SeedSelect(
              groups: _fruit,
              defaultOpen: true,
              errorMessage: message,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await mount(null);
    final option = _optionFocus(tester, 'Alpha');
    expect(option.hasPrimaryFocus, isTrue);
    await mount('Required');
    expect(find.text('Required'), findsNothing);
    expect(find.byType(SeedField), findsOneWidget);
    expect(option.hasPrimaryFocus, isTrue);
    await mount('');
    expect(option.hasPrimaryFocus, isTrue);
  });

  testWidgets('defaultOpen has no keyboard selection until navigation', (
    tester,
  ) async {
    final changes = <List<String>>[];
    final requests = <(bool, SeedOverlayDismissReason)>[];
    await tester.pumpWidget(
      seedAppSized(
        SeedSelect(
          groups: _fruit,
          defaultOpen: true,
          onOpenChange: (open, reason) => requests.add((open, reason)),
          onValueChange: changes.add,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _press(tester, LogicalKeyboardKey.enter);
    expect(changes, isEmpty);
    expect(requests, [(false, SeedOverlayDismissReason.keyboardClose)]);
    expect(find.byType(MenuItemButton), findsNothing);
  });

  for (final key in [
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
  ]) {
    testWidgets('disabled selection ignores Enter and anchors $key', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        seedAppSized(
          SeedSelect(
            groups: const [
              SeedSelectGroup(
                items: [
                  SeedSelectItem(value: 'a', label: 'Alpha'),
                  SeedSelectItem(value: 'b', label: 'Apple', enabled: false),
                  SeedSelectItem(value: 'c', label: 'Banana'),
                ],
              ),
            ],
            defaultValue: const ['b'],
            onValueChange: changes.add,
          ),
        ),
      );
      await _press(tester, LogicalKeyboardKey.tab);
      await _press(tester, LogicalKeyboardKey.arrowDown);
      await _press(tester, LogicalKeyboardKey.enter);
      expect(changes, isEmpty);
      expect(find.byType(MenuItemButton), findsNWidgets(3));
      await _press(tester, key);
      await _press(tester, LogicalKeyboardKey.enter);
      expect(changes, [
        [key == LogicalKeyboardKey.arrowUp ? 'a' : 'c'],
      ]);
    });
  }

  for (final alignment in [
    AlignmentDirectional.bottomStart,
    Alignment.bottomLeft,
  ]) {
    testWidgets('Fieldset lock suppresses defaultOpen with $alignment', (
      tester,
    ) async {
      final locked = ValueNotifier(true);
      addTearDown(locked.dispose);
      final changes = <List<String>>[];
      await tester.pumpWidget(
        seedAppSized(
          ValueListenableBuilder(
            valueListenable: locked,
            builder: (_, disabled, child) =>
                SeedFieldset(enabled: !disabled, child: child!),
            child: SeedSelect(
              groups: _fruit,
              placeholder: 'Choose',
              defaultOpen: true,
              menuAlignment: alignment,
              onValueChange: changes.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNothing);

      locked.value = false;
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNothing);
      await tester.tap(find.text('Choose'));
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNWidgets(3));

      locked.value = true;
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNothing);
      expect(changes, isEmpty);
    });

    for (final controlled in [false, true]) {
      testWidgets(
        'Field readOnly locks a Select with $alignment and controlled=$controlled',
        (tester) async {
          final locked = ValueNotifier(false);
          final trigger = FocusNode();
          final changes = <List<String>>[];
          addTearDown(locked.dispose);
          addTearDown(trigger.dispose);
          await tester.pumpWidget(
            seedAppSized(
              ValueListenableBuilder(
                valueListenable: locked,
                builder: (_, readOnly, child) => SeedField(
                  focusNode: trigger,
                  readOnly: readOnly,
                  child: child!,
                ),
                child: SeedSelect(
                  groups: _fruit,
                  placeholder: 'Choose',
                  semanticsLabel: 'Fruit',
                  defaultOpen: true,
                  open: controlled ? true : null,
                  menuAlignment: alignment,
                  onValueChange: changes.add,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(_optionFocus(tester, 'Alpha').hasPrimaryFocus, isTrue);

          locked.value = true;
          await tester.pumpAndSettle();
          expect(
            find.byType(MenuItemButton),
            controlled ? findsNWidgets(3) : findsNothing,
          );
          final semantics = tester
              .getSemantics(find.bySemanticsLabel('Fruit'))
              .getSemanticsData();
          expect(semantics.flagsCollection.isEnabled, Tristate.isTrue);
          expect(semantics.flagsCollection.isFocused, isNot(Tristate.none));
          expect(semantics.flagsCollection.isReadOnly, isTrue);
          expect(semantics.hasAction(SemanticsAction.tap), isFalse);
          if (controlled) {
            expect(_optionFocus(tester, 'Alpha').canRequestFocus, isFalse);
            await tester.tap(find.text('Apple'));
          }
          trigger.requestFocus();
          await tester.pump();
          expect(trigger.hasPrimaryFocus, isTrue);
          await _press(tester, LogicalKeyboardKey.enter);
          expect(changes, isEmpty);
        },
      );
    }

    for (final (empty, controlled) in [
      (true, false),
      (false, false),
      (true, true),
      (false, true),
    ]) {
      testWidgets(
        'Tab leaves Select with $alignment, empty=$empty, controlled=$controlled',
        (tester) async {
          final next = FocusNode();
          final requests = <(bool, SeedOverlayDismissReason)>[];
          addTearDown(next.dispose);
          await tester.pumpWidget(
            seedAppSized(
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SeedSelect(
                    groups: empty
                        ? const <SeedSelectGroup<int>>[]
                        : const [
                            SeedSelectGroup(
                              items: [
                                SeedSelectItem(
                                  value: 1,
                                  label: 'Unavailable',
                                  enabled: false,
                                ),
                              ],
                            ),
                          ],
                    menuAlignment: alignment,
                    open: controlled ? true : null,
                    onOpenChange: (open, reason) =>
                        requests.add((open, reason)),
                    semanticsLabel: 'Options',
                  ),
                  TextButton(
                    focusNode: next,
                    onPressed: () {},
                    child: const Text('Next'),
                  ),
                ],
              ),
            ),
          );
          await _press(tester, LogicalKeyboardKey.tab);
          if (!controlled) await _press(tester, LogicalKeyboardKey.enter);
          SemanticsNode trigger() =>
              tester.getSemantics(find.bySemanticsLabel('Options'));
          expect(trigger().flagsCollection.isExpanded, Tristate.isTrue);
          await _press(tester, LogicalKeyboardKey.tab);
          expect(next.hasPrimaryFocus, isTrue);
          expect(requests.last, (false, SeedOverlayDismissReason.focusOut));
          expect(
            trigger().flagsCollection.isExpanded,
            controlled ? Tristate.isTrue : Tristate.isFalse,
          );
        },
      );
    }
  }

  testWidgets('held trigger handles repeated arrows without moving focus', (
    tester,
  ) async {
    final trigger = FocusNode();
    final changes = <List<String>>[];
    addTearDown(trigger.dispose);
    await tester.pumpWidget(
      seedAppSized(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SeedField(
              focusNode: trigger,
              child: SeedSelect(groups: _fruit, onValueChange: changes.add),
            ),
            TextButton(
              onPressed: () => fail('Focus escaped'),
              child: const Text('Next'),
            ),
          ],
        ),
      ),
    );
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.enter);
    await _shiftTab(tester);
    expect(trigger.hasPrimaryFocus, isTrue);
    const arrow = LogicalKeyboardKey.arrowDown;
    await tester.sendKeyDownEvent(arrow);
    await tester.sendKeyRepeatEvent(arrow);
    await tester.sendKeyUpEvent(arrow);
    await tester.pumpAndSettle();
    expect(trigger.hasPrimaryFocus, isTrue);
    await _press(tester, LogicalKeyboardKey.enter);
    expect(changes, [
      ['c'],
    ]);
  });

  for (final start in ['closed', 'option', 'held trigger']) {
    testWidgets('multi-word typeahead consumes Space from $start', (
      tester,
    ) async {
      final selection = <List<int>>[];
      final opens = <bool>[];
      await tester.pumpWidget(
        seedAppSized(
          SeedSelect(
            placeholder: 'Choose',
            groups: const [
              SeedSelectGroup(
                items: [
                  SeedSelectItem(value: 1, label: 'New Orleans'),
                  SeedSelectItem(value: 2, label: 'New York'),
                  SeedSelectItem(value: 3, label: 'Newark'),
                ],
              ),
            ],
            onValueChange: selection.add,
            onOpenChange: (open, _) => opens.add(open),
          ),
        ),
      );
      final open = start != 'closed';
      await _press(tester, LogicalKeyboardKey.tab);
      if (open) await _press(tester, LogicalKeyboardKey.enter);
      for (final key in [
        LogicalKeyboardKey.keyN,
        LogicalKeyboardKey.keyE,
        LogicalKeyboardKey.keyW,
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pump();
      }
      if (start == 'held trigger') await _shiftTab(tester);
      final beforeSpace = List.of(selection);
      await _press(tester, LogicalKeyboardKey.space);
      expect(selection, beforeSpace);
      expect(opens, open ? [true] : isEmpty);
      await _press(tester, LogicalKeyboardKey.keyO);
      if (open) {
        expect(_optionFocus(tester, 'New Orleans').hasPrimaryFocus, isTrue);
        await _press(tester, LogicalKeyboardKey.enter);
      }
      expect(selection.last, [1]);
      expect(opens, open ? [true, false] : isEmpty);
    });
  }

  for (final open in [false, true]) {
    testWidgets('repeated character cycles Select matches with open=$open', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        seedAppSized(SeedSelect(groups: _fruit, onValueChange: changes.add)),
      );
      await _press(tester, LogicalKeyboardKey.tab);
      if (open) await _press(tester, LogicalKeyboardKey.enter);
      const key = LogicalKeyboardKey.keyA;
      await tester.sendKeyDownEvent(key, character: 'a');
      await tester.pump();
      if (open) expect(_optionFocus(tester, 'Apple').hasPrimaryFocus, isTrue);
      await tester.sendKeyRepeatEvent(key, character: 'a');
      await tester.sendKeyUpEvent(key);
      await tester.pump();
      if (open) {
        expect(_optionFocus(tester, 'Alpha').hasPrimaryFocus, isTrue);
        await _press(tester, LogicalKeyboardKey.enter);
      }
      expect(
        changes,
        open
            ? [
                ['a'],
              ]
            : [
                ['a'],
                ['b'],
              ],
      );
    });
  }

  testWidgets('an unlabeled Select keeps option focus as form errors change', (
    tester,
  ) async {
    final changes = <List<String>>[];
    await tester.pumpWidget(
      seedAppSized(
        Form(
          child: SeedSelectFormField(
            groups: _fruit,
            multiple: true,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (value) =>
                (value?.length ?? 0) < 2 ? 'Choose two values' : null,
            onValueChange: changes.add,
          ),
        ),
      ),
    );
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    final alpha = _optionFocus(tester, 'Alpha');
    await _press(tester, LogicalKeyboardKey.enter);
    expect(find.text('Choose two values'), findsOneWidget);
    expect(alpha.hasPrimaryFocus, isTrue);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    final apple = _optionFocus(tester, 'Apple');
    await _press(tester, LogicalKeyboardKey.enter);
    expect(find.text('Choose two values'), findsNothing);
    expect(apple.hasPrimaryFocus, isTrue);
    expect(changes, [
      ['a'],
      ['a', 'b'],
    ]);
  });

  for (final size in [SeedInputButtonSize.medium, SeedInputButtonSize.large]) {
    testWidgets('custom option labels inherit $size and state colors', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppSized(
          SeedSelect(
            size: size,
            open: true,
            groups: const [
              SeedSelectGroup(
                items: [
                  SeedSelectItem(value: 1, label: 'Plain'),
                  SeedSelectItem(
                    value: 2,
                    label: 'Custom',
                    labelWidget: Text('Custom'),
                  ),
                  SeedSelectItem(
                    value: 3,
                    label: 'Disabled plain',
                    enabled: false,
                  ),
                  SeedSelectItem(
                    value: 4,
                    label: 'Disabled custom',
                    labelWidget: Row(
                      children: [
                        Text('Muted'),
                        Text('Override', style: TextStyle(color: Colors.red)),
                      ],
                    ),
                    enabled: false,
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      TextStyle style(String label) =>
          tester.renderObject<RenderParagraph>(find.text(label)).text.style!;
      expect(style('Custom'), style('Plain'));
      expect(style('Muted'), style('Disabled plain'));
      expect(style('Custom').color, isNot(style('Muted').color));
      expect(style('Override').color, Colors.red);
      expect(style('Override').fontSize, style('Disabled plain').fontSize);
    });
  }

  testWidgets('two trigger taps before a frame open and close Select', (
    tester,
  ) async {
    final requests = <(bool, SeedOverlayDismissReason)>[];
    await tester.pumpWidget(
      seedAppSized(
        SeedSelect(
          groups: _fruit,
          placeholder: 'Choose',
          onOpenChange: (open, reason) => requests.add((open, reason)),
        ),
      ),
    );
    final trigger = find.text('Choose');
    await tester.tap(trigger);
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    expect(requests, [
      (true, SeedOverlayDismissReason.trigger),
      (false, SeedOverlayDismissReason.trigger),
    ]);
    expect(find.byType(MenuItemButton), findsNothing);
  });
}
