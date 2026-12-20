import 'dart:ui' show SemanticsAction, SemanticsInputType, Tristate;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

Widget _host(Widget child, {double textScale = 1}) => MaterialApp(
  locale: const Locale('ko'),
  supportedLocales: const [Locale('en'), Locale('ko')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: SeedThemeData.light(fontFamily: seedTestFontFamily).toThemeData(),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        body: Center(
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    ),
  ),
);

Finder get _editable => find.byType(EditableText);
Finder get _clearButton => find.bySemanticsLabel('지우기');

FocusNode _inputFocus(WidgetTester tester) =>
    tester.widget<EditableText>(_editable).focusNode;

String _text(WidgetTester tester) =>
    tester.widget<EditableText>(_editable).controller.text;

void main() {
  group('Directional layout', () {
    for (final direction in TextDirection.values) {
      final rtl = direction == TextDirection.rtl;
      Widget host(Widget child) => seedAppSized(
        Directionality(textDirection: direction, child: child),
        width: 320,
      );

      testWidgets('search input keeps its start and end in ${direction.name}', (
        tester,
      ) async {
        await tester.pumpWidget(
          host(
            const SeedSearchInput(
              defaultValue: 'query',
              clearButtonLabel: 'Clear query',
            ),
          ),
        );
        final bounds = tester.getRect(find.byType(SeedSearchInput));
        final input = tester.getRect(find.byType(EditableText));
        final clear = find.bySemanticsLabel('Clear query');
        final button = tester.getRect(clear);
        expect(rtl ? bounds.right - input.right : input.left - bounds.left, 16);
        expect(
          rtl ? button.left - bounds.left : bounds.right - button.right,
          4,
        );
        expect(button.size, const Size(44, 44));
        await tester.tap(clear);
        await tester.pumpAndSettle();
        expect(find.text('query'), findsNothing);
      });
    }
  });

  group('SeedPressable focus (why the clear button needs extra handling)', () {
    testWidgets('a mouse click moves focus from input to pressable', (
      tester,
    ) async {
      final inputFocus = FocusNode();
      addTearDown(inputFocus.dispose);
      await tester.pumpWidget(
        _host(
          Row(
            children: [
              Expanded(child: TextField(focusNode: inputFocus)),
              SeedPressable(
                semanticsLabel: 'plain',
                onTap: () {},
                child: const SizedBox(width: 44, height: 44),
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(inputFocus.hasFocus, isTrue);

      await tester.tap(
        find.bySemanticsLabel('plain'),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(inputFocus.hasFocus, isFalse);
    });
  });

  group('SeedSearchInput rendering', () {
    testWidgets('uses the search-input.yaml tokens', (tester) async {
      await tester.pumpWidget(
        _host(const SeedSearchInput(placeholder: '검색어를 입력하세요')),
      );
      final root = find.byType(SeedSearchInput);
      expect(tester.getSize(root).height, 44);

      final container = tester.widget<Container>(
        find.descendant(of: root, matching: find.byType(Container)).first,
      );
      final decoration = container.decoration! as BoxDecoration;
      final theme = SeedThemeData.light(fontFamily: seedTestFontFamily);
      expect(decoration.color, theme.colorScheme.bg.neutralWeak);
      expect(decoration.borderRadius, SeedBorderRadius.r2_5);
      expect(
        container.padding?.resolve(TextDirection.ltr),
        const EdgeInsets.only(left: SeedDimension.x4, right: SeedDimension.x1),
      );

      final editable = tester.widget<EditableText>(_editable);
      expect(editable.style.fontSize, theme.typography.t6Regular.fontSize);
      expect(editable.style.fontWeight, theme.typography.t6Regular.fontWeight);
      expect(editable.style.color, theme.colorScheme.fg.neutral);
      expect(editable.textInputAction, TextInputAction.search);

      final hint = tester.widget<Text>(find.text('검색어를 입력하세요'));
      expect(hint.style?.color, theme.colorScheme.fg.placeholder);
      expect(hint.style?.fontSize, theme.typography.t6Regular.fontSize);
    });

    testWidgets('clear button is 44px with a 20px neutral-subtle icon', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const SeedSearchInput(defaultValue: '당근')));
      expect(tester.getSize(_clearButton), const Size(44, 44));
      final icon = tester.widget<Icon>(
        find.descendant(of: _clearButton, matching: find.byType(Icon)),
      );
      expect(icon.size, SeedDimension.x5);
      expect(
        icon.color,
        SeedThemeData.light(fontFamily: seedTestFontFamily)
            .colorScheme
            .fg
            .neutralSubtle,
      );
      // The button sits flush with the 4px right padding of the root.
      final rootRect = tester.getRect(find.byType(SeedSearchInput));
      expect(tester.getRect(_clearButton).right, rootRect.right - 4);
    });

    testWidgets('keeps the 44px height with a large text scale', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const SeedSearchInput(defaultValue: '당근'), textScale: 2),
      );
      expect(tester.getSize(find.byType(SeedSearchInput)).height, 44);
      expect(tester.takeException(), isNull);
    });

    testWidgets('exposes search semantics with localized labels', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(const SeedSearchInput(defaultValue: '당근')));

      final data = tester.getSemantics(_editable).getSemanticsData();
      expect(data.label, contains('검색'));
      expect(data.flagsCollection.isTextField, isTrue);
      expect(
        data.inputType,
        kIsWeb ? SemanticsInputType.text : SemanticsInputType.search,
      );
      expect(
        tester
            .getSemantics(_clearButton)
            .getSemanticsData()
            .flagsCollection
            .isButton,
        isTrue,
      );
      handle.dispose();
    });

    testWidgets('keeps a stable input type while composing a search', (
      tester,
    ) async {
      var value = '';
      final submissions = <String>[];
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => SeedSearchInput(
              value: value,
              onValueChange: (text) => setState(() => value = text),
              onSubmit: submissions.add,
            ),
          ),
        ),
      );
      SemanticsInputType type() =>
          tester.getSemantics(_editable).getSemanticsData().inputType;
      // On web, switching the DOM input from text to search for each
      // semantics update breaks an IME's in-progress syllable.
      final editingType = kIsWeb
          ? SemanticsInputType.text
          : SemanticsInputType.search;
      expect(type(), editingType);
      await tester.showKeyboard(_editable);
      await tester.pump();
      final editor = tester.state<EditableTextState>(_editable);
      expect(type(), editingType);
      for (final text in ['ㄷ', '다', '당']) {
        final edit = TextEditingValue(
          text: text,
          selection: const TextSelection.collapsed(offset: 1),
          composing: const TextRange(start: 0, end: 1),
        );
        tester.testTextInput.updateEditingValue(edit);
        await tester.pump();
        expect(type(), editingType);
        expect(tester.state<EditableTextState>(_editable), same(editor));
        expect(editor.currentTextEditingValue, edit);
        expect(value, text);
        expect(submissions, isEmpty);
      }
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(type(), editingType);
      expect(submissions, ['당']);
    });

    testWidgets('label overrides and SeedLocalizations apply', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          const SeedSearchInput(
            defaultValue: '당근',
            semanticsLabel: '동네 검색',
            clearButtonLabel: '검색어 지우기',
          ),
        ),
      );
      expect(
        tester.getSemantics(_editable).getSemanticsData().label,
        contains('동네 검색'),
      );
      expect(find.bySemanticsLabel('검색어 지우기'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: SeedThemeData.light().toThemeData(),
          home: const Scaffold(body: SeedSearchInput(defaultValue: 'a')),
        ),
      );
      expect(
        tester.getSemantics(_editable).getSemanticsData().label,
        contains('Search'),
      );
      expect(find.bySemanticsLabel('Clear'), findsOneWidget);
      handle.dispose();
    });
  });

  group('SeedSearchInput submit', () {
    for (final committed in ['서울', '서울역', '서울역점']) {
      testWidgets('same-frame search submits the committed value $committed', (
        tester,
      ) async {
        final submitted = <String>[];
        final value = ValueNotifier('서울');
        addTearDown(value.dispose);
        await tester.pumpWidget(
          _host(
            ValueListenableBuilder(
              valueListenable: value,
              builder: (_, text, _) => SeedSearchInput(
                value: text,
                onValueChange: (_) => value.value = committed,
                onSubmit: submitted.add,
              ),
            ),
          ),
        );
        await tester.showKeyboard(_editable);
        tester.testTextInput.enterText('서울역');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        expect(submitted, [committed]);
        expect(
          tester.widget<EditableText>(_editable).controller.text,
          committed,
        );
        expect(_inputFocus(tester).hasFocus, isFalse);
      });
    }

    testWidgets('onSubmit can move focus to another control', (tester) async {
      final nextFocus = FocusNode();
      addTearDown(nextFocus.dispose);
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              SeedSearchInput(onSubmit: (_) => nextFocus.requestFocus()),
              Focus(focusNode: nextFocus, child: const SizedBox(height: 10)),
            ],
          ),
        ),
      );
      await tester.showKeyboard(_editable);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();

      expect(_inputFocus(tester).hasFocus, isFalse);
      expect(nextFocus.hasFocus, isTrue);
    });

    testWidgets('calls onSubmit with the value and blurs by default', (
      tester,
    ) async {
      final submitted = <String>[];
      await tester.pumpWidget(_host(SeedSearchInput(onSubmit: submitted.add)));
      await tester.showKeyboard(_editable);
      await tester.enterText(_editable, '당근');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();

      expect(submitted, ['당근']);
      expect(_inputFocus(tester).hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('keeps focus when blurOnSubmit is false', (tester) async {
      final submitted = <String>[];
      await tester.pumpWidget(
        _host(SeedSearchInput(onSubmit: submitted.add, blurOnSubmit: false)),
      );
      await tester.showKeyboard(_editable);
      await tester.enterText(_editable, '당근');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();

      expect(submitted, ['당근']);
      expect(_inputFocus(tester).hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    });

    testWidgets('blurs on submit without onSubmit', (tester) async {
      await tester.pumpWidget(_host(const SeedSearchInput()));
      await tester.showKeyboard(_editable);
      await tester.enterText(_editable, '당근');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(_inputFocus(tester).hasFocus, isFalse);
    });

    testWidgets('submits committed Korean text when the action arrives '
        'during composition', (tester) async {
      final submitted = <String>[];
      final changes = <String>[];
      await tester.pumpWidget(
        _host(
          SeedSearchInput(
            onSubmit: submitted.add,
            onValueChange: changes.add,
            blurOnSubmit: false,
          ),
        ),
      );
      await tester.showKeyboard(_editable);
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '당그',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 1, end: 2),
        ),
      );
      await tester.pump();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '당근',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 1, end: 2),
        ),
      );
      await tester.pump();
      // Composing updates do not submit.
      expect(submitted, isEmpty);

      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();

      // One action submits once, with the composed syllable included.
      expect(submitted, ['당근']);
      final controller = tester.widget<EditableText>(_editable).controller;
      expect(controller.value.composing, TextRange.empty);
      expect(changes.last, '당근');
    });
  });

  group('SeedSearchInput clear button', () {
    testWidgets('Escape clears the latest web query before dismissing', (
      tester,
    ) async {
      final changes = <String>[];
      var dismissals = 0;
      await tester.pumpWidget(
        _host(
          CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): () {
                dismissals++;
              },
            },
            child: SeedSearchInput(onValueChange: changes.add),
          ),
        ),
      );
      await tester.showKeyboard(_editable);
      // The browser can deliver Escape before the clear button is built.
      tester.testTextInput.enterText('당근');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_text(tester), kIsWeb ? '' : '당근');
      expect(changes, kIsWeb ? ['당근', ''] : ['당근']);
      expect(dismissals, kIsWeb ? 0 : 1);
      expect(_inputFocus(tester).hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(dismissals, kIsWeb ? 1 : 2);
    });

    for (final submit in [true, false]) {
      testWidgets('browser focus then tap preserves editing state '
          '(submitted: $submit)', (tester) async {
        final changes = <String>[];
        await tester.pumpWidget(
          _host(SeedSearchInput(onValueChange: changes.add)),
        );
        await tester.enterText(_editable, 'seed42');
        await tester.pump();
        if (submit) {
          await tester.testTextInput.receiveAction(TextInputAction.search);
          await tester.pumpAndSettle();
        }
        expect(_inputFocus(tester).hasPrimaryFocus, !submit);

        // The web engine can replace the entire pointer sequence with these
        // two actions. Allow focus to settle before dispatching the click.
        final button = tester.getSemantics(_clearButton);
        button.owner!.performAction(button.id, SemanticsAction.focus);
        await tester.pumpAndSettle();
        final focusedButton = tester.getSemantics(_clearButton);
        expect(focusedButton.flagsCollection.isFocused, Tristate.isTrue);
        focusedButton.owner!.performAction(
          focusedButton.id,
          SemanticsAction.tap,
        );
        await tester.pumpAndSettle();

        expect(changes, ['seed42', '']);
        expect(_text(tester), isEmpty);
        expect(_clearButton, findsNothing);
        expect(_inputFocus(tester).hasPrimaryFocus, !submit);
        expect(tester.testTextInput.hasAnyClients, !submit);
        if (!submit) {
          tester.testTextInput.enterText('next');
          await tester.pump();
          expect(_text(tester), 'next');
        }
      }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
    }

    testWidgets('appears only with a value, clears and keeps focus (touch)', (
      tester,
    ) async {
      final changes = <String>[];
      await tester.pumpWidget(
        _host(SeedSearchInput(onValueChange: changes.add)),
      );
      expect(_clearButton, findsNothing);

      await tester.showKeyboard(_editable);
      await tester.enterText(_editable, '당근');
      await tester.pump();
      expect(_clearButton, findsOneWidget);

      await tester.tap(_clearButton);
      await tester.pump();

      expect(_text(tester), '');
      expect(changes.last, '');
      expect(_clearButton, findsNothing);
      expect(_inputFocus(tester).hasFocus, isTrue);

      // Typing continues right away.
      await tester.enterText(_editable, '오이');
      await tester.pump();
      expect(_text(tester), '오이');
      expect(changes.last, '오이');
    });

    testWidgets('keeps focus when clicked with a mouse', (tester) async {
      await tester.pumpWidget(_host(const SeedSearchInput()));
      await tester.showKeyboard(_editable);
      await tester.enterText(_editable, '당근');
      await tester.pump();

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(gesture.removePointer);
      await gesture.addPointer(location: tester.getCenter(_clearButton));
      await gesture.down(tester.getCenter(_clearButton));
      await tester.pump();
      expect(_inputFocus(tester).hasFocus, isTrue);
      await gesture.up();
      await tester.pump();

      expect(_text(tester), '');
      expect(_inputFocus(tester).hasFocus, isTrue);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('mouse clear after submit leaves the focus scope active', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const SeedSearchInput()));
      await tester.enterText(_editable, 'seed42');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      final scope = FocusManager.instance.primaryFocus;
      final editor = tester.state<EditableTextState>(_editable);
      expect(scope, isA<FocusScopeNode>());

      await tester.tap(_clearButton, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();

      expect(_text(tester), isEmpty);
      expect(tester.getSemantics(_editable).value, isEmpty);
      expect(tester.state<EditableTextState>(_editable), same(editor));
      expect(FocusManager.instance.primaryFocus, same(scope));
      expect(tester.testTextInput.hasAnyClients, isFalse);
    });

    testWidgets('keyboard activation clears and returns focus to the input', (
      tester,
    ) async {
      final changes = <String>[];
      await tester.pumpWidget(
        _host(SeedSearchInput(onValueChange: changes.add)),
      );
      await tester.showKeyboard(_editable);
      await tester.enterText(_editable, '당근');
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_inputFocus(tester).hasFocus, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(_text(tester), '');
      expect(changes.last, '');
      expect(_clearButton, findsNothing);
      expect(_inputFocus(tester).hasFocus, isTrue);

      await tester.enterText(_editable, '오이');
      expect(_text(tester), '오이');
    });

    testWidgets('leaves an unfocused input unfocused', (tester) async {
      final other = FocusNode();
      addTearDown(other.dispose);
      await tester.pumpWidget(
        _host(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Focus(focusNode: other, child: const SizedBox(height: 10)),
              const SeedSearchInput(defaultValue: '당근'),
            ],
          ),
        ),
      );
      other.requestFocus();
      await tester.pump();

      await tester.tap(_clearButton);
      await tester.pump();

      expect(_text(tester), '');
      expect(_inputFocus(tester).hasFocus, isFalse);
      expect(other.hasFocus, isTrue);
    });

    testWidgets('is hidden while disabled or read-only', (tester) async {
      await tester.pumpWidget(
        _host(const SeedSearchInput(defaultValue: '당근', enabled: false)),
      );
      expect(_clearButton, findsNothing);

      await tester.pumpWidget(
        _host(const SeedSearchInput(defaultValue: '당근', readOnly: true)),
      );
      expect(_clearButton, findsNothing);
      expect(tester.widget<EditableText>(_editable).readOnly, isTrue);

      await tester.pumpWidget(
        _host(
          const SeedFieldset(
            enabled: false,
            child: SeedSearchInput(defaultValue: '당근'),
          ),
        ),
      );
      expect(_clearButton, findsNothing);
    });
  });

  group('SeedSearchInput focus node ownership', () {
    const platforms = TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
      TargetPlatform.macOS,
    });

    testWidgets('replacing the focused search node keeps the editor active', (
      tester,
    ) async {
      final first = FocusNode();
      final second = FocusNode();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      final changes = <String>[];

      Widget build(FocusNode node) => seedAppSized(
        SeedSearchInput(focusNode: node, onValueChange: changes.add),
      );

      await tester.pumpWidget(build(first));
      final selectAllOnFocus = tester
          .widget<EditableText>(_editable)
          .selectAllOnFocus;
      await tester.tap(_editable);
      await tester.pump();
      expect(first.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);

      const composing = TextEditingValue(
        text: '동네',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 1, end: 2),
      );
      tester.testTextInput.updateEditingValue(composing);
      await tester.pump();
      final state = tester.state<EditableTextState>(_editable);
      tester.testTextInput.log.clear();

      await tester.pumpWidget(build(second));
      await tester.pump();
      expect(second.hasPrimaryFocus, isTrue);
      expect(first.hasFocus, isFalse);
      expect(tester.state<EditableTextState>(_editable), same(state));
      expect(state.currentTextEditingValue, composing);
      expect(
        tester.widget<EditableText>(_editable).selectAllOnFocus,
        selectAllOnFocus,
      );
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(
        tester.testTextInput.log.map((call) => call.method),
        isNot(contains(anyOf('TextInput.clearClient', 'TextInput.hide'))),
      );
      expect(changes, ['동네']);

      tester.testTextInput.enterText('동네 검색');
      await tester.pump();
      expect(state.currentTextEditingValue.text, '동네 검색');
      expect(changes, ['동네', '동네 검색']);
    }, variant: platforms);

    testWidgets('focus transfers between the internal and supplied nodes', (
      tester,
    ) async {
      final external = FocusNode();
      addTearDown(external.dispose);

      await tester.pumpWidget(seedAppSized(const SeedSearchInput()));
      final internal = tester.widget<EditableText>(_editable).focusNode;
      await tester.tap(_editable);
      await tester.pump();
      expect(internal.hasPrimaryFocus, isTrue);

      await tester.pumpWidget(
        seedAppSized(SeedSearchInput(focusNode: external)),
      );
      await tester.pump();
      expect(external.hasPrimaryFocus, isTrue);
      expect(internal.hasFocus, isFalse);

      await tester.pumpWidget(seedAppSized(const SeedSearchInput()));
      await tester.pump();
      expect(
        tester.widget<EditableText>(_editable).focusNode.hasPrimaryFocus,
        isTrue,
      );
      expect(external.hasFocus, isFalse);

      // The caller can attach the old node to another widget.
      await tester.pumpWidget(
        seedAppSized(Focus(focusNode: external, child: const SizedBox())),
      );
      external.requestFocus();
      await tester.pump();
      expect(external.hasPrimaryFocus, isTrue);
    });

    testWidgets('replacing an unfocused search node leaves other focus alone', (
      tester,
    ) async {
      final other = FocusNode();
      final first = FocusNode();
      final second = FocusNode();
      addTearDown(other.dispose);
      addTearDown(first.dispose);
      addTearDown(second.dispose);

      Widget build(FocusNode node) => seedAppSized(
        Column(
          children: [
            Focus(focusNode: other, child: const SizedBox(height: 10)),
            SeedSearchInput(focusNode: node),
          ],
        ),
      );

      await tester.pumpWidget(build(first));
      other.requestFocus();
      await tester.pump();
      expect(other.hasPrimaryFocus, isTrue);

      await tester.pumpWidget(build(second));
      await tester.pump();
      expect(other.hasPrimaryFocus, isTrue);
      expect(second.hasFocus, isFalse);
    });

    for (final fieldset in [false, true]) {
      testWidgets('focus is not transferred on disable (fieldset: $fieldset)', (
        tester,
      ) async {
        final first = FocusNode();
        final second = FocusNode();
        addTearDown(first.dispose);
        addTearDown(second.dispose);

        Widget build(FocusNode node, {required bool enabled}) => seedAppSized(
          SeedFieldset(
            enabled: !fieldset || enabled,
            child: SeedSearchInput(
              focusNode: node,
              defaultValue: '동네',
              enabled: fieldset || enabled,
            ),
          ),
        );

        await tester.pumpWidget(build(first, enabled: true));
        expect(find.byIcon(Icons.cancel), findsOneWidget);
        await tester.tap(_editable);
        await tester.pump();
        expect(first.hasPrimaryFocus, isTrue);
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: '동네',
            selection: TextSelection.collapsed(offset: 2),
            composing: TextRange(start: 1, end: 2),
          ),
        );
        await tester.pump();

        await tester.pumpWidget(build(second, enabled: false));
        await tester.pump();
        expect(second.hasFocus, isFalse);
        expect(tester.testTextInput.hasAnyClients, isFalse);
        expect(
          tester.widget<EditableText>(_editable).controller.value.composing,
          TextRange.empty,
        );
        expect(find.byIcon(Icons.cancel), findsNothing);

        await tester.pumpWidget(build(second, enabled: true));
        await tester.pump();
        expect(second.hasFocus, isFalse);
        expect(_text(tester), '동네');
        expect(find.byIcon(Icons.cancel), findsOneWidget);
        await tester.tap(_editable);
        await tester.pump();
        expect(second.hasPrimaryFocus, isTrue);
        expect(tester.testTextInput.hasAnyClients, isTrue);
      }, variant: platforms);
    }
  });

  group('SeedSearchInput value ownership', () {
    testWidgets('controlled value follows the parent', (tester) async {
      var value = '당근';
      final changes = <String>[];
      late StateSetter setOuter;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) {
              setOuter = setState;
              return SeedSearchInput(
                value: value,
                onValueChange: (next) {
                  changes.add(next);
                  setState(() => value = next);
                },
              );
            },
          ),
        ),
      );
      await tester.tap(_clearButton);
      await tester.pumpAndSettle();
      expect(changes, ['']);
      expect(_text(tester), '');

      setOuter(() => value = '오이');
      await tester.pump();
      expect(_text(tester), '오이');
      expect(_clearButton, findsOneWidget);
    });

    testWidgets('a controlled parent that keeps its value rejects the clear', (
      tester,
    ) async {
      final changes = <String>[];
      await tester.pumpWidget(
        _host(SeedSearchInput(value: '당근', onValueChange: changes.add)),
      );
      await tester.tap(_clearButton);
      await tester.pumpAndSettle();
      expect(changes, ['']);
      expect(_text(tester), '당근');
    });

    testWidgets('controller drives the text and the clear button', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(SeedSearchInput(controller: controller)));
      expect(_clearButton, findsNothing);

      controller.text = '당근';
      await tester.pump();
      expect(_clearButton, findsOneWidget);

      await tester.tap(_clearButton);
      await tester.pump();
      expect(controller.text, '');
    });

    testWidgets('defaultValue seeds an uncontrolled input', (tester) async {
      await tester.pumpWidget(_host(const SeedSearchInput(defaultValue: '당근')));
      expect(_text(tester), '당근');
      await tester.showKeyboard(_editable);
      await tester.enterText(_editable, '오이');
      await tester.pump();
      expect(_text(tester), '오이');
    });
  });
}
