import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

import 'package:flutter/rendering.dart';

void main() {
  group('field API', () {
    setUpAll(loadSeedTestFonts);
    testWidgets(
      'picker display and accessible state are independent of stored values',
      (tester) async {
        final changes = <List<String>>[];
        await tester.pumpWidget(
          seedAppSized(
            SeedFieldButton(
              label: 'Time',
              semanticsLabel: 'Opening at nine',
              expanded: true,
              invalid: true,
              values: const ['09:00'],
              valueChild: const Text('9 AM'),
              showClear: true,
              onValuesChange: changes.add,
              onPressed: () {},
            ),
          ),
        );
        final input = tester.widget<SeedInputButton>(
          find.byType(SeedInputButton),
        );
        expect(input.value, '09:00');
        expect(input.semanticsLabel, 'Opening at nine');
        expect(input.expanded, isTrue);
        expect(input.invalid, isTrue);
        expect(find.byType(SeedChip), findsNothing);
        expect(find.text('9 AM'), findsOneWidget);
        await tester.tap(find.byIcon(Icons.cancel));
        expect(changes, [<String>[]]);
        await tester.pumpWidget(
          seedAppSized(
            const SeedFieldButton(
              invalid: false,
              errorMessage: 'Not available',
              showClear: true,
              valueChild: Text('Choose'),
            ),
          ),
        );
        expect(find.text('Not available'), findsNothing);
        expect(find.byIcon(Icons.cancel), findsNothing);
        expect(
          tester.widget<SeedField>(find.byType(SeedField)).invalid,
          isFalse,
        );
      },
    );

    testWidgets('invalid, description and placeholder drive the input', (
      tester,
    ) async {
      await tester.pumpWidget(
        fontApp(
          const SeedField(
            description: 'help',
            invalid: true,
            errorMessage: 'wrong',
            indicatorText: 'optional',
            child: SeedTextInput(placeholder: 'hint', invalid: true),
          ),
        ),
      );
      expect(find.text('hint'), findsOneWidget);
      expect(find.text('wrong'), findsOneWidget);
      expect(
        tester.widget<SeedField>(find.byType(SeedField)).isInvalid,
        isTrue,
      );
    });

    test('compatibility names report through the official getters', () {
      expect(const SeedInputButton(invalid: true).invalid, isTrue);
      expect(const SeedQuantityPicker(invalid: true).invalid, isTrue);
      expect(const SeedTextInput(placeholder: 'a').hintText, 'a');
    });

    testWidgets(
      'FieldButton has no default chevron and can show plain values',
      (tester) async {
        await tester.pumpWidget(
          fontApp(
            const SeedFieldButton(values: ['Value'], showValueChips: false),
          ),
        );
        expect(find.byIcon(Icons.keyboard_arrow_down), findsNothing);
        expect(find.byType(SeedChip), findsNothing);
        expect(find.text('Value'), findsOneWidget);
      },
    );
    TextStyle labelStyle(WidgetTester tester, String text) =>
        tester.widget<Text>(find.text(text)).style!;

    testWidgets('labelWeight reaches every field composition', (tester) async {
      await tester.pumpWidget(
        fontApp(
          SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SeedTextField(
                  label: 'Text',
                  labelWeight: SeedFieldLabelWeight.bold,
                ),
                SeedFieldButton(
                  label: 'Button',
                  labelWeight: SeedFieldLabelWeight.bold,
                  onPressed: () {},
                ),
                const SeedSelect<int>(
                  label: 'Select',
                  labelWeight: SeedFieldLabelWeight.bold,
                  groups: [],
                ),
                SeedRadioGroup<int>(
                  label: 'Radio',
                  labelWeight: SeedFieldLabelWeight.bold,
                  child: const SizedBox.shrink(),
                ),
                SeedRadioGroup<int>(
                  label: 'Plain',
                  child: const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      );
      for (final label in ['Text', 'Button', 'Select', 'Radio']) {
        expect(labelStyle(tester, label).fontWeight, FontWeight.w700);
      }
      expect(labelStyle(tester, 'Plain').fontWeight, FontWeight.w500);
      expect(labelStyle(tester, 'Plain').fontSize, SeedFontSize.t5);
    });
  });

  group('input behavior', () {
    setUpAll(loadSeedTestFonts);
    testWidgets('error messages show the official icon', (tester) async {
      await tester.pumpWidget(
        fontApp(
          const SizedBox(width: 300, child: SeedTextField(errorMessage: 'E')),
        ),
      );
      expect(find.byIcon(Icons.error), findsOneWidget);
    });

    test('AttachmentController status updates replace progress', () {
      final controller = SeedAttachmentController(
        items: const [
          SeedAttachmentItem(
            id: '1',
            name: 'x',
            status: SeedAttachmentStatus.uploading,
            progress: .5,
          ),
        ],
        maxCount: 3,
      );
      addTearDown(controller.dispose);
      controller.updateStatus('1', SeedAttachmentStatus.error);
      expect(controller.items.single.progress, isNull);
      controller.updateStatus(
        '1',
        SeedAttachmentStatus.uploading,
        progress: .2,
      );
      expect(controller.items.single.progress, .2);
    });
  });
  group('controller ownership', () {
    testWidgets('replaces external controllers and detaches old listeners', (
      tester,
    ) async {
      final first = TextEditingController(text: 'first');
      final second = TextEditingController(text: 'second');
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      await tester.pumpWidget(themedApp(SeedTextInput(controller: first)));
      await tester.pumpWidget(themedApp(SeedTextInput(controller: second)));
      expect(find.text('second'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller,
        same(second),
      );
      first.text = 'detached';
      await tester.pump();
      expect(find.text('detached'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      second.text = 'still owned by caller';
    });

    testWidgets(
      'external to internal preserves editing value without disposing caller',
      (tester) async {
        final controller = TextEditingController(text: 'keep me');
        addTearDown(controller.dispose);
        controller.selection = const TextSelection.collapsed(offset: 3);
        await tester.pumpWidget(
          themedApp(SeedTextInput(controller: controller)),
        );
        await tester.pumpWidget(themedApp(const SeedTextInput()));
        final current = tester
            .widget<TextField>(find.byType(TextField))
            .controller!;
        expect(current, isNot(same(controller)));
        expect(current.value, controller.value);
        await tester.pumpWidget(const SizedBox());
        controller.text = 'caller can still use it';
      },
    );

    testWidgets('internal to external and focus node replacement', (
      tester,
    ) async {
      final controller = TextEditingController(text: 'replacement');
      final first = FocusNode();
      final second = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      await tester.pumpWidget(
        themedApp(SeedTextInput(initialValue: 'initial', focusNode: first)),
      );
      await tester.pumpWidget(
        themedApp(SeedTextInput(controller: controller, focusNode: second)),
      );
      expect(find.text('replacement'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode,
        same(second),
      );
      second.requestFocus();
      await tester.pump();
      expect(second.hasFocus, isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('controlled text in Form', () {
    testWidgets('controlled text field accepts external update inside Form', (
      tester,
    ) async {
      var value = 'first';
      final formKey = GlobalKey<FormState>();
      String? saved;
      late StateSetter update;
      await tester.pumpWidget(
        seedApp(
          StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return Form(
                key: formKey,
                child: SeedTextField(
                  value: value,
                  validator: (text) => text == value ? null : 'stale value',
                  onSaved: (text) => saved = text,
                ),
              );
            },
          ),
        ),
      );
      update(() => value = 'second');
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('second'), findsOneWidget);
      expect(formKey.currentState!.validate(), isTrue);
      formKey.currentState!.save();
      expect(saved, 'second');
      await tester.enterText(find.byType(TextField), 'unaccepted edit');
      await tester.pumpAndSettle();
      expect(find.text('second'), findsOneWidget);
      expect(formKey.currentState!.validate(), isTrue);
    });
  });

  group('grapheme counting', () {
    testWidgets(
      'text field counts graphemes and exposes sliced input without truncating',
      (tester) async {
        SeedTextValueChange? change;
        await tester.pumpWidget(
          koreanApp(
            SeedTextField(
              maxGraphemeCount: 2,
              onValueChanged: (value) => change = value,
            ),
          ),
        );
        await tester.enterText(find.byType(TextField), '🇰🇷👨‍👩‍👧‍👦가');
        await tester.pump();
        expect(change!.graphemes, hasLength(3));
        expect(change!.slicedValue, '🇰🇷👨‍👩‍👧‍👦');
        expect(find.text('🇰🇷👨‍👩‍👧‍👦가'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('InputButton clear', () {
    testWidgets('nested clear action does not open input button', (
      tester,
    ) async {
      var opened = 0;
      var cleared = 0;
      await tester.pumpWidget(
        koreanAppCentered(
          SizedBox(
            width: 280,
            child: SeedInputButton(
              value: '선택됨',
              showClear: true,
              onClear: () => cleared++,
              onPressed: () => opened++,
            ),
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('선택 내용 지우기'));
      expect(cleared, 1);
      expect(opened, 0);
    });
  });

  group('label focus', () {
    setUpAll(loadSeedTestFonts);

    testWidgets(
      'composed field labels focus implicit and explicit input nodes',
      (tester) async {
        final external = FocusNode();
        for (final explicit in [false, true]) {
          await tester.pumpWidget(
            scaledApp(
              SeedField(
                label: 'Name',
                child: SeedTextInput(focusNode: explicit ? external : null),
              ),
            ),
          );
          await tester.tap(find.text('Name'));
          await tester.pump();
          expect(
            tester
                .widget<TextField>(find.byType(TextField))
                .focusNode!
                .hasFocus,
            isTrue,
          );
          if (explicit) expect(external.hasFocus, isTrue);
        }
        await tester.pumpWidget(
          scaledApp(
            const SeedField(
              label: 'Disabled',
              disabled: true,
              child: SeedTextInput(),
            ),
          ),
        );
        await tester.tap(find.text('Disabled'));
        await tester.pump();
        expect(
          tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
          isFalse,
        );
        await tester.pumpWidget(const SizedBox());
        external.dispose();
      },
    );
  });

  group('form reset', () {
    testWidgets('form reset restores text and grapheme counter', (
      tester,
    ) async {
      final form = GlobalKey<FormState>();
      await tester.pumpWidget(
        koreanApp(
          Form(
            key: form,
            child: const SeedTextField(
              defaultValue: 'Original',
              maxGraphemeCount: 20,
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'Changed');
      form.currentState!.reset();
      await tester.pump();
      expect(find.text('Original'), findsOneWidget);
    });
  });

  group('field description, count and chip semantics', () {
    Widget host(Widget child) => MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      home: Scaffold(
        body: Center(child: SizedBox(width: 350, child: child)),
      ),
    );
    testWidgets('field associates both description and error with input', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        host(
          const SeedTextField(
            label: 'Name',
            description: 'Use a full name',
            errorMessage: 'Name is invalid',
          ),
        ),
      );
      final nodes = tester.semantics.simulatedAccessibilityTraversal();
      expect(
        nodes.any(
          (n) =>
              n.getSemanticsData().flagsCollection.isTextField &&
              n.hint.contains('Use a full name') &&
              n.hint.contains('Name is invalid'),
        ),
        isTrue,
      );
      expect(find.text('Name is invalid'), findsOneWidget);
      expect(find.text('Use a full name'), findsNothing);
      semantics.dispose();
    });

    for (final textarea in [false, true]) {
      testWidgets(
        'count and required marker are independent, textarea=$textarea',
        (tester) async {
          final formKey = GlobalKey<FormState>();
          final controller = TextEditingController(text: 'abc');
          addTearDown(controller.dispose);
          final field = textarea
              ? SeedTextField.textarea(
                  controller: controller,
                  label: 'Name',
                  required: true,
                  showRequiredIndicator: false,
                  maxGraphemeCount: 2,
                  hideCharacterCount: true,
                )
              : SeedTextField(
                  controller: controller,
                  label: 'Name',
                  required: true,
                  showRequiredIndicator: false,
                  maxGraphemeCount: 2,
                  hideCharacterCount: true,
                );
          await tester.pumpWidget(host(Form(key: formKey, child: field)));
          final fieldWidget = tester.widget<SeedField>(find.byType(SeedField));
          expect(fieldWidget.required, isTrue);
          expect(find.text('*'), findsNothing);
          expect(fieldWidget.characterCount, isNull);
          expect(fieldWidget.maxCharacterCount, isNull);
          expect(formKey.currentState!.validate(), isFalse);
          expect(controller.text, 'abc');
        },
      );
    }

    testWidgets('field button chip deletion is independently accessible', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var opens = 0;
      await tester.pumpWidget(
        host(
          SeedFieldButton(
            label: 'Fruits',
            defaultValues: const ['Apple'],
            onPressed: () => opens++,
          ),
        ),
      );
      final nodes = tester.semantics.simulatedAccessibilityTraversal();
      final action = nodes.singleWhere(
        (n) =>
            n.label.contains('Apple') &&
            n.getSemanticsData().hasAction(SemanticsAction.tap) &&
            n.label.toLowerCase().contains('delete'),
      );
      tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
        action.id,
        SemanticsAction.tap,
      );
      await tester.pumpAndSettle();
      expect(find.text('Apple'), findsNothing);
      expect(opens, 0);
      semantics.dispose();
    });
  });

  group('field button indicator', () {
    Widget host(Widget child, {double width = 320}) => MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      home: Scaffold(
        body: Center(
          child: SizedBox(width: width, child: child),
        ),
      ),
    );

    group('FieldButton.IndicatorText', () {
      testWidgets('indicator is shown beside the label', (tester) async {
        await tester.pumpWidget(
          host(
            SeedFieldButton(
              label: 'Region',
              indicator: 'Optional',
              onPressed: () {},
            ),
          ),
        );
        final label = tester.getRect(find.text('Region'));
        final indicator = tester.getRect(find.text('Optional'));
        expect(indicator.left, greaterThan(label.right));
        expect(indicator.center.dy, closeTo(label.center.dy, 2));
      });

      testWidgets('no indicator by default', (tester) async {
        await tester.pumpWidget(
          host(SeedFieldButton(label: 'Region', onPressed: () {})),
        );
        expect(find.text('Optional'), findsNothing);
      });
    });
  });

  group('text input pointer focus', () {
    testWidgets('clearing by touch keeps the keyboard open', (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final changes = <String>[];
      await tester.pumpWidget(
        seedAppSized(
          SeedTextInput(
            clearable: true,
            focusNode: focus,
            onValueChange: (change) => changes.add(change.value),
          ),
        ),
      );
      final input = find.byType(EditableText);
      await tester.enterText(input, 'seed');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      expect(changes, ['seed', '']);
      expect(tester.widget<EditableText>(input).controller.text, isEmpty);
      expect(focus.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    });

    testWidgets(
      'padding and affixes focus the editor and keep mouse taps inside',
      (tester) async {
        final node = FocusNode();
        addTearDown(node.dispose);
        var outside = 0;
        await tester.pumpWidget(
          seedAppNarrow(
            SeedTextInput(
              focusNode: node,
              prefixText: 'prefix',
              suffixText: 'suffix',
              onTapOutside: (_) {
                outside++;
                node.unfocus();
              },
            ),
          ),
        );
        final padding =
            tester.getRect(find.byType(SeedTextInput)).centerLeft +
            const Offset(3, 0);
        for (final point in [
          padding,
          tester.getCenter(find.text('prefix')),
          tester.getCenter(find.text('suffix')),
        ]) {
          await tester.tapAt(point);
          await tester.pump();
          expect(node.hasPrimaryFocus, isTrue);
          expect(tester.testTextInput.isVisible, isTrue);
          final mouse = await tester.startGesture(
            point,
            kind: PointerDeviceKind.mouse,
          );
          await tester.pump();
          expect(outside, 0);
          expect(node.hasPrimaryFocus, isTrue);
          await mouse.up();
          await mouse.removePointer();
          node.unfocus();
          await tester.pump();
        }
        await tester.tap(find.byType(TextField));
        await tester.pump();
        await tester.tapAt(const Offset(1, 1), kind: PointerDeviceKind.mouse);
        await tester.pump();
        expect(outside, 1);
        expect(node.hasFocus, isFalse);
      },
    );

    testWidgets('decoration respects editor focusability and nested actions', (
      tester,
    ) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      var suffixTaps = 0;
      var editorTaps = 0;
      for (final (disabled, readOnly, canFocus) in [
        (true, false, true),
        (false, true, true),
        (false, false, false),
        (false, false, true),
      ]) {
        await tester.pumpWidget(
          seedAppNarrow(
            SeedField(
              disabled: disabled,
              readOnly: readOnly,
              child: SeedTextInput(
                focusNode: node,
                canRequestFocus: canFocus,
                prefixText: 'prefix',
                onTap: () => editorTaps++,
                suffixIcon: GestureDetector(
                  onTap: () => suffixTaps++,
                  child: const Icon(Icons.info),
                ),
              ),
            ),
          ),
        );
        if (disabled || readOnly || !canFocus) {
          await tester.tap(find.text('prefix'));
          await tester.pump();
          expect(node.hasFocus, isFalse);
        }
      }
      await tester.tap(find.byIcon(Icons.info));
      await tester.pump();
      expect(suffixTaps, 1);
      expect(node.hasFocus, isFalse);
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(editorTaps, 1);
      expect(node.hasPrimaryFocus, isTrue);
    });
  });

  testWidgets('field indicator gap follows the text scale', (tester) async {
    for (final scale in [1.0, 2.0]) {
      await tester.pumpWidget(
        scaledApp(
          const SeedField(
            label: 'Label',
            indicatorText: '(optional)',
            child: SizedBox.shrink(),
          ),
          scale: scale,
        ),
      );
      final label = tester.getRect(find.text('Label'));
      final indicator = tester.getRect(find.text('(optional)'));
      expect(indicator.left - label.right, closeTo(4 * scale, .01));
    }
  });
}
