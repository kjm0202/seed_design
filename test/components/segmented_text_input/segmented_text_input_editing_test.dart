import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';

const _textSegments = [
  SeedSegmentedTextInputSegment(length: 6, inputMode: TextInputType.text),
  SeedSegmentedTextInputSegment(length: 6, inputMode: TextInputType.text),
];

class _CustomSegmentedField extends SeedSegmentedTextInputFormField {
  _CustomSegmentedField({required super.onSaved})
    : super(children: _textSegments, defaultValue: const ['abcde', '']);

  @override
  FormFieldState<List<String>> createState() => FormFieldState<List<String>>();
}

Widget _host(Widget child) => MaterialApp(
  theme: SeedThemeData.light(fontFamily: seedTestFontFamily).toThemeData(),
  home: Scaffold(
    body: Center(child: SizedBox(width: 343, child: child)),
  ),
);

Finder _field(int index) => find.byType(EditableText).at(index);

EditableTextState _editor(WidgetTester tester, [int index = 0]) =>
    tester.state<EditableTextState>(_field(index));

Future<void> _focus(WidgetTester tester, [int index = 0]) async {
  await tester.showKeyboard(_field(index));
  await tester.pump();
}

TextEditingValue _value(
  String text, {
  int? offset,
  TextRange composing = TextRange.empty,
}) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: offset ?? text.length),
  composing: composing,
);

Widget _clipboardHost(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(child: SizedBox(width: 320, child: child)),
  ),
);

EditableText _editable(WidgetTester tester, int index) =>
    _editor(tester, index).widget;

String _text(WidgetTester tester, int index) =>
    _editable(tester, index).controller.text.replaceAll('\u200b', '');

Future<void> _tapSegment(WidgetTester tester, int index) async {
  await tester.tap(_field(index));
  await tester.pump();
  expect(_editable(tester, index).focusNode.hasFocus, isTrue);
}

