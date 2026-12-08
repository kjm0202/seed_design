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
  testWidgets('names the 24px ScaleFeedback button', (tester) async {
    await _open(tester, '/scale-feedback');

    final stage = find.byKey(const ValueKey('scale-feedback-panel:크기 대비:0'));
    await tester.ensureVisible(stage);
    await tester.pumpAndSettle();

    final button = find
        .descendant(of: stage, matching: find.byType(SeedPressable))
        .first;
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
    for (final label in [first, second]) {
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
