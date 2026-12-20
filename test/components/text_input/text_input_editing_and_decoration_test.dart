import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

Finder get _editor => find.byType(EditableText);

Finder _borderOf(Type type) => find.descendant(
  of: find.byType(type),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).border is Border,
  ),
);

void main() {
  group('Default decoration', () {
    setUpAll(loadSeedTestFonts);
    testWidgets('TextInput has no clear button by default', (tester) async {
      await tester.pumpWidget(
        fontApp(
          const SizedBox(width: 300, child: SeedTextInput(defaultValue: 'abc')),
        ),
      );
      expect(find.byIcon(Icons.close_rounded), findsNothing);
    });
  });

  for (final composed in [false, true]) {
    final type = composed ? 'TextField' : 'TextInput';

    testWidgets('mouse clear preserves the active $type client', (
      tester,
    ) async {
      final changes = <String>[];
      await tester.pumpWidget(
        seedAppSized(
          composed
              ? SeedTextField(clearable: true, onChanged: changes.add)
              : SeedTextInput(clearable: true, onChanged: changes.add),
        ),
      );
      await tester.enterText(_editor, '편집');
      await tester.pump();
      final state = tester.state<EditableTextState>(_editor);
      final focus = state.widget.focusNode;
      expect(focus.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);

      tester.testTextInput.log.clear();
      await tester.tap(
        find.byIcon(Icons.close_rounded),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(state.widget.controller.text, isEmpty);
      expect(tester.state<EditableTextState>(_editor), same(state));
      expect(focus.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(
        tester.testTextInput.log.map((call) => call.method),
        isNot(
          contains(
            anyOf(
              'TextInput.clearClient',
              'TextInput.setClient',
              'TextInput.hide',
            ),
          ),
        ),
      );

      tester.testTextInput.enterText('계속');
      await tester.pump();
      expect(state.widget.controller.text, '계속');
      expect(changes, ['편집', '', '계속']);
    });

    testWidgets('$type invalid changes preserve undo and redo', (tester) async {
      final undo = UndoHistoryController();
      final invalid = ValueNotifier(false);
      addTearDown(undo.dispose);
      addTearDown(invalid.dispose);
      await tester.pumpWidget(
        seedAppSized(
          ValueListenableBuilder(
            valueListenable: invalid,
            builder: (_, value, _) => composed
                ? SeedTextField(
                    errorMessage: value ? 'Invalid value' : null,
                    undoController: undo,
                  )
                : SeedTextInput(invalid: value, undoController: undo),
          ),
        ),
      );
      for (final text in ['a', 'ab']) {
        await tester.enterText(_editor, text);
        await tester.pump(const Duration(milliseconds: 600));
      }
      final state = tester.state<EditableTextState>(_editor);
      expect(undo.value.canUndo, isTrue);

      invalid.value = true;
      await tester.pumpAndSettle();
      expect(tester.state<EditableTextState>(_editor), same(state));
      expect(state.widget.focusNode.hasPrimaryFocus, isTrue);
      expect(undo.value.canUndo, isTrue);
      expect(
        tester.getSemantics(_editor).getSemanticsData().validationResult,
        SemanticsValidationResult.invalid,
      );
      undo.undo();
      await tester.pump();
      expect(state.widget.controller.text, 'a');
      expect(undo.value.canRedo, isTrue);

      invalid.value = false;
      await tester.pumpAndSettle();
      expect(tester.state<EditableTextState>(_editor), same(state));
      expect(state.widget.focusNode.hasPrimaryFocus, isTrue);
      expect(
        tester.getSemantics(_editor).getSemanticsData().validationResult,
        isNot(SemanticsValidationResult.invalid),
      );
      expect(undo.value.canRedo, isTrue);
      undo.redo();
      await tester.pump();
      expect(state.widget.controller.text, 'ab');
    });
  }

  testWidgets(
    'clear preserves outside focus and supports keyboard activation',
    (tester) async {
      final outside = FocusNode();
      final input = FocusNode();
      addTearDown(outside.dispose);
      addTearDown(input.dispose);
      await tester.pumpWidget(
        seedAppSized(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Focus(focusNode: outside, child: const Text('Outside')),
              SeedTextInput(
                focusNode: input,
                clearable: true,
                defaultValue: 'draft',
              ),
            ],
          ),
        ),
      );
      outside.requestFocus();
      await tester.pump();
      final clear = find.byIcon(Icons.close_rounded);
      await tester.tap(clear, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(outside.hasPrimaryFocus, isTrue);
      expect(input.hasFocus, isFalse);
      expect(clear, findsNothing);

      await tester.enterText(_editor, 'draft');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(input.hasFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(_editor).controller.text, isEmpty);
      expect(input.hasPrimaryFocus, isTrue);
    },
  );

  for (final dark in [false, true]) {
    for (final variant in SeedTextInputVariant.values) {
      testWidgets(
        'disabled ${variant.name} retains invalid stroke, dark=$dark',
        (tester) async {
          final theme = dark ? SeedThemeData.dark() : SeedThemeData.light();
          for (final invalid in [false, true]) {
            await tester.pumpWidget(
              themedApp(
                SeedField(
                  invalid: invalid,
                  disabled: true,
                  child: SeedTextInput(variant: variant, defaultValue: 'draft'),
                ),
                theme: theme.toThemeData(),
              ),
            );
            await tester.pumpAndSettle();
            final border = _borderOf(SeedTextInput);
            final colors = tester.element(border).seedColor;
            final decor =
                tester.widget<DecoratedBox>(border).decoration as BoxDecoration;
            final painted = decor.border! as Border;
            final stroke = BorderSide(
              color: invalid
                  ? colors.stroke.criticalSolid
                  : colors.stroke.neutralWeak,
              width: invalid ? 2 : 1,
            );
            expect(
              painted,
              variant == SeedTextInputVariant.outline
                  ? Border.fromBorderSide(stroke)
                  : Border(bottom: stroke),
            );
            expect(
              decor.color,
              variant == SeedTextInputVariant.outline
                  ? colors.bg.disabled
                  : colors.bg.transparent,
            );
            expect(
              tester.widget<EditableText>(_editor).style.color,
              colors.fg.disabled,
            );
          }
        },
      );
    }
  }

  testWidgets('input button fades its error stroke over the base in 100 ms', (
    tester,
  ) async {
    Future<void> show(bool invalid) => tester.pumpWidget(
      seedAppSized(SeedInputButton(value: 'value', invalid: invalid)),
    );
    BorderSide overlay() {
      final box = tester
          .widgetList<DecoratedBox>(_borderOf(SeedInputButton))
          .singleWhere(
            (item) => item.position == DecorationPosition.foreground,
          );
      return ((box.decoration as BoxDecoration).border! as Border).top;
    }

    await show(false);
    final position = tester.getRect(find.text('value'));
    expect(overlay().color.a, 0);
    await show(true);
    await tester.pump(const Duration(milliseconds: 50));
    expect(overlay().width, 2);
    expect(overlay().color.a, inExclusiveRange(0, 1));
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      overlay().color,
      tester
          .element(find.byType(SeedInputButton))
          .seedColor
          .stroke
          .criticalSolid,
    );
    expect(tester.getRect(find.text('value')), position);
    await show(false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(overlay().color.a, 0);
  });

  testWidgets(
    'the disabled InputButton and FieldButton already retain the error stroke',
    (tester) async {
      var activations = 0;
      for (final widget in [
        SeedInputButton(
          enabled: false,
          invalid: true,
          onPressed: () => activations++,
        ),
        SeedFieldButton(
          enabled: false,
          errorMessage: 'Error',
          onPressed: () => activations++,
        ),
      ]) {
        await tester.pumpWidget(seedAppSized(widget));
        await tester.pumpAndSettle();
        final border = _borderOf(SeedInputButton);
        final colors = tester.element(border.first).seedColor;
        final layers = tester.widgetList<DecoratedBox>(border);
        final decor =
            layers
                    .singleWhere(
                      (box) => box.position == DecorationPosition.foreground,
                    )
                    .decoration
                as BoxDecoration;
        final background =
            layers
                    .singleWhere(
                      (box) => box.position == DecorationPosition.background,
                    )
                    .decoration
                as BoxDecoration;
        expect(background.border, Border.all(color: colors.stroke.neutralWeak));
        expect(
          decor.border,
          Border.all(color: colors.stroke.criticalSolid, width: 2),
        );
        expect(background.color, colors.bg.disabled);
        await tester.tap(border.first);
        expect(activations, 0);
      }
    },
  );

  for (final (size, height) in [
    (SeedTextInputSize.large, 56.0),
    (SeedTextInputSize.medium, 46.0),
  ]) {
    testWidgets('${size.name} underline adds padding outside its minimum', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppSized(
          SeedTextInput(
            size: size,
            variant: SeedTextInputVariant.underline,
            defaultValue: 'one',
          ),
        ),
      );
      final box = _borderOf(SeedTextInput);
      expect(tester.getSize(box).height, height);
      await tester.tapAt(tester.getTopLeft(box) + const Offset(5, 3));
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(_editor).focusNode.hasFocus, isTrue);
      expect(tester.getSize(box).height, height);
      expect(
        tester.getCenter(_editor).dy,
        closeTo(tester.getCenter(box).dy, 1),
      );
    });
  }

  for (final (size, minHeight, textInset) in [
    (SeedTextInputSize.large, 110.0, 22.0),
    (SeedTextInputSize.medium, 94.0, 18.0),
  ]) {
    testWidgets('${size.name} underline textarea adds root padding', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppSized(
          SeedTextInput.textarea(
            size: size,
            variant: SeedTextInputVariant.underline,
            defaultValue: 'one',
            maxLines: 2,
          ),
        ),
      );
      final box = _borderOf(SeedTextInput);
      expect(
        (
          tester.getSize(box).height,
          tester.getTopLeft(_editor).dy - tester.getTopLeft(box).dy,
        ),
        (minHeight, textInset),
      );
    });
  }

  for (final variant in SeedTextInputVariant.values) {
    testWidgets('${variant.name} textarea centers all four affixes', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppSized(
          SeedTextField.textarea(
            variant: variant,
            defaultValue: 'one',
            prefixText: 'prefix',
            prefixIcon: const Icon(Icons.star),
            suffixText: 'suffix',
            suffixIcon: const Icon(Icons.info),
          ),
          width: 360,
        ),
      );
      expect(
        tester.getRect(find.byIcon(Icons.star)).right,
        lessThan(tester.getRect(find.text('prefix')).left),
      );
      final box = _borderOf(SeedTextInput);
      for (final text in ['one', 'one\ntwo\nthree\nfour\nfive']) {
        await tester.enterText(_editor, text);
        await tester.pumpAndSettle();
        for (final affix in [
          find.text('prefix'),
          find.byIcon(Icons.star),
          find.text('suffix'),
          find.byIcon(Icons.info),
        ]) {
          expect(
            tester.getCenter(affix).dy,
            closeTo(tester.getCenter(box).dy, 0.001),
          );
        }
      }
    });
  }
}
