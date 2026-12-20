import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsValidationResult;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';

// Consumer-level behavior tests for SeedSegmentedTextInput, mirroring the
// official headless `SegmentedTextInput.test.tsx`. Soft-keyboard input is
// simulated with `testTextInput.updateEditingValue`, the path Android and
// iOS keyboards use, and not only with hardware key events.

Widget _app(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  double textScale = 1,
  double width = 343,
}) => MaterialApp(
  theme: SeedThemeData.light(fontFamily: seedTestFontFamily).toThemeData(),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: Directionality(
          textDirection: direction,
          child: Center(
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    ),
  ),
);

Widget _resident({
  List<String>? value,
  List<String> defaultValue = const [],
  ValueChanged<List<String>>? onValueChange,
  bool readOnly = false,
}) => SeedSegmentedTextInput(
  semanticsLabel: '주민등록번호',
  value: value,
  defaultValue: defaultValue,
  onValueChange: onValueChange,
  readOnly: readOnly,
  children: const [
    SeedSegmentedTextInputSegment(
      semanticsLabel: '앞 6자리',
      length: 6,
      autofillHints: [AutofillHints.birthday],
      placeholder: '생년월일 6자리',
      sizing: SeedSegmentedTextInputSizing.fill,
    ),
    SeedSegmentedTextInputSeparator(child: Text(' - ')),
    SeedSegmentedTextInputSegment(
      semanticsLabel: '뒤 첫 번째 자리',
      length: 1,
      placeholderWidget: SeedSegmentedTextInputDots(count: 1),
      staticSuffix: SeedSegmentedTextInputDots(count: 6),
      sizing: SeedSegmentedTextInputSizing.fill,
      align: SeedSegmentedTextInputAlign.center,
    ),
  ],
);

Widget _card({
  List<String> defaultValue = const [],
  ValueChanged<List<String>>? onValueChange,
}) => SeedSegmentedTextInput(
  semanticsLabel: '카드번호',
  defaultValue: defaultValue,
  onValueChange: onValueChange,
  children: [
    for (var i = 0; i < 4; i++) ...[
      if (i > 0) const SeedSegmentedTextInputSeparator(child: Text(' - ')),
      SeedSegmentedTextInputSegment(
        semanticsLabel: '${i + 1}',
        length: 4,
        masked: i >= 2,
        placeholder: i >= 2 ? null : '0000',
        autofillHints: i == 0
            ? const [AutofillHints.creditCardNumber]
            : const <String>[],
      ),
    ],
    const SeedSegmentedTextInputSuffix(child: Icon(Icons.credit_card)),
  ],
);

Finder _segment(int index) => find.byType(EditableText).at(index);

List<EditableTextState> _states(WidgetTester tester) =>
    tester.stateList<EditableTextState>(find.byType(EditableText)).toList();

/// Index of the focused segment, or -1.
int _focusedIndex(WidgetTester tester) =>
    _states(tester).indexWhere((s) => s.widget.focusNode.hasFocus);

/// Text shown by a segment; empty segments hold a zero-width placeholder.
String _shown(WidgetTester tester, int index) => tester
    .widget<EditableText>(_segment(index))
    .controller
    .text
    .replaceAll('​', '');

TextEditingValue _editing(WidgetTester tester) =>
    _states(tester)[_focusedIndex(tester)].textEditingValue;

/// Types [text] one character at a time like a soft keyboard.
Future<void> _type(WidgetTester tester, String text) async {
  for (final char in text.split('')) {
    final value = _editing(tester);
    final sel = value.selection;
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: value.text.replaceRange(sel.start, sel.end, char),
        selection: TextSelection.collapsed(offset: sel.start + 1),
      ),
    );
    await tester.pump();
  }
}

/// Inserts [text] at once (IME clipboard paste, keyboard suggestion).
Future<void> _insert(WidgetTester tester, String text) async {
  final value = _editing(tester);
  final sel = value.selection;
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: value.text.replaceRange(sel.start, sel.end, text),
      selection: TextSelection.collapsed(offset: sel.start + text.length),
    ),
  );
  await tester.pump();
}

/// Soft-keyboard Backspace: deletes the character before the caret of the
/// current editing state, as an IME `deleteSurroundingText` does.
Future<void> _softBackspace(WidgetTester tester) async {
  final value = _editing(tester);
  final sel = value.selection;
  if (sel.isCollapsed && sel.start == 0) return; // IME has nothing to delete
  final start = sel.isCollapsed ? sel.start - 1 : sel.start;
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: value.text.replaceRange(start, sel.end, ''),
      selection: TextSelection.collapsed(offset: start),
    ),
  );
  await tester.pump();
}

Future<void> _focus(WidgetTester tester, int index) async {
  await tester.showKeyboard(_segment(index));
  await tester.pump();
}

void _setCaret(WidgetTester tester, int index, int base, [int? extent]) {
  tester.widget<EditableText>(_segment(index)).controller.selection =
      TextSelection(baseOffset: base, extentOffset: extent ?? base);
}

void _mockClipboard(WidgetTester tester, String text) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.getData') return {'text': text};
      if (call.method == 'Clipboard.hasStrings') return {'value': true};
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
}

