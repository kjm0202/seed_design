import 'dart:ui' show CheckedState, SemanticsRole;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

const _preview = ValueKey('analyzer-preview');
const _controls = ValueKey('analyzer-controls');

Future<void> _open(
  WidgetTester tester,
  String route, {
  Size size = const Size(951, 669),
  double bottomPadding = 0,
  double gestureInset = 0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(bottom: bottomPadding);
  tester.view.viewPadding = FakeViewPadding(bottom: bottomPadding);
  tester.view.systemGestureInsets = FakeViewPadding(bottom: gestureInset);
  addTearDown(tester.view.reset);

  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  tester.state<NavigatorState>(find.byType(Navigator).first).pushNamed(route);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('owner badge uses the sheet body and footer insets once', (
    tester,
  ) async {
    await _open(tester, '/badge', size: const Size(390, 844));
    final trigger = find
        .byWidgetPredicate(
          (w) => w is SeedBadgeAction && w.semanticsLabel == '집주인 인증 안내',
        )
        .first;
    expect(
      find.descendant(of: trigger, matching: find.byIcon(Icons.info_outline)),
      findsOneWidget,
    );
    await tester.ensureVisible(trigger);
    await tester.pumpAndSettle();
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    final confirm = find.widgetWithText(SeedButton, '확인');
    expect(tester.getRect(confirm).left, 16);
    expect(tester.getRect(confirm).right, 374);
    expect(
      tester.widget<SeedBottomSheet>(find.byType(SeedBottomSheet)).content,
      isA<Text>(),
    );
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.text('집주인 인증 매물'), findsNothing);
  });

  testWidgets(
    'result image is named separately and refresh moves the content',
    (tester) async {
      await _open(tester, '/result-section', size: const Size(390, 844));
      expect(find.semantics.byLabel('다이아몬드'), findsOne);
      final title = find.text('완료되었어요');
      final top = tester.getTopLeft(title).dy;
      final pull = await tester.startGesture(
        tester.getCenter(find.byType(SeedPullToRefresh)),
      );
      await pull.moveBy(const Offset(0, 24));
      await tester.pump();
      await pull.moveBy(const Offset(0, 200));
      await tester.pump();
      await pull.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(tester.getTopLeft(title).dy, closeTo(top + 88, 1));
      expect(
        tester
            .widget<SeedProgressCircle>(find.byType(SeedProgressCircle))
            .value,
        isNull,
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(title).dy, top);
    },
    semanticsEnabled: true,
  );

  testWidgets(
    'overflowing avatar columns keep their own diameters and gutters',
    (tester) async {
      await _open(tester, '/avatar', size: const Size(390, 844));
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('All').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('All').last);
      await tester.pumpAndSettle();
      final avatars = find.byType(SeedAvatar);
      expect(avatars, findsNWidgets(10));
      for (var i = 1; i < 10; i++) {
        expect(
          tester.getTopLeft(avatars.at(i)).dx -
              tester.getTopRight(avatars.at(i - 1)).dx,
          16,
        );
      }
    },
  );

  testWidgets('All rows share spare height and scroll with a minimum gap', (
    tester,
  ) async {
    await _open(tester, '/toggle-button', size: const Size(390, 844));
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byType(DropdownButton<String>).at(i));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All').last);
      await tester.pumpAndSettle();
    }
    final buttons = find.byType(SeedToggleButton);
    expect(buttons, findsNWidgets(4));
    double rowStep() =>
        tester.getTopLeft(buttons.at(2)).dy -
        tester.getTopLeft(buttons.first).dy;
    expect(
      rowStep(),
      closeTo((tester.getSize(find.byKey(_preview)).height - 16) / 2, 0.1),
    );
    await tester.tap(buttons.at(2));
    await tester.pumpAndSettle();
    expect(tester.widget<SeedToggleButton>(buttons.at(2)).pressed, isTrue);
    tester.view.physicalSize = const Size(390, 250);
    await tester.pumpAndSettle();
    expect(rowStep(), tester.getSize(buttons.at(1)).height + 16);
    await tester.drag(find.byKey(_preview), const Offset(0, -90));
    await tester.pumpAndSettle();
    expect(buttons.at(2).hitTestable(), findsOneWidget);
  });

  testWidgets(
    'scale groups and specimens use nested headings and aligned buttons',
    (tester) async {
      await _open(tester, '/scale-feedback');
      for (final (label, level) in [
        ('SEED 컴포넌트', 2),
        ('ActionButton — size', 3),
      ]) {
        expect(
          tester.getSemantics(find.text(label)).getSemanticsData().headingLevel,
          level,
        );
      }
      final panel = find.byKey(
        const ValueKey('scale-feedback-panel:ActionButton — size:0'),
      );
      final buttons = find.descendant(
        of: panel,
        matching: find.byType(SeedButton),
      );
      expect(buttons, findsNWidgets(SeedButtonSize.values.length));
      expect(
        tester.getCenter(buttons.first).dy,
        tester.getCenter(buttons.last).dy,
      );
    },
    semanticsEnabled: true,
  );

  testWidgets('list radio navigation leaves the standalone selection intact', (
    tester,
  ) async {
    await _open(tester, '/scale-feedback', size: const Size(540, 1500));
    await tester.ensureVisible(find.text('RadioGroupItem'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.bySemanticsLabel('ListItem 안의 RadioGroup')).role,
      SemanticsRole.radioGroup,
    );
    await tester.tap(find.text('Radiomark 2'));
    await tester.pumpAndSettle();
    for (final label in ['RadioGroupItem', 'Radiomark 2', 'Radiomark 1']) {
      expect(
        tester
            .getSemantics(find.widgetWithText(SeedPressable, label))
            .flagsCollection
            .isChecked,
        label == 'Radiomark 1' ? CheckedState.isFalse : CheckedState.isTrue,
      );
    }
  }, semanticsEnabled: true);

  testWidgets('FAQ sections are level two headings', (tester) async {
    await _open(tester, '/accordion');
    for (final label in ['Inline', 'Separated']) {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.text(label)).getSemanticsData().headingLevel,
        2,
      );
    }
  }, semanticsEnabled: true);

  testWidgets('interest help has a specific accessible name', (tester) async {
    await _open(tester, '/badge');
    final badges = find.byWidgetPredicate(
      (widget) => widget is SeedBadge && widget.label.startsWith('t1 '),
    );
    expect(
      tester.getTopLeft(badges.at(1)).dy -
          tester.getBottomLeft(badges.first).dy,
      8,
    );
    expect(
      tester.getTopLeft(find.text('Prefix').first).dy -
          tester.getBottomLeft(badges.last).dy,
      16,
    );
    final action = find.byWidgetPredicate(
      (w) => w is SeedBadgeAction && w.semanticsLabel == '관심 등록 안내',
    );
    expect(action, findsNWidgets(2));
    expect(
      find.descendant(of: action, matching: find.byIcon(Icons.info_outline)),
      findsNWidgets(2),
    );
    await tester.ensureVisible(action.first);
    await tester.pumpAndSettle();
    final named = find.semantics.byLabel('관심 등록 안내');
    expect(named, findsAtLeast(1));
    expect(named.evaluate().first.flagsCollection.isButton, isTrue);
  }, semanticsEnabled: true);

  for (final (route, bottom) in [
    ('/scale-feedback', 56),
    ('/badge', 40),
    ('/tag-group', 40),
    ('/accordion', 16),
  ]) {
    testWidgets('$route reserves the correct end inset', (tester) async {
      await _open(tester, route, bottomPadding: 24);
      expect(
        tester
            .widget<ListView>(find.byType(ListView).first)
            .padding!
            .resolve(TextDirection.ltr)
            .bottom,
        bottom,
      );
    });
  }

  for (final reduced in [true, false]) {
    testWidgets(
      'manual feedback follows measured size and reduced motion ($reduced)',
      (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: reduced);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await _open(tester, '/scale-feedback');
        for (final label in ['순수 CSS', 'scale-feedback 상수']) {
          final text = find.text(label);
          await tester.ensureVisible(text);
          await tester.pumpAndSettle();
          final button = find.widgetWithText(SeedPressable, label);
          final size = tester.getSize(button);
          final surface = find.descendant(
            of: button,
            matching: find.byType(AnimatedContainer),
          );
          Color? color() =>
              (tester.widget<AnimatedContainer>(surface).decoration
                      as BoxDecoration)
                  .color;
          final initial = color();
          final focus = Focus.of(tester.element(text));
          focus.requestFocus();
          await tester.pumpAndSettle();
          expect(focus.hasPrimaryFocus, isTrue);
          final gesture = await tester.startGesture(tester.getCenter(text));
          await tester.pumpAndSettle();
          expect(color(), isNot(initial));
          final scale = tester.widget<AnimatedScale>(
            find.ancestor(of: text, matching: find.byType(AnimatedScale)).first,
          );
          expect(
            scale.scale,
            closeTo(
              SeedScaleCalculator.calculateScale(
                width: size.width,
                height: size.height,
                disableAnimations: reduced,
              ),
              0.00001,
            ),
          );
          await gesture.up();
          await tester.pumpAndSettle();
          expect(color(), initial);
        }
      },
    );
  }

  testWidgets('both reaction sizes inherit the 18px prefix icon', (
    tester,
  ) async {
    await _open(tester, '/reaction-button');
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All').last);
    await tester.pumpAndSettle();
    final buttons = find.byType(SeedReactionButton);
    expect(buttons, findsNWidgets(2));
    for (var index = 0; index < 2; index++) {
      final button = buttons.at(index);
      final icon = tester.widget<SeedReactionButton>(button).prefixIcon!;
      expect(
        tester.getSize(
          find.descendant(of: button, matching: find.byWidget(icon)),
        ),
        const Size.square(18),
      );
    }
  });

  testWidgets('All sizes share the toggle preview width equally', (
    tester,
  ) async {
    await _open(tester, '/toggle-button', size: const Size(400, 900));
    await tester.tap(find.byType(DropdownButton<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('All').last);
    await tester.pumpAndSettle();
    final buttons = find.byType(SeedToggleButton);
    expect(buttons, findsNWidgets(2));
    expect(tester.getTopLeft(buttons.first).dx, 16);
    expect(tester.getTopLeft(buttons.last).dx, 208);
  });

  testWidgets('names the 24px ScaleFeedback button', (tester) async {
    await _open(tester, '/scale-feedback');

    final stage = find.byKey(const ValueKey('scale-feedback-panel:크기 대비:0'));
    await tester.ensureVisible(stage);
    await tester.pumpAndSettle();

    final button = find
        .descendant(of: stage, matching: find.byType(SeedPressable))
        .first;
    expect(tester.getSize(button), const Size.square(24));
    expect(
      tester.getSize(find.widgetWithText(SeedPressable, '300px 바')),
      const Size(300, 44),
    );
    final data = tester.getSemantics(button).getSemanticsData();
    expect(data.label, '24px 정사각');
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.hasAction(SemanticsAction.tap), isTrue);
  }, semanticsEnabled: true);

  testWidgets('tabs directly between the nested checkboxes', (tester) async {
    await _open(tester, '/scale-feedback', size: const Size(951, 1400));

    final first = find.text('이중 축소');
    final second = find.text('마크 축소 끔');
    await tester.ensureVisible(second);
    await tester.pumpAndSettle();

    final preceding = Focus.of(tester.element(find.text('클래스만')));
    preceding.requestFocus();
    await tester.pump();
    expect(preceding.hasPrimaryFocus, isTrue);
    for (final label in [find.text('ref만'), first, second]) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(Focus.of(tester.element(label)).hasPrimaryFocus, isTrue);
    }

    for (final label in [first, second]) {
      final node = tester.getSemantics(label);
      expect(node.label, tester.widget<Text>(label).data);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      for (
        SemanticsNode? ancestor = node;
        ancestor != null;
        ancestor = ancestor.parent
      ) {
        expect(ancestor.flagsCollection.isButton, isFalse);
      }
    }

    final checkbox = find.widgetWithText(SeedCheckbox, '마크 축소 끔');
    expect(tester.widget<SeedCheckbox>(checkbox).checked, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(tester.widget<SeedCheckbox>(checkbox).checked, isFalse);
    expect(
      tester
          .widget<SeedCheckbox>(find.widgetWithText(SeedCheckbox, '이중 축소'))
          .checked,
      isTrue,
    );
  }, semanticsEnabled: true);

  testWidgets('keeps passive press feedback and the mark opt-out', (
    tester,
  ) async {
    await _open(tester, '/scale-feedback');

    for (final (index, label) in ['이중 축소', '마크 축소 끔'].indexed) {
      final stage = find.byKey(
        ValueKey('scale-feedback-panel:커스텀 래퍼 안의 SEED 마크:$index'),
      );
      final checkbox = find.widgetWithText(SeedCheckbox, label);
      await tester.ensureVisible(checkbox);
      await tester.pumpAndSettle();
      final stageScales = find.descendant(
        of: stage,
        matching: find.byType(AnimatedScale),
      );
      final markScale = find.descendant(
        of: checkbox,
        matching: find.byType(AnimatedScale),
      );

      final press = await tester.startGesture(tester.getCenter(checkbox));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedScale>(stageScales.first).scale,
        lessThan(1),
      );
      if (index == 0) {
        expect(tester.widget<AnimatedScale>(markScale).scale, lessThan(1));
      } else {
        expect(tester.widget<AnimatedScale>(markScale).scale, 1);
      }

      await press.cancel();
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedScale>(stageScales.first).scale, 1);
      expect(tester.widget<SeedCheckbox>(checkbox).checked, isTrue);
    }
  });

  for (final (route, next) in [
    ('/action-button', 'iconOnly'),
    ('/chip-button', 'iconOnly'),
    ('/chip-toggle', 'iconOnly'),
    ('/avatar', '24'),
  ]) {
    for (final (padding, gestures) in [(48.0, 0.0), (0.0, 48.0)]) {
      testWidgets('$route keeps last setting above inset $padding/$gestures', (
        tester,
      ) async {
        await _open(
          tester,
          route,
          bottomPadding: padding,
          gestureInset: gestures,
        );
        final control = find.byType(DropdownButton<String>).last;
        expect(tester.getRect(control).bottom, lessThanOrEqualTo(621));
        expect(control.hitTestable(), findsOneWidget);
        await tester.tap(control);
        await tester.pumpAndSettle();
        await tester.tap(find.text(next).last);
        await tester.pumpAndSettle();
        expect(tester.widget<DropdownButton<String>>(control).value, next);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final (route, type) in [
    ('/avatar', SeedAvatar),
    ('/avatar-stack', SeedAvatarStack),
    ('/action-button', SeedButton),
    ('/chip-button', SeedChip),
    ('/chip-toggle', SeedChip),
    ('/toggle-button', SeedToggleButton),
    ('/reaction-button', SeedReactionButton),
    ('/manner-temp-level', SeedMannerTempBadge),
  ]) {
    for (final width in [640.0, 951.0]) {
      testWidgets('$route centers the preview at ${width.toInt()}dp', (
        tester,
      ) async {
        await _open(tester, route, size: Size(width, 669));
        final specimen = find.byType(type);
        expect(specimen.hitTestable(), findsOneWidget);
        final center = tester.getCenter(specimen);
        expect(center.dx, closeTo(width / 2, 2));
        expect(center.dy, greaterThan(180));
        expect(center.dy, lessThan(400));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('longer previews still scroll in a narrow window', (
    tester,
  ) async {
    await _open(tester, '/manner-temp-level', size: const Size(360, 640));
    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All').last);
    await tester.pumpAndSettle();

    final badges = find.byType(SeedMannerTempBadge);
    final lastBadge = badges.last;
    expect(lastBadge.hitTestable(), findsNothing);
    await tester.drag(badges.first, const Offset(-800, 0));
    await tester.pumpAndSettle();
    expect(lastBadge.hitTestable(), findsOneWidget);
    expect(tester.widget<SeedMannerTempBadge>(lastBadge).level, 10);
    expect(tester.takeException(), isNull);
  });

  for (final (route, label, value) in [
    ('/action-button', 'layout', 'withText'),
    ('/chip-button', 'layout', 'withText'),
    ('/chip-toggle', 'layout', 'withText'),
    ('/toggle-button', 'size', 'small'),
    ('/manner-temp-level', 'level', 'l1'),
  ]) {
    testWidgets(
      '$route pins settings and aligns the selected value to the end',
      (tester) async {
        await _open(tester, route);
        final title = tester.getRect(find.text(label));
        final selected = tester.getRect(find.text(value));
        expect(title.left, closeTo(16, 1));
        expect(title.center.dy, closeTo(669 - 26, 1));
        expect(selected.right, closeTo(951 - 16 - 24, 2));
        expect(selected.center.dy, closeTo(title.center.dy, 1));
        expect(tester.getRect(find.byKey(_controls)).bottom, closeTo(669, 1));
      },
    );
  }

  testWidgets('keeps the preview and controls usable in a short window', (
    tester,
  ) async {
    await _open(tester, '/action-button', size: const Size(640, 250));
    final preview = find.byKey(_preview);
    final shortPreviewHeight = tester.getSize(preview).height;
    expect(shortPreviewHeight, greaterThanOrEqualTo(48));
    final specimen = find.descendant(
      of: preview,
      matching: find.byType(SeedButton),
    );
    expect(specimen.hitTestable(), findsOneWidget);

    final controls = find.byKey(_controls);
    final last = find.byType(DropdownButton<String>).last;
    await tester.drag(controls, const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(last.hitTestable(), findsOneWidget);
    await tester.tap(last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('iconOnly').last);
    await tester.pumpAndSettle();
    expect(specimen.hitTestable(), findsOneWidget);
    expect(tester.widget<SeedButton>(specimen).semanticsLabel, '추가');

    tester.view.physicalSize = const Size(640, 640);
    await tester.pumpAndSettle();
    expect(tester.getSize(preview).height, greaterThan(shortPreviewHeight));
    expect(specimen.hitTestable(), findsOneWidget);
    expect(tester.widget<SeedButton>(specimen).semanticsLabel, '추가');
    expect(tester.takeException(), isNull);
  });
}
