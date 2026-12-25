import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

Future<void> _open(
  WidgetTester tester, {
  String? route,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (route != null) {
    tester.platformDispatcher.defaultRouteNameTestValue = route;
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  }
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
}

Finder _boxWithLabel(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(SeedBox));

Future<void> _tapText(WidgetTester tester, String label) async {
  final text = find.text(label);
  await tester.ensureVisible(text);
  await tester.tap(text);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Box margin shows actual Dart insets and responsive alignment', (
    tester,
  ) async {
    await _open(
      tester,
      route: '/margin-playground',
      size: const Size(390, 4000),
    );

    const uniformLabel = 'EdgeInsets.all(16)';
    final uniform = _boxWithLabel(uniformLabel);
    final uniformBox = tester.widget<SeedBox>(uniform);
    expect(uniformBox.margin, const EdgeInsets.all(16));
    final painted = find.descendant(
      of: uniform,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).color == uniformBox.color,
      ),
    );
    expect(
      tester.getTopLeft(painted) - tester.getTopLeft(uniform),
      const Offset(16, 16),
    );
    expect(
      tester
          .widget<SeedBox>(
            _boxWithLabel('EdgeInsetsDirectional.only(start: 24)'),
          )
          .margin,
      const EdgeInsetsDirectional.only(start: 24),
    );
    expect(
      tester.widget<SeedBox>(_boxWithLabel('EdgeInsets.zero')).margin,
      EdgeInsets.zero,
    );
    expect(
      tester.widget<SeedBox>(_boxWithLabel('Custom overlap layout')).margin,
      isNull,
    );
    expect(find.text('mt="-8px"'), findsNothing);
    expect(find.text('mx="auto"'), findsNothing);

    final responsive = _boxWithLabel('horizontal: width >= 768 ? 32 : 8');
    final centered = _boxWithLabel('width >= 768 ? centerLeft : center');
    expect(
      tester.widget<SeedBox>(responsive).margin,
      const EdgeInsets.symmetric(horizontal: 8),
    );
    expect(tester.getCenter(centered).dx, closeTo(195, 0.1));

    tester.view.physicalSize = const Size(800, 4000);
    await tester.pumpAndSettle();
    expect(
      tester.widget<SeedBox>(responsive).margin,
      const EdgeInsets.symmetric(horizontal: 32),
    );
    expect(tester.getCenter(centered).dx, lessThan(400));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home opens the separate Flutter catalog and its example links', (
    tester,
  ) async {
    await _open(tester);
    final tourSection = find.widgetWithText(SeedChip, 'Foundation');
    expect(tourSection, findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Flutter 패키지 예제'));
    await tester.pumpAndSettle();
    expect(find.text('Flutter 패키지 예제'), findsOneWidget);
    expect(tourSection, findsNothing);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    for (final (label, widgetType) in [
      ('Scroll Area와 플로팅 버튼', SeedScrollArea),
      ('알림 배지와 열고 닫는 패널', SeedCollapsible),
      ('폼과 화면 레이아웃', SeedBottomNavigation),
    ]) {
      await _tapText(tester, label);
      expect(find.byType(widgetType), findsOneWidget);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text('Flutter 패키지 예제'), findsOneWidget);
    }
  });

  for (final (route, label) in [
    ('/flutter', 'Scroll Area와 플로팅 버튼'),
    ('/flutter/scroll', '항목 추가'),
    ('/flutter/disclosure', 'Notification Badge'),
    ('/flutter/layout', '게시글 미리보기'),
    ('/margin-playground', 'All four sides'),
  ]) {
    testWidgets('$route fits 320 dp with 200% text scale', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      const size = Size(320, 640);
      await _open(tester, route: route, size: size);
      final text = find.text(label);
      await tester.scrollUntilVisible(
        text,
        160,
        scrollable: find.byType(Scrollable).first,
      );
      expect(text, findsOneWidget);
      await tester.pumpAndSettle();
      expect((Offset.zero & size).overlaps(tester.getRect(text)), isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Scroll Area takes keyboard focus and animates the FAB label', (
    tester,
  ) async {
    await _open(tester, route: '/flutter/scroll');
    final area = tester.widget<SeedScrollArea>(find.byType(SeedScrollArea));
    final position = area.controller!.position;
    final fab = find.byType(SeedFloatingActionButton);
    final expanded = tester.getSize(fab);
    expect(expanded.width, greaterThan(48));
    expect(expanded.height, 48);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(position.pixels, greaterThan(0));
    await tester.pump(const Duration(milliseconds: 40));
    final transitioning = tester.getSize(fab);
    expect(transitioning.width, inExclusiveRange(48, expanded.width));
    expect(transitioning.height, expanded.height);
    await tester.pumpAndSettle();
    expect(tester.getSize(fab), const Size.square(48));

    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(position.pixels, position.maxScrollExtent);
    expect(find.text('항목 32').hitTestable(), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    expect(position.pixels, 0);
    expect(tester.getSize(fab), expanded);

    await tester.tap(fab);
    await tester.pumpAndSettle();
    expect(find.text('추가한 항목 1개').hitTestable(), findsOneWidget);
    await tester.drag(find.byType(SeedScrollArea), const Offset(0, -320));
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(0));
    await tester.tap(find.byType(SeedContextualFloatingButton));
    await tester.pumpAndSettle();
    expect(position.pixels, 0);
    expect(tester.getSize(fab), expanded);
  });

  testWidgets('Notification badges follow their icon and text anchors in RTL', (
    tester,
  ) async {
    await _open(tester, route: '/flutter/disclosure');
    final icon = find.byIcon(Icons.notifications_none);
    final text = find.text('소식');
    final badges = find.byType(SeedNotificationBadge);
    final count = badges.first;
    final dot = badges.last;
    expect(tester.getTopLeft(count).dy, lessThan(tester.getTopLeft(icon).dy));
    expect(tester.getTopLeft(dot).dy, tester.getTopLeft(text).dy);
    expect(tester.getCenter(count).dx, greaterThan(tester.getCenter(icon).dx));
    expect(tester.getTopLeft(dot).dx, greaterThan(tester.getTopRight(text).dx));

    await tester.tap(find.byType(SeedSwitch));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(count).dy, lessThan(tester.getTopLeft(icon).dy));
    expect(tester.getTopLeft(dot).dy, tester.getTopLeft(text).dy);
    expect(tester.getCenter(count).dx, lessThan(tester.getCenter(icon).dx));
    expect(tester.getTopRight(dot).dx, lessThan(tester.getTopLeft(text).dx));
  });

  testWidgets('Collapsible closes its input and restores the entered text', (
    tester,
  ) async {
    await _open(tester, route: '/flutter/disclosure');
    final editor = find.byType(EditableText);
    await tester.ensureVisible(editor);
    await tester.enterText(editor, '상태 유지');
    expect(editor.hitTestable(), findsOneWidget);

    const trigger = '메모 패널 열기 또는 닫기';
    final content = find.byType(SeedCollapsibleContent);
    final openHeight = tester.getSize(content).height;
    await tester.tap(find.text(trigger));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.getSize(content).height, inExclusiveRange(0, openHeight));
    await tester.pumpAndSettle();
    expect(editor.hitTestable(), findsNothing);

    await _tapText(tester, trigger);
    expect(editor.hitTestable(), findsOneWidget);
    expect(tester.widget<EditableText>(editor).controller.text, '상태 유지');
  });

  testWidgets('Declarative modal opens as a sheet or dialog and closes', (
    tester,
  ) async {
    await _open(tester, route: '/flutter/disclosure');
    await _tapText(tester, '안내 열기');
    expect(find.text('시트로 열렸습니다.'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('모달 안내'), findsNothing);

    tester.view.physicalSize = const Size(900, 844);
    await tester.pumpAndSettle();
    await _tapText(tester, '안내 열기');
    expect(find.text('다이얼로그로 열렸습니다.'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('모달 안내'), findsNothing);
  });

  testWidgets(
    'Layout example switches destinations and saves or resets Select',
    (tester) async {
      await _open(tester, route: '/flutter/layout');
      expect(find.byType(SeedGrid), findsOneWidget);
      expect(find.byType(SeedMiddleTruncate), findsOneWidget);
      final placeholder = find.byType(SeedContentPlaceholder);
      expect(
        tester.widget<SeedContentPlaceholder>(placeholder).type,
        SeedContentPlaceholderType.post,
      );

      await _tapText(tester, '상품');
      expect(find.text('상품 미리보기'), findsOneWidget);
      expect(
        tester.widget<SeedContentPlaceholder>(placeholder).type,
        SeedContentPlaceholderType.buySell,
      );
      expect(find.byType(SeedSelectFormField<String>), findsOneWidget);
      await _tapText(tester, '저장');
      expect(find.text('범위를 선택해 주세요.'), findsOneWidget);

      await _tapText(tester, '범위 선택');
      await _tapText(tester, '전체 공개');
      expect(find.text('범위를 선택해 주세요.'), findsNothing);
      await _tapText(tester, '저장');
      expect(find.text('저장한 값 public'), findsOneWidget);
      await _tapText(tester, '초기화');
      expect(find.text('범위 선택'), findsOneWidget);
      expect(find.text('범위를 선택해 주세요.'), findsNothing);
      expect(find.text('저장한 값 public'), findsNothing);

      await _tapText(tester, 'Flutter 예제 목록');
      expect(find.text('Flutter 패키지 예제'), findsOneWidget);
    },
  );
}
