@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

@JS('document.querySelector')
external _Entry? _find(String selector);

extension type _Entry(JSObject _) implements JSObject {
  external void click();
  external String get value;
  external set value(String value);
  external String get inputMode;
  external bool get readOnly;
  external bool dispatchEvent(_Event event);
}

@JS('Event')
extension type _Event._(JSObject _) implements JSObject {
  external factory _Event(String type);
}

void main() {
  // Enable the engine accessibility inputs once per browser suite. Doing
  // this during a widget test would leave an extra SemanticsHandle.
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    _find('flt-semantics-placeholder')?.click();
  });
  testWidgets(
    'composition is retained when the accessibility input omits its composing range',
    (tester) async {
      final changes = <List<String>>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: SeedThemeData.light().toThemeData(),
          home: Scaffold(
            body: SeedSegmentedTextInput(
              onValueChange: changes.add,
              children: const [
                SeedSegmentedTextInputSegment(
                  length: 1,
                  inputMode: TextInputType.text,
                  semanticsLabel: 'First',
                ),
                SeedSegmentedTextInputSegment(
                  length: 1,
                  inputMode: TextInputType.text,
                  semanticsLabel: 'Next',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final input = find.byType(EditableText).first;
      await tester.showKeyboard(input);
      await tester.pump();
      final id = tester.getSemantics(input).identifier;
      final native = _find('[flt-semantics-identifier="$id"] > input');
      expect(native, isNotNull);
      native!.dispatchEvent(_Event('compositionstart'));
      for (final c in ['ㄷ', '다', '당']) {
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: c,
            selection: const TextSelection.collapsed(offset: 1),
          ),
        );
        await tester.pump();
        expect(changes, isEmpty);
      }
      native.dispatchEvent(_Event('compositionend'));
      await tester.pump();
      expect(changes.single, ['당', '']);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText).last)
            .focusNode
            .hasFocus,
        isTrue,
      );
    },
  );

  testWidgets(
    'a composition with no input releases a pending controlled update',
    (tester) async {
      final changes = <List<String>>[];
      Future<void> show(String value) => tester.pumpWidget(
        MaterialApp(
          theme: SeedThemeData.light().toThemeData(),
          home: Scaffold(
            body: SeedSegmentedTextInput(
              onValueChange: changes.add,
              value: [value],
              children: const [
                SeedSegmentedTextInputSegment(
                  length: 1,
                  inputMode: TextInputType.text,
                  semanticsLabel: 'Letter',
                ),
              ],
            ),
          ),
        ),
      );
      await show('A');
      await tester.pumpAndSettle();
      final input = find.byType(EditableText);
      await tester.showKeyboard(input);
      await tester.pump();
      final editor = tester.widget<EditableText>(input);
      final native = _find('input[aria-label="Letter"]')!;
      native.dispatchEvent(_Event('compositionstart'));
      await show('B');
      expect(editor.controller.text, 'A');
      native.dispatchEvent(_Event('compositionend'));
      await tester.pump();
      expect(editor.controller.text, 'B');
      expect(editor.focusNode.hasFocus, isTrue);
      expect(changes, isEmpty);
    },
  );

  testWidgets('read-only and numeric keyboard hints update before focus', (
    tester,
  ) async {
    Future<void> show({required bool locked}) => tester.pumpWidget(
      MaterialApp(
        theme: SeedThemeData.light().toThemeData(),
        home: Scaffold(
          body: Column(
            children: [
              SeedSegmentedTextInput(
                readOnly: locked,
                children: [
                  SeedSegmentedTextInputSegment(
                    length: 4,
                    semanticsLabel: 'Amount',
                    inputMode: locked
                        ? TextInputType.number
                        : const TextInputType.numberWithOptions(decimal: true),
                  ),
                  const SeedSegmentedTextInputSegment(
                    length: 4,
                    masked: true,
                    semanticsLabel: 'PIN',
                  ),
                ],
              ),
              SeedSearchInput(semanticsLabel: 'Find', readOnly: locked),
            ],
          ),
        ),
      ),
    );
    for (final locked in [true, false, true]) {
      await show(locked: locked);
      await tester.pump();
      for (final name in ['Amount', 'PIN', 'Find']) {
        final input = _find('input[aria-label="$name"]')!;
        expect(input.readOnly, locked, reason: name);
        if (name == 'PIN') expect(input.inputMode, 'numeric');
        if (name == 'Amount') {
          expect(input.inputMode, locked ? 'numeric' : 'decimal');
        }
      }
    }
  });

  testWidgets('inactive autofill and masked inputs keep their browser values', (
    tester,
  ) async {
    Future<void> show(String value) => tester.pumpWidget(
      MaterialApp(
        theme: SeedThemeData.light().toThemeData(),
        home: Scaffold(
          body: Column(
            children: [
              const SeedSearchInput(semanticsLabel: 'Search'),
              SeedSegmentedTextInput(
                value: [value, value, value],
                children: const [
                  SeedSegmentedTextInputSegment(
                    length: 2,
                    semanticsLabel: 'Plain',
                  ),
                  SeedSegmentedTextInputSegment(
                    length: 2,
                    semanticsLabel: 'Hint',
                    autofillHints: [AutofillHints.creditCardExpirationYear],
                  ),
                  SeedSegmentedTextInputSegment(
                    length: 2,
                    semanticsLabel: 'Masked',
                    masked: true,
                  ),
                ],
              ),
              AutofillGroup(
                child: SeedSegmentedTextInput(
                  value: [value],
                  children: const [
                    SeedSegmentedTextInputSegment(
                      length: 2,
                      semanticsLabel: 'Grouped',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    String valueOf(String name) => _find('input[aria-label="$name"]')!.value;
    await show('');
    await tester.showKeyboard(find.byType(EditableText).first);
    await tester.pump();
    for (final next in ['12', '34']) {
      await show(next);
      await tester.pump();
      expect(valueOf('Plain'), next);
      for (final name in ['Hint', 'Grouped', 'Masked']) {
        expect(valueOf(name), isEmpty, reason: name);
      }
    }
    _find('input[aria-label="Plain"]')!.value = '56';
    await show('78');
    await tester.pump();
    expect(valueOf('Plain'), '56');
  });
}
