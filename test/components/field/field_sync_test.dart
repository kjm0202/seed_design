import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart' show SemanticsValidationResult;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  final editors = find.byType(EditableText);

  for (final (custom, useCallback, neighborEnabled) in [
    (false, false, false),
    (false, true, false),
    (true, true, false),
    (true, true, true),
  ]) {
    testWidgets(
      'unfocused decoration is outside '
      '(builder=$custom, callback=$useCallback, neighborEnabled=$neighborEnabled)',
      (tester) async {
        final active = FocusNode();
        addTearDown(active.dispose);
        var outside = 0;
        var neighborOutside = 0;
        final TapRegionCallback? onTapOutside = useCallback
            ? (_) {
                outside++;
                active.unfocus();
              }
            : null;
        await tester.pumpWidget(
          seedAppNarrow(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SeedTextInput(
                  focusNode: active,
                  prefixText: 'Own prefix',
                  onTapOutside: onTapOutside,
                  inputBuilder: custom
                      ? (_, controller, focusNode) => TextField(
                          controller: controller,
                          focusNode: focusNode,
                          onTapOutside: onTapOutside,
                        )
                      : null,
                ),
                SeedTextInput(
                  enabled: neighborEnabled,
                  prefixText: 'Neighbor prefix',
                  inputBuilder: custom
                      ? (_, controller, focusNode) => TextField(
                          controller: controller,
                          focusNode: focusNode,
                          onTapOutside: (_) => neighborOutside++,
                        )
                      : null,
                ),
              ],
            ),
          ),
        );

        await tester.tap(editors.first);
        await tester.pump();
        expect(active.hasPrimaryFocus, isTrue);
        await tester.tap(
          find.text('Own prefix'),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        expect(active.hasPrimaryFocus, isTrue);
        expect(outside, 0);

        await tester.tap(
          find.text('Neighbor prefix'),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        expect(outside, useCallback ? 1 : 0);
        expect(active.hasFocus, isFalse);
        if (neighborEnabled) {
          expect(
            tester.widget<EditableText>(editors.last).focusNode.hasFocus,
            isTrue,
          );
          await tester.tap(
            find.text('Neighbor prefix'),
            kind: PointerDeviceKind.mouse,
          );
          await tester.pump();
          expect(neighborOutside, 0);
          expect(
            tester.widget<EditableText>(editors.last).focusNode.hasFocus,
            isTrue,
          );
        }
      },
    );
  }

  testWidgets('preserves external Flutter text field tap regions', (
    tester,
  ) async {
    final active = FocusNode();
    addTearDown(active.dispose);
    var taps = 0;
    var outside = 0;
    await tester.pumpWidget(
      seedAppNarrow(
        Column(
          children: [
            SeedTextInput(focusNode: active, onTapOutside: (_) => outside++),
            TextFieldTapRegion(
              child: GestureDetector(
                onTap: () => taps++,
                child: const Text('Accessory'),
              ),
            ),
          ],
        ),
      ),
    );

    await tester.tap(editors);
    await tester.pump();
    await tester.tap(find.text('Accessory'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(taps, 1);
    expect(outside, 0);
    expect(active.hasPrimaryFocus, isTrue);
  });

  testWidgets('editing each input changes only that input', (tester) async {
    await tester.pumpWidget(
      seedAppNarrow(
        const SeedField(
          label: 'Pair',
          child: Column(
            children: [
              SeedTextInput(defaultValue: 'A'),
              SeedTextInput(defaultValue: 'B'),
            ],
          ),
        ),
      ),
    );
    List<String> texts() => tester
        .widgetList<EditableText>(editors)
        .map((editor) => editor.controller.text)
        .toList();

    await tester.tap(editors.first);
    await tester.pump();
    tester.testTextInput.enterText('X');
    await tester.pump();
    expect(texts(), ['X', 'B']);

    await tester.tap(editors.last);
    await tester.pump();
    tester.testTextInput.enterText('Y');
    await tester.pump();
    expect(texts(), ['X', 'Y']);

    await tester.tap(find.text('Pair'));
    await tester.pump();
    expect(
      tester.widget<EditableText>(editors.first).focusNode.hasPrimaryFocus,
      isTrue,
    );
  });

  testWidgets('label selects the first focusable registered input', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppNarrow(
        const SeedField(
          label: 'Pair',
          child: Column(
            children: [SeedTextInput(canRequestFocus: false), SeedTextInput()],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Pair'));
    await tester.pump();
    expect(
      tester.widget<EditableText>(editors.last).focusNode.hasPrimaryFocus,
      isTrue,
    );
    expect(
      tester.widget<EditableText>(editors.first).focusNode.hasFocus,
      isFalse,
    );
  });

  testWidgets('a Field focus node still supports a single implicit input', (
    tester,
  ) async {
    final external = FocusNode();
    addTearDown(external.dispose);
    await tester.pumpWidget(
      seedAppNarrow(
        SeedField(
          label: 'Account',
          focusNode: external,
          child: const SeedTextInput(),
        ),
      ),
    );
    expect(tester.widget<EditableText>(editors).focusNode, same(external));
    await tester.tap(find.text('Account'));
    await tester.pump();
    expect(external.hasPrimaryFocus, isTrue);
  });

  testWidgets('only one implicit editor uses the external Field node', (
    tester,
  ) async {
    final external = FocusNode();
    addTearDown(external.dispose);
    await tester.pumpWidget(
      seedAppNarrow(
        SeedField(
          label: 'Pair',
          focusNode: external,
          child: const Column(children: [SeedTextInput(), SeedTextInput()]),
        ),
      ),
    );
    expect(
      tester.widget<EditableText>(editors.first).focusNode,
      same(external),
    );
    final other = tester.widget<EditableText>(editors.last).focusNode;
    expect(other, isNot(same(external)));
    await tester.tap(editors.last);
    await tester.pump();
    expect(other.hasPrimaryFocus, isTrue);
    await tester.tap(find.text('Pair'));
    await tester.pump();
    expect(external.hasPrimaryFocus, isTrue);
  });

  testWidgets('explicit Field and editor nodes retain their own targets', (
    tester,
  ) async {
    final labelTarget = FocusNode();
    final editor = FocusNode();
    addTearDown(labelTarget.dispose);
    addTearDown(editor.dispose);
    await tester.pumpWidget(
      seedAppNarrow(
        SeedField(
          label: 'Account',
          focusNode: labelTarget,
          child: Column(
            children: [
              Focus(focusNode: labelTarget, child: const Text('Other target')),
              SeedTextInput(focusNode: editor),
            ],
          ),
        ),
      ),
    );
    await tester.tap(editors);
    await tester.pump();
    expect(editor.hasPrimaryFocus, isTrue);
    await tester.tap(find.text('Account'));
    await tester.pump();
    expect(labelTarget.hasPrimaryFocus, isTrue);
  });

  testWidgets('the editor exposes its effective name and states once', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      for (final (
            fieldLabel,
            fieldRequired,
            fieldInvalid,
            inputRequired,
            inputInvalid,
          )
          in [
            (null, false, false, true, true),
            ('Field name', false, false, true, true),
            ('Field name', true, true, false, false),
            (null, true, false, false, true),
            (null, false, true, true, false),
            (null, false, false, true, false),
            (null, false, false, false, true),
            (null, false, false, false, false),
          ]) {
        await tester.pumpWidget(
          seedAppNarrow(
            SeedField(
              label: fieldLabel,
              required: fieldRequired,
              invalid: fieldInvalid,
              child: SeedTextInput(
                semanticsLabel: 'Account',
                required: inputRequired,
                invalid: inputInvalid,
              ),
            ),
          ),
        );
        final nodes = tester.semantics.simulatedAccessibilityTraversal();
        final named = nodes
            .where((n) => n.label == (fieldLabel ?? 'Account'))
            .single;
        final data = named.getSemanticsData();
        expect(data.flagsCollection.isTextField, isTrue);
        expect(
          data.flagsCollection.isRequired.toBoolOrNull() == true,
          fieldRequired || inputRequired,
        );
        expect(
          data.validationResult,
          fieldInvalid || inputInvalid
              ? SemanticsValidationResult.invalid
              : SemanticsValidationResult.none,
        );
        if (fieldLabel != null) {
          expect(nodes.where((n) => n.label.contains('Account')), isEmpty);
        }
      }
    } finally {
      handle.dispose();
    }
  });

  testWidgets('swapping a controller updates the mounted FormField', (
    tester,
  ) async {
    final formKey = GlobalKey<FormState>();
    final first = TextEditingController(text: 'a');
    final second = TextEditingController(text: 'b');
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    TextEditingController? controller = first;
    var formChanges = 0;
    final edits = <String>[];
    final saved = <String?>[];
    final validated = <String?>[];
    late StateSetter update;
    await tester.pumpWidget(
      seedAppNarrow(
        Form(
          key: formKey,
          onChanged: () => formChanges++,
          child: StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return SeedTextField(
                controller: controller,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                onChanged: edits.add,
                onSaved: saved.add,
                validator: (value) {
                  validated.add(value);
                  return value == 'b' ? 'Invalid b' : null;
                },
              );
            },
          ),
        ),
      ),
    );
    final form = formKey.currentState!;
    final field = form.fields.single;
    String displayed() => tester.widget<EditableText>(editors).controller.text;

    expect(field.value, 'a');
    update(() => controller = second);
    await tester.pump();
    expect(displayed(), 'b');
    expect(form.fields.single, same(field));
    expect(field.value, 'b');
    expect(field.hasInteractedByUser, isFalse);
    expect(formChanges, 0);
    expect(edits, isEmpty);
    expect(validated, isEmpty);

    final fieldWidget = field.widget;
    second.selection = const TextSelection.collapsed(offset: 1);
    await tester.pump();
    expect(field.widget, same(fieldWidget));
    expect(formChanges, 0);

    form.save();
    expect(saved, ['b']);
    expect(form.validate(), isFalse);
    expect(validated, ['b']);
    await tester.pump();
    expect(find.text('Invalid b'), findsOneWidget);

    first.text = 'detached';
    await tester.pump();
    expect(field.value, 'b');
    second.text = 'c';
    expect(field.value, 'c');
    await tester.pump();
    expect(formChanges, 1);
    expect(edits, isEmpty);

    update(() => controller = null);
    await tester.pump();
    expect(displayed(), 'c');
    expect(field.value, 'c');
    expect(formChanges, 1);

    await tester.enterText(editors, 'typed');
    expect(field.value, 'typed');
    expect(edits, ['typed']);
    form.reset();
    await tester.pump();
    expect(displayed(), 'c');
    expect(field.value, 'c');
  });
}
