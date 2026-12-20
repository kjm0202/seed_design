import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  testWidgets('releasing value restores the draft, count and saved text', (
    tester,
  ) async {
    final form = GlobalKey<FormState>();
    final edits = <String>[];
    String? saved;
    Future<void> pump(String? value) => tester.pumpWidget(
      seedAppSized(
        Form(
          key: form,
          child: SeedTextField(
            value: value,
            defaultValue: 'seed',
            maxGraphemeCount: 10,
            onChanged: edits.add,
            onSaved: (text) => saved = text,
          ),
        ),
      ),
    );
    await pump(null);
    await tester.enterText(find.byType(EditableText), 'A');
    await tester.pump();
    await pump('BB');
    expect(find.text('2/10', findRichText: true), findsOneWidget);
    await pump(null);
    expect(find.text('1/10', findRichText: true), findsOneWidget);
    expect(form.currentState!.fields.single.value, 'A');
    form.currentState!.save();
    expect(saved, 'A');
    expect(edits, ['A']);
    form.currentState!.reset();
    await tester.pump();
    expect(find.text('seed'), findsOneWidget);
  });

  testWidgets('explicit invalid gates messages and keeps forced errors', (
    tester,
  ) async {
    for (final textarea in [false, true]) {
      final input = textarea ? SeedTextField.textarea : SeedTextField.new;
      Future<void> pump(bool? invalid, {String? message, String? forced}) =>
          tester.pumpWidget(
            seedAppSized(
              input(
                semanticsLabel: 'Address',
                invalid: invalid,
                description: 'Help',
                errorMessage: message,
                forceErrorText: forced,
              ),
            ),
          );
      await pump(false, message: 'Error');
      final editor = find.bySemanticsLabel('Address');
      expect(editor, findsOneWidget);
      expect(tester.getSemantics(editor).hint, 'Help');
      expect(find.text('Help'), findsOneWidget);
      expect(find.text('Error'), findsNothing);
      expect(tester.widget<SeedField>(find.byType(SeedField)).invalid, isFalse);
      await pump(true);
      expect(tester.widget<SeedField>(find.byType(SeedField)).invalid, isTrue);
      expect(find.text('Help'), findsOneWidget);
      await pump(true, message: 'Error');
      expect(find.text('Error'), findsOneWidget);
      await pump(false, message: 'Error', forced: 'Forced');
      expect(find.text('Forced'), findsOneWidget);
      await pump(null, message: 'Error');
      expect(find.text('Error'), findsOneWidget);
    }
  });

  for (final done in [true, false]) {
    for (final acceptsEdit in [false, true]) {
      testWidgets(
        'validates the parent value after immediate ${done ? 'Done' : 'blur'} '
        'when the parent ${acceptsEdit ? 'accepts' : 'rejects'} an edit',
        (tester) async {
          const initial = '42';
          const proposal = '42x';
          const validationError = 'Unexpected value';
          final expected = acceptsEdit ? proposal : initial;
          final expectedError = acceptsEdit && !done ? 'Invalid edit' : null;
          final focus = FocusNode();
          addTearDown(focus.dispose);
          final form = GlobalKey<FormState>();
          final proposals = <String>[];
          final validated = <String?>[];
          String? saved;
          var controlledValue = initial;

          await tester.pumpWidget(
            MaterialApp(
              theme: SeedThemeData.light().toThemeData(),
              home: Scaffold(
                body: Form(
                  key: form,
                  autovalidateMode: done
                      ? AutovalidateMode.disabled
                      : AutovalidateMode.onUnfocus,
                  child: StatefulBuilder(
                    builder: (context, setState) => SeedTextField(
                      value: controlledValue,
                      focusNode: focus,
                      autovalidateMode: done
                          ? AutovalidateMode.onUnfocus
                          : AutovalidateMode.disabled,
                      textInputAction: TextInputAction.done,
                      onValueChange: (change) {
                        proposals.add(change.value);
                        if (acceptsEdit) {
                          setState(() => controlledValue = change.value);
                        }
                      },
                      validator: (value) {
                        validated.add(value);
                        return value == expected
                            ? expectedError
                            : validationError;
                      },
                      onSaved: (value) => saved = value,
                    ),
                  ),
                ),
              ),
            ),
          );
          final editor = find.byType(EditableText);
          await tester.showKeyboard(editor);
          await tester.pump();
          expect(focus.hasPrimaryFocus, isTrue);
          expect(validated, isEmpty);

          tester.testTextInput.updateEditingValue(
            const TextEditingValue(
              text: proposal,
              selection: TextSelection.collapsed(offset: proposal.length),
            ),
          );
          if (done) {
            await tester.testTextInput.receiveAction(TextInputAction.done);
          } else {
            focus.unfocus();
          }

          await tester.pumpAndSettle();
          expect(focus.hasFocus, isFalse);
          expect(proposals, [proposal]);
          expect(tester.widget<EditableText>(editor).controller.text, expected);
          final field = form.currentState!.fields.single;
          expect(
            [validated, field.errorText],
            [
              [expected],
              expectedError,
            ],
          );
          expect(find.text(validationError), findsNothing);
          if (expectedError != null) {
            expect(find.text(expectedError), findsOneWidget);
          }
          expect(field.value, expected);
          form.currentState!.save();
          expect(saved, expected);
        },
      );
    }
  }
}
