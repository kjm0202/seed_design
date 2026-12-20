import 'dart:ui' as ui;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

const _items = [
  SeedSelectGroup<String>(
    items: [
      SeedSelectItem(value: 'apple', label: 'Apple'),
      SeedSelectItem(value: 'banana', label: 'Banana'),
    ],
  ),
];

Widget _narrowHost(Widget child) => mui.MaterialApp(
  theme: SeedThemeData.light().toThemeData(),
  home: mui.Scaffold(
    body: mui.Center(child: mui.SizedBox(width: 240, child: child)),
  ),
);

const _fruit = [
  SeedSelectGroup<String>(
    items: [
      SeedSelectItem(value: 'apple', label: '사과'),
      SeedSelectItem(value: 'banana', label: '바나나'),
      SeedSelectItem(value: 'cherry', label: '체리'),
    ],
  ),
];

void main() {
  setUpAll(loadSeedTestFonts);

  testWidgets(
    'description changes keep the standalone popup and ancestor label',
    (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      Future<void> mount(String? description) async {
        await tester.pumpWidget(
          _narrowHost(
            SeedField(
              label: 'Fruit',
              focusNode: focus,
              child: SeedSelect(groups: _items, description: description),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await mount('Pick one');
      await tester.tap(find.text('Fruit'));
      await tester.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isTrue);
      expect(
        tester
            .widget<SeedInputButton>(find.byType(SeedInputButton))
            .semanticsLabel,
        'Fruit',
      );
      await tester.tap(find.byType(SeedInputButton));
      await tester.pumpAndSettle();
      await mount(null);
      expect(find.text('Apple'), findsOneWidget);
      await mount('Choose one');
      await tester.tap(find.text('Apple'));
      await tester.pumpAndSettle();
      expect(find.text('Banana'), findsNothing);
      expect(find.text('Apple'), findsOneWidget);
    },
  );

  for (final readOnly in [false, true]) {
    testWidgets(
      'required reaches the independent trigger with readOnly=$readOnly',
      (tester) async {
        Future<void> mount({
          bool? required,
          bool decorated = false,
          bool mark = false,
        }) async {
          final select = SeedSelect(
            groups: _items,
            semanticsLabel: 'Choose fruit',
            required: required,
            readOnly: readOnly,
            label: decorated ? 'Fruit' : null,
            showRequiredIndicator: mark,
          );
          await tester.pumpWidget(
            _narrowHost(
              decorated ? SeedField(required: true, child: select) : select,
            ),
          );
          await tester.pumpAndSettle();
        }

        bool isRequired() {
          final node = tester.getSemantics(
            find.bySemanticsLabel('Choose fruit'),
          );
          expect(node.flagsCollection.isButton, isTrue);
          return node.flagsCollection.isRequired.toBoolOrNull() == true;
        }

        await mount();
        expect(isRequired(), isFalse);
        await mount(required: true);
        expect(isRequired(), isTrue);
        await mount(decorated: true);
        expect(isRequired(), isTrue);
        expect(find.text('*'), findsNothing);
        await mount(decorated: true, required: false, mark: true);
        expect(isRequired(), isFalse);
        expect(find.text('*'), findsOneWidget);
      },
    );
  }

  testWidgets(
    'multiple selection preserves duplicate entries until toggled off',
    (tester) async {
      final changes = <List<String>>[];
      final sets = <Set<String>>[];
      await tester.pumpWidget(
        _narrowHost(
          SeedSelect(
            groups: _items,
            multiple: true,
            defaultValue: const ['apple', 'apple'],
            onValueChange: changes.add,
            onValuesChanged: sets.add,
          ),
        ),
      );
      expect(find.text('Apple, Apple'), findsOneWidget);
      await tester.tap(find.byType(SeedInputButton));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MenuItemButton, 'Banana'));
      await tester.pumpAndSettle();
      expect(find.text('Apple, Apple, Banana'), findsOneWidget);
      await tester.tap(find.widgetWithText(MenuItemButton, 'Apple'));
      await tester.pumpAndSettle();
      expect(changes, [
        ['apple', 'apple', 'banana'],
        ['banana'],
      ]);
      expect(sets, [
        {'apple', 'banana'},
        {'banana'},
      ]);
    },
  );

  testWidgets('right placement centers content vertically by default', (
    tester,
  ) async {
    await tester.pumpWidget(
      _narrowHost(
        const SeedSelect(groups: _items, side: SeedOverlaySide.right),
      ),
    );
    await tester.tap(find.byType(SeedInputButton));
    await tester.pumpAndSettle();
    final trigger = tester.getRect(find.byType(SeedInputButton));
    final menu = tester.getRect(find.byType(SingleChildScrollView));
    expect(menu.left, greaterThan(trigger.right));
    expect(menu.center.dy, closeTo(trigger.center.dy, 0.5));
  });

  for (final size in [SeedInputButtonSize.large, SeedInputButtonSize.medium]) {
    testWidgets('value reserves the chevron gap for $size', (tester) async {
      await tester.pumpWidget(
        _narrowHost(
          SeedSelect(
            groups: _items,
            size: size,
            placeholder: 'A long placeholder that will be truncated',
          ),
        ),
      );
      final label = tester.getRect(
        find.text('A long placeholder that will be truncated'),
      );
      final arrow = tester.getRect(find.byIcon(Icons.keyboard_arrow_down));
      expect(
        arrow.left - label.right,
        size == SeedInputButtonSize.large ? 10 : 8,
      );
    });
  }

  testWidgets(
    'a custom suffix rotates beside a formatted value and clear action',
    (tester) async {
      await tester.pumpWidget(
        _narrowHost(
          SeedSelect<String>(
            groups: _items,
            defaultValue: const ['apple'],
            showClear: true,
            semanticsLabel: 'Fruit',
            size: SeedInputButtonSize.medium,
            suffixIcon: const Icon(Icons.star, semanticLabel: 'Decoration'),
            valueBuilder: (_, items) => Text('Count ${items.length}'),
          ),
        ),
      );
      final suffix = find.byIcon(Icons.star);
      expect(tester.getSize(suffix), const Size.square(16));
      expect(find.byIcon(Icons.keyboard_arrow_down), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Fruit')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Decoration')), findsNothing);
      expect(find.text('Count 1'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.cancel));
      await tester.pumpAndSettle();
      expect(find.text('Count 0'), findsOneWidget);
      expect(find.byIcon(Icons.cancel), findsNothing);
      expect(find.text('Apple'), findsNothing);
      for (final open in [true, false]) {
        await tester.tapAt(tester.getCenter(suffix));
        await tester.pumpAndSettle();
        final rotation = tester.widget<AnimatedRotation>(
          find.ancestor(of: suffix, matching: find.byType(AnimatedRotation)),
        );
        expect(rotation.turns, open ? .5 : 0);
        expect(find.text('Apple'), open ? findsOneWidget : findsNothing);
      }
    },
  );

  testWidgets('hiding the suffix preserves required and invalid semantics', (
    tester,
  ) async {
    await tester.pumpWidget(
      _narrowHost(
        const SeedSelect(
          groups: _items,
          semanticsLabel: 'Fruit',
          suffixIcon: null,
          required: true,
          invalid: true,
        ),
      ),
    );
    expect(find.byIcon(Icons.keyboard_arrow_down), findsNothing);
    expect(find.byType(AnimatedRotation), findsNothing);
    final node = tester.getSemantics(find.bySemanticsLabel('Fruit'));
    expect(node.flagsCollection.isRequired.toBoolOrNull(), isTrue);
    expect(
      node.getSemanticsData().validationResult,
      SemanticsValidationResult.invalid,
    );
  });

  testWidgets('each option switches its decorative indicator with selection', (
    tester,
  ) async {
    await tester.pumpWidget(
      _narrowHost(
        const SeedSelect<String>(
          multiple: true,
          defaultOpen: true,
          defaultValue: ['b', 'c', 'd'],
          groups: [
            SeedSelectGroup(
              items: [
                SeedSelectItem(
                  value: 'a',
                  label: 'Apple',
                  selected: Icon(Icons.star, semanticLabel: 'Decoration'),
                  unselected: Icon(Icons.add),
                ),
                SeedSelectItem(value: 'b', label: 'Banana', selected: null),
                SeedSelectItem(
                  value: 'c',
                  label: 'Cherry',
                  enabled: false,
                  selected: Icon(Icons.info),
                ),
                SeedSelectItem(value: 'd', label: 'Date'),
              ],
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(
      tester
          .widget<MenuItemButton>(find.widgetWithText(MenuItemButton, 'Banana'))
          .trailingIcon,
      isNull,
    );
    final disabled = tester.element(find.byIcon(Icons.info));
    expect(IconTheme.of(disabled).color, disabled.seedColor.fg.disabled);
    expect(tester.getSize(find.byIcon(Icons.add)), const Size.square(14));
    expect(find.byIcon(Icons.star), findsNothing);
    await tester.tap(find.text('Apple'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.add), findsNothing);
    final star = tester.element(find.byIcon(Icons.star));
    expect(IconTheme.of(star).color, star.seedColor.fg.neutral);
    expect(find.bySemanticsLabel('Apple'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Decoration')), findsNothing);
    await tester.tapAt(tester.getCenter(find.byIcon(Icons.star)));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star), findsNothing);
    expect(find.byIcon(Icons.add), findsOneWidget);
  });

  testWidgets('a decorated const Select follows ancestor validation', (
    tester,
  ) async {
    for (final invalid in [false, true, false]) {
      await tester.pumpWidget(
        _narrowHost(
          SeedField(
            invalid: invalid,
            child: const SeedSelect(
              groups: _items,
              semanticsLabel: 'Choose fruit',
              description: 'Pick one',
              errorMessage: 'Hidden',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hidden'), findsNothing);
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Choose fruit'))
            .getSemanticsData()
            .validationResult,
        invalid
            ? SemanticsValidationResult.invalid
            : SemanticsValidationResult.none,
      );
    }
  });

  testWidgets('invalid controls the error footer and trigger validation', (
    tester,
  ) async {
    Future<void> mount(bool invalid, String? message) async {
      await tester.pumpWidget(
        _narrowHost(
          SeedSelect(
            groups: _items,
            label: 'Fruit',
            semanticsLabel: 'Choose fruit',
            description: 'Pick one',
            invalid: invalid,
            errorMessage: message,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    SemanticsValidationResult validation() => tester
        .getSemantics(find.bySemanticsLabel('Choose fruit'))
        .getSemanticsData()
        .validationResult;
    await mount(false, 'Required');
    expect(find.text('Pick one'), findsOneWidget);
    expect(find.text('Required'), findsNothing);
    expect(validation(), SemanticsValidationResult.none);
    await mount(true, null);
    expect(validation(), SemanticsValidationResult.invalid);
    expect(find.text('Pick one'), findsOneWidget);
    await mount(true, 'Required');
    expect(find.text('Required'), findsOneWidget);
    expect(find.text('Pick one'), findsNothing);
  });

  group('Select positioning, trigger and option interaction', () {
    const legacyAlignment = Alignment.bottomLeft;
    const choices = [
      SeedSelectGroup(
        items: [SeedSelectItem(value: 'one', label: 'First option')],
      ),
    ];

    for (final alignment in [
      AlignmentDirectional.bottomStart,
      legacyAlignment,
    ]) {
      final legacy = alignment == legacyAlignment;
      for (final offset in [Offset.zero, const Offset(24, 8)]) {
        testWidgets(
          'popup position uses both offset components $legacy $offset',
          (tester) async {
            await tester.pumpWidget(
              _narrowHost(
                SeedSelect<String>(
                  placeholder: 'Pick',
                  groups: choices,
                  menuAlignment: alignment,
                  menuOffset: offset,
                ),
              ),
            );
            await tester.tap(find.text('Pick'));
            await tester.pumpAndSettle();
            final trigger = tester.getRect(find.byType(SeedInputButton));
            final option = tester.getRect(find.byType(MenuItemButton));
            expect(option.left - trigger.left, offset.dx);
            expect(option.top - trigger.bottom, offset.dy + SeedDimension.x2);
          },
        );
      }

      for (final matchWidth in [true, false]) {
        testWidgets('popup width in an unconstrained Row $legacy $matchWidth', (
          tester,
        ) async {
          final placeholder = ValueNotifier('Pick');
          addTearDown(placeholder.dispose);
          await tester.pumpWidget(
            _narrowHost(
              Row(
                children: [
                  ValueListenableBuilder(
                    valueListenable: placeholder,
                    builder: (context, value, _) => SeedSelect<String>(
                      placeholder: value,
                      groups: choices,
                      menuAlignment: alignment,
                      matchWidth: matchWidth,
                    ),
                  ),
                ],
              ),
            ),
          );
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('Pick'));
          await tester.pumpAndSettle();
          double optionWidth() =>
              tester.getSize(find.byType(MenuItemButton)).width;
          double triggerWidth() =>
              tester.getSize(find.byType(SeedInputButton)).width;
          final initial = optionWidth();
          if (matchWidth) {
            expect(initial, triggerWidth());
          } else {
            expect(initial, isNot(triggerWidth()));
            if (!legacy) expect(initial, 240);
          }
          final originalTrigger = triggerWidth();
          placeholder.value = 'Pick more';
          await tester.pumpAndSettle();
          expect(triggerWidth(), greaterThan(originalTrigger));
          expect(optionWidth(), matchWidth ? triggerWidth() : initial);
        });
      }

      testWidgets('popup can be narrower than its longest option $legacy', (
        tester,
      ) async {
        await tester.pumpWidget(
          _narrowHost(
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 100),
                child: SeedSelect<String>(
                  placeholder: 'Pick',
                  menuAlignment: alignment,
                  groups: const [
                    SeedSelectGroup(
                      items: [
                        SeedSelectItem(
                          value: 'one',
                          label:
                              'A long option label that cannot fit on one line',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Pick'));
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byType(SeedInputButton)).width, 100);
        expect(tester.getSize(find.byType(MenuItemButton)).width, 100);
      });
    }

    testWidgets('a custom placeholder offers no clear action', (tester) async {
      final values = <List<String>>[];
      var clears = 0;
      await tester.pumpWidget(
        _narrowHost(
          SeedSelect<String>(
            showClear: true,
            valueBuilder: (context, items) =>
                Text(items.isEmpty ? 'Custom placeholder' : items.single.label),
            groups: choices,
            onValueChange: values.add,
            onClear: () => clears++,
          ),
        ),
      );
      final clear = find.bySemanticsLabel('Clear selection');
      expect(find.text('Custom placeholder'), findsOneWidget);
      if (clear.evaluate().isNotEmpty) {
        await tester.tap(clear);
        await tester.pumpAndSettle();
      }
      expect(values, isEmpty);
      expect(clears, 0);
      expect(clear, findsNothing);
      await tester.tap(find.text('Custom placeholder'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('First option'));
      await tester.pumpAndSettle();
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(values, [
        ['one'],
        <String>[],
      ]);
      expect(clears, 1);
      expect(find.text('Custom placeholder'), findsOneWidget);
      expect(clear, findsNothing);
    });

    testWidgets('read-only arrows scroll without changing focus or selection', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final openChanges = <bool>[];
      final values = <List<String>>[];
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 400);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: SeedThemeData.light().toThemeData(),
          home: Scaffold(
            body: SingleChildScrollView(
              controller: controller,
              child: Column(
                children: [
                  const SizedBox(height: 100),
                  SeedSelect<String>(
                    groups: choices,
                    readOnly: true,
                    defaultValue: const ['one'],
                    onValueChange: values.add,
                    onOpenStateChanged: openChanges.add,
                  ),
                  TextButton(onPressed: () {}, child: const Text('Next')),
                  const SizedBox(height: 800),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('First option'));
      await tester.pumpAndSettle();
      final focused = FocusManager.instance.primaryFocus;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(controller.offset, greaterThan(0));
      final firstOffset = controller.offset;
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(controller.offset, greaterThan(firstOffset));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(controller.offset, firstOffset);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(controller.offset, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus, same(focused));
      expect(find.text('First option'), findsOneWidget);
      expect(find.byType(MenuItemButton), findsNothing);
      expect(values, isEmpty);
      expect(openChanges, isEmpty);
    });

    for (final alignment in [
      AlignmentDirectional.bottomStart,
      legacyAlignment,
    ]) {
      testWidgets(
        'modal sibling and barrier receive distinct taps $alignment',
        (tester) async {
          var presses = 0;
          final reasons = <SeedOverlayDismissReason>[];
          await tester.pumpWidget(
            MaterialApp(
              theme: SeedThemeData.light().toThemeData(),
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showSeedDialog<void>(
                      context: context,
                      builder: (context) => SeedDialog(
                        title: 'Layer',
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextButton(
                              onPressed: () => presses++,
                              child: const Text('Sibling'),
                            ),
                            SeedSelect<String>(
                              placeholder: 'Pick',
                              groups: choices,
                              menuAlignment: alignment,
                              onOpenChange: (open, reason) {
                                if (!open) reasons.add(reason);
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    child: const Text('Launch'),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Launch'));
          await tester.pumpAndSettle();
          Future<void> open() async {
            await tester.tap(find.text('Pick'));
            await tester.pumpAndSettle();
            expect(find.text('First option'), findsOneWidget);
          }

          await open();
          await tester.tap(find.text('Sibling'));
          await tester.pumpAndSettle();
          expect(presses, 1);
          expect(reasons, [SeedOverlayDismissReason.outside]);
          expect(find.text('First option'), findsNothing);
          expect(find.text('Layer'), findsOneWidget);

          await open();
          await tester.tapAt(const Offset(5, 5));
          await tester.pumpAndSettle();
          expect(reasons, [
            SeedOverlayDismissReason.outside,
            SeedOverlayDismissReason.outside,
          ]);
          expect(find.text('First option'), findsNothing);
          expect(find.text('Layer'), findsOneWidget);
          await tester.tapAt(const Offset(5, 5));
          await tester.pumpAndSettle();
          expect(find.text('Layer'), findsNothing);
        },
      );
    }
  });

  group('Select default overlay', () {
    Future<void> pumpSelect(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: SeedThemeData.light().toThemeData(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 200,
                child: SeedSelect<int>(
                  placeholder: 'Pick',
                  groups: const [
                    SeedSelectGroup(
                      items: [
                        SeedSelectItem(value: 1, label: 'One'),
                        SeedSelectItem(value: 2, label: 'Two', enabled: false),
                        SeedSelectItem(value: 3, label: 'Three'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets(
      'closing returns focus to the trigger, not an earlier control',
      (tester) async {
        final earlier = FocusNode();
        addTearDown(earlier.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: SeedThemeData.light().toThemeData(),
            home: Scaffold(
              body: Column(
                children: [
                  TextField(focusNode: earlier),
                  SizedBox(
                    width: 200,
                    child: SeedSelect<int>(
                      placeholder: 'Pick',
                      groups: const [
                        SeedSelectGroup(
                          items: [SeedSelectItem(value: 1, label: 'One')],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        earlier.requestFocus();
        await tester.pump();
        await tester.tap(find.text('Pick'));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('One'), findsNothing);
        expect(earlier.hasFocus, isFalse);
      },
    );

    // Measured on the official example: a 154px list flips below 170px of room.
    for (final (space, flipsUp) in [(169.0, true), (170.0, false)]) {
      testWidgets('with ${space}px below it opens ${flipsUp ? 'up' : 'down'}', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(390, 600 + 40 + space);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: SeedThemeData.light(fontFamily: seedTestFontFamily)
                .toThemeData(),
            home: Scaffold(
              body: Stack(
                children: [
                  Positioned(
                    top: 600,
                    left: 16,
                    width: 200,
                    child: SeedSelect<int>(
                      placeholder: 'Pick',
                      size: SeedInputButtonSize.large,
                      groups: const [
                        SeedSelectGroup(
                          items: [
                            SeedSelectItem(value: 1, label: 'One'),
                            SeedSelectItem(value: 2, label: 'Two'),
                            SeedSelectItem(value: 3, label: 'Three'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
        final trigger = tester.getRect(find.byType(SeedInputButton));
        final view = tester.view.physicalSize.height;
        final room = view - trigger.bottom;
        tester.view.physicalSize = Size(390, view + space - room);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Pick'));
        await tester.pumpAndSettle();
        // Measure the padded list itself. On web, a DecoratedBox ancestor
        // can span the entire app instead of just the popup.
        final surface = tester.getRect(
          find.widgetWithText(SingleChildScrollView, 'One'),
        );
        final anchor = tester.getRect(find.byType(SeedInputButton));
        expect(tester.view.physicalSize.height - anchor.bottom, space);
        expect(surface.height, 154, reason: 'the size this threshold assumes');
        if (flipsUp) {
          expect(surface.bottom, lessThanOrEqualTo(anchor.top));
        } else {
          expect(surface.top, greaterThanOrEqualTo(anchor.bottom));
        }
      });
    }

    testWidgets('closed trigger opens with vertical arrows', (tester) async {
      await pumpSelect(tester);
      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('One'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(find.text('One'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('One'), findsOneWidget, reason: 'now the trigger value');
      expect(find.text('Three'), findsNothing);
    });

    for (final (name, show)
        in <(String, Future<void> Function(BuildContext, Widget))>[
          (
            'dialog',
            (context, child) => showSeedDialog<void>(
              context: context,
              builder: (_) => SeedDialog(title: 'Layer', content: child),
            ),
          ),
          (
            'bottom sheet',
            (context, child) => showSeedBottomSheet<void>(
              context: context,
              builder: (_) => SeedBottomSheet(title: 'Layer', content: child),
            ),
          ),
        ]) {
      testWidgets('works above a $name; Escape closes only the Select', (
        tester,
      ) async {
        final values = <List<int>>[];
        await tester.pumpWidget(
          MaterialApp(
            theme: SeedThemeData.light().toThemeData(),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => show(
                    context,
                    SizedBox(
                      width: 200,
                      child: SeedSelect<int>(
                        placeholder: 'Pick',
                        onValueChange: values.add,
                        groups: const [
                          SeedSelectGroup(
                            items: [
                              SeedSelectItem(value: 1, label: 'One'),
                              SeedSelectItem(value: 2, label: 'Two'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  child: const Text('Launch'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Launch'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Pick'));
        await tester.pumpAndSettle();
        expect(find.text('One'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('One'), findsNothing);
        expect(find.text('Layer'), findsOneWidget);

        await tester.tap(find.text('Pick'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Two'));
        await tester.pumpAndSettle();
        expect(values, [
          [2],
        ]);
        expect(find.text('Layer'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // One barrier tap closes only the list; the next closes the layer.
        await tester.tap(find.text('Two'));
        await tester.pumpAndSettle();
        expect(find.text('One'), findsOneWidget);
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect(find.text('One'), findsNothing);
        expect(find.text('Layer'), findsOneWidget);
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect(find.text('Layer'), findsNothing);
      });
    }

    testWidgets(
      'touch cancellation animates the option even with a mouse attached',
      (tester) async {
        await pumpSelect(tester);
        await tester.tap(find.text('Pick'));
        await tester.pumpAndSettle();
        final mouse = await tester.createGesture(
          kind: ui.PointerDeviceKind.mouse,
        );
        await mouse.addPointer(location: const Offset(790, 590));
        addTearDown(mouse.removePointer);
        final option = find.ancestor(
          of: find.text('One'),
          matching: find.byType(MenuItemButton),
        );
        AnimatedPadding highlight() => tester.widget<AnimatedPadding>(
          find
              .descendant(of: option, matching: find.byType(AnimatedPadding))
              .first,
        );
        final touch = await tester.startGesture(tester.getCenter(option));
        await tester.pump(const Duration(milliseconds: 120));
        expect(highlight().padding, const EdgeInsets.symmetric(horizontal: 8));
        expect(highlight().duration, SeedDuration.colorTransition);
        await touch.cancel();
        await tester.pump();
        expect(highlight().padding, EdgeInsets.zero);
        expect(highlight().duration, SeedDuration.colorTransition);
        await tester.pumpAndSettle();
        await mouse.moveTo(tester.getCenter(option));
        await tester.pumpAndSettle();
        expect(highlight().padding, const EdgeInsets.symmetric(horizontal: 8));
        expect(highlight().duration, Duration.zero);
      },
    );

    testWidgets('highlight insets by marginX and skips disabled options', (
      tester,
    ) async {
      await pumpSelect(tester);
      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();
      EdgeInsetsGeometry inset(String label) => tester
          .widget<AnimatedPadding>(
            find
                .descendant(
                  of: find.ancestor(
                    of: find.text(label),
                    matching: find.byType(MenuItemButton),
                  ),
                  matching: find.byType(AnimatedPadding),
                )
                .first,
          )
          .padding;
      expect(inset('One'), EdgeInsets.zero, reason: 'pointer open: none yet');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(inset('One'), const EdgeInsets.symmetric(horizontal: 8));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(inset('One'), EdgeInsets.zero);
      expect(inset('Three'), const EdgeInsets.symmetric(horizontal: 8));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(inset('One'), const EdgeInsets.symmetric(horizontal: 8));
    });
  });
  group('value formatting and typeahead', () {
    const fruits = [
      SeedSelectGroup<String>(
        items: [
          SeedSelectItem(value: 'a', label: 'Apple'),
          SeedSelectItem(value: 'b', label: 'Banana'),
          SeedSelectItem(value: 'c', label: 'Cherry', enabled: false),
          SeedSelectItem(value: 'd', label: 'Durian'),
        ],
      ),
    ];

    testWidgets('Select applies formatValue to a single selection', (
      tester,
    ) async {
      await tester.pumpWidget(
        fontApp(
          SizedBox(
            width: 300,
            child: SeedSelect<String>(
              groups: fruits,
              value: const ['a'],
              formatValue: (items) => 'Picked ${items.single.label}',
            ),
          ),
        ),
      );
      expect(find.text('Picked Apple'), findsOneWidget);
    });

    testWidgets('closed Select typeahead commits without opening', (
      tester,
    ) async {
      final values = <List<String>>[];
      await tester.pumpWidget(
        fontApp(
          SizedBox(
            width: 300,
            child: SeedSelect<String>(
              groups: fruits,
              onValueChange: values.add,
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
      await tester.pump();
      expect(values, [
        ['b'],
      ]);
      expect(find.byType(MenuItemButton), findsNothing);
      // Disabled options are skipped.
      await tester.pump(const Duration(seconds: 1));
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.pump();
      expect(values.length, 1);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('open Select typeahead moves focus to the match', (
      tester,
    ) async {
      final values = <List<String>>[];
      await tester.pumpWidget(
        fontApp(
          SizedBox(
            width: 300,
            child: SeedSelect<String>(
              groups: fruits,
              onValueChange: values.add,
            ),
          ),
        ),
      );
      await tester.tap(find.byType(SeedInputButton));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
      await tester.pump();
      expect(values, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(values, [
        ['d'],
      ]);
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('pointer and keyboard isolation', () {
    testWidgets(
      'Select clear pointer cannot affect the next keyboard activation',
      (tester) async {
        final changes = <List<String>>[];
        await tester.pumpWidget(
          seedAppSized(
            SeedSelect<String>(
              defaultValue: const ['a'],
              showClear: true,
              groups: const [
                SeedSelectGroup(
                  items: [
                    SeedSelectItem(value: 'a', label: 'Apple'),
                    SeedSelectItem(value: 'b', label: 'Banana'),
                  ],
                ),
              ],
              onValueChange: changes.add,
            ),
          ),
        );
        await tester.tap(find.bySemanticsLabel('Clear selection'));
        await tester.pumpAndSettle();
        expect(changes, [<String>[]]);
        tester
            .widget<SeedInputButton>(find.byType(SeedInputButton))
            .focusNode!
            .requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.byType(MenuItemButton), findsNWidgets(2));
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(changes, [
          <String>[],
          ['a'],
        ]);
        expect(find.byType(MenuItemButton), findsNothing);
      },
    );

    testWidgets(
      'cancelled Select pointer gesture cannot contaminate keyboard open',
      (tester) async {
        final changes = <List<String>>[];
        await tester.pumpWidget(
          seedAppSized(
            SeedSelect<String>(
              groups: const [
                SeedSelectGroup(
                  items: [SeedSelectItem(value: 'a', label: 'Apple')],
                ),
              ],
              onValueChange: changes.add,
            ),
          ),
        );
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(SeedInputButton)),
        );
        await gesture.moveBy(const Offset(0, 100));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.byType(MenuItemButton), findsNothing);
        tester
            .widget<SeedInputButton>(find.byType(SeedInputButton))
            .focusNode!
            .requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(changes, [
          ['a'],
        ]);
      },
    );
  });
  group('keyboard and focus', () {
    for (final width in [390.0, 800.0]) {
      testWidgets(
        'default Select keeps keyboard in menu and closes on Escape $width',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 844);
          addTearDown(tester.view.reset);
          final triggerHost = FocusNode(debugLabel: 'select-host');
          final background = FocusNode(debugLabel: 'background');
          final openEvents = <(bool, SeedOverlayDismissReason)>[];
          final values = <List<int>>[];
          try {
            await tester.pumpWidget(
              MaterialApp(
                theme: SeedThemeData.light(fontFamily: seedTestFontFamily)
                    .toThemeData(),
                home: Scaffold(
                  body: Column(
                    children: [
                      Focus(
                        focusNode: triggerHost,
                        child: SizedBox(
                          width: 280,
                          child: SeedSelect<int>(
                            groups: const [
                              SeedSelectGroup(
                                items: [
                                  SeedSelectItem(value: 1, label: 'Apple'),
                                  SeedSelectItem(value: 2, label: 'Banana'),
                                ],
                              ),
                            ],
                            placeholder: 'Choose fruit',
                            onOpenChange: (open, reason) =>
                                openEvents.add((open, reason)),
                            onValueChange: values.add,
                          ),
                        ),
                      ),
                      TextField(
                        focusNode: background,
                        decoration: const InputDecoration(
                          labelText: 'Background',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
            await tester.tap(find.text('Choose fruit'));
            await tester.pumpAndSettle();
            bool isOpen() => find.byType(MenuItemButton).evaluate().isNotEmpty;
            expect(isOpen(), isTrue);
            final options = tester
                .widgetList<MenuItemButton>(find.byType(MenuItemButton))
                .toList();
            expect(options, hasLength(2));
            expect(
              options[0].focusNode!.hasFocus,
              isTrue,
              reason: 'Opening Select puts keyboard focus on the first option',
            );
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
            await tester.pumpAndSettle();
            expect(
              options[0].focusNode!.hasFocus,
              isTrue,
              reason:
                  'React pointer open seeds no highlight; first ArrowDown '
                  'highlights the first enabled item',
            );
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
            await tester.pumpAndSettle();
            expect(
              options[1].focusNode!.hasFocus,
              isTrue,
              reason: 'second ArrowDown advances to the next option',
            );
            expect(
              background.hasFocus,
              isFalse,
              reason: 'ArrowDown highlights menu option, never the page input',
            );
            expect(isOpen(), isTrue);
            expect(values, isEmpty);
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await tester.pumpAndSettle();
            expect(
              isOpen(),
              isFalse,
              reason: 'Escape closes the Select after ArrowDown',
            );
            expect(
              triggerHost.hasFocus,
              isTrue,
              reason: 'Keyboard dismiss returns to the trigger',
            );
            expect(openEvents.last.$1, isFalse);
            expect(tester.takeException(), isNull);
          } finally {
            await tester.pumpWidget(const SizedBox.shrink());
            triggerHost.dispose();
            background.dispose();
          }
        },
      );
    }

    testWidgets('Tab beyond last option dismisses the non-modal listbox', (
      tester,
    ) async {
      final background = FocusNode();
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: SeedThemeData.light(fontFamily: seedTestFontFamily)
                .toThemeData(),
            home: Scaffold(
              body: Column(
                children: [
                  const SeedSelect<String>(
                    groups: [
                      SeedSelectGroup(
                        items: [SeedSelectItem(value: 'a', label: 'Apple')],
                      ),
                    ],
                    placeholder: 'Choose fruit',
                  ),
                  TextField(focusNode: background),
                ],
              ),
            ),
          ),
        );
        await tester.tap(find.text('Choose fruit'));
        await tester.pumpAndSettle();
        expect(find.byType(MenuItemButton).evaluate().isNotEmpty, isTrue);
        final option = tester.widget<MenuItemButton>(
          find.byType(MenuItemButton),
        );
        expect(option.focusNode!.hasFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(
          find.byType(MenuItemButton).evaluate().isNotEmpty,
          isFalse,
          reason: 'React FloatingFocusManager closes Select when Tab leaves listbox',
        );
        expect(
          background.hasFocus,
          isTrue,
          reason: 'Tab should advance to the next field',
        );
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        background.dispose();
      }
    });

    testWidgets('Shift+Tab keeps Select open on its trigger, then leaves', (
      tester,
    ) async {
      final before = FocusNode();
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: SeedThemeData.light(fontFamily: seedTestFontFamily)
                .toThemeData(),
            home: Scaffold(
              body: Column(
                children: [
                  TextButton(
                    focusNode: before,
                    onPressed: () {},
                    child: const Text('Before'),
                  ),
                  const SeedSelect<String>(
                    groups: [
                      SeedSelectGroup(
                        items: [SeedSelectItem(value: 'a', label: 'Apple')],
                      ),
                    ],
                    placeholder: 'Choose fruit',
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.tap(find.text('Choose fruit'));
        await tester.pumpAndSettle();
        expect(find.byType(MenuItemButton).evaluate().isNotEmpty, isTrue);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
        expect(find.byType(MenuItemButton).evaluate().isNotEmpty, isTrue);
        expect(before.hasFocus, isFalse);
        // The trigger's keys keep driving the open list, with focus unmoved.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<MenuItemButton>(find.byType(MenuItemButton).first)
              .focusNode!
              .hasFocus,
          isFalse,
        );
        expect(find.byType(MenuItemButton).evaluate().isNotEmpty, isTrue);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
        expect(find.byType(MenuItemButton).evaluate().isNotEmpty, isFalse);
        expect(before.hasFocus, isTrue);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        before.dispose();
      }
    });

    testWidgets(
      'controlled open emits focusOut proposal on Tab without closing',
      (tester) async {
        final proposals = <(bool, SeedOverlayDismissReason)>[];
        await tester.pumpWidget(
          MaterialApp(
            theme: SeedThemeData.light(fontFamily: seedTestFontFamily)
                .toThemeData(),
            home: Scaffold(
              body: Column(
                children: [
                  SeedSelect<String>(
                    open: true,
                    onOpenChange: (open, reason) =>
                        proposals.add((open, reason)),
                    groups: const [
                      SeedSelectGroup(
                        items: [SeedSelectItem(value: 'a', label: 'Apple')],
                      ),
                    ],
                  ),
                  const TextField(),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(MenuItemButton).evaluate().isNotEmpty, isTrue);
        final option = tester.widget<MenuItemButton>(
          find.byType(MenuItemButton),
        );
        expect(option.focusNode!.hasFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(proposals, [(false, SeedOverlayDismissReason.focusOut)]);
        expect(
          find.byType(MenuItemButton).evaluate().isNotEmpty,
          isTrue,
          reason: 'parent open=true remains authoritative',
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('readonly', () {
    for (final width in [390.0, 800.0]) {
      for (final side in [null, SeedOverlaySide.bottom]) {
        testWidgets('readonly focus and activation $width $side', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 844);
          addTearDown(tester.view.reset);
          final before = FocusNode();
          final after = FocusNode();
          final semantics = tester.ensureSemantics();
          var changes = 0;
          final opened = <bool>[];
          try {
            await tester.pumpWidget(
              MaterialApp(
                theme: SeedThemeData.light().toThemeData(),
                home: Scaffold(
                  body: Column(
                    children: [
                      TextButton(
                        focusNode: before,
                        onPressed: () {},
                        child: const Text('Before'),
                      ),
                      SeedSelect<String>(
                        key: const Key('readonly'),
                        groups: _items,
                        defaultValue: const ['banana'],
                        readOnly: true,
                        side: side,
                        onValueChange: (_) => changes++,
                        onOpenStateChanged: opened.add,
                      ),
                      const SeedSelect<String>(
                        groups: _items,
                        enabled: false,
                        defaultValue: ['apple'],
                      ),
                      TextButton(
                        focusNode: after,
                        onPressed: () {},
                        child: const Text('After'),
                      ),
                    ],
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            final readonly = find.byKey(const Key('readonly'));
            final detector = tester.widget<FocusableActionDetector>(
              find
                  .descendant(
                    of: readonly,
                    matching: find.byType(FocusableActionDetector),
                  )
                  .first,
            );
            before.requestFocus();
            await tester.pump();
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            expect(
              detector.focusNode!.hasFocus,
              isTrue,
              reason: 'readonly remains a Tab stop',
            );
            final node = tester.getSemantics(
              find
                  .descendant(
                    of: readonly,
                    matching: find.byWidgetPredicate(
                      (widget) =>
                          widget is Semantics &&
                          widget.properties.readOnly == true &&
                          widget.properties.enabled == true,
                    ),
                  )
                  .first,
            );
            expect(node.flagsCollection.isReadOnly, isTrue);
            expect(node.flagsCollection.isEnabled, ui.Tristate.isTrue);

            for (final key in [
              LogicalKeyboardKey.arrowDown,
              LogicalKeyboardKey.enter,
              LogicalKeyboardKey.space,
            ]) {
              await tester.sendKeyEvent(key);
              await tester.pumpAndSettle();
            }
            await tester.tap(find.text('Banana'));
            await tester.pumpAndSettle();
            expect(opened, isEmpty);
            expect(changes, 0);
            expect(find.text('Banana'), findsOneWidget);
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            expect(
              after.hasFocus,
              isTrue,
              reason: 'disabled select is skipped',
            );
            expect(tester.takeException(), isNull);
          } finally {
            semantics.dispose();
            await tester.pumpWidget(const SizedBox.shrink());
            before.dispose();
            after.dispose();
          }
        });
      }
    }
    testWidgets('readonly Field label and external focus stay connected', (
      tester,
    ) async {
      final external = FocusNode();
      try {
        Future<void> mount() => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SeedField(
                label: 'Field label',
                focusNode: external,
                child: SeedSelect<String>(
                  groups: _items,
                  defaultValue: const ['banana'],
                  readOnly: true,
                ),
              ),
            ),
          ),
        );
        await mount();
        await tester.tap(find.text('Field label'));
        await tester.pumpAndSettle();
        expect(external.hasPrimaryFocus, isTrue);
        external.unfocus();
        await tester.pumpAndSettle();
        external.requestFocus();
        await tester.pumpAndSettle();
        expect(external.hasPrimaryFocus, isTrue);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        external.dispose();
      }
    });
    testWidgets('built-in label focuses readonly Select', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SeedSelect<String>(
              groups: _items,
              defaultValue: ['banana'],
              readOnly: true,
              label: 'Select label',
            ),
          ),
        ),
      );
      await tester.tap(find.text('Select label'));
      await tester.pumpAndSettle();
      final detector = tester.widget<FocusableActionDetector>(
        find.byType(FocusableActionDetector).first,
      );
      expect(detector.focusNode!.hasPrimaryFocus, isTrue);
      expect(tester.takeException(), isNull);
    });
    testWidgets('FieldButton readonly still disallows focus', (tester) async {
      final focus = FocusNode();
      try {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SeedInputButton(
                value: 'Field',
                readOnly: true,
                focusNode: focus,
                onPressed: () {},
              ),
            ),
          ),
        );
        focus.requestFocus();
        await tester.pump();
        expect(focus.hasFocus, isFalse);
        expect(focus.canRequestFocus, isFalse);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        focus.dispose();
      }
    });
  });

  group('keyboard highlight', () {
    for (final width in [390.0, 800.0]) {
      testWidgets(
        'pointer-open Select ArrowDown seeds selected option on first key at $width',
        (tester) async {
          tester.view.physicalSize = mui.Size(width, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            _narrowHost(
              const SeedSelect<String>(groups: _fruit, defaultValue: ['apple']),
            ),
          );
          await tester.tap(find.text('사과'));
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(
            tester.widget<SeedInputButton>(find.byType(SeedInputButton)).value,
            '사과',
            reason:
                'React useSelectHighlight pointer opens without highlight; '
                'first ArrowDown seeds the selected apple, rather than banana',
          );
        },
      );
    }

    for (final width in [390.0, 800.0]) {
      testWidgets(
        'keyboard-open controlled Select highlights selected item at $width',
        (tester) async {
          tester.view.physicalSize = mui.Size(width, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final proposed = <List<String>>[];
          await tester.pumpWidget(
            _narrowHost(
              SeedSelect<String>(
                groups: _fruit,
                value: const ['banana'],
                onValueChange: proposed.add,
              ),
            ),
          );
          final input = tester.widget<SeedInputButton>(
            find.byType(SeedInputButton),
          );
          expect(input.focusNode, isNotNull);
          input.focusNode!.requestFocus();
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          final options = find.byType(mui.MenuItemButton);
          expect(options, findsNWidgets(3));
          final focus = tester
              .widget<mui.MenuItemButton>(options.at(1))
              .focusNode;
          expect(
            focus?.hasFocus,
            true,
            reason: 'React useSelectHighlight.ts seeds keyboard focus/highlight on selected banana',
          );
          expect(proposed, isEmpty);
        },
      );
    }
  });

  group('anchoring', () {
    testWidgets(
      'select can anchor above trigger and closes after single selection',
      (tester) async {
        int? selected;
        await tester.pumpWidget(
          koreanApp(
            Center(
              child: SizedBox(
                width: 220,
                child: SeedSelect<int>(
                  side: SeedOverlaySide.top,
                  onChanged: (value) => selected = value,
                  groups: const [
                    SeedSelectGroup(
                      items: [SeedSelectItem(value: 1, label: 'Choice')],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('선택해주세요'));
        await tester.pumpAndSettle();
        expect(
          tester.getBottomLeft(find.text('Choice')).dy,
          lessThan(tester.getTopLeft(find.text('선택해주세요')).dy),
        );
        await tester.tap(find.text('Choice'));
        await tester.pumpAndSettle();
        expect(selected, 1);
        expect(find.byType(MenuItemButton), findsNothing);
      },
    );
  });

  group('disabled while open', () {
    testWidgets(
      'disabling an open select closes its popup and prevents changes',
      (tester) async {
        bool enabled = true;
        late StateSetter updateParent;
        final selected = <int>[];
        await tester.pumpWidget(
          koreanAppCentered(
            SizedBox(
              width: 260,
              child: StatefulBuilder(
                builder: (context, setState) {
                  updateParent = setState;
                  return SeedSelect<int>(
                    enabled: enabled,
                    groups: const [
                      SeedSelectGroup<int>(
                        items: [
                          SeedSelectItem(value: 1, label: 'First option'),
                          SeedSelectItem(value: 2, label: 'Second option'),
                        ],
                      ),
                    ],
                    onChanged: selected.add,
                  );
                },
              ),
            ),
          ),
        );

        await tester.tap(find.text('선택해주세요'));
        await tester.pumpAndSettle();
        expect(find.text('First option'), findsOneWidget);
        expect(find.byType(MenuItemButton).evaluate().isNotEmpty, isTrue);

        updateParent(() => enabled = false);
        await tester.pumpAndSettle();
        expect(find.byType(MenuItemButton).evaluate().isNotEmpty, isFalse);
        expect(find.text('First option'), findsNothing);
        expect(find.text('Second option'), findsNothing);

        // The disabled trigger cannot reopen with pointer or keyboard activation.
        await tester.tap(find.text('선택해주세요'));
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.byType(MenuItemButton).evaluate().isNotEmpty, isFalse);
        expect(selected, isEmpty);

        // Re-enabling must not resurrect the dismissed popup or commit a stale
        // option. Escape cancels the fresh popup, and only a later click selects.
        updateParent(() => enabled = true);
        await tester.pumpAndSettle();
        expect(find.byType(MenuItemButton).evaluate().isNotEmpty, isFalse);
        expect(selected, isEmpty);

        await tester.tap(find.text('선택해주세요'));
        await tester.pumpAndSettle();
        expect(find.byType(MenuItemButton).evaluate().isNotEmpty, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(MenuItemButton).evaluate().isNotEmpty, isFalse);
        expect(selected, isEmpty);

        await tester.tap(find.text('선택해주세요'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Second option'));
        await tester.pumpAndSettle();
        expect(find.byType(MenuItemButton).evaluate().isNotEmpty, isFalse);
        expect(selected, [2]);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('multiple selection', () {
    testWidgets('multiple select keeps menu open and toggles existing values', (
      tester,
    ) async {
      final changes = <Set<int>>[];
      await tester.pumpWidget(
        koreanAppNarrow(
          SeedSelect<int>(
            multiple: true,
            onValuesChanged: changes.add,
            groups: const [
              SeedSelectGroup(
                items: [
                  SeedSelectItem(value: 1, label: 'Apple'),
                  SeedSelectItem(value: 2, label: 'Pear'),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('선택해주세요'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apple'));
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton).evaluate().isNotEmpty, isTrue);
      await tester.tap(find.text('Pear'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(MenuItemButton).first,
          matching: find.text('Apple'),
        ),
      );
      await tester.pumpAndSettle();
      expect(changes, [
        {1},
        {1, 2},
        {2},
      ]);
    });
  });

  group('search text and unresolved values', () {
    testWidgets(
      'select searches independent text and keeps unresolved values',
      (tester) async {
        final groups = ValueNotifier<List<SeedSelectGroup<String>>>([]);
        final selection = <List<String>>[];
        addTearDown(groups.dispose);
        await tester.pumpWidget(
          seedAppTopLeft(
            SizedBox(
              width: 250,
              child: ValueListenableBuilder(
                valueListenable: groups,
                builder: (_, options, _) => SeedSelect<String>(
                  groups: options,
                  multiple: true,
                  defaultValue: const ['missing'],
                  formatSelectedValue: (items) => items
                      .map(
                        (entry) =>
                            entry.item?.textValue ??
                            'Waiting for ${entry.value}',
                      )
                      .join(', '),
                  onValueChange: selection.add,
                ),
              ),
            ),
          ),
        );
        expect(find.text('Waiting for missing'), findsOneWidget);

        groups.value = const [
          SeedSelectGroup(
            items: [
              SeedSelectItem(
                value: 'missing',
                label: 'Loaded',
                textValue: 'Resolved',
              ),
              SeedSelectItem(
                value: 'pear',
                label: 'Pear',
                textValue: 'Fruit',
                typeaheadLabel: 'z',
              ),
            ],
          ),
        ];
        await tester.pumpAndSettle();
        expect(find.text('Resolved'), findsOneWidget);
        await tester.tap(find.byType(SeedInputButton));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(selection, [
          ['missing', 'pear'],
        ]);
      },
    );

    testWidgets('a resolved empty label does not display the placeholder', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppTopLeft(
          const SizedBox(
            width: 250,
            child: SeedSelect<String>(
              placeholder: 'Choose',
              defaultValue: ['value'],
              groups: [
                SeedSelectGroup(
                  items: [
                    SeedSelectItem(
                      value: 'value',
                      label: 'Visible option',
                      textValue: '',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('Choose'), findsNothing);
      await tester.tap(find.byType(SeedInputButton));
      await tester.pumpAndSettle();
      expect(find.text('Visible option'), findsOneWidget);
    });
  });

  testWidgets('disabled Select keeps its invalid outline', (tester) async {
    await tester.pumpWidget(
      seedAppNarrow(
        const SeedSelect<int>(
          enabled: false,
          invalid: true,
          placeholder: 'Choose',
          groups: [
            SeedSelectGroup(items: [SeedSelectItem(value: 1, label: 'One')]),
          ],
        ),
      ),
    );
    final trigger = find.byType(SeedInputButton);
    final colors = tester.element(trigger).seedColor;
    final surface = tester.widget<AnimatedContainer>(
      find.descendant(of: trigger, matching: find.byType(AnimatedContainer)),
    );
    final decoration = surface.decoration! as BoxDecoration;
    expect(decoration.color, colors.bg.disabled);
    final outlines = tester.widgetList<DecoratedBox>(
      find.descendant(of: trigger, matching: find.byType(DecoratedBox)),
    );
    expect(
      outlines
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .map((decoration) => decoration.border),
      contains(Border.all(color: colors.stroke.criticalSolid, width: 2)),
    );
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    expect(find.text('One'), findsNothing);
  });

  group('option label semantics', () {
    testWidgets(
      'uses the option label only when custom content has no semantic name',
      (tester) async {
        final changes = <List<int>>[];
        await tester.pumpWidget(
          seedAppCentered(
            SeedSelect<int>(
              open: true,
              multiple: true,
              defaultValue: const [1],
              onValueChange: changes.add,
              groups: const [
                SeedSelectGroup(
                  items: [
                    SeedSelectItem(
                      value: 1,
                      label: 'Fallback',
                      textValue: 'Trigger',
                      typeaheadLabel: 'Search',
                      description: 'Details',
                      labelWidget: ExcludeSemantics(child: Text('Decorative')),
                    ),
                    SeedSelectItem(
                      value: 2,
                      label: 'Unused',
                      description: 'Second',
                      labelWidget: Padding(
                        padding: EdgeInsets.all(2),
                        child: Text('Custom'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        final row = tester
            .getSemantics(find.text('Details'))
            .getSemanticsData();
        expect(row.label.split('\n'), ['Fallback', 'Details']);
        final selected = tester.getSemantics(
          find.ancestor(
            of: find.text('Details'),
            matching: find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.selected == true,
            ),
          ),
        );
        expect(
          selected.getSemanticsData().flagsCollection.isSelected,
          ui.Tristate.isTrue,
        );
        expect(row.hasAction(SemanticsAction.tap), isTrue);
        final other = tester.getSemantics(find.text('Second'));
        expect(other.getSemanticsData().label.split('\n'), [
          'Custom',
          'Second',
        ]);
        tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
          other.id,
          SemanticsAction.tap,
        );
        await tester.pump();
        expect(changes, [
          [1, 2],
        ]);
      },
    );

    testWidgets('updates nested semantic names without rebuilding Select', (
      tester,
    ) async {
      final name = ValueNotifier('');
      addTearDown(name.dispose);
      await tester.pumpWidget(
        seedAppCentered(
          SeedSelect<int>(
            open: true,
            groups: [
              SeedSelectGroup(
                items: [
                  SeedSelectItem(
                    value: 1,
                    label: 'Fallback',
                    description: 'Details',
                    labelWidget: ValueListenableBuilder<String>(
                      valueListenable: name,
                      builder: (_, value, _) => Semantics(
                        container: true,
                        explicitChildNodes: true,
                        child: Semantics(
                          container: true,
                          label: value,
                          image: true,
                          child: const SizedBox.square(dimension: 20),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final value in ['', 'Thumbnail', '']) {
        name.value = value;
        await tester.pumpAndSettle();
        final label = tester
            .getSemantics(find.text('Details'))
            .getSemanticsData()
            .label;
        expect(label.split('\n'), [
          value.isEmpty ? 'Fallback' : value,
          'Details',
        ]);
      }
    });
  });
}