Future<void> _requestPaste(WidgetTester tester) async {
  // The browser owns Ctrl+V. Exercise the Flutter clipboard action directly
  // for pending requests. Browser edits are tested via updateEditingValue.
  if (kIsWeb) {
    Actions.invoke(
      FocusManager.instance.primaryFocus!.context!,
      const PasteTextIntent(SelectionChangedCause.keyboard),
    );
    await tester.pump();
    return;
  }
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

void _mockClipboard(WidgetTester tester, Future<String> Function() read) {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.getData') return {'text': await read()};
    if (call.method == 'Clipboard.hasStrings') return {'value': true};
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
}

void main() {
  setUpAll(loadSeedTestFonts);

  group('Editing in forms', () {
    testWidgets('a custom form state can edit, save and reset segments', (
      tester,
    ) async {
      final form = GlobalKey<FormState>();
      List<String>? saved;
      await tester.pumpWidget(
        _host(
          Form(
            key: form,
            child: _CustomSegmentedField(onSaved: (value) => saved = value),
          ),
        ),
      );
      await _focus(tester);
      tester.testTextInput.updateEditingValue(_value('abcdef'));
      await tester.idle();
      final prefix = _editor(tester, 1).textEditingValue.text;
      tester.testTextInput.updateEditingValue(_value('${prefix}x'));
      form.currentState!.save();
      expect(saved, ['abcdef', 'x']);
      await tester.pump();

      form.currentState!.reset();
      await tester.pumpAndSettle();
      expect(_text(tester, 0), 'abcde');
      expect(_text(tester, 1), isEmpty);
    });

    for (final done in [true, false]) {
      testWidgets(
        'commits marked text on ${done ? 'Done' : 'blur'}',
        (tester) async {
          final form = GlobalKey<FormState>();
          final changes = <List<String>>[];
          List<String>? saved;
          await tester.pumpWidget(
            _host(
              Form(
                key: form,
                child: SeedSegmentedTextInputFormField(
                  defaultValue: const ['홍', ''],
                  onValueChange: changes.add,
                  onSaved: (value) => saved = value,
                  children: [
                    const SeedSegmentedTextInputSegment(
                      length: 2,
                      inputMode: TextInputType.text,
                    ),
                    _textSegments[1],
                  ],
                ),
              ),
            ),
          );
          await _focus(tester);
          final composing = _value(
            '홍길',
            composing: const TextRange(start: 1, end: 2),
          );
          tester.testTextInput.updateEditingValue(composing);
          await tester.pump();
          expect(_editor(tester).textEditingValue, composing);
          expect(changes, isEmpty);

          if (done) {
            await tester.testTextInput.receiveAction(TextInputAction.done);
          } else {
            _editor(tester, 1).widget.focusNode.requestFocus();
          }
          await tester.idle();
          form.currentState!.save();
          await tester.pump();
          expect(_editor(tester).textEditingValue.text, '홍길');
          expect(_editor(tester).textEditingValue.composing, TextRange.empty);
          expect(_editor(tester).widget.focusNode.hasFocus, isFalse);
          expect(_editor(tester, 1).widget.focusNode.hasFocus, !done);
          expect(changes, [
            ['홍길', ''],
          ]);
          expect(saved, ['홍길', '']);
        },
        variant: const TargetPlatformVariant({
          TargetPlatform.android,
          TargetPlatform.iOS,
        }),
      );
    }

    for (final withEdit in [false, true]) {
      testWidgets('discards composition on reset (prior edit: $withEdit)', (
        tester,
      ) async {
        final form = GlobalKey<FormState>();
        final changes = <List<String>>[];
        List<String>? saved;
        var resets = 0;
        await tester.pumpWidget(
          _host(
            Form(
              key: form,
              child: SeedSegmentedTextInputFormField(
                defaultValue: const ['ab', 'cd'],
                onValueChange: changes.add,
                onSaved: (value) => saved = value,
                onReset: () => resets++,
                children: _textSegments,
              ),
            ),
          ),
        );
        await _focus(tester);
        if (withEdit) {
          tester.testTextInput.updateEditingValue(_value('abx'));
          await tester.pump();
        }
        final base = withEdit ? 'abx' : 'ab';
        final draft = '$base한';
        tester.testTextInput.updateEditingValue(
          _value(
            draft,
            composing: TextRange(start: base.length, end: base.length + 1),
          ),
        );
        await tester.pump();
        expect(_editor(tester).textEditingValue.text, draft);
        form.currentState!.reset();
        form.currentState!.save();
        expect(_editor(tester).textEditingValue, _value('ab'));
        expect(saved, ['ab', 'cd']);
        expect(resets, 1);
        await tester.pump();
        expect(
          changes,
          withEdit
              ? [
                  ['abx', 'cd'],
                ]
              : isEmpty,
        );
        tester.testTextInput.updateEditingValue(_value('ab새'));
        form.currentState!.save();
        await tester.pump();
        expect(saved, ['ab새', 'cd']);
        expect(changes.last, ['ab새', 'cd']);
      });
    }

    testWidgets('resets a controlled form to its parent value', (tester) async {
      final form = GlobalKey<FormState>();
      final changes = <List<String>>[];
      List<String>? saved;
      await tester.pumpWidget(
        _host(
          Form(
            key: form,
            child: SeedSegmentedTextInputFormField(
              value: const ['홍', ''],
              defaultValue: const ['갑', '을'],
              onValueChange: changes.add,
              onSaved: (value) => saved = value,
              onReset: () => form.currentState!.save(),
              children: _textSegments,
            ),
          ),
        ),
      );
      await _focus(tester);
      tester.testTextInput.updateEditingValue(
        _value('홍길', composing: const TextRange(start: 1, end: 2)),
      );
      await tester.pump();
      form.currentState!.reset();
      expect(saved, ['홍', '']);
      expect(_editor(tester).textEditingValue, _value('홍'));
      expect(changes, isEmpty);

      tester.testTextInput.updateEditingValue(_value('홍민'));
      form.currentState!.save();
      await tester.pump();
      expect(changes, [
        ['홍민', ''],
      ]);
      expect(saved, ['홍', '']);
      expect(_editor(tester).textEditingValue, _value('홍'));
    });

    testWidgets('merges adjacent edits before the next form frame', (
      tester,
    ) async {
      final form = GlobalKey<FormState>();
      final changes = <List<String>>[];
      List<String>? saved;
      await tester.pumpWidget(
        _host(
          Form(
            key: form,
            child: SeedSegmentedTextInputFormField(
              defaultValue: const ['abcde', ''],
              onSaved: (value) => saved = value,
              onValueChange: changes.add,
              children: _textSegments,
            ),
          ),
        ),
      );
      await _focus(tester);
      tester.testTextInput.updateEditingValue(_value('abcdef'));
      await tester.idle();
      expect(_editor(tester, 1).widget.focusNode.hasFocus, isTrue);
      final prefix = _editor(tester, 1).textEditingValue.text;
      tester.testTextInput.updateEditingValue(_value('${prefix}x'));
      form.currentState!.save();
      await tester.pump();
      expect(saved, ['abcdef', 'x']);
      expect(changes, [
        ['abcdef', ''],
        ['abcdef', 'x'],
      ]);
      expect(_editor(tester).textEditingValue.text, 'abcdef');
      expect(_editor(tester, 1).textEditingValue.text, 'x');
    });
  });

  group('Editor state across rebuilds', () {
    for (final removeSibling in [false, true]) {
      testWidgets(
        'keyed editor carries its draft (remove sibling: $removeSibling)',
        (tester) async {
          final changes = <List<String>>[];
          Widget input(List<String> order) => _host(
            SeedSegmentedTextInput(
              defaultValue: removeSibling
                  ? const ['갑', '을', '홍']
                  : const ['갑', '홍'],
              onValueChange: changes.add,
              children: [
                for (final key in order)
                  SeedSegmentedTextInputSegment(
                    key: ValueKey(key),
                    length: 4,
                    inputMode: TextInputType.text,
                  ),
              ],
            ),
          );
          final order = ['a', if (removeSibling) 'other', 'b'];
          await tester.pumpWidget(input(order));
          await _focus(tester, order.length - 1);
          final editor = _editor(tester, order.length - 1);
          final draft = _value(
            '홍길',
            composing: const TextRange(start: 1, end: 2),
          );
          tester.testTextInput.updateEditingValue(draft);
          await tester.pump();
          await tester.pumpWidget(input(['b', 'a']));
          expect(_editor(tester), same(editor));
          expect(editor.widget.focusNode.hasFocus, isTrue);
          expect(editor.textEditingValue, draft);
          expect(_editor(tester, 1).textEditingValue.text, '갑');
          expect(changes, isEmpty);

          tester.testTextInput.updateEditingValue(_value('홍길'));
          await tester.pump();
          expect(changes, [
            ['홍길', '갑'],
          ]);
        },
      );
    }

    for (final start in SeedSegmentedTextInputSizing.values) {
      testWidgets('retains native undo from ${start.name}', (tester) async {
        Widget input(SeedSegmentedTextInputSizing sizing) => _host(
          SeedSegmentedTextInput(
            children: [
              SeedSegmentedTextInputSegment(
                key: const ValueKey('editor'),
                length: 4,
                sizing: sizing,
              ),
            ],
          ),
        );
        await tester.pumpWidget(input(start));
        await _focus(tester);
        final editor = _editor(tester);
        for (final text in ['1', '12']) {
          tester.testTextInput.updateEditingValue(_value(text));
          await tester.pump(const Duration(milliseconds: 600));
        }
        await tester.pumpWidget(
          input(
            SeedSegmentedTextInputSizing.values.firstWhere((s) => s != start),
          ),
        );
        expect(_editor(tester), same(editor));
        expect(editor.widget.focusNode.hasFocus, isTrue);
        expect(editor.textEditingValue.text, '12');

        if (kIsWeb) {
          // Web delegates Ctrl+Z to the browser. Verify the retained history
          // through Flutter's undo action even without a browser key event.
          Actions.invoke(
            editor.widget.focusNode.context!,
            const UndoTextIntent(SelectionChangedCause.keyboard),
          );
        } else {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        }
        await tester.pump();
        expect(editor.textEditingValue.text, '1');
      }, variant: const TargetPlatformVariant({TargetPlatform.linux}));
    }
  });

  group('Hardware keyboard shortcuts', () {
    for (final modifier in [
      LogicalKeyboardKey.metaLeft,
      LogicalKeyboardKey.altLeft,
      LogicalKeyboardKey.shiftLeft,
      LogicalKeyboardKey.controlLeft,
    ]) {
      testWidgets('${modifier.keyLabel} Backspace stays in the empty slot', (
        tester,
      ) async {
        final changes = <List<String>>[];
        await tester.pumpWidget(
          _host(
            SeedSegmentedTextInput(
              defaultValue: const ['1234', ''],
              onValueChange: changes.add,
              children: const [
                SeedSegmentedTextInputSegment(length: 4),
                SeedSegmentedTextInputSegment(length: 4),
              ],
            ),
          ),
        );
        await _focus(tester, 1);
        await tester.sendKeyDownEvent(modifier);
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.sendKeyUpEvent(modifier);
        await tester.pump();
        expect(_editor(tester).textEditingValue.text, '1234');
        expect(_editor(tester, 1).widget.focusNode.hasFocus, isTrue);
        expect(changes, isEmpty);

        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();
        expect(changes, [
          ['123', ''],
        ]);
        expect(_editor(tester).widget.focusNode.hasFocus, isTrue);
      }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));
    }
  });

  group('iOS text editing', () {
    for (final prefix in ['', '홍']) {
      testWidgets('preserves iOS unmarked Hangul edits after "$prefix"', (
        tester,
      ) async {
        final material = TextEditingController.fromValue(_value(prefix));
        final seed = TextEditingController.fromValue(_value(prefix));
        addTearDown(material.dispose);
        addTearDown(seed.dispose);
        final changes = <List<String>>[];
        final inputs = [
          TextField(controller: material),
          SeedTextInput(controller: seed),
          SeedSegmentedTextInput(
            defaultValue: [prefix, ''],
            onValueChange: changes.add,
            children: [
              SeedSegmentedTextInputSegment(
                length: prefix.isEmpty ? 6 : 3,
                inputMode: TextInputType.text,
              ),
              _textSegments[1],
            ],
          ),
        ];
        for (final input in inputs) {
          await tester.pumpWidget(_host(input));
          await _focus(tester);
          expect(_editor(tester).textEditingValue, _value(prefix));
          expect(
            TextEditingValue.fromJSON(tester.testTextInput.editingState!),
            _value(prefix),
          );
          // The native log's ordinary fields delete and replace the previous
          // jamo/syllable without setting a marked range.
          for (final suffix in ['ㅎ', '', '하', '', '한']) {
            var value = _value(prefix + suffix);
            if (suffix == '하') {
              // Also check affinity on an otherwise accepted platform edit.
              value = value.copyWith(
                selection: value.selection.copyWith(
                  affinity: TextAffinity.upstream,
                ),
              );
            }
            tester.testTextInput.log.clear();
            tester.testTextInput.updateEditingValue(value);
            await tester.pump();
            expect(_editor(tester).textEditingValue, value);
            expect(
              tester.testTextInput.log.where(
                (call) => call.method == 'TextInput.setEditingState',
              ),
              isEmpty,
              reason: '$input must leave the keyboard edit intact',
            );
          }
        }
        expect(changes, [
          for (final suffix in ['ㅎ', '', '하', '', '한']) [prefix + suffix, ''],
        ]);
      }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));
    }

    testWidgets('replaces an unmarked syllable in a full iOS slot', (
      tester,
    ) async {
      final form = GlobalKey<FormState>();
      final changes = <List<String>?>[];
      List<String>? saved;
      await tester.pumpWidget(
        _host(
          Form(
            key: form,
            child: SeedSegmentedTextInputFormField(
              defaultValue: const ['홍ㅎ길', '동'],
              onValueChange: changes.add,
              onSaved: (value) => saved = value,
              children: const [
                SeedSegmentedTextInputSegment(
                  length: 3,
                  inputMode: TextInputType.text,
                ),
                SeedSegmentedTextInputSegment(
                  length: 3,
                  inputMode: TextInputType.text,
                ),
              ],
            ),
          ),
        ),
      );
      await _focus(tester);
      tester.testTextInput.updateEditingValue(_value('홍ㅎ길', offset: 2));
      await tester.pump();

      // UIKit can use replaceRange with no composing range. The replacement
      // ends at the existing caret and leaves the next character in place.
      for (final text in ['홍하길', '홍한길']) {
        final value = _value(text, offset: 2);
        tester.testTextInput.log.clear();
        tester.testTextInput.updateEditingValue(value);
        await tester.pump();
        expect(_editor(tester).textEditingValue, value);
        expect(_editor(tester).widget.focusNode.hasFocus, isTrue);
        expect(_editor(tester, 1).textEditingValue.text, '동');
        expect(
          tester.testTextInput.log.map((call) => call.method),
          isNot(contains('TextInput.setEditingState')),
        );
      }
      form.currentState!.save();
      expect(saved, ['홍한길', '동']);
      expect(changes, [
        ['홍하길', '동'],
        ['홍한길', '동'],
      ]);
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

    testWidgets('keeps hardware Backspace with a truly empty iOS slot', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        _host(
          SeedSegmentedTextInput(
            defaultValue: const ['홍길', ''],
            onValueChange: changes.add,
            children: _textSegments,
          ),
        ),
      );
      await _focus(tester, 1);
      expect(_editor(tester, 1).textEditingValue, _value(''));
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(_editor(tester).textEditingValue.text, '홍');
      expect(_editor(tester).widget.focusNode.hasFocus, isTrue);
      expect(changes, [
        ['홍', ''],
      ]);
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));
  });

  group('External keypad input', () {
    testWidgets(
      'tapping the focused read-only segment reopens its external keypad',
      (tester) async {
        final changes = <List<String>>[];
        final taps = <int>[];
        var showKeypad = false;
        await tester.pumpWidget(
          _segmentedTextInputExternalKeypadHost(
            StatefulBuilder(
              builder: (_, setState) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SeedSegmentedTextInput(
                    readOnly: true,
                    value: const ['42', '00'],
                    onValueChange: changes.add,
                    children: [
                      SeedSegmentedTextInputSegment(
                        length: 2,
                        onTap: () => setState(() {
                          taps.add(0);
                          showKeypad = true;
                        }),
                      ),
                      SeedSegmentedTextInputSegment(
                        length: 2,
                        disabled: true,
                        onTap: () => taps.add(1),
                      ),
                    ],
                  ),
                  if (showKeypad)
                    TextFieldTapRegion(
                      child: GestureDetector(
                        onTap: () => setState(() => showKeypad = false),
                        child: const Text('Hide keypad'),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );

        final segment = find.byType(TextField).first;
        await tester.tap(segment);
        await tester.pump();
        final focus = tester.widget<TextField>(segment).focusNode!;
        expect(focus.hasFocus, isTrue);
        expect(find.text('Hide keypad'), findsOneWidget);

        await tester.tap(find.text('Hide keypad'));
        await tester.pump();
        expect(focus.hasFocus, isTrue);
        expect(find.text('Hide keypad'), findsNothing);
        await tester.tap(segment);
        await tester.pump();
        expect(find.text('Hide keypad'), findsOneWidget);
        expect(FocusManager.instance.primaryFocus, same(focus));
        await tester.tap(segment);
        await tester.pump();

        await tester.tap(find.byType(TextField).last);
        await tester.pump();
        expect(taps, [0, 0, 0]);
        expect(changes, isEmpty);
        if (kIsWeb) {
          // Web attaches a read-only DOM input for selection.
          expect(tester.testTextInput.setClientArgs!['readOnly'], isTrue);
        } else {
          expect(tester.testTextInput.isVisible, isFalse);
        }
      },
    );
  });

  group('Clipboard requests', () {
    for (final change in [
      'root readOnly',
      'root disabled',
      'field disabled',
      'segment readOnly',
      'replacement',
      'focus',
      'composition',
      'unmount',
    ]) {
      testWidgets('discards delayed clipboard after $change', (tester) async {
        final pending = Completer<String>();
        var clipboardRequests = 0;
        _mockClipboard(tester, () {
          clipboardRequests++;
          return pending.future;
        });
        final changes = <List<String>>[];
        var changed = false;
        late StateSetter rebuild;
        await tester.pumpWidget(
          _clipboardHost(
            StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                if (changed && change == 'unmount') return const SizedBox();
                return SeedField(
                  disabled: changed && change == 'field disabled',
                  child: SeedSegmentedTextInput(
                    readOnly: changed && change == 'root readOnly',
                    disabled: changed && change == 'root disabled',
                    onValueChange: changes.add,
                    children: [
                      SeedSegmentedTextInputSegment(
                        key: ValueKey(changed && change == 'replacement'),
                        readOnly: changed && change == 'segment readOnly',
                        length: 2,
                      ),
                      const SeedSegmentedTextInputSegment(length: 2),
                    ],
                  ),
                );
              },
            ),
          ),
        );
        await _tapSegment(tester, 0);
        await _requestPaste(tester);
        expect(clipboardRequests, 1);
        expect(changes, isEmpty);
        rebuild(() => changed = true);
        await tester.pump();
        if (change == 'focus') await _tapSegment(tester, 1);
        if (change == 'composition') {
          tester.testTextInput.updateEditingValue(
            _value('1', composing: const TextRange(start: 0, end: 1)),
          );
          await tester.pump();
        }
        pending.complete('12');
        await tester.pumpAndSettle();
        expect(changes, isEmpty);
        if (change != 'unmount') {
          expect(_text(tester, 0), change == 'composition' ? '1' : '');
          expect(_text(tester, 1), '');
        }
        if (change == 'focus') {
          expect(_editable(tester, 1).focusNode.hasFocus, isTrue);
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('keeps a delayed paste across an equivalent rebuild', (
      tester,
    ) async {
      final pending = Completer<String>();
      final changes = <List<String>>[];
      _mockClipboard(tester, () => pending.future);
      Widget app() => _clipboardHost(
        SeedSegmentedTextInput(
          onValueChange: changes.add,
          children: [SeedSegmentedTextInputSegment(length: 2)],
        ),
      );
      await tester.pumpWidget(app());
      await _tapSegment(tester, 0);
      await _requestPaste(tester);
      await tester.pumpWidget(app());
      pending.complete('12');
      await tester.pumpAndSettle();
      expect(_text(tester, 0), '12');
      expect(changes, [
        ['12'],
      ]);
    });

    testWidgets('ignores an older clipboard response after a new request', (
      tester,
    ) async {
      final older = Completer<String>();
      final newer = Completer<String>();
      var requests = 0;
      final changes = <List<String>>[];
      _mockClipboard(
        tester,
        () => requests++ == 0 ? older.future : newer.future,
      );
      await tester.pumpWidget(
        _clipboardHost(
          SeedSegmentedTextInput(
            onValueChange: changes.add,
            children: const [SeedSegmentedTextInputSegment(length: 4)],
          ),
        ),
      );
      await _tapSegment(tester, 0);
      await _requestPaste(tester);
      await _requestPaste(tester);
      expect(requests, 2);
      newer.complete('34');
      await tester.pumpAndSettle();
      older.complete('12');
      await tester.pumpAndSettle();
      expect(_text(tester, 0), '34');
      expect(changes, [
        ['34'],
      ]);
    });

    testWidgets('toolbar paste applies to the still-focused editor', (
      tester,
    ) async {
      final pending = Completer<String>();
      var requests = 0;
      final changes = <List<String>>[];
      _mockClipboard(tester, () {
        requests++;
        return pending.future;
      });
      await tester.pumpWidget(
        _clipboardHost(
          SeedSegmentedTextInput(
            onValueChange: changes.add,
            children: const [SeedSegmentedTextInputSegment(length: 2)],
          ),
        ),
      );
      await _tapSegment(tester, 0);
      if (kIsWeb) {
        // The browser menu supplies the edit without a Flutter clipboard read.
        tester.testTextInput.updateEditingValue(_value('12'));
        await tester.pump();
        expect(requests, 0);
      } else {
        _editor(tester).showToolbar();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Paste'));
        await tester.pump();
        expect(requests, 1);
        expect(changes, isEmpty);
        pending.complete('12');
      }
      await tester.pumpAndSettle();
      expect(_text(tester, 0), '12');
      expect(changes, [
        ['12'],
      ]);
    });
  });

  group('Grapheme editing', () {
    const accent = 'e\u0301';
    const family = '👩‍👩‍👧‍👦';
    const segments = [
      SeedSegmentedTextInputSegment(length: 1, inputMode: TextInputType.text),
      SeedSegmentedTextInputSegment(length: 1, inputMode: TextInputType.text),
      SeedSegmentedTextInputSegment(length: 1, inputMode: TextInputType.text),
    ];

    for (final clipboard in [true, false]) {
      testWidgets('keeps whole graphemes during '
          '${clipboard ? 'clipboard action' : 'native text insertion'}', (
        tester,
      ) async {
        const text = '😀$accent${family}Z';
        if (clipboard) _mockClipboard(tester, () async => text);
        final changes = <List<String>>[];
        await tester.pumpWidget(
          _clipboardHost(
            SeedSegmentedTextInput(
              onValueChange: changes.add,
              children: segments,
            ),
          ),
        );
        await _tapSegment(tester, 0);
        if (clipboard) {
          await _requestPaste(tester);
        } else {
          tester.testTextInput.updateEditingValue(_value(text));
        }
        await tester.pumpAndSettle();
        expect(changes, [
          ['😀', accent, family],
        ]);
        expect(
          [for (var i = 0; i < 3; i++) _text(tester, i)],
          ['😀', accent, family],
        );
        expect(_editable(tester, 2).focusNode.hasFocus, isTrue);
        expect(tester.takeException(), isNull);
      });
    }

    for (final character in ['😀', accent, family]) {
      testWidgets('Backspace from an empty segment removes $character', (
        tester,
      ) async {
        final changes = <List<String>>[];
        await tester.pumpWidget(
          _clipboardHost(
            SeedSegmentedTextInput(
              defaultValue: [character, ''],
              onValueChange: changes.add,
              children: segments.take(2).toList(),
            ),
          ),
        );
        await _tapSegment(tester, 1);
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pumpAndSettle();
        expect(changes, [
          ['', ''],
        ]);
        expect(_text(tester, 0), '');
        expect(_editable(tester, 0).focusNode.hasFocus, isTrue);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('counts a committed IME grapheme as one position', (
      tester,
    ) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        _clipboardHost(
          SeedSegmentedTextInput(
            onValueChange: changes.add,
            children: segments,
          ),
        ),
      );
      await _tapSegment(tester, 0);
      tester.testTextInput.updateEditingValue(
        _value(accent, composing: const TextRange(start: 0, end: 2)),
      );
      await tester.pump();
      expect(changes, isEmpty);
      tester.testTextInput.updateEditingValue(_value(accent));
      await tester.pumpAndSettle();
      expect(_text(tester, 0), accent);
      expect(_editable(tester, 1).focusNode.hasFocus, isTrue);
      expect(changes, [
        [accent, '', ''],
      ]);
    });

    testWidgets('paste includes a partially selected grapheme', (tester) async {
      final changes = <List<String>>[];
      _mockClipboard(tester, () async => accent);
      await tester.pumpWidget(
        _clipboardHost(
          SeedSegmentedTextInput(
            defaultValue: const ['A😀B'],
            onValueChange: changes.add,
            children: const [
              SeedSegmentedTextInputSegment(
                length: 4,
                inputMode: TextInputType.text,
              ),
            ],
          ),
        ),
      );
      await _tapSegment(tester, 0);
      _editable(tester, 0).controller.selection = const TextSelection(
        baseOffset: 1,
        extentOffset: 2,
      );
      await _requestPaste(tester);
      await tester.pumpAndSettle();
      expect(_text(tester, 0), 'A${accent}B');
      expect(changes, [
        ['A${accent}B'],
      ]);
      expect(_editable(tester, 0).controller.selection.baseOffset, 3);
      expect(tester.takeException(), isNull);
    });
  });
}

Widget _segmentedTextInputExternalKeypadHost(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);
