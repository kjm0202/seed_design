import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

Future<void> _open(
  WidgetTester tester,
  String route, {
  required double width,
  required double height,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  tester.state<NavigatorState>(find.byType(Navigator).first).pushNamed(route);
  await tester.pumpAndSettle();
}

Finder _panel(String title, int index) =>
    find.byKey(ValueKey('scale-feedback-panel:$title:$index'));

Future<void> _openTypography(
  WidgetTester tester,
  String route, {
  required Size size,
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    textScale == 1
        ? const StackflowSpaApp()
        : MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(textScale),
            ),
            child: const StackflowSpaApp(),
          ),
  );
  await tester.pumpAndSettle();
  tester.state<NavigatorState>(find.byType(Navigator).first).pushNamed(route);
  await tester.pumpAndSettle();
}

Future<NavigatorState> open(WidgetTester tester, String route) async {
  tester.view.physicalSize = const Size(440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  navigator.pushNamed(route);
  await tester.pumpAndSettle();
  return navigator;
}

Future<void> _openHome(
  WidgetTester tester, {
  required double width,
  required double height,
  double scale = 1,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: Size(width, height),
        textScaler: TextScaler.linear(scale),
      ),
      child: const StackflowSpaApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Iterable<SemanticsNode> _nodes(SemanticsNode node) sync* {
  yield node;
  final children = <SemanticsNode>[];
  node.visitChildren((child) {
    children.add(child);
    return true;
  });
  for (final child in children) {
    yield* _nodes(child);
  }
}

void main() {
  testWidgets('Avatar Stack demo mixes inherited and explicit sizes', (
    tester,
  ) async {
    await open(tester, '/avatar-stack');
    final stack = find.byType(SeedAvatarStack);
    final avatars = find.descendant(
      of: stack,
      matching: find.byType(SeedAvatar),
    );

    expect(tester.widget<SeedAvatarStack>(stack).size, SeedAvatarSize.size64);
    expect(avatars, findsNWidgets(3));
    expect(tester.getSize(avatars.at(0)), const Size.square(64));
    expect(tester.getSize(avatars.at(1)), const Size.square(64));
    expect(tester.getSize(avatars.at(2)), const Size.square(36));

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('24').last);
    await tester.pumpAndSettle();

    expect(tester.widget<SeedAvatarStack>(stack).size, SeedAvatarSize.size24);
    expect(tester.getSize(avatars.at(0)), const Size.square(24));
    expect(tester.getSize(avatars.at(1)), const Size.square(24));
    expect(tester.getSize(avatars.at(2)), const Size.square(36));
    expect(tester.takeException(), isNull);
  });

  group('ScaleFeedback and Typography', () {
    testWidgets('ScaleFeedback list toggle remains functional after split', (
      tester,
    ) async {
      await _open(tester, '/scale-feedback', width: 390, height: 844);
      final stage = _panel('Checkbox / RadioGroup — ListItem 안', 0);
      final prefixRow = find
          .descendant(of: stage, matching: find.byType(SeedListItem))
          .first;
      expect(tester.widget<SeedListItem>(prefixRow).checked, true);
      await tester.ensureVisible(find.text('prefix Checkmark'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('prefix Checkmark'));
      await tester.pumpAndSettle();
      expect(tester.widget<SeedListItem>(prefixRow).checked, false);
      expect(tester.takeException(), isNull);
    });
    testWidgets(
      'Typography steps stay scrollable without overflow at 320/200%',
      (tester) async {
        await _openTypography(
          tester,
          '/typography-scale',
          size: const Size(320, 568),
          textScale: 2,
        );
        expect(find.text('t1'), findsOneWidget);
        final list = find.byType(ListView).first;
        final scroll = find
            .descendant(of: list, matching: find.byType(Scrollable))
            .first;
        expect(
          tester.state<ScrollableState>(scroll).position.maxScrollExtent,
          greaterThan(568),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('ActionButton analyzer', () {
    testWidgets(
      'React ALL variant expands action-button showcase into a grid',
      (tester) async {
        tester.view.physicalSize = const Size(440, 960);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(const StackflowSpaApp());
        tester
            .state<NavigatorState>(find.byType(Navigator))
            .pushNamed('/action-button');
        await tester.pumpAndSettle();

        await tester.tap(find.byType(DropdownButton<String>).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('All').last);
        await tester.pumpAndSettle();

        expect(find.byType(Table), findsOneWidget);
        expect(find.text('그리드 표시'), findsOneWidget);
      },
    );
  });

  group('MannerTemp', () {
    testWidgets(
      'MannerTemp level changes preserve temperature and ALL has ten badges',
      (tester) async {
        await open(tester, '/manner-temp-level');
        expect(
          tester
              .widget<SeedMannerTempBadge>(find.byType(SeedMannerTempBadge))
              .level,
          1,
        );
        await tester.tap(find.byType(DropdownButton<int>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('l5').last);
        await tester.pumpAndSettle();
        final badge = tester.widget<SeedMannerTempBadge>(
          find.byType(SeedMannerTempBadge),
        );
        expect(badge.level, 5);
        expect(badge.temperature, 36.5);
        await tester.tap(find.byType(DropdownButton<int>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('All').last);
        await tester.pumpAndSettle();
        expect(find.byType(SeedMannerTempBadge), findsNWidgets(10));
      },
    );
  });

  group('ScaleFeedback Home action', () {
    testWidgets('ScaleFeedback AppBarRight Home action returns to Home', (
      tester,
    ) async {
      await _openHome(tester, width: 390, height: 844);
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .pushNamed('/scale-feedback');
      await tester.pumpAndSettle();
      final homeAction = find.byWidgetPredicate(
        (widget) =>
            widget is SeedTopNavigationIconButton &&
            widget.semanticsLabel == '홈',
      );
      expect(homeAction, findsOneWidget);
      await tester.tap(homeAction);
      await tester.pumpAndSettle();
      expect(find.byType(CustomScrollView), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('text width, loading layout, and static text scale', (
    tester,
  ) async {
    await _open(tester, '/text-and-loading', width: 440, height: 960);
    final width = tester.getSize(find.byType(SeedConsistentWidth)).width;
    await _tapText(tester, '굵기 전환');
    expect(tester.getSize(find.byType(SeedConsistentWidth)).width, width);

    final indicator = find.byType(SeedLoadingIndicator);
    final size = tester.getSize(indicator);
    await tester.tap(find.text('로딩 시작'));
    await tester.pump();
    expect(find.byType(SeedProgressCircle), findsOneWidget);
    expect(tester.getSize(indicator), size);
    await _tapText(tester, '로딩 종료');
    expect(find.byType(SeedProgressCircle), findsNothing);

    await _tapText(tester, '글자 배율 전환');
    double fontSize(String label) =>
        MediaQuery.textScalerOf(tester.element(find.text(label))).scale(20);
    expect(fontSize('시스템 배율 적용'), 36);
    expect(fontSize('고정 타이포그래피'), 20);
  });

  testWidgets('Image Behavior switches among held, failed and decoded images', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(840, 660);
    tester.platformDispatcher.defaultRouteNameTestValue = '/e2e/image-behavior';
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    await tester.pumpWidget(const StackflowSpaApp());
    await tester.pumpAndSettle();
    final frame = find.byType(SeedImageFrame);
    expect(find.text('이미지 로딩 중'), findsOneWidget);
    final size = tester.getSize(frame);
    expect(size.width / size.height, closeTo(4 / 3, .01));
    await tester.tap(find.text('불러오기 실패'));
    await tester.pumpAndSettle();
    expect(find.text('이미지 로딩 중'), findsNothing);
    final fallback = find.widgetWithText(SeedButton, '대체 이미지');
    await tester.tap(fallback);
    await tester.pumpAndSettle();
    expect(find.text('대체 이미지 선택됨'), findsOneWidget);
    expect(tester.getSize(frame), size);
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('assets/peng.jpeg'),
        tester.element(frame),
      ),
    );
    await tester.tap(find.text('정상 이미지'));
    await tester.pumpAndSettle();
    final image = find.descendant(
      of: frame,
      matching: find.byWidgetPredicate(
        (widget) => widget is RawImage && widget.image != null,
      ),
    );
    expect(image, findsOneWidget);
    expect(find.text('대체 이미지 선택됨'), findsNothing);
    expect(find.text('샘플'), findsOneWidget);
    await tester.tap(find.widgetWithText(SeedSwitch, '프레임 테두리'));
    await tester.pumpAndSettle();
    expect(tester.widget<SeedImageFrame>(frame).stroke, isFalse);
    await tester.tap(find.text('로딩 유지'));
    await tester.pumpAndSettle();
    expect(find.text('이미지 로딩 중'), findsOneWidget);
    expect(tester.getSize(frame), size);
    await tester.tap(find.text('불러오기 실패'));
    await tester.pumpAndSettle();
    expect(find.text('대체 이미지 선택됨'), findsOneWidget);
    await tester.tap(find.text('로딩 유지'));
    await tester.pumpAndSettle();
    expect(find.text('이미지 로딩 중'), findsOneWidget);
    expect(find.text('대체 이미지 선택됨'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('Grid toggle semantics', () {
    for (final route in ['/avatar', '/checkbox']) {
      testWidgets('$route announces the grid name and toggle state once', (
        tester,
      ) async {
        await _open(tester, route, width: 440, height: 960);
        const label = '그리드 표시';
        final control = find.byType(SeedSwitch);
        expect(find.text(label), findsOneWidget);

        SemanticsNode expectGridState(bool checked) {
          var root = tester.getSemantics(control);
          while (root.parent != null) {
            root = root.parent!;
          }
          final nodes = _nodes(root).toList();
          final toggles = nodes.where(
            (node) => node.flagsCollection.isToggled != Tristate.none,
          );
          expect(toggles, hasLength(1));
          final node = toggles.single;
          final data = node.getSemanticsData();
          expect(data.label, label);
          expect(data.hasAction(SemanticsAction.tap), isTrue);
          expect(
            data.flagsCollection.isToggled,
            checked ? Tristate.isTrue : Tristate.isFalse,
          );
          expect(nodes.where((node) => node.label.contains(label)), [node]);
          return node;
        }

        expectGridState(false);
        await tester.tap(control);
        await tester.pumpAndSettle();
        final on = expectGridState(true);
        on.owner!.performAction(on.id, SemanticsAction.tap);
        await tester.pumpAndSettle();
        expectGridState(false);
        expect(tester.takeException(), isNull);
      }, semanticsEnabled: true);
    }
  });
}