Future<void> _keyboardPaste(WidgetTester tester, String text) async {
  if (kIsWeb) {
    // Browser paste arrives as an editing value, without a Flutter shortcut.
    await _insert(tester, text);
    await tester.pumpAndSettle();
    return;
  }
  _mockClipboard(tester, text);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadSeedTestFonts);

  group('Frame and semantics', () {
    // The Seed Material theme styles TextField with an outlined border. Segments
    // sit inside the group's own frame and must not draw a second one.
    testWidgets('segments draw no Material input border of their own', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_card()));
      void expectNoSegmentBorders() {
        final decorators = find.byType(InputDecorator);
        expect(decorators, findsNWidgets(4));
        for (final element in decorators.evaluate()) {
          final decoration = (element.widget as InputDecorator).decoration;
          expect(decoration.border, InputBorder.none);
          expect(decoration.enabledBorder, InputBorder.none);
          expect(decoration.focusedBorder, InputBorder.none);
          expect(decoration.disabledBorder, InputBorder.none);
          expect(decoration.errorBorder, InputBorder.none);
          expect(decoration.focusedErrorBorder, InputBorder.none);
          // Descendant fills can also draw rounded rectangles on the web.
          expect(
            find.byWidget(element.widget),
            isNot(paints..rrect(style: kIsWeb ? PaintingStyle.stroke : null)),
          );
        }
      }

      expectNoSegmentBorders();
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      expectNoSegmentBorders();
    });

    testWidgets('renders a group whose values follow segment order', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(_resident(defaultValue: ['931205', '1'])));

      expect(find.bySemanticsLabel('주민등록번호'), findsOneWidget);
      expect(find.bySemanticsLabel('앞 6자리'), findsOneWidget);
      expect(find.bySemanticsLabel('뒤 첫 번째 자리'), findsOneWidget);
      expect(_shown(tester, 0), '931205');
      expect(_shown(tester, 1), '1');
      // Separators and static dots are hidden from assistive technologies.
      expect(find.bySemanticsLabel(' - '), findsNothing);
      final first = tester.widget<EditableText>(_segment(0));
      expect(first.keyboardType, TextInputType.number);
      expect(first.autofillHints, [AutofillHints.birthday]);
      handle.dispose();
    });
  });

  group('Typing and navigation', () {
    testWidgets('typing fills a segment and moves to the next at its end', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(_app(_resident(onValueChange: changes.add)));

      await _focus(tester, 0);
      await _type(tester, '9312051');

      expect(changes.last, ['931205', '1']);
      expect(_focusedIndex(tester), 1);
      expect(() => changes.last.add('x'), throwsUnsupportedError);
    });

    testWidgets('drops non-digit characters', (tester) async {
      await tester.pumpWidget(_app(_resident()));
      await _focus(tester, 0);
      await _type(tester, '9a3-1');
      expect(_shown(tester, 0), '931');
    });

    testWidgets('rejects an insertion in the middle of a full segment', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        _app(
          _resident(defaultValue: ['931205', ''], onValueChange: changes.add),
        ),
      );
      await _focus(tester, 0);
      _setCaret(tester, 0, 2);
      await _type(tester, '0');

      expect(_shown(tester, 0), '931205');
      expect(_focusedIndex(tester), 0);
      expect(changes, isEmpty);
    });

    testWidgets('soft-keyboard Backspace in an empty segment deletes the '
        "previous segment's last character", (tester) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        _app(
          _resident(defaultValue: ['931205', ''], onValueChange: changes.add),
        ),
      );
      await _focus(tester, 1);
      await _softBackspace(tester);
      await tester.pump();

      expect(changes.single, ['93120', '']);
      expect(_shown(tester, 0), '93120');
      expect(_focusedIndex(tester), 0);

      // Keeps deleting from the previous segment's end.
      await _softBackspace(tester);
      expect(_shown(tester, 0), '9312');
    });

    testWidgets('hardware Backspace in an empty segment behaves the same', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_resident(defaultValue: ['931205', ''])));
      await _focus(tester, 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();

      expect(_shown(tester, 0), '93120');
      expect(_focusedIndex(tester), 0);
    });

    testWidgets('Backspace pads a short empty list only once', (tester) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(_app(_resident(onValueChange: changes.add)));
      for (var i = 0; i < 2; i++) {
        await _focus(tester, 1);
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();
        expect(_focusedIndex(tester), 0);
      }
      expect(changes.single, ['', '']);
    });

    testWidgets('stays in the segment when Backspace empties it', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_resident(defaultValue: ['931205', '1'])));
      await _focus(tester, 1);
      _setCaret(tester, 1, 1);
      await _softBackspace(tester);
      await tester.pump();

      expect(_shown(tester, 1), '');
      expect(_focusedIndex(tester), 1);
      expect(_shown(tester, 0), '931205');
    });

    testWidgets('moves between segments with arrow keys at the edges', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_resident(defaultValue: ['931205', ''])));
      await _focus(tester, 0);
      _setCaret(tester, 0, 3);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(_focusedIndex(tester), 0, reason: 'caret not at the edge yet');

      _setCaret(tester, 0, 6);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(_focusedIndex(tester), 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(_focusedIndex(tester), 0);
      expect(
        _editing(tester).selection,
        const TextSelection.collapsed(offset: 6),
      );
    });

    testWidgets('moving forward inserts before an existing segment value', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        _app(_card(defaultValue: ['1234', '67'], onValueChange: changes.add)),
      );
      await _focus(tester, 0);
      _setCaret(tester, 0, 4);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(_focusedIndex(tester), 1);
      expect(
        _editing(tester).selection,
        const TextSelection.collapsed(offset: 0),
      );
      await _type(tester, '5');
      expect(changes.single, ['1234', '567', '', '']);
    });

    testWidgets('mirrors arrow keys in RTL', (tester) async {
      await tester.pumpWidget(
        _app(
          _resident(defaultValue: ['931205', '']),
          direction: TextDirection.rtl,
        ),
      );
      // The first segment is laid out on the right.
      expect(
        tester.getCenter(_segment(0)).dx,
        greaterThan(tester.getCenter(_segment(1)).dx),
      );
      await _focus(tester, 0);
      _setCaret(tester, 0, 6);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(_focusedIndex(tester), 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(_focusedIndex(tester), 0);
    });
  });

  group('Masked segments', () {
    testWidgets('card number: masked segments paint dots, keep the caret at '
        'the end and move to neighbors with arrow keys', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(_card(defaultValue: ['1234', '5678', '12', ''])),
      );

      final third = tester.widget<EditableText>(_segment(2));
      expect(third.obscureText, isTrue);
      expect(third.autofillHints, isNull, reason: 'masked defaults to off');
      expect(tester.widget<EditableText>(_segment(1)).obscureText, isFalse);
      // 4 dots per masked segment, none for the visible segments.
      final dots = find.descendant(
        of: find.byType(SeedSegmentedTextInput),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.constraints?.maxWidth == 7 &&
              w.constraints?.maxHeight == 7,
        ),
      );
      expect(dots, findsNWidgets(8));

      await _focus(tester, 2);
      _setCaret(tester, 2, 0);
      await tester.pump();
      expect(
        _editing(tester).selection,
        const TextSelection.collapsed(offset: 2),
      );

      // Selecting everything stays possible so it can be replaced.
      _setCaret(tester, 2, 0, 2);
      await tester.pump();
      expect(_editing(tester).selection.start, 0);
      expect(_editing(tester).selection.end, 2);
      _setCaret(tester, 2, 2);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(_focusedIndex(tester), 3);

      await _focus(tester, 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(_focusedIndex(tester), 1);

      // Each segment is its own labelled, obscured text field node.
      final node = tester.getSemantics(_segment(2));
      expect(node.label, contains('3'));
      expect(node.flagsCollection.isObscured, isTrue);
      handle.dispose();
    });

    testWidgets('masked caret blinks every half second', (tester) async {
      await tester.pumpWidget(_app(_card()));
      await _focus(tester, 2);
      final caret = find.byWidgetPredicate(
        (widget) => widget is Opacity && widget.child is DecoratedBox,
      );
      double opacity() => tester.widget<Opacity>(caret).opacity;
      expect(opacity(), 1);
      await tester.pump(const Duration(milliseconds: 500));
      expect(opacity(), 0);
      await tester.pump(const Duration(milliseconds: 500));
      expect(opacity(), 1);
      await _focus(tester, 0);
      expect(caret, findsNothing);
    });

    testWidgets('entering a filled masked segment keeps its caret at the end', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(_card(defaultValue: ['1234', '5678', '12', ''])),
      );
      await _focus(tester, 1);
      _setCaret(tester, 1, 4);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(_focusedIndex(tester), 2);
      expect(
        _editing(tester).selection,
        const TextSelection.collapsed(offset: 2),
      );
      await _type(tester, '3');
      expect(_shown(tester, 2), '123');
    });

    testWidgets('soft-keyboard deletion crosses into a masked segment', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        _app(
          _card(
            defaultValue: ['1234', '5678', '12', ''],
            onValueChange: changes.add,
          ),
        ),
      );
      await _focus(tester, 3);
      await _softBackspace(tester);
      await tester.pump();
      expect(changes.single, ['1234', '5678', '1', '']);
      expect(_focusedIndex(tester), 2);
    });

    testWidgets(
      'an editor and a suffix keep their own semantics bounds next to masked segments',
      (tester) async {
        Widget build({required bool withSuffix}) => _app(
          SeedField(
            label: '카드번호',
            child: SeedSegmentedTextInput(
              children: [
                const SeedSegmentedTextInputSegment(
                  length: 4,
                  semanticsLabel: '첫 번째',
                  autofillHints: [AutofillHints.creditCardNumber],
                ),
                if (withSuffix)
                  const SeedSegmentedTextInputSegment(
                    length: 4,
                    semanticsLabel: '일반',
                  ),
                const SeedSegmentedTextInputSegment(
                  length: 4,
                  semanticsLabel: '가림',
                  masked: true,
                ),
                if (withSuffix)
                  SeedSegmentedTextInputSuffix(
                    child: Semantics(
                      label: '카드사',
                      image: true,
                      child: const SizedBox(width: 30, height: 20),
                    ),
                  ),
              ],
            ),
          ),
        );
        await tester.pumpWidget(build(withSuffix: false));
        final first = tester.getSemantics(_segment(0));
        expect(first.label, '첫 번째');
        expect(
          first.rect.width,
          lessThanOrEqualTo(tester.getSize(_segment(0)).width),
        );
        expect(first.identifier, kIsWeb ? isNotEmpty : isEmpty);
        await tester.tapAt(tester.getTopLeft(_segment(0)) + first.rect.center);
        await tester.pump();
        expect(_focusedIndex(tester), 0);
        await tester.pumpWidget(build(withSuffix: true));
        final icon = tester.getSemantics(find.bySemanticsLabel('카드사'));
        expect(icon.rect.size, const Size(30, 20));
      },
    );

    testWidgets(
      'inactive segments track accepted values without exposing a newly masked editor',
      (tester) async {
        Widget build({
          List<String> values = const ['', '', ''],
          bool mask = false,
          bool grouped = false,
        }) {
          final input = SeedSegmentedTextInput(
            value: values,
            children: [
              const SeedSegmentedTextInputSegment(
                length: 2,
                semanticsLabel: '첫 번째',
              ),
              SeedSegmentedTextInputSegment(
                length: 2,
                semanticsLabel: '두 번째',
                masked: mask,
              ),
              const SeedSegmentedTextInputSegment(
                length: 2,
                semanticsLabel: '세 번째',
                autofillHints: [AutofillHints.creditCardExpirationYear],
              ),
            ],
          );
          return _app(grouped ? AutofillGroup(child: input) : input);
        }

        await tester.pumpWidget(build());
        await _focus(tester, 1);
        await _focus(tester, 0);
        await _keyboardPaste(tester, '12-34-56');
        expect(_shown(tester, 1), isEmpty);
        const updated = ['21', '43', '65'];
        await tester.pumpWidget(build(values: updated));
        final first = tester.getSemantics(_segment(0));
        final second = tester.getSemantics(_segment(1));
        expect(second.value, '43');
        // Web uses opaque identifiers for input mode and composition,
        // including protected fields. They never contain the value.
        final third = tester.getSemantics(_segment(2));
        final ids = [first.identifier, second.identifier, third.identifier];
        expect(ids, everyElement(kIsWeb ? isNotEmpty : isEmpty));
        if (kIsWeb) expect(ids.toSet(), hasLength(3));
        await tester.pumpWidget(build(values: updated, mask: true));
        expect(tester.getSemantics(_segment(1)).value, '••');
        expect(
          tester.getSemantics(_segment(1)).identifier,
          kIsWeb ? isNotEmpty : isEmpty,
        );
        await tester.pumpWidget(build(grouped: true, values: updated));
        expect(tester.getSemantics(_segment(1)).value, '43');
        expect(
          tester.getSemantics(_segment(1)).identifier,
          kIsWeb ? isNotEmpty : isEmpty,
        );
      },
    );

    testWidgets('masked semantics count only entered characters and keep IME '
        'Backspace across an empty segment', (tester) async {
      final handle = tester.ensureSemantics();
      final changes = <List<String>>[];
      await tester.pumpWidget(
        _app(
          _card(
            defaultValue: ['1234', '5678', '9', ''],
            onValueChange: changes.add,
          ),
        ),
      );

      expect(tester.getSemantics(_segment(2)).value, '•');
      expect(tester.getSemantics(_segment(3)).value, isEmpty);

      final last = tester.getSemantics(_segment(3));
      last.owner!.performAction(last.id, SemanticsAction.tap);
      await tester.pump();
      final empty = tester.getSemantics(_segment(3));
      expect(empty.flagsCollection.isObscured, isTrue);
      expect(empty.flagsCollection.isFocused, Tristate.isTrue);
      expect(empty.value, isEmpty);
      expect(empty.currentValueLength, 0);
      expect(empty.textSelection, const TextSelection.collapsed(offset: 0));
      expect(tester.testTextInput.setClientArgs?['obscureText'], isTrue);
      expect(tester.testTextInput.editingState?['text'], '\u200B');
      expect(tester.testTextInput.editingState?['selectionBase'], 1);

      await _type(tester, '12');
      expect(tester.getSemantics(_segment(3)).value, '••');
      await _softBackspace(tester);
      expect(tester.getSemantics(_segment(3)).value, '•');
      await _softBackspace(tester);
      expect(tester.getSemantics(_segment(3)).value, isEmpty);
      expect(_focusedIndex(tester), 3);

      await _softBackspace(tester);
      expect(changes.last, ['1234', '5678', '', '']);
      expect(_focusedIndex(tester), 2);
      expect(tester.getSemantics(_segment(2)).value, isEmpty);
      handle.dispose();
    });

    testWidgets('masked semantics select whole graphemes in the editor', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      const text = '👩‍👩‍👧‍👦e\u0301';
      await tester.pumpWidget(
        _app(
          const SeedSegmentedTextInput(
            defaultValue: [text],
            children: [
              SeedSegmentedTextInputSegment(
                length: 4,
                masked: true,
                inputMode: TextInputType.text,
                semanticsLabel: '비밀번호',
                sizing: SeedSegmentedTextInputSizing.fill,
              ),
            ],
          ),
        ),
      );
      await _focus(tester, 0);

      final node = tester.getSemantics(_segment(0));
      expect(node.value, '••');
      expect(node.currentValueLength, 2);
      expect(node.textSelection, const TextSelection.collapsed(offset: 2));
      expect(
        node.getSemanticsData().hasAction(SemanticsAction.setSelection),
        isTrue,
      );
      node.owner!.performAction(node.id, SemanticsAction.setSelection, {
        'base': 0,
        'extent': 2,
      });
      await tester.pump();
      expect(
        _editing(tester).selection,
        TextSelection(baseOffset: 0, extentOffset: text.length),
      );
      expect(
        tester.getSemantics(_segment(0)).textSelection,
        const TextSelection(baseOffset: 0, extentOffset: 2),
      );
      handle.dispose();
    });
  });

  group('Insertion, paste, and autofill', () {
    testWidgets('a multi-character insertion distributes a resident number '
        'with one change', (tester) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(_app(_resident(onValueChange: changes.add)));
      await _focus(tester, 0);
      await _insert(tester, '931205-1234567');
      await tester.pump();

      expect(changes, [
        ['931205', '1'],
      ]);
      expect(_shown(tester, 0), '931205');
      expect(_shown(tester, 1), '1');
    });

    testWidgets('compact digits appended to a birthday keep the prefix', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        _app(_resident(defaultValue: ['1', '3'], onValueChange: changes.add)),
      );
      await _focus(tester, 0);
      _setCaret(tester, 0, 1);
      await _insert(tester, '19900102');
      expect(changes.single, ['119900', '1']);
    });

    testWidgets('a full compact iOS birthday replacement still normalizes', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        _app(_resident(defaultValue: ['12', '3'], onValueChange: changes.add)),
      );
      await _focus(tester, 0);
      _setCaret(tester, 0, 2);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '19900102',
          selection: TextSelection.collapsed(offset: 8),
        ),
      );
      await tester.pump();
      expect(changes.single, ['900102', '3']);
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

    testWidgets('a system date insertion replaces existing digits', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        _app(_resident(defaultValue: ['1', '3'], onValueChange: changes.add)),
      );
      await _focus(tester, 0);
      _setCaret(tester, 0, 1);
      await _insert(tester, '1990-01-02');
      expect(changes.single, ['900102', '3']);
      expect(_focusedIndex(tester), 1);
    });

    testWidgets('non-numeric system paste preserves the selection', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        _app(_card(defaultValue: ['1234'], onValueChange: changes.add)),
      );
      await _focus(tester, 0);
      _setCaret(tester, 0, 0, 4);
      await _insert(tester, 'ab');
      expect(_shown(tester, 0), '1234');
      expect(
        _editing(tester).selection,
        const TextSelection(baseOffset: 0, extentOffset: 4),
      );
      expect(changes, isEmpty);
    });

    testWidgets('keyboard paste distributes with one change', (tester) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(_app(_resident(onValueChange: changes.add)));
      await _focus(tester, 0);
      await _keyboardPaste(tester, '931205-1234567');

      expect(changes, [
        ['931205', '1'],
      ]);
      expect(_focusedIndex(tester), 1);
    });

    testWidgets('paste stops before masked segments and focuses the first '
        'masked segment', (tester) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(_app(_card(onValueChange: changes.add)));
      await _focus(tester, 0);
      await _keyboardPaste(tester, '1234-5678-9012-3456');

      expect(changes, [
        ['1234', '5678', '', ''],
      ]);
      // The second editor receives the paste without ever taking focus.
      expect(_shown(tester, 1), '5678');
      expect(tester.getSemantics(_segment(1)).value, '5678');
      expect(_shown(tester, 2), '');
      expect(_focusedIndex(tester), 2);
    });

    testWidgets('autofill of the whole card number stops before masked '
        'segments with one change', (tester) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(_app(_card(onValueChange: changes.add)));
      await _focus(tester, 0);
      // Android autofill replaces the whole field value.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '1234567890123456',
          selection: TextSelection.collapsed(offset: 16),
        ),
      );
      await tester.pump();
      expect(changes, [
        ['1234', '5678', '', ''],
      ]);
    });

    testWidgets('rejects a paste that overflows while characters remain after '
        'the caret', (tester) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        _app(
          _card(defaultValue: ['1234', '', '', ''], onValueChange: changes.add),
        ),
      );
      await _focus(tester, 0);
      _setCaret(tester, 0, 2);
      await _keyboardPaste(tester, '99');
      expect(_shown(tester, 0), '1234');
      expect(_shown(tester, 1), '');
      expect(changes, isEmpty);

      // The same through an IME insertion.
      _setCaret(tester, 0, 2);
      await _insert(tester, '99');
      await tester.pump();
      expect(_shown(tester, 0), '1234');
      expect(changes, isEmpty);
    });

    testWidgets('normalizes a birth date autofill and moves to the next '
        'segment', (tester) async {
      await tester.pumpWidget(_app(_resident(defaultValue: ['9312', '1'])));
      await _focus(tester, 0);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '2000-01-01',
          selection: TextSelection.collapsed(offset: 10),
        ),
      );
      await tester.pump();

      expect(_shown(tester, 0), '000101');
      expect(_shown(tester, 1), '1');
      expect(_focusedIndex(tester), 1);
    });
  });

  group('Read-only and controlled values', () {
    testWidgets('does not change read-only segments', (tester) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        _app(
          _resident(
            readOnly: true,
            defaultValue: ['9312', ''],
            onValueChange: changes.add,
          ),
        ),
      );
      await tester.tap(_segment(0));
      await tester.pump();
      _setCaret(tester, 0, 0, 4);
      await _keyboardPaste(tester, '1234');
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(_shown(tester, 0), '9312');
      expect(changes, isEmpty);
    });

    testWidgets('a controlled parent that rejects a change keeps the previous '
        'value', (tester) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        _app(_resident(value: ['9312', ''], onValueChange: changes.add)),
      );
      await _focus(tester, 0);
      await _type(tester, '0');
      await tester.pumpAndSettle();

      expect(changes, [
        ['93120', ''],
      ]);
      expect(_shown(tester, 0), '9312');

      // A rejected multi-segment paste also restores every segment.
      await _insert(tester, '051');
      await tester.pumpAndSettle();
      expect(changes.last, ['931205', '1']);
      expect(_shown(tester, 0), '9312');
      expect(_shown(tester, 1), '');
    });

    testWidgets('a controlled parent that applies changes stays in sync', (
      tester,
    ) async {
      var value = <String>['', ''];
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => _app(
            _resident(
              value: value,
              onValueChange: (next) => setState(() => value = next),
            ),
          ),
        ),
      );
      await _focus(tester, 0);
      await _type(tester, '9312051');
      await tester.pumpAndSettle();
      expect(value, ['931205', '1']);
      expect(_shown(tester, 1), '1');
    });
  });

  group('IME composition', () {
    testWidgets('blur commits only the draft entered before a Field lock', (
      tester,
    ) async {
      final changes = <List<String>>[];
      Widget input(bool locked) => _app(
        SeedField(
          readOnly: locked,
          child: SeedSegmentedTextInput(
            onValueChange: changes.add,
            children: const [
              SeedSegmentedTextInputSegment(
                length: 2,
                inputMode: TextInputType.text,
              ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(input(false));
      await _focus(tester, 0);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '가',
          selection: TextSelection.collapsed(offset: 1),
          composing: TextRange(start: 0, end: 1),
        ),
      );
      await tester.pump();
      expect(changes, isEmpty);
      await tester.pumpWidget(input(true));
      _states(tester).single.widget.focusNode.unfocus();
      await tester.pumpAndSettle();
      expect(changes.single, ['가']);
      expect(_shown(tester, 0), '가');
    });

    testWidgets('is not rewritten while composing and moves on commit', (
      tester,
    ) async {
      final changes = <List<String>>[];
      var value = <String>['93120', ''];
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => _app(
            _resident(
              value: value,
              onValueChange: (next) {
                changes.add(next);
                setState(() => value = next);
              },
            ),
          ),
        ),
      );
      await _focus(tester, 0);
      const composing = TextEditingValue(
        text: '93120ㄱ',
        selection: TextSelection.collapsed(offset: 6),
        composing: TextRange(start: 5, end: 6),
      );
      tester.testTextInput.updateEditingValue(composing);
      await tester.pump();

      // Neither the text, the selection nor the composing range changes.
      expect(_editing(tester), composing);
      expect(changes, isEmpty);

      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '931205',
          selection: TextSelection.collapsed(offset: 6),
          composing: TextRange(start: 5, end: 6),
        ),
      );
      await tester.pump();
      expect(changes, isEmpty);

      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '931205',
          selection: TextSelection.collapsed(offset: 6),
        ),
      );
      await tester.pumpAndSettle();
      expect(changes, [
        ['931205', ''],
      ]);
      expect(_focusedIndex(tester), 1);
    });

    testWidgets('rejects a composed insertion that overflows a full segment', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        _app(
          _resident(defaultValue: ['931205', ''], onValueChange: changes.add),
        ),
      );
      await _focus(tester, 0);
      _setCaret(tester, 0, 2);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '9302120',
          selection: TextSelection.collapsed(offset: 3),
          composing: TextRange(start: 2, end: 3),
        ),
      );
      await tester.pump();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '9302120',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      await tester.pump();
      expect(_shown(tester, 0), '931205');
      expect(_editing(tester).selection.baseOffset, 2);
      expect(changes, isEmpty);
    });

    testWidgets(
      'cancelling an empty composition keeps the original value and focus',
      (tester) async {
        final changes = <List<String>>[];
        await tester.pumpWidget(
          _app(
            SeedSegmentedTextInput(
              onValueChange: changes.add,
              children: const [
                SeedSegmentedTextInputSegment(
                  length: 1,
                  inputMode: TextInputType.text,
                ),
                SeedSegmentedTextInputSegment(
                  length: 1,
                  inputMode: TextInputType.text,
                ),
              ],
            ),
          ),
        );
        await _focus(tester, 0);
        final start = _editing(tester);
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: '${start.text}ㄷ',
            selection: TextSelection.collapsed(offset: start.text.length + 1),
            composing: TextRange(
              start: start.text.length,
              end: start.text.length + 1,
            ),
          ),
        );
        await tester.pump();
        tester.testTextInput.updateEditingValue(start);
        await tester.pump();
        expect(changes, isEmpty);
        expect(_shown(tester, 0), isEmpty);
        expect(_focusedIndex(tester), 0);
      },
    );

    testWidgets('a rejected composition restores the latest controlled value', (
      tester,
    ) async {
      final changes = <List<String>>[];
      Future<void> show(String first) => tester.pumpWidget(
        _app(_resident(value: [first, ''], onValueChange: changes.add)),
      );
      await show('123');
      await _focus(tester, 0);
      const draft = TextEditingValue(
        text: '1234567',
        selection: TextSelection.collapsed(offset: 7),
        composing: TextRange(start: 3, end: 7),
      );
      tester.testTextInput.updateEditingValue(draft);
      await tester.pump();
      await show('456');
      expect(_editing(tester), draft);
      tester.testTextInput.updateEditingValue(
        draft.copyWith(composing: TextRange.empty),
      );
      await tester.pump();
      expect(_shown(tester, 0), '456');
      expect(_editing(tester).selection.baseOffset, 3);
      expect(_focusedIndex(tester), 0);
      expect(changes, isEmpty);
    });

    testWidgets('composes Korean text in a text segment', (tester) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        _app(
          SeedSegmentedTextInput(
            semanticsLabel: '이름',
            onValueChange: changes.add,
            children: const [
              SeedSegmentedTextInputSegment(
                semanticsLabel: '성',
                length: 1,
                inputMode: TextInputType.text,
              ),
              SeedSegmentedTextInputSegment(
                semanticsLabel: '이름',
                length: 2,
                inputMode: TextInputType.text,
              ),
            ],
          ),
        ),
      );
      await _focus(tester, 0);
      // Composition starts in an empty segment.
      final start = _editing(tester);
      for (final syllable in ['ㄱ', '기', '김']) {
        final composing = TextEditingValue(
          text: start.text + syllable,
          selection: TextSelection.collapsed(offset: start.text.length + 1),
          composing: TextRange(
            start: start.text.length,
            end: start.text.length + 1,
          ),
        );
        tester.testTextInput.updateEditingValue(composing);
        await tester.pump();
        expect(_editing(tester), composing);
      }
      expect(changes, isEmpty);
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: '${start.text}김',
          selection: TextSelection.collapsed(offset: start.text.length + 1),
        ),
      );
      await tester.pump();
      expect(changes, [
        ['김', ''],
      ]);
      expect(_shown(tester, 0), '김');
      expect(_focusedIndex(tester), 1);
    });
  });

  group('Segment sizing', () {
    testWidgets('fill placeholder can use the full editable width', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_resident(), width: 358));
      final placeholder = find.text('생년월일 6자리');
      final paragraph = tester.renderObject<RenderParagraph>(placeholder);
      expect(
        paragraph.size.width,
        greaterThanOrEqualTo(paragraph.getMaxIntrinsicWidth(double.infinity)),
      );
    });

    testWidgets('stays inside its width at a large text scale', (tester) async {
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _card(defaultValue: ['1234', '5678', '12', '']),
              const SizedBox(height: 8),
              _resident(defaultValue: ['931205', '1']),
            ],
          ),
          textScale: 2,
          width: 320,
        ),
      );
      expect(tester.takeException(), isNull);
      for (final root in find.byType(SeedSegmentedTextInput).evaluate()) {
        final box = root.renderObject! as RenderBox;
        expect(box.size.width, lessThanOrEqualTo(320));
        expect(box.size.height, greaterThanOrEqualTo(52));
      }
    });

    testWidgets('uses large tokens by default and medium tokens on request', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _card(),
              const SeedSegmentedTextInput(
                size: SeedSegmentedTextInputSize.medium,
                children: [SeedSegmentedTextInputSegment(length: 4)],
              ),
            ],
          ),
        ),
      );
      final roots = find.byType(SeedSegmentedTextInput);
      expect(tester.getSize(roots.at(0)).height, 52);
      expect(tester.getSize(roots.at(1)).height, 40);
    });

    testWidgets('reserves a tappable digit before a clipped dot suffix', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const SeedSegmentedTextInput(
            children: [
              SeedSegmentedTextInputSegment(
                length: 1,
                sizing: SeedSegmentedTextInputSizing.fill,
                align: SeedSegmentedTextInputAlign.center,
                staticSuffix: SeedSegmentedTextInputDots(count: 6),
              ),
            ],
          ),
          width: 122,
        ),
      );
      expect(tester.getSize(_segment(0)).width, greaterThan(0));
      await tester.tap(_segment(0));
      await tester.pump();
      await _type(tester, '5');
      expect(_shown(tester, 0), '5');
    });

    for (final count in [6, 7, 13]) {
      testWidgets('clips narrow mixed fill slots with $count dots', (
        tester,
      ) async {
        await tester.pumpWidget(
          _app(
            SeedSegmentedTextInput(
              children: [
                const SeedSegmentedTextInputSegment(
                  length: 6,
                  sizing: SeedSegmentedTextInputSizing.fill,
                  placeholder: '생년월일 6자리',
                ),
                const SeedSegmentedTextInputSeparator(child: Text(' - ')),
                SeedSegmentedTextInputSegment(
                  length: 1,
                  sizing: SeedSegmentedTextInputSizing.fill,
                  align: SeedSegmentedTextInputAlign.center,
                  placeholderWidget: const SeedSegmentedTextInputDots(count: 1),
                  staticSuffix: SeedSegmentedTextInputDots(count: count),
                ),
                const SeedSegmentedTextInputSegment(length: 4, masked: true),
                const SeedSegmentedTextInputSuffix(
                  child: Icon(Icons.credit_card),
                ),
              ],
            ),
            width: 240,
            textScale: 2,
          ),
        );
        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(SeedSegmentedTextInput)).width, 240);
      });
    }
  });

  group('Field integration', () {
    testWidgets('a Field names the group and passes its states', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          const SeedField(
            label: '카드번호',
            errorMessage: '카드번호를 확인해 주세요',
            required: true,
            child: SeedSegmentedTextInput(
              children: [
                SeedSegmentedTextInputSegment(semanticsLabel: '앞', length: 4),
                SeedSegmentedTextInputSegment(semanticsLabel: '뒤', length: 4),
              ],
            ),
          ),
        ),
      );
      final group = tester.getSemantics(find.byType(SeedSegmentedTextInput));
      expect(group.label, contains('카드번호'));
      final segment = tester.getSemantics(_segment(1));
      expect(segment.label, contains('뒤'));
      expect(segment.validationResult, SemanticsValidationResult.invalid);
      expect(segment.flagsCollection.isRequired, Tristate.isTrue);

      // Tapping the label focuses the first segment.
      await tester.tap(find.text('카드번호').first);
      await tester.pump();
      expect(_focusedIndex(tester), 0);
      handle.dispose();
    });

    for (final disabled in [true, false]) {
      testWidgets(
        'explicit segment false overrides the Field (disabled: $disabled)',
        (tester) async {
          await tester.pumpWidget(
            _app(
              SeedField(
                disabled: disabled,
                readOnly: !disabled,
                child: const SeedSegmentedTextInput(
                  children: [
                    SeedSegmentedTextInputSegment(
                      length: 2,
                      disabled: false,
                      readOnly: false,
                    ),
                    SeedSegmentedTextInputSegment(length: 2),
                  ],
                ),
              ),
            ),
          );
          await _focus(tester, 0);
          await _type(tester, '1');
          expect(_shown(tester, 0), '1');
          final sibling = _states(tester).last.widget;
          expect(
            disabled ? !sibling.focusNode.canRequestFocus : sibling.readOnly,
            isTrue,
          );
        },
      );
    }

    testWidgets('Field descriptions reach plain and masked editors', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          const SeedField(
            description: '안내',
            errorMessage: '오류',
            child: SeedSegmentedTextInput(
              children: [
                SeedSegmentedTextInputSegment(length: 2),
                SeedSegmentedTextInputSegment(length: 2, masked: true),
              ],
            ),
          ),
        ),
      );
      for (final i in [0, 1]) {
        expect(tester.getSemantics(_segment(i)).hint, '안내\n오류');
      }
      handle.dispose();
    });

    testWidgets('const editors follow changes to the nearest Field hint', (
      tester,
    ) async {
      Future<void> check(String description, String? error) async {
        await tester.pumpWidget(
          _app(
            SeedField(
              description: description,
              errorMessage: error,
              child: const SeedSegmentedTextInput(
                children: [
                  SeedSegmentedTextInputSegment(length: 2),
                  SeedSegmentedTextInputSegment(length: 2, masked: true),
                ],
              ),
            ),
          ),
        );
        for (final i in [0, 1]) {
          expect(
            tester.getSemantics(_segment(i)).hint,
            [description, ?error].join('\n'),
          );
        }
      }

      await check('안내 A', '오류 X');
      await check('안내 B', '오류 X');
      await check('안내 B', '오류 Y');
      await check('안내 B', null);
      await check('안내 C', null);
    });

    testWidgets('automatic focus opens a read-only masked keypad once', (
      tester,
    ) async {
      var calls = 0;
      await tester.pumpWidget(
        _app(
          SeedSegmentedTextInput(
            children: [
              const SeedSegmentedTextInputSegment(length: 1),
              SeedSegmentedTextInputSegment(
                length: 4,
                masked: true,
                readOnly: true,
                onFocus: () => calls++,
              ),
            ],
          ),
        ),
      );
      await _focus(tester, 0);
      await _type(tester, '1');
      await tester.pump();
      expect(_focusedIndex(tester), 1);
      await tester.tap(_segment(1));
      await tester.pump();
      expect(calls, 1);
    });

    testWidgets('a disabled Field disables every segment', (tester) async {
      await tester.pumpWidget(
        _app(
          const SeedField(
            disabled: true,
            child: SeedSegmentedTextInput(
              children: [
                SeedSegmentedTextInputSegment(length: 4),
                SeedSegmentedTextInputSegment(length: 4),
              ],
            ),
          ),
        ),
      );
      for (final state in _states(tester)) {
        expect(state.widget.focusNode.canRequestFocus, isFalse);
      }
    });

    testWidgets('focus fades a fixed stroke over the base border', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_resident()));
      BorderSide stroke(bool overlay) {
        final root = tester.widget<AnimatedContainer>(
          find.byType(AnimatedContainer),
        );
        final decoration =
            (overlay ? root.foregroundDecoration : root.decoration)
                as BoxDecoration;
        return (decoration.border! as Border).top;
      }

      final base = stroke(false);
      expect(base.width, 1);
      expect(stroke(true).width, 2);
      expect(stroke(true).color.a, 0);
      await _focus(tester, 0);
      expect(stroke(false), base);
      expect(stroke(true).width, 2);
      expect(stroke(true).color.a, 1);
    });

    testWidgets('keeps the group focused while moving between segments', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_resident()));
      await _focus(tester, 0);
      BoxDecoration decoration() =>
          tester
                  .widget<AnimatedContainer>(find.byType(AnimatedContainer))
                  .foregroundDecoration!
              as BoxDecoration;
      expect((decoration().border! as Border).top.width, 2);
      expect((decoration().border! as Border).top.color.a, 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_focusedIndex(tester), 1);
      expect((decoration().border! as Border).top.width, 2);
      expect((decoration().border! as Border).top.color.a, 1);
    });
  });

  testWidgets('keyed reorder preserves value positions and editor focus', (
    tester,
  ) async {
    final changes = <List<String>>[];
    Widget input(List<String> order) => _app(
      SeedSegmentedTextInput(
        defaultValue: const ['12', '34'],
        onValueChange: changes.add,
        children: [
          for (final key in order)
            SeedSegmentedTextInputSegment(key: ValueKey(key), length: 4),
        ],
      ),
    );
    await tester.pumpWidget(input(['a', 'b']));
    await _focus(tester, 0);
    await tester.pumpWidget(input(['b', 'a']));
    expect(_focusedIndex(tester), 1);
    expect(_shown(tester, 0), '12');
    expect(_shown(tester, 1), '34');
    expect(changes, isEmpty);
    await _type(tester, '5');
    expect(changes.single, ['12', '345']);
  });

  for (final inForm in [false, true]) {
    testWidgets(
      'moving a masked segment keeps its text private ${inForm ? 'in a form' : 'in an uncontrolled input'}',
      (tester) async {
        final handle = tester.ensureSemantics();
        final formKey = GlobalKey<FormState>();
        final changes = <List<String>>[];
        List<String>? saved;
        Widget build(List<String> order) {
          final segments = [
            for (final key in order)
              SeedSegmentedTextInputSegment(
                key: ValueKey(key),
                semanticsLabel: key,
                masked: key == 'password',
                length: 4,
              ),
          ];
          return _app(
            inForm
                ? Form(
                    key: formKey,
                    child: SeedSegmentedTextInputFormField(
                      onValueChange: changes.add,
                      onSaved: (values) => saved = values,
                      children: segments,
                    ),
                  )
                : SeedSegmentedTextInput(
                    onValueChange: changes.add,
                    children: segments,
                  ),
          );
        }

        await tester.pumpWidget(build(['id', 'password']));
        await _focus(tester, 0);
        await _type(tester, '12349876');
        expect(changes.last, ['1234', '9876']);
        changes.clear();
        await tester.pumpWidget(build(['password', 'id']));
        expect(_shown(tester, 1), '1234');
        expect(tester.getSemantics(_segment(0)).value, '••••');
        expect(tester.getSemantics(_segment(1)).value, '1234');
        expect(changes, isEmpty);
        if (inForm) {
          formKey.currentState!.save();
          expect(saved, ['9876', '1234']);
        }
        await _focus(tester, 1);
        await _softBackspace(tester);
        expect(changes.single, ['9876', '123']);
        await tester.pumpWidget(build(['other', 'id']));
        expect(_shown(tester, 0), isEmpty);
        expect(_shown(tester, 1), '123');
        expect(changes, hasLength(1));
        handle.dispose();
      },
    );
  }

  testWidgets('revealing a keyed segment preserves its own value', (
    tester,
  ) async {
    Widget input(bool masked) => _app(
      SeedSegmentedTextInput(
        defaultValue: const ['9876'],
        children: [
          SeedSegmentedTextInputSegment(
            key: const ValueKey('secret'),
            length: 4,
            masked: masked,
          ),
        ],
      ),
    );
    await tester.pumpWidget(input(true));
    await tester.pumpWidget(input(false));
    expect(_shown(tester, 0), '9876');
    expect(tester.widget<EditableText>(_segment(0)).obscureText, isFalse);
  });

  testWidgets('keeps segment order when keyed segments are reordered', (
    tester,
  ) async {
    final changes = <List<String>>[];
    Widget build(List<String> order) => _app(
      SeedSegmentedTextInput(
        semanticsLabel: 'reorder',
        onValueChange: changes.add,
        children: [
          for (final key in order)
            SeedSegmentedTextInputSegment(
              key: ValueKey(key),
              semanticsLabel: key,
              length: 2,
            ),
        ],
      ),
    );
    await tester.pumpWidget(build(['a', 'b']));
    await tester.pumpWidget(build(['b', 'a']));
    await _focus(tester, 0);
    await _insert(tester, '5678');
    expect(changes.last, ['56', '78']);
  });

  testWidgets('Form adapter validates, saves and resets the value list', (
    tester,
  ) async {
    final formKey = GlobalKey<FormState>();
    List<String>? saved;
    await tester.pumpWidget(
      _app(
        Form(
          key: formKey,
          child: SeedSegmentedTextInputFormField(
            label: '생년월일',
            defaultValue: const ['', ''],
            validator: (value) =>
                (value ?? const []).join().length == 7 ? null : '7자리를 입력하세요',
            onSaved: (value) => saved = value,
            children: const [
              SeedSegmentedTextInputSegment(semanticsLabel: '앞', length: 6),
              SeedSegmentedTextInputSegment(semanticsLabel: '뒤', length: 1),
            ],
          ),
        ),
      ),
    );
    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('7자리를 입력하세요'), findsOneWidget);

    await _focus(tester, 0);
    await _insert(tester, '9312051');
    await tester.pumpAndSettle();
    expect(formKey.currentState!.validate(), isTrue);
    formKey.currentState!.save();
    expect(saved, ['931205', '1']);

    formKey.currentState!.reset();
    await tester.pumpAndSettle();
    expect(_shown(tester, 0), '');
  });
}
