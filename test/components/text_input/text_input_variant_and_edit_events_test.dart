import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _host(Widget child) => MaterialApp(
  theme: SeedThemeData.light().toThemeData(),
  home: Scaffold(
    body: Center(child: SizedBox(width: 320, child: child)),
  ),
);

Finder get _editor => find.byType(EditableText);

Finder _deleteChip(String label, [int occurrence = 0]) => find.descendant(
  of: find
      .byWidgetPredicate(
        (widget) => widget is SeedChip && widget.label == label,
      )
      .at(occurrence),
  matching: find.byIcon(Icons.close_rounded),
);

void main() {
  testWidgets('variant changes preserve the live editor and selection', (
    tester,
  ) async {
    const value = 'a typed draft';
    const selection = TextSelection(baseOffset: 2, extentOffset: 7);
    final variant = ValueNotifier(SeedTextInputVariant.outline);
    addTearDown(variant.dispose);
    await tester.pumpWidget(
      _host(
        ValueListenableBuilder(
          valueListenable: variant,
          builder: (context, value, child) => SeedTextInput(variant: value),
        ),
      ),
    );
    await tester.enterText(_editor, value);
    final state = tester.state<EditableTextState>(_editor);
    final controller = state.widget.controller;
    controller.selection = selection;
    await tester.pumpAndSettle();

    for (final next in [
      SeedTextInputVariant.underline,
      SeedTextInputVariant.outline,
    ]) {
      variant.value = next;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      expect(tester.takeException(), isNull);
      expect(tester.state<EditableTextState>(_editor), same(state));
      expect(state.widget.controller, same(controller));
      expect(state.widget.focusNode.hasFocus, isTrue);
      expect(controller.text, value);
      expect(controller.selection, selection);
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('disabled underline keeps a transparent surface', (tester) async {
    Future<Color?> fill(SeedTextInputVariant variant, bool enabled) async {
      await tester.pumpWidget(
        _host(SeedTextInput(variant: variant, enabled: enabled)),
      );
      await tester.pumpAndSettle();
      final surface = find.descendant(
        of: find.byType(SeedTextInput),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).border != null,
        ),
      );
      return (tester.widget<DecoratedBox>(surface).decoration as BoxDecoration)
          .color;
    }

    expect(
      await fill(SeedTextInputVariant.underline, true),
      const Color(0x00000000),
    );
    expect(
      await fill(SeedTextInputVariant.underline, false),
      const Color(0x00000000),
    );
    expect(
      await fill(SeedTextInputVariant.outline, false),
      const Color(0xFFF3F4F5),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('fixed textareas scroll without losing the multiline editor', (
    tester,
  ) async {
    const text = 'one\ntwo\nthree\nfour\nfive\nsix\nseven';
    for (final composed in [false, true]) {
      Future<void> pump(bool resize) => tester.pumpWidget(
        _host(
          composed
              ? SeedTextField.textarea(autoResize: resize)
              : SeedTextInput.textarea(autoResize: resize),
        ),
      );
      await pump(false);
      final input = find.byType(SeedTextInput);
      final height = tester.getSize(input).height;
      await tester.enterText(_editor, text);
      await tester.pumpAndSettle();
      expect(tester.getSize(input).height, height);
      final state = tester.state<EditableTextState>(_editor);
      expect(state.widget.controller.text, text);
      final scrollable = find.descendant(
        of: _editor,
        matching: find.byType(Scrollable),
      );
      expect(
        tester.state<ScrollableState>(scrollable).position.maxScrollExtent,
        greaterThan(0),
      );
      await pump(true);
      await tester.pumpAndSettle();
      expect(tester.state<EditableTextState>(_editor), same(state));
      expect(tester.getSize(input).height, greaterThan(height));
    }
  });

  testWidgets('auto-expanding textareas grow and scroll at maxLines', (
    tester,
  ) async {
    const contents = <String>[
      'one',
      'two',
      'three',
      'four',
      'five',
      'six',
      'seven',
    ];
    for (final field in [false, true]) {
      final input = field
          ? const SeedTextField.textarea(key: ValueKey('field'), maxLines: 2)
          : const SeedTextInput.textarea(key: ValueKey('input'), maxLines: 2);
      await tester.pumpWidget(_host(input));
      await tester.enterText(_editor, contents.first);
      await tester.pumpAndSettle();
      final singleLineHeight = tester.getSize(_editor).height;
      await tester.enterText(_editor, contents.take(2).join('\n'));
      await tester.pumpAndSettle();
      final twoLineHeight = tester.getSize(_editor).height;
      expect(twoLineHeight, greaterThan(singleLineHeight));

      final text = contents.join('\n');
      await tester.enterText(_editor, text);
      await tester.pumpAndSettle();
      final editable = tester.widget<EditableText>(_editor);
      expect(editable.maxLines, 2);
      expect(editable.controller.text, text);
      expect(tester.getSize(_editor).height, twoLineHeight);
      final scrollable = find.descendant(
        of: _editor,
        matching: find.byType(Scrollable),
      );
      final position = tester.state<ScrollableState>(scrollable).position;
      expect(position.maxScrollExtent, greaterThan(0));
    }
  });

  testWidgets('default autoResize calls still grow past one line', (
    tester,
  ) async {
    const text = 'one\ntwo\nthree';
    const input = SeedTextInput(
      autoResize: true,
      minLines: 2,
      defaultValue: text,
    );
    const field = SeedTextField(
      autoResize: true,
      minLines: 2,
      defaultValue: text,
    );
    expect(input.maxLines, 1);
    expect(field.maxLines, 1);
    for (final widget in [input, field]) {
      await tester.pumpWidget(_host(widget));
      final editable = tester.widget<EditableText>(_editor);
      expect(editable.maxLines, isNull);
      expect(editable.minLines, 2);
      expect(editable.controller.text, text);
    }
  });

  testWidgets('an explicit maximum bounds the auto-resize minimum', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(const SeedTextField.textarea(maxLines: 1, minLines: 2)),
    );
    final editable = tester.widget<EditableText>(_editor);
    expect(editable.maxLines, 1);
    expect(editable.minLines, 1);
    expect(tester.takeException(), isNull);
  });

  for (final search in [true, false]) {
    testWidgets(
      '${search ? 'SearchInput' : 'TextInput'} restores value after a callback error',
      (tester) async {
        final error = StateError('consumer failed');
        final changes = <String>[];
        void reject(String value) {
          changes.add(value);
          throw error;
        }

        await tester.pumpWidget(
          _host(
            search
                ? SeedSearchInput(value: 'parent', onValueChange: reject)
                : SeedTextInput(
                    value: 'parent',
                    onValueChange: (change) => reject(change.value),
                  ),
          ),
        );
        await tester.enterText(_editor, 'draft');
        expect(tester.takeException(), same(error));
        await tester.pump();
        await tester.pump();
        final controller = tester.widget<EditableText>(_editor).controller;
        expect(controller.text, 'parent');
        expect(controller.selection, const TextSelection.collapsed(offset: 6));
        expect(changes, ['draft']);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('SearchInput clear retains focus after a callback error', (
    tester,
  ) async {
    final error = StateError('consumer failed to clear');
    final changes = <String>[];
    await tester.pumpWidget(
      _host(
        SeedSearchInput(
          value: 'parent',
          onValueChange: (value) {
            changes.add(value);
            throw error;
          },
        ),
      ),
    );
    await tester.showKeyboard(_editor);
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Clear'));
    expect(tester.takeException(), same(error));
    await tester.pumpAndSettle();
    final editable = tester.widget<EditableText>(_editor);
    expect(editable.controller.text, 'parent');
    expect(editable.focusNode.hasFocus, isTrue);
    expect(changes, ['']);
  });

  testWidgets('repeated deletion of the same rendered chip is ignored', (
    tester,
  ) async {
    final changes = <List<String>>[];
    await tester.pumpWidget(
      _host(
        SeedFieldButton(
          defaultValues: const ['A', 'B'],
          onValuesChange: changes.add,
        ),
      ),
    );
    final deleteB = _deleteChip('B');
    await tester.tap(deleteB);
    expect(deleteB, findsOneWidget);
    await tester.tap(deleteB);
    expect(tester.takeException(), isNull);
    expect(changes, [
      ['A'],
    ]);
    await tester.pumpAndSettle();
    expect(find.text('B'), findsNothing);
    expect(find.text('A'), findsOneWidget);
  });

  testWidgets('duplicate labels keep their individual delete targets', (
    tester,
  ) async {
    final changes = <List<String>>[];
    await tester.pumpWidget(
      _host(
        SeedFieldButton(
          defaultValues: const ['A', 'B', 'A', 'C'],
          onValuesChanged: changes.add,
        ),
      ),
    );
    await tester.tap(_deleteChip('A', 1));
    await tester.tap(_deleteChip('A', 1));
    await tester.tap(_deleteChip('C'));
    expect(tester.takeException(), isNull);
    expect(changes, [
      ['A', 'B', 'C'],
      ['A', 'B'],
    ]);
    expect(() => changes.first.add('D'), throwsUnsupportedError);
    await tester.pumpAndSettle();
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    expect(find.text('C'), findsNothing);
  });

  testWidgets('a controlled chip follows the parent list on rebuild', (
    tester,
  ) async {
    final values = ValueNotifier<List<String>>(const ['A', 'B']);
    addTearDown(values.dispose);
    final changes = <List<String>>[];
    await tester.pumpWidget(
      _host(
        ValueListenableBuilder(
          valueListenable: values,
          builder: (context, value, child) =>
              SeedFieldButton(values: value, onValuesChange: changes.add),
        ),
      ),
    );
    await tester.tap(_deleteChip('B'));
    await tester.pumpAndSettle();
    expect(find.text('B'), findsOneWidget);
    expect(changes, [
      ['A'],
    ]);
    values.value = changes.single;
    await tester.pumpAndSettle();
    expect(find.text('B'), findsNothing);
    await tester.tap(_deleteChip('A'));
    expect(changes.last, isEmpty);
  });
}
