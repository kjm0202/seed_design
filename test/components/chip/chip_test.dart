import 'dart:ui' show CheckedState;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  testWidgets('toggle uses Space while a button chip accepts Enter', (
    tester,
  ) async {
    final events = <String>[];
    await tester.pumpWidget(
      seedAppCentered(
        Column(
          children: [
            SeedChip(
              label: 'Toggle',
              onCheckedChange: (value) => events.add('$value'),
            ),
            SeedChip(label: 'Button', onPressed: () => events.add('button')),
          ],
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.numpadEnter);
    expect(events, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(events, ['true', 'button']);
  });

  testWidgets('required changes preserve prefix state and delete focus', (
    tester,
  ) async {
    var deletes = 0;
    Future<void> show(bool required) async {
      await tester.pumpWidget(
        seedAppCentered(
          SeedChip(
            label: 'Tag',
            semanticsLabel: 'Named tag',
            checked: true,
            required: required,
            prefix: StatefulBuilder(
              builder: (_, _) => const SizedBox.square(dimension: 8),
            ),
            onDeleted: () => deletes++,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(false);
    final prefix = tester.state(
      find.descendant(
        of: find.byType(SeedChip),
        matching: find.byType(StatefulBuilder),
      ),
    );
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
    }
    final deleteFocus = FocusManager.instance.primaryFocus;
    for (final required in [true, false]) {
      await show(required);
      expect(
        tester.state(
          find.descendant(
            of: find.byType(SeedChip),
            matching: find.byType(StatefulBuilder),
          ),
        ),
        same(prefix),
      );
      expect(FocusManager.instance.primaryFocus, same(deleteFocus));
      expect(
        tester
            .getSemantics(find.byType(SeedPressable).first)
            .flagsCollection
            .isRequired
            .toBoolOrNull(),
        required ? true : null,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
    }
    expect(deletes, 2);
  });

  testWidgets('mixed semantics preserve the underlying checked proposal', (
    tester,
  ) async {
    final changes = <bool>[];
    for (final checked in [true, false]) {
      await tester.pumpWidget(
        seedAppCentered(
          SeedChip(
            label: 'Partial',
            semanticsLabel: 'Partial selection',
            checked: checked,
            indeterminate: true,
            required: true,
            onCheckedChange: changes.add,
          ),
        ),
      );
      final node = tester.getSemantics(find.byType(SeedPressable));
      expect(node.label, 'Partial selection');
      expect(node.flagsCollection.isChecked, CheckedState.mixed);
      expect(node.flagsCollection.isRequired.toBoolOrNull(), true);
      await tester.tap(find.text('Partial'));
      await tester.pumpAndSettle();
    }
    expect(changes, [false, true]);
  });

  testWidgets(
    'equal nullable chip values retain separate focus nodes by occurrence',
    (tester) async {
      final presses = <String>[];
      Future<void> show(List<String> labels) async {
        await tester.pumpWidget(
          seedAppCentered(
            SeedChipRadioGroup<Object?>(
              value: 1,
              options: [
                for (final label in labels)
                  SeedChipOption<Object?>(
                    value: label == 'One'
                        ? 1
                        : label == 'Text'
                        ? '1'
                        : null,
                    label: label,
                    onPressed: () => presses.add(label),
                  ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      List<FocusNode> nodes() => tester
          .widgetList<SeedChip>(find.byType(SeedChip))
          .map((chip) => chip.focusNode!)
          .toList();
      await show(['One', 'First', 'Text', 'Second']);
      final before = nodes();
      expect(before.toSet(), hasLength(4));
      before.last.requestFocus();
      await tester.pumpAndSettle();
      await show(['First', 'Second', 'Text', 'One']);
      expect(nodes(), [before[1], before[3], before[2], before[0]]);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(presses, ['Second']);
    },
  );

  testWidgets('disabled fieldset blocks chip and radio presses', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      seedAppCentered(
        SeedFieldset(
          enabled: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SeedChip(
                label: 'Toggle',
                defaultChecked: false,
                onPressed: () => taps++,
              ),
              SeedChipRadioGroup<int>(
                options: const [
                  SeedChipOption(value: 0, label: 'Zero'),
                  SeedChipOption(value: 1, label: 'One'),
                ],
                onValueChange: (_) => taps++,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Toggle'));
    await tester.tap(find.text('One'));
    expect(taps, 0);
    expect(
      tester
          .getSemantics(find.byType(SeedChipRadioGroup<int>))
          .flagsCollection
          .isEnabled
          .toBoolOrNull(),
      false,
    );
  });
  testWidgets('horizontal scrolling allows a full single line chip label', (
    tester,
  ) async {
    const text = 'A chip label longer than its viewport';
    await tester.pumpWidget(
      seedAppSized(
        const SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SeedChip(label: text),
        ),
        width: 120,
      ),
    );
    expect(tester.getSize(find.text(text)).width, greaterThan(120));
    expect(tester.getSemantics(find.byType(SeedChip)).label, text);
  });

  testWidgets(
    'controlled toggle falls back to onPressed without changing state',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        seedAppCentered(
          SeedChip(
            label: 'Agree',
            checked: true,
            required: true,
            invalid: true,
            onPressed: () => taps++,
          ),
        ),
      );
      await tester.tap(find.text('Agree'));
      await tester.pump();
      expect(taps, 1);
      final data = tester
          .getSemantics(find.byType(SeedPressable))
          .getSemanticsData();
      expect(data.flagsCollection.isRequired.toBoolOrNull(), true);
      expect(data.validationResult, SemanticsValidationResult.invalid);
      expect(
        tester
            .getSemantics(find.byType(SeedPressable))
            .flagsCollection
            .isChecked,
        CheckedState.isTrue,
      );
    },
  );

  testWidgets(
    'icon radio items keep their name and report repeat presses independently',
    (tester) async {
      final calls = <String>[];
      Future<void> show(bool enabled) => tester.pumpWidget(
        seedAppCentered(
          SeedChipRadioGroup<int>(
            value: 1,
            semanticsLabel: 'Timer',
            enabled: enabled,
            invalid: true,
            onValueChange: (value) => calls.add('select $value'),
            options: [
              SeedChipOption.iconOnly(
                value: 1,
                icon: const Icon(Icons.timer),
                semanticsLabel: 'Three seconds',
                onPressed: () => calls.add('timer'),
              ),
              SeedChipOption(
                value: 2,
                label: 'Ten',
                suffix: const Icon(Icons.arrow_forward),
                onPressed: () => calls.add('ten'),
              ),
            ],
          ),
        ),
      );
      await show(true);
      final timer = find.bySemanticsLabel('Three seconds');
      final node = tester.getSemantics(timer);
      expect(node.flagsCollection.isInMutuallyExclusiveGroup, true);
      expect(node.flagsCollection.isChecked, CheckedState.isTrue);
      expect(tester.getSize(find.byType(SeedChip).first).aspectRatio, 1);
      await tester.tap(timer);
      await tester.tap(find.byIcon(Icons.arrow_forward));
      await tester.tap(find.text('Ten'));
      await tester.pump();
      expect(calls, ['timer', 'ten', 'select 2', 'ten', 'select 2']);
      expect(
        tester.getSemantics(timer).flagsCollection.isChecked,
        CheckedState.isTrue,
      );
      await show(false);
      final group = tester
          .getSemantics(find.byType(SeedChipRadioGroup<int>))
          .getSemanticsData();
      expect(group.flagsCollection.isEnabled.toBoolOrNull(), false);
      expect(group.hint, kIsWeb ? 'Disabled' : '');
      expect(group.validationResult, SemanticsValidationResult.invalid);
      await tester.tap(find.text('Ten'));
      expect(calls, hasLength(5));
    },
  );

  group('Layout', () {
    for (final direction in TextDirection.values) {
      for (final variant in [
        SeedChipVariant.solid,
        SeedChipVariant.outlineStrong,
      ]) {
        testWidgets(
          'avatar and label insets in ${direction.name} ${variant.name}',
          (tester) async {
            const chipKey = ValueKey('chip');
            const avatarKey = ValueKey('avatar');
            await tester.pumpWidget(
              seedAppCentered(
                Directionality(
                  textDirection: direction,
                  child: SeedChip(
                    key: chipKey,
                    label: 'Topic',
                    prefixAvatar: const ColoredBox(
                      key: avatarKey,
                      color: Color(0xFF000000),
                    ),
                    variant: variant,
                  ),
                ),
              ),
            );

            final chip = tester.getRect(find.byKey(chipKey));
            final avatar = tester.getRect(find.byKey(avatarKey));
            final label = tester.getRect(find.text('Topic'));
            final rtl = direction == TextDirection.rtl;
            final leadingInset = rtl
                ? chip.right - avatar.right
                : avatar.left - chip.left;
            final trailingInset = rtl
                ? label.left - chip.left
                : chip.right - label.right;
            expect([leadingInset, trailingInset], [8, 14]);
          },
        );
      }
    }
  });

  group('Selection', () {
    for (final iconOnly in [false, true]) {
      final presentation = iconOnly ? 'Icon-only' : 'Labeled';
      for (final controlled in [false, true]) {
        final mode = controlled ? 'controlled' : 'uncontrolled';
        testWidgets(
          '$presentation $mode chips handle two taps before a rebuild',
          (tester) async {
            final calls = <bool>[];
            final checked = controlled ? false : null;
            await tester.pumpWidget(
              seedAppCentered(
                iconOnly
                    ? SeedChip.iconOnly(
                        icon: const Icon(Icons.add),
                        semanticsLabel: 'Topic',
                        checked: checked,
                        defaultChecked: controlled ? null : false,
                        onCheckedChange: calls.add,
                      )
                    : SeedChip(
                        label: 'Topic',
                        checked: checked,
                        defaultChecked: controlled ? null : false,
                        onCheckedChange: calls.add,
                      ),
              ),
            );

            final target = iconOnly
                ? find.byIcon(Icons.add)
                : find.text('Topic');
            CheckedState checkedState() => tester
                .getSemantics(find.bySemanticsLabel('Topic'))
                .flagsCollection
                .isChecked;
            expect(checkedState(), CheckedState.isFalse);
            await tester.tap(target);
            await tester.tap(target);
            expect(calls, controlled ? [true, true] : [true, false]);
            await tester.pumpAndSettle();
            expect(checkedState(), CheckedState.isFalse);

            await tester.tap(target);
            await tester.pumpAndSettle();
            expect(
              calls,
              controlled ? [true, true, true] : [true, false, true],
            );
            expect(
              checkedState(),
              controlled ? CheckedState.isFalse : CheckedState.isTrue,
            );
          },
        );
      }
    }
  });

  group('Semantics', () {
    for (final toggle in [false, true]) {
      final type = toggle ? 'toggle' : 'action';
      testWidgets(
        'deletable $type chips expose separate main and delete actions',
        (tester) async {
          final calls = <String>[];
          Widget chip({bool enabled = true}) => seedAppCentered(
            SeedChip(
              label: 'Topic',
              semanticsLabel: 'Topic filter',
              prefix: const Icon(
                Icons.add,
                semanticLabel: 'Prefix description',
              ),
              defaultChecked: toggle ? false : null,
              onCheckedChange: toggle
                  ? (checked) => calls.add('checked $checked')
                  : null,
              onPressed: () => calls.add('main'),
              onDeleted: () => calls.add('delete'),
              enabled: enabled,
            ),
          );
          await tester.pumpWidget(chip());

          final main = find.bySemanticsLabel('Topic filter');
          final delete = find.bySemanticsLabel('Delete Topic');
          expect(main, findsOneWidget);
          expect(delete, findsOneWidget);
          expect(find.bySemanticsLabel('Prefix description'), findsNothing);
          final mainNode = tester.getSemantics(main);
          final deleteNode = tester.getSemantics(delete);
          expect(mainNode.id, isNot(deleteNode.id));
          expect(mainNode.flagsCollection.isButton, !toggle);
          expect(
            mainNode.flagsCollection.isChecked,
            toggle ? CheckedState.isFalse : CheckedState.none,
          );
          expect(deleteNode.flagsCollection.isButton, isTrue);
          expect(
            mainNode.getSemanticsData().hasAction(SemanticsAction.tap),
            isTrue,
          );
          expect(
            deleteNode.getSemanticsData().hasAction(SemanticsAction.tap),
            isTrue,
          );

          deleteNode.owner!.performAction(deleteNode.id, SemanticsAction.tap);
          await tester.pump();
          expect(calls, ['delete']);
          mainNode.owner!.performAction(mainNode.id, SemanticsAction.tap);
          await tester.pumpAndSettle();
          expect(calls, ['delete', toggle ? 'checked true' : 'main']);
          if (toggle) {
            expect(
              tester.getSemantics(main).flagsCollection.isChecked,
              CheckedState.isTrue,
            );
          }

          calls.clear();
          await tester.tap(find.byIcon(Icons.close_rounded));
          await tester.pumpAndSettle();
          expect(calls, ['delete']);
          await tester.tap(find.text('Topic'));
          await tester.pumpAndSettle();
          expect(calls, ['delete', toggle ? 'checked false' : 'main']);

          await tester.pumpWidget(chip(enabled: false));
          for (final target in [main, delete]) {
            expect(
              tester
                  .getSemantics(target)
                  .getSemanticsData()
                  .hasAction(SemanticsAction.tap),
              isFalse,
            );
          }
        },
      );
    }

    testWidgets(
      'action chips expose button semantics and toggle chips expose checked state',
      (tester) async {
        await tester.pumpWidget(
          seedAppCentered(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SeedChip(label: 'Filter', defaultChecked: false),
                SeedChip(label: 'Action', onPressed: () {}),
              ],
            ),
          ),
        );
        final toggle = find.bySemanticsLabel('Filter');
        final flags = tester.getSemantics(toggle).flagsCollection;
        expect(flags.isButton, isFalse);
        expect(flags.isChecked, CheckedState.isFalse);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(toggle).flagsCollection.isChecked,
          CheckedState.isTrue,
        );
        expect(
          tester
              .getSemantics(find.bySemanticsLabel('Action'))
              .flagsCollection
              .isButton,
          isTrue,
        );
      },
    );
  });
}
