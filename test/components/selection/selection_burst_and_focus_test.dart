import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  for (final nativeGroup in [false, true]) {
    final groupName = nativeGroup ? 'Flutter RadioGroup' : 'SeedRadioGroup';
    testWidgets('$groupName has one Tab stop when its selection is disabled', (
      tester,
    ) async {
      final before = FocusNode();
      final first = FocusNode();
      final second = FocusNode();
      final third = FocusNode();
      final after = FocusNode();
      for (final node in [before, first, second, third, after]) {
        addTearDown(node.dispose);
      }
      final proposals = <String?>[];
      var selectionEnabled = false;
      var thirdEnabled = true;
      late StateSetter update;
      await tester.pumpWidget(
        seedAppCentered(
          StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              final radios = Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SeedRadio(
                    value: 'a',
                    label: 'A',
                    enabled: selectionEnabled,
                    focusNode: first,
                  ),
                  SeedRadio(value: 'b', label: 'B', focusNode: second),
                  SeedRadio(
                    value: 'c',
                    label: 'C',
                    enabled: thirdEnabled,
                    focusNode: third,
                  ),
                ],
              );
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SeedButton(
                    label: 'Before',
                    focusNode: before,
                    onPressed: () {},
                  ),
                  if (nativeGroup)
                    RadioGroup<String>(
                      groupValue: 'a',
                      onChanged: proposals.add,
                      child: radios,
                    )
                  else
                    SeedRadioGroup<String>(
                      value: 'a',
                      onValueChange: proposals.add,
                      child: radios,
                    ),
                  SeedButton(
                    label: 'After',
                    focusNode: after,
                    onPressed: () {},
                  ),
                ],
              );
            },
          ),
        ),
      );
      Future<void> tab({bool reverse = false}) async {
        if (reverse) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        if (reverse) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
      }

      before.requestFocus();
      await tester.pump();
      await tab();
      expect(second.hasPrimaryFocus, isTrue);
      expect(proposals, isEmpty);
      final selected = tester.getSemantics(
        find.widgetWithText(SeedRadio<String>, 'A'),
      );
      expect(
        selected.getSemanticsData().flagsCollection.isChecked,
        CheckedState.isTrue,
      );
      expect(
        selected.getSemanticsData().flagsCollection.isEnabled,
        Tristate.isFalse,
      );
      await tab();
      expect(after.hasPrimaryFocus, isTrue);
      await tab(reverse: true);
      expect(second.hasPrimaryFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(third.hasPrimaryFocus, isTrue);
      expect(proposals, ['c']);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(second.hasPrimaryFocus, isTrue);
      expect(proposals, ['c', 'b']);

      await tab(reverse: true);
      expect(before.hasPrimaryFocus, isTrue);
      update(() => selectionEnabled = true);
      await tester.pump();
      await tab();
      expect(first.hasPrimaryFocus, isTrue);
      await tab();
      expect(after.hasPrimaryFocus, isTrue);
      update(() {
        selectionEnabled = false;
        thirdEnabled = false;
      });
      await tester.pump();
      await tab(reverse: true);
      expect(second.hasPrimaryFocus, isTrue);
      expect(proposals, ['c', 'b']);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(proposals, ['c', 'b', 'b']);
    });
  }

  for (final control in ['Checkbox', 'Switch']) {
    for (final externalNode in [false, true]) {
      testWidgets(
        '$control keeps ${externalNode ? 'external' : 'default'} focus during validation',
        (tester) async {
          final node = externalNode ? FocusNode() : null;
          if (node != null) addTearDown(node.dispose);
          const key = ValueKey('validated control');
          final calls = <bool>[];
          Future<void> show({
            bool invalid = false,
            bool required = false,
          }) async {
            await tester.pumpWidget(
              seedAppCentered(
                control == 'Checkbox'
                    ? SeedCheckbox(
                        key: key,
                        label: control,
                        focusNode: node,
                        invalid: invalid,
                        required: required,
                        onCheckedChange: calls.add,
                      )
                    : SeedSwitch(
                        key: key,
                        label: control,
                        focusNode: node,
                        invalid: invalid,
                        required: required,
                        onCheckedChange: calls.add,
                      ),
              ),
            );
          }

          await show();
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          final focus = FocusManager.instance.primaryFocus!;
          if (node != null) expect(focus, same(node));
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pump();
          expect(calls, [true]);

          for (final (invalid, required) in [
            (false, true),
            (false, false),
            (true, false),
            (false, true),
            (false, false),
          ]) {
            await show(invalid: invalid, required: required);
            expect(FocusManager.instance.primaryFocus, same(focus));
            final semantics = tester
                .getSemantics(find.byKey(key))
                .getSemanticsData();
            expect(
              semantics.validationResult,
              invalid
                  ? SemanticsValidationResult.invalid
                  : SemanticsValidationResult.none,
            );
            expect(
              semantics.flagsCollection.isRequired,
              required ? Tristate.isTrue : Tristate.none,
            );
            final focusControl = find.descendant(
              of: find.byKey(key),
              matching: find.byType(SeedPressable),
            );
            expect(
              tester
                  .getSemantics(focusControl)
                  .getSemanticsData()
                  .flagsCollection
                  .isFocused,
              Tristate.isTrue,
            );
            final previous = calls.last;
            final count = calls.length;
            await tester.sendKeyEvent(LogicalKeyboardKey.space);
            await tester.pump();
            expect(calls, hasLength(count + 1));
            expect(calls.last, !previous);
          }
        },
      );
    }
  }

  const label = 'Toggle';
  const key = ValueKey('selection control');
  for (final control in [
    'Checkbox',
    'ToggleButton',
    'SelectBox',
    'Collapsible',
    'Switch',
    'ReactionButton',
  ]) {
    Widget buildControl(bool? value, ValueChanged<bool> onChange) =>
        switch (control) {
          'Checkbox' => SeedCheckbox(
            key: key,
            label: label,
            checked: value,
            onCheckedChange: onChange,
          ),
          'ToggleButton' => SeedToggleButton(
            key: key,
            label: label,
            pressed: value,
            onPressedChange: onChange,
          ),
          'SelectBox' => SeedSelectBox(
            key: key,
            title: label,
            checked: value,
            onCheckedChange: onChange,
          ),
          'Collapsible' => SeedCollapsible(
            open: value,
            onOpenChange: onChange,
            child: const SeedCollapsibleTrigger(key: key, child: Text(label)),
          ),
          'Switch' => SeedSwitch(
            key: key,
            label: label,
            checked: value,
            onCheckedChange: onChange,
          ),
          _ => SeedReactionButton(
            key: key,
            label: label,
            pressed: value,
            onPressedChange: onChange,
          ),
        };

    for (final controlled in [false, true]) {
      testWidgets(
        '$control handles two ${controlled ? 'controlled' : 'uncontrolled'} activations before rebuilding',
        (tester) async {
          final calls = <bool>[];
          await tester.pumpWidget(
            seedAppCentered(buildControl(controlled ? false : null, calls.add)),
          );
          bool active() {
            final flags = tester
                .getSemantics(find.byKey(key))
                .getSemanticsData()
                .flagsCollection;
            return switch (control) {
              'Collapsible' => flags.isExpanded == Tristate.isTrue,
              'ToggleButton' ||
              'Switch' ||
              'ReactionButton' => flags.isToggled == Tristate.isTrue,
              _ => flags.isChecked == CheckedState.isTrue,
            };
          }

          expect(active(), isFalse);
          await tester.tap(find.text(label));
          await tester.tap(find.text(label));
          expect(calls, controlled ? [true, true] : [true, false]);
          await tester.pumpAndSettle();
          expect(active(), isFalse);
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
          expect(calls.last, isTrue);
          expect(active(), !controlled);
        },
      );
    }
  }
}
