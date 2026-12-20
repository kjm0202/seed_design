import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

import 'dart:ui' show CheckedState;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

TextStyle _renderedStyle(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(find.text(text)).text.style!;

BoxDecoration _radioMarkDecoration(
  WidgetTester tester,
  Finder card,
  Size size,
) {
  final mark = find
      .descendant(
        of: card,
        matching: find.byElementPredicate((element) {
          final widget = element.widget;
          final box = element.renderObject;
          return widget is DecoratedBox &&
              widget.position == DecorationPosition.background &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).color != null &&
              box is RenderBox &&
              box.hasSize &&
              box.size == size;
        }),
      )
      .first;
  return tester.widget<DecoratedBox>(mark).decoration as BoxDecoration;
}

void main() {
  testWidgets('custom checkmark follows selection while semantics stay mixed', (
    tester,
  ) async {
    Widget host({bool enabled = true, SeedSelectBoxControl? control}) =>
        seedApp(
          SeedSelectBox(
            title: 'Plan',
            control: control,
            enabled: enabled,
            indeterminate: true,
            checkmarkIcon: const Focus(
              child: Icon(Icons.star, semanticLabel: 'Decoration'),
            ),
          ),
        );
    await tester.pumpWidget(host());
    final icon = find.byIcon(Icons.star);
    expect(Focus.of(tester.element(icon)).canRequestFocus, isFalse);
    final card = find.byType(SeedSelectBox);
    final colors = tester.element(card).seedColor;
    Color? color() => IconTheme.of(tester.element(icon)).color;
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    expect(tester.getSize(icon), const Size.square(15));
    expect(color(), colors.fg.placeholder);
    expect(find.bySemanticsLabel(RegExp('Decoration')), findsNothing);
    await tester.tapAt(tester.getCenter(icon));
    await tester.pumpAndSettle();
    expect(color(), colors.fg.neutral);
    expect(
      tester.getSemantics(card).flagsCollection.isChecked,
      CheckedState.mixed,
    );
    await tester.pumpWidget(host(enabled: false));
    await tester.pumpAndSettle();
    expect(color(), colors.fg.disabled);
    await tester.pumpWidget(host(control: SeedSelectBoxControl.none));
    expect(icon, findsNothing);
  });

  testWidgets('check requirements and radio invalid state reach semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final card = find.byType(SeedSelectBox);
    await tester.pumpWidget(
      seedAppSized(const SeedSelectBox(title: 'Terms', required: true)),
    );
    expect(
      tester.getSemantics(card).flagsCollection.isRequired.toBoolOrNull(),
      true,
    );
    for (final invalid in [true, false]) {
      await tester.pumpWidget(
        seedAppSized(
          SeedSelectBoxGroup.radio(
            semanticsLabel: 'Plan',
            enabled: false,
            invalid: invalid,
            children: const [SeedSelectBox(title: 'Basic', value: 1)],
          ),
        ),
      );
      for (final target in [find.byType(SeedSelectBoxGroup), card]) {
        expect(
          tester.getSemantics(target).flagsCollection.isEnabled.toBoolOrNull(),
          false,
        );
        expect(
          tester.getSemantics(target).getSemanticsData().validationResult,
          invalid
              ? SemanticsValidationResult.invalid
              : SemanticsValidationResult.none,
        );
      }
    }
    handle.dispose();
  });

  testWidgets('footer spans the card and suffix uses the trigger inset', (
    tester,
  ) async {
    const footerKey = ValueKey('footer');
    const suffixKey = ValueKey('suffix');
    const bodyKey = ValueKey('body');
    for (final visibility in [
      SeedSelectBoxFooterVisibility.always,
      SeedSelectBoxFooterVisibility.whenSelected,
    ]) {
      await tester.pumpWidget(
        seedAppSized(
          SeedSelectBox(
            title: 'Option',
            label: const SizedBox(
              key: bodyKey,
              height: 24,
              width: double.infinity,
            ),
            suffix: const SizedBox(key: suffixKey, width: 20, height: 20),
            control: SeedSelectBoxControl.none,
            checked: true,
            footerVisibility: visibility,
            footer: const SizedBox(
              key: footerKey,
              height: 40,
              width: double.infinity,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final card = tester.getRect(find.byType(SeedSelectBox));
      final footer = tester.getRect(find.byKey(footerKey));
      final suffix = tester.getRect(find.byKey(suffixKey));
      final body = tester.getRect(find.byKey(bodyKey));
      expect(footer.bottomLeft, card.bottomLeft);
      expect(footer.width, card.width);
      expect(footer.top - body.bottom, 16);
      expect(card.right - suffix.right, 16);
      expect(suffix.left - body.right, 6);
    }
  });

  testWidgets(
    'the selection stroke fades over 100ms without moving the label',
    (tester) async {
      Widget host(bool selected) =>
          seedAppSized(SeedSelectBox(title: 'Plan', checked: selected));
      Color outline() => tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(SeedSelectBox),
              matching: find.byType(DecoratedBox),
            ),
          )
          .where((box) => box.position == DecorationPosition.foreground)
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .map((box) => box.border)
          .whereType<Border>()
          .singleWhere((border) => border.top.width == 2)
          .top
          .color;

      await tester.pumpWidget(host(false));
      final initial = tester.getRect(find.text('Plan'));
      expect(outline().a, 0);
      await tester.pumpWidget(host(true));
      await tester.pump(const Duration(milliseconds: 50));
      expect(outline().a, inExclusiveRange(0, 1));
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        outline(),
        tester.element(find.text('Plan')).seedColor.stroke.neutralContrast,
      );
      expect(tester.getRect(find.text('Plan')), initial);
    },
  );

  testWidgets('selected neutral radio fill responds to a held press', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppSized(
        const SeedSelectBoxGroup.radio(
          value: 1,
          children: [SeedSelectBox(title: 'Plan', value: 1)],
        ),
      ),
    );
    final card = find.byType(SeedSelectBox);
    final colors = tester.element(card).seedColor;
    Color? fill() =>
        _radioMarkDecoration(tester, card, const Size.square(20)).color;
    expect(fill(), colors.bg.neutralSolid);
    final press = await tester.startGesture(tester.getCenter(card));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(fill(), colors.bg.neutralSolidPressed);
    await press.up();
    await tester.pumpAndSettle();
    expect(fill(), colors.bg.neutralSolid);
  });

  testWidgets('readonly select box does not change and group fits columns', (
    tester,
  ) async {
    var changes = 0;
    await tester.pumpWidget(
      koreanApp(
        SizedBox(
          width: 320,
          child: SeedSelectBoxGroup(
            columns: 2,
            children: [
              SeedSelectBox(
                title: 'One',
                readOnly: true,
                onSelected: (_) => changes++,
              ),
              const SeedSelectBox(
                title: 'Two',
                selected: true,
                footer: Text('Extra'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('One'));
    await tester.pumpAndSettle();
    expect(changes, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'closed LayoutBuilder footer keeps its state in a two-column list',
    (tester) async {
      final cards = find.byType(SeedSelectBox);
      final editor = find.byType(TextField);
      final title = find.text('Editable card');
      await tester.pumpWidget(
        seedApp(
          ListView(
            children: [
              SeedSelectBoxGroup(
                columns: 2,
                children: [
                  SeedSelectBox(
                    title: 'Editable card',
                    footer: LayoutBuilder(
                      builder: (context, constraints) => SizedBox(
                        width: constraints.maxWidth,
                        height: 72,
                        child: const TextField(),
                      ),
                    ),
                  ),
                  const SeedSelectBox(
                    title: 'Second card',
                    customContent: SizedBox(height: 24),
                  ),
                  const SeedSelectBox(title: 'Last card'),
                ],
              ),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(editor.hitTestable(), findsNothing);

      double equalCardHeight() {
        final first = tester.getRect(cards.at(0));
        expect(tester.getRect(cards.at(1)).height, first.height);
        final last = tester.getRect(cards.at(2));
        expect(last.height, first.height);
        expect(last.top, first.bottom + 12);
        return first.height;
      }

      final closedHeight = equalCardHeight();
      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(editor.hitTestable(), findsOneWidget);
      final openHeight = equalCardHeight();
      expect(openHeight, greaterThan(closedHeight));
      await tester.enterText(editor, 'draft');

      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(editor.hitTestable(), findsNothing);
      expect(equalCardHeight(), closedHeight);

      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(equalCardHeight(), openHeight);
      expect(find.text('draft').hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    'measures a LayoutBuilder in an open footer and in ordinary content',
    (tester) async {
      Widget layoutSlot(String text, double height) => LayoutBuilder(
        builder: (context, constraints) => SizedBox(
          width: constraints.maxWidth,
          height: height,
          child: Text(text),
        ),
      );

      // These two slots also hit the intrinsic assertion in 2.2.0.
      await tester.pumpWidget(
        seedAppSized(
          SeedSelectBoxGroup(
            columns: 2,
            children: [
              SeedSelectBox(
                title: 'First card',
                selected: true,
                footer: layoutSlot('Open footer', 40),
              ),
              const SeedSelectBox(title: 'Second card'),
              SeedSelectBox(
                title: 'Last card',
                customContent: layoutSlot('Ordinary content', 96),
              ),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Open footer').hitTestable(), findsOneWidget);
      expect(find.text('Ordinary content').hitTestable(), findsOneWidget);
      final cards = find.byType(SeedSelectBox);
      final last = tester.getRect(cards.at(2));
      expect(last.height, greaterThan(96));
      expect(tester.getRect(cards.at(0)).height, last.height);
      expect(tester.getRect(cards.at(1)).height, last.height);
    },
  );

  testWidgets(
    'a collapsed footer stops scheduling frames and resumes on reopen',
    (tester) async {
      Widget card(bool open) => seedAppSized(
        SeedSelectBox(
          title: 'Card',
          selected: open,
          footer: const SeedSkeleton(width: 40, height: 20),
        ),
      );

      final skeleton = find.byType(SeedSkeleton);
      const second = Duration(seconds: 1);
      await tester.pumpWidget(card(false));
      final state = tester.state(skeleton);
      await tester.pump(second);
      expect(tester.binding.hasScheduledFrame, isFalse);

      await tester.pumpWidget(card(true));
      await tester.pump(second);
      await tester.pump();
      expect(skeleton.hitTestable(), findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isTrue);

      await tester.pumpWidget(card(false));
      await tester.pump(const Duration(milliseconds: 100));
      expect(TickerMode.valuesOf(tester.element(skeleton)).enabled, isTrue);
      await tester.pump(second);
      expect(TickerMode.valuesOf(tester.element(skeleton)).enabled, isFalse);
      await tester.pump();
      expect(tester.state(skeleton), same(state));
      expect(skeleton.hitTestable(), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);

      await tester.pumpWidget(card(true));
      await tester.pump(second);
      await tester.pump();
      expect(tester.state(skeleton), same(state));
      expect(skeleton.hitTestable(), findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isTrue);
    },
  );

  testWidgets(
    'closing the footer preserves editor state and fades before hiding input and semantics',
    (tester) async {
      final handle = tester.ensureSemantics();
      final focus = FocusNode();
      addTearDown(focus.dispose);
      Widget card(bool open) => seedAppSized(
        SeedSelectBox(
          title: 'Card',
          checked: open,
          footer: Semantics(
            label: 'Footer editor',
            container: true,
            child: TextField(focusNode: focus),
          ),
        ),
      );
      final root = find.byType(SeedSelectBox);
      await tester.pumpWidget(card(true));
      final full = tester.getSize(root).height;
      await tester.enterText(find.byType(TextField), 'draft');
      await tester.pumpAndSettle();
      await tester.pumpWidget(card(false));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('draft'), findsOneWidget);
      final mid = tester.getSize(root).height;
      final opacity = tester
          .widget<FadeTransition>(
            find
                .descendant(of: root, matching: find.byType(FadeTransition))
                .first,
          )
          .opacity
          .value;
      expect(opacity, allOf(greaterThan(0), lessThan(1)));
      expect(mid, lessThan(full));
      await tester.pumpAndSettle();
      expect(tester.getSize(root).height, lessThan(mid));
      expect(find.semantics.byLabel(RegExp('Footer editor')), findsNothing);
      expect(find.byType(TextField).hitTestable(), findsNothing);
      focus.requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isFalse);
      await tester.pumpWidget(card(true));
      await tester.pumpAndSettle();
      expect(find.text('draft'), findsOneWidget);
      expect(find.byType(TextField).hitTestable(), findsOneWidget);
      expect(find.semantics.byLabel(RegExp('Footer editor')), findsWidgets);
      handle.dispose();
    },
  );

  group('group selection and semantics', () {
    List<bool?> checks(WidgetTester tester) => tester
        .widgetList<SeedPressable>(find.byType(SeedPressable))
        .map((item) => item.checked)
        .toList();
    testWidgets('mixed check semantics leave the check color tied to checked', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        seedApp(const SeedSelectBox(title: 'Mixed', indeterminate: true)),
      );
      final icon = find.byIcon(Icons.check_rounded);
      final colors = tester.element(icon).seedColor;
      expect(tester.widget<Icon>(icon).color, colors.fg.placeholder);
      expect(find.byIcon(Icons.remove_rounded), findsNothing);
      final semantics = tester.getSemantics(find.byType(SeedSelectBox));
      expect(
        semantics.getSemanticsData().flagsCollection.isChecked,
        CheckedState.mixed,
      );
      await tester.tap(icon);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 70));
      final color = tester.widget<Icon>(icon).color;
      expect(color, isNot(colors.fg.placeholder));
      expect(color, isNot(colors.fg.neutral));
      await tester.pumpAndSettle();
      expect(tester.widget<Icon>(icon).color, colors.fg.neutral);
      expect(
        tester
            .getSemantics(find.byType(SeedSelectBox))
            .flagsCollection
            .isChecked,
        CheckedState.mixed,
      );
      handle.dispose();
    });

    testWidgets('explicit empty uncontrolled radio chooses exactly one', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedApp(
          const SeedSelectBoxGroup.radio(
            children: [
              SeedSelectBox(title: 'One', value: 'one'),
              SeedSelectBox(title: 'Two', value: 'two'),
            ],
          ),
        ),
      );
      expect(checks(tester), [false, false]);
      await tester.tap(find.text('One'));
      await tester.pumpAndSettle();
      expect(checks(tester), [true, false]);
      await tester.tap(find.text('Two'));
      await tester.pumpAndSettle();
      expect(checks(tester), [false, true]);
    });

    testWidgets('layout-only group still permits multiple checked cards', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedApp(
          const SeedSelectBoxGroup(
            children: [
              SeedSelectBox(title: 'One'),
              SeedSelectBox(title: 'Two'),
            ],
          ),
        ),
      );
      await tester.tap(find.text('One'));
      await tester.tap(find.text('Two'));
      await tester.pumpAndSettle();
      expect(checks(tester), [true, true]);
    });

    testWidgets(
      'mark visibility does not affect input semantics and Space only',
      (tester) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          seedApp(
            const SeedSelectBoxGroup.radio(
              children: [
                SeedSelectBox(
                  title: 'One',
                  value: 'one',
                  control: SeedSelectBoxControl.none,
                  invalid: true,
                ),
                SeedSelectBox(
                  title: 'Two',
                  value: 'two',
                  control: SeedSelectBoxControl.checkmark,
                ),
              ],
            ),
          ),
        );
        final first = tester
            .getSemantics(find.byType(SeedSelectBox).first)
            .getSemanticsData();
        expect(first.validationResult, SemanticsValidationResult.invalid);
        expect(first.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
        expect(first.flagsCollection.isChecked, CheckedState.isFalse);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(checks(tester), [false, false]);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(checks(tester), [true, false]);
        handle.dispose();
      },
    );

    testWidgets(
      'readOnly cards remain navigable but selection stays unchanged',
      (tester) async {
        final events = <Object?>[];
        await tester.pumpWidget(
          seedApp(
            SeedSelectBoxGroup.radio(
              defaultValue: 'one',
              readOnly: true,
              onValueChange: events.add,
              children: const [
                SeedSelectBox(title: 'One', value: 'one'),
                SeedSelectBox(title: 'Two', value: 'two'),
              ],
            ),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final nodes = tester
            .widgetList<FocusableActionDetector>(
              find.byType(FocusableActionDetector),
            )
            .map((e) => e.focusNode!)
            .toList();
        expect(nodes.first.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        expect(nodes.last.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.tap(find.text('Two'));
        await tester.pumpAndSettle();
        expect(checks(tester), [true, false]);
        expect(events, isEmpty);
      },
    );

    testWidgets('radio option reactivation does not emit a change', (
      tester,
    ) async {
      final events = <String?>[];
      await tester.pumpWidget(
        seedApp(
          SeedRadioGroup<String>(
            defaultValue: 'one',
            onValueChange: events.add,
            child: const Column(
              children: [
                SeedRadio(value: 'one', label: 'One'),
                SeedRadio(value: 'two', label: 'Two'),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.text('One'));
      await tester.tap(find.text('Two'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Two'));
      expect(events, ['two']);
    });

    testWidgets(
      'radio uses the group value even with individual checked state',
      (tester) async {
        await tester.pumpWidget(
          seedApp(
            const SeedSelectBoxGroup.radio(
              children: [
                SeedSelectBox(title: 'One', value: 'one', checked: true),
              ],
            ),
          ),
        );
        expect(checks(tester), [false]);
        await tester.tap(find.text('One'));
        await tester.pumpAndSettle();
        expect(checks(tester), [true]);
      },
    );
  });

  group('card layout and styling', () {
    testWidgets(
      'an incomplete row sets the shared card height when it has the tallest card',
      (tester) async {
        await tester.pumpWidget(
          seedAppSized(
            const SeedSelectBoxGroup(
              columns: 2,
              children: [
                SeedSelectBox(title: 'A'),
                SeedSelectBox(title: 'B'),
                SeedSelectBox(
                  title: 'Tall',
                  customContent: SizedBox(height: 80),
                ),
              ],
            ),
          ),
        );
        final cards = find.byType(SeedSelectBox);
        final first = tester.getRect(cards.first);
        final last = tester.getRect(cards.last);
        expect(first.height, last.height);
        expect(first.height, greaterThan(100));
        expect(last.top, first.bottom + 12);
        expect(last.left, first.left);
      },
    );

    testWidgets(
      'custom labels inherit title typography and can override its color',
      (tester) async {
        for (final enabled in [true, false]) {
          await tester.pumpWidget(
            seedAppSized(
              SeedSelectBox(
                title: 'title',
                enabled: enabled,
                label: const Column(
                  children: [
                    Text('custom'),
                    Text(
                      'explicit',
                      style: TextStyle(color: Color(0xff00ff00)),
                    ),
                  ],
                ),
              ),
            ),
          );
          final ctx = tester.element(find.text('custom'));
          final title = ctx.seedTypography.t5Medium;
          final inherited = _renderedStyle(tester, 'custom');
          expect(inherited.fontSize, title.fontSize);
          expect(inherited.fontWeight, title.fontWeight);
          expect(
            inherited.color,
            enabled ? ctx.seedColor.fg.neutral : ctx.seedColor.fg.disabled,
          );
          expect(
            _renderedStyle(tester, 'explicit').color,
            const Color(0xff00ff00),
          );
        }
      },
    );

    testWidgets('disabled radio cards use gray-300 fill or outlined 10px dot', (
      tester,
    ) async {
      for (final dark in [false, true]) {
        final gray = dark ? SeedPalette.gray300Dark : SeedPalette.gray300Light;
        await tester.pumpWidget(
          scaledApp(
            const SeedSelectBoxGroup.radio(
              enabled: false,
              value: 2,
              children: [
                SeedSelectBox(title: 'Off', value: 1),
                SeedSelectBox(title: 'On', value: 2),
              ],
            ),
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();
        final cards = find.byType(SeedSelectBox);
        final off = _radioMarkDecoration(
          tester,
          cards.first,
          const Size.square(20),
        );
        final on = _radioMarkDecoration(
          tester,
          cards.last,
          const Size.square(20),
        );
        expect(off.color, gray);
        expect(on.color!.a, 0);
        expect((on.border! as Border).top.color, gray);
        expect(
          _radioMarkDecoration(tester, cards.last, const Size.square(10)).color,
          gray,
        );
      }
    });
  });
}
