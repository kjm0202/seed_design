import 'dart:convert';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/restorable_app.dart';

class _DateSelectionCodec extends Codec<DateTime, String> {
  const _DateSelectionCodec();

  @override
  Converter<DateTime, String> get encoder => const _DateSelectionEncoder();

  @override
  Converter<String, DateTime> get decoder => const _DateSelectionDecoder();
}

class _DateSelectionEncoder extends Converter<DateTime, String> {
  const _DateSelectionEncoder();

  @override
  String convert(DateTime input) => input.toIso8601String();
}

class _DateSelectionDecoder extends Converter<String, DateTime> {
  const _DateSelectionDecoder();

  @override
  DateTime convert(String input) => DateTime.parse(input);
}

void main() {
  testWidgets('unmatched popup width honors alignment and custom suffix', (
    tester,
  ) async {
    const groups = [
      SeedSelectGroup(
        items: [SeedSelectItem(value: 'a', label: 'Apple')],
      ),
    ];
    Future<Rect> open(SeedSelectFormField<String> field) async {
      await tester.pumpWidget(restorableApp(Form(child: field)));
      await tester.tap(find.byType(SeedInputButton));
      await tester.pumpAndSettle();
      return tester.getRect(find.byType(SingleChildScrollView));
    }

    final centered = await open(
      SeedSelectFormField(groups: groups, matchWidth: false),
    );
    final trigger = tester.getRect(find.byType(SeedInputButton));
    expect(centered.width, lessThan(trigger.width));
    expect(centered.center.dx, closeTo(trigger.center.dx, .5));
    expect(find.byIcon(Icons.keyboard_arrow_down), findsOneWidget);
    await tester.tap(find.text('Apple'));
    await tester.pumpAndSettle();

    final aligned = await open(
      SeedSelectFormField(
        groups: groups,
        matchWidth: false,
        align: SeedOverlayAlign.start,
        suffixIcon: const Icon(Icons.star),
      ),
    );
    expect(aligned.left, closeTo(trigger.left, .5));
    expect(find.byIcon(Icons.star), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_down), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Apple'), findsOneWidget);
  });

  testWidgets(
    'description keeps ancestor focus and name until a local label takes precedence',
    (tester) async {
      final form = GlobalKey<FormState>();
      final focus = FocusNode();
      addTearDown(focus.dispose);
      Future<void> mount({String? label, String? description}) async {
        await tester.pumpWidget(
          restorableApp(
            Form(
              key: form,
              child: SeedField(
                label: 'Fruit',
                focusNode: focus,
                required: true,
                showRequiredIndicator: false,
                child: SeedSelectFormField<String>(
                  label: label,
                  description: description,
                  placeholder: 'Pick one',
                  groups: const [
                    SeedSelectGroup(
                      items: [SeedSelectItem(value: 'a', label: 'Apple')],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await mount(description: 'Choose one');
      await tester.tap(find.text('Fruit'));
      await tester.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isTrue);
      expect(find.text('Apple'), findsNothing);
      final trigger = find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            widget.properties.expanded != null,
      );
      final node = tester.getSemantics(trigger);
      expect(node.label, 'Fruit');
      expect(node.flagsCollection.isRequired.toBoolOrNull(), isTrue);
      expect(form.currentState!.validate(), isTrue);
      final select = tester.state(find.byType(SeedSelect<String>));
      await mount();
      expect(focus.hasPrimaryFocus, isTrue);
      expect(tester.getSemantics(trigger).label, 'Fruit');
      await tester.tap(find.text('Pick one'));
      await tester.pumpAndSettle();
      expect(find.text('Apple'), findsOneWidget);
      await mount(label: 'Variety', description: 'Local description');
      expect(tester.state(find.byType(SeedSelect<String>)), same(select));
      expect(find.text('Apple'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Variety'));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(trigger).label, 'Variety');
      expect(
        tester
            .widget<SeedInputButton>(find.byType(SeedInputButton))
            .focusNode!
            .hasPrimaryFocus,
        isTrue,
      );
      expect(focus.hasFocus, isFalse);
    },
  );

  testWidgets('required read-only Form selection has no implicit validator', (
    tester,
  ) async {
    final form = GlobalKey<FormState>();
    await tester.pumpWidget(
      restorableApp(
        Form(
          key: form,
          child: SeedSelectFormField<String>(
            label: 'Fruit',
            required: true,
            readOnly: true,
            groups: const [],
          ),
        ),
      ),
    );
    expect(form.currentState!.validate(), isTrue);
    expect(find.text('*'), findsNothing);
    final node = tester.getSemantics(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.button == true &&
            widget.properties.readOnly == true,
      ),
    );
    expect(node.flagsCollection.isRequired.toBoolOrNull(), isTrue);
  });

  group('Form validation, reset and restoration', () {
    testWidgets(
      'select Form adapter validates saves and resets its single selection',
      (tester) async {
        final form = GlobalKey<FormState>();
        List<String>? saved;
        var resets = 0;
        await tester.pumpWidget(
          restorableApp(
            Form(
              key: form,
              child: SeedSelectFormField<String>(
                groups: const [
                  SeedSelectGroup(
                    items: [
                      SeedSelectItem(value: 'a', label: 'Apple'),
                      SeedSelectItem(value: 'b', label: 'Banana'),
                    ],
                  ),
                ],
                validator: (value) => value!.isEmpty ? 'Choose fruit' : null,
                onSaved: (value) => saved = value,
                onReset: () => resets++,
              ),
            ),
          ),
        );
        expect(form.currentState!.validate(), isFalse);
        await tester.pump();
        expect(find.text('Choose fruit'), findsOneWidget);
        await tester.tap(find.text('Select an option'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Banana'));
        await tester.pumpAndSettle();
        expect(form.currentState!.validate(), isTrue);
        form.currentState!.save();
        expect(saved, ['b']);
        form.currentState!.reset();
        await tester.pumpAndSettle();
        expect(resets, 1);
        expect(find.text('Select an option'), findsOneWidget);
        expect(find.text('Banana'), findsNothing);
      },
    );

    testWidgets(
      'Select Form restores its selection for display validation and saving',
      (tester) async {
        final form = GlobalKey<FormState>();
        final changes = <List<String>>[];
        List<String>? validated;
        List<String>? saved;
        var resets = 0;
        await tester.pumpWidget(
          restorableApp(
            Form(
              key: form,
              child: SeedSelectFormField<String>(
                restorationId: 'fruit',
                defaultValue: const ['a'],
                groups: const [
                  SeedSelectGroup(
                    items: [
                      SeedSelectItem(value: 'a', label: 'Apple'),
                      SeedSelectItem(value: 'b', label: 'Banana'),
                    ],
                  ),
                ],
                validator: (value) {
                  validated = value;
                  return value?.singleOrNull == 'b' ? null : 'Choose banana';
                },
                onSaved: (value) => saved = value,
                onReset: () => resets++,
                onValueChange: changes.add,
              ),
            ),
          ),
        );
        await tester.tap(find.text('Apple'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Banana'));
        await tester.pumpAndSettle();
        expect(find.text('Banana'), findsOneWidget);

        await tester.restartAndRestore();
        expect(find.text('Banana'), findsOneWidget);
        expect(form.currentState!.validate(), isTrue);
        expect(validated, ['b']);
        form.currentState!.save();
        expect(saved, ['b']);

        form.currentState!.reset();
        await tester.pumpAndSettle();
        expect(resets, 1);
        await tester.restartAndRestore();
        expect(find.text('Apple'), findsOneWidget);
        form.currentState!.save();
        expect(saved, ['a']);
        expect(changes, [
          ['b'],
        ]);
      },
    );

    testWidgets(
      'Select Form restores ordered custom values and a cleared selection',
      (tester) async {
        final form = GlobalKey<FormState>();
        final earlier = DateTime.utc(2025);
        final later = DateTime.utc(2026);
        List<DateTime>? saved;
        await tester.pumpWidget(
          restorableApp(
            Form(
              key: form,
              child: SeedSelectFormField<DateTime>(
                restorationId: 'years',
                restorationValueCodec: const _DateSelectionCodec(),
                multiple: true,
                showClear: true,
                defaultValue: [later],
                groups: [
                  SeedSelectGroup(
                    items: [
                      SeedSelectItem(value: earlier, label: '2025'),
                      SeedSelectItem(value: later, label: '2026'),
                    ],
                  ),
                ],
                onSaved: (value) => saved = value,
              ),
            ),
          ),
        );
        await tester.tap(find.text('2026'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('2025'));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        await tester.restartAndRestore();
        expect(find.text('2026, 2025'), findsOneWidget);
        form.currentState!.save();
        expect(saved, [later, earlier]);

        await tester.tap(find.byIcon(Icons.cancel));
        await tester.pumpAndSettle();
        await tester.restartAndRestore();
        expect(find.text('Select an option'), findsOneWidget);
        form.currentState!.save();
        expect(saved, isEmpty);
      },
    );

    testWidgets('Select Form falls back for custom values without a codec', (
      tester,
    ) async {
      await tester.pumpWidget(
        restorableApp(
          SeedSelectFormField<Object>(
            restorationId: 'fruit',
            defaultValue: const ['a'],
            groups: [
              SeedSelectGroup(
                items: [
                  const SeedSelectItem(value: 'a', label: 'Apple'),
                  const SeedSelectItem(value: 'b', label: 'Banana'),
                  SeedSelectItem(
                    value: Uri(path: 'pear'),
                    label: 'Pear',
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('Apple'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Banana'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Banana'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pear'));
      await tester.pumpAndSettle();
      expect(find.text('Pear'), findsOneWidget);

      await tester.restartAndRestore();
      expect(find.text('Apple'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final parentValue in <List<String>?>[
      const ['a'],
      const [],
      null,
    ]) {
      testWidgets('Select Form restores with parent selection $parentValue', (
        tester,
      ) async {
        final form = GlobalKey<FormState>();
        final changes = <List<String>>[];
        var parentControls = false;
        List<String>? validated;
        List<String>? saved;
        await tester.pumpWidget(
          restorableApp(
            Builder(
              builder: (context) => Form(
                key: form,
                child: SeedSelectFormField<String>(
                  restorationId: 'fruit',
                  value: parentControls ? parentValue : null,
                  controlled: parentControls && parentValue == null,
                  defaultValue: const ['a'],
                  groups: const [
                    SeedSelectGroup(
                      items: [
                        SeedSelectItem(value: 'a', label: 'Apple'),
                        SeedSelectItem(value: 'b', label: 'Banana'),
                      ],
                    ),
                  ],
                  validator: (value) {
                    validated = value;
                    return null;
                  },
                  onSaved: (value) => saved = value,
                  onValueChange: changes.add,
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Apple'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Banana'));
        await tester.pumpAndSettle();

        parentControls = true;
        await tester.restartAndRestore();
        final label = parentValue?.isNotEmpty == true
            ? 'Apple'
            : 'Select an option';
        expect(find.text(label), findsOneWidget);
        expect(form.currentState!.validate(), isTrue);
        expect(validated, parentValue);
        form.currentState!.reset();
        await tester.pumpAndSettle();
        expect(find.text(label), findsOneWidget);
        form.currentState!.save();
        expect(saved, parentValue);
        expect(changes, [
          ['b'],
        ]);
      });
    }

    testWidgets(
      'controlled empty Select proposals and reset preserve parent ownership',
      (tester) async {
        final form = GlobalKey<FormState>();
        final changes = <List<String>>[];
        List<String>? saved;
        await tester.pumpWidget(
          restorableApp(
            Form(
              key: form,
              child: SeedSelectFormField<String>(
                value: const [],
                groups: const [
                  SeedSelectGroup(
                    items: [SeedSelectItem(value: 'a', label: 'Apple')],
                  ),
                ],
                onValueChange: changes.add,
                onSaved: (value) => saved = value,
              ),
            ),
          ),
        );
        await tester.tap(find.text('Select an option'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Apple'));
        await tester.pumpAndSettle();
        expect(changes, [
          ['a'],
        ]);
        expect(find.text('Select an option'), findsOneWidget);
        form.currentState!.reset();
        form.currentState!.save();
        expect(saved, isEmpty);
      },
    );
  });
}
