import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/spa_history.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

Future<NavigatorState> _start(
  WidgetTester tester, {
  String path = '/',
  Size size = const Size(840, 700),
  VoidCallback? onBrowserBack,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.defaultRouteNameTestValue = path;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  await tester.pumpWidget(StackflowSpaApp(onBrowserBack: onBrowserBack));
  await tester.pumpAndSettle();
  return tester.state<NavigatorState>(find.byType(Navigator));
}

void main() {
  const steps = [
    ('/alert-dialog-step', 'Alert Dialog 열기', SeedAlertDialog),
    ('/bottom-sheet-step', 'Bottom Sheet 열기', SeedBottomSheet),
    ('/menu-sheet-step', 'Menu Sheet 열기', SeedMenuSheet),
  ];

  for (final (path, label, overlay) in steps) {
    testWidgets('$path opens only the foreground Activity overlay', (
      tester,
    ) async {
      final navigator = await _start(tester, path: path);
      navigator.pushNamed(path);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(SeedButton, label));
      await tester.pumpAndSettle();
      expect(find.byType(overlay, skipOffstage: false), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Home entry opens one sheet above a retained BottomSheet Step', (
    tester,
  ) async {
    await _start(tester, path: '/bottom-sheet-step');
    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is SeedTopNavigationIconButton &&
            widget.semanticsLabel == 'Home',
      ),
    );
    await tester.pumpAndSettle();
    final entry = find.text('Bottom Sheet 위 Alert Dialog (step)');
    await Scrollable.ensureVisible(tester.element(entry), alignment: .35);
    await tester.pumpAndSettle();
    await tester.tap(entry);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open BottomSheet'));
    await tester.pumpAndSettle();
    expect(find.byType(SeedBottomSheet, skipOffstage: false), findsOneWidget);
    expect(find.text('BottomSheet (step)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the underlying Activity keeps its own Step after a child Step', (
    tester,
  ) async {
    final navigator = await _start(tester, path: '/bottom-sheet-step');
    final parentLaunch = find.text('Bottom Sheet 열기');
    await tester.tap(parentLaunch);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SeedButton, '닫기'));
    await tester.pumpAndSettle();
    navigator.pushNamed('/menu-sheet-step');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Menu Sheet 열기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();
    navigator.pop();
    await tester.pumpAndSettle();
    final history = SpaHistoryDelegate.of(tester.element(parentLaunch));
    expect(
      history.currentConfiguration.activities.single.name,
      '/bottom-sheet-step?bottom-sheet=open',
    );
    expect(find.byType(SeedBottomSheet), findsNothing);
    await tester.tap(parentLaunch);
    await tester.pumpAndSettle();
    expect(find.byType(SeedBottomSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (path, opener) in [
    ('/bottom-sheet-step', 'Bottom Sheet 열기'),
    ('/bottom-sheet-with-alert-dialog-step', 'Open BottomSheet'),
  ]) {
    testWidgets('$path footer closes locally and outside tap requests Back', (
      tester,
    ) async {
      var browserBacks = 0;
      await _start(tester, path: path, onBrowserBack: () => browserBacks++);
      final launch = find.text(opener);
      await tester.tap(launch);
      await tester.pumpAndSettle();
      final history = SpaHistoryDelegate.of(tester.element(launch));
      final footerClose = find.widgetWithText(SeedButton, '닫기');
      await tester.tap(footerClose);
      await tester.pumpAndSettle();
      expect(browserBacks, 0);
      expect(find.byType(SeedBottomSheet), findsNothing);
      expect(
        history.currentConfiguration.activities.single.name,
        '$path?bottom-sheet=open',
      );
      await tester.tap(launch);
      await tester.pumpAndSettle();
      expect(find.byType(SeedBottomSheet), findsOneWidget);
      await tester.tapAt(const Offset(4, 100));
      await tester.pumpAndSettle();
      expect(browserBacks, 1);
      expect(find.byType(SeedBottomSheet), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the saved name survives the sheet reverse transition', (
    tester,
  ) async {
    final navigator = await _start(tester, path: '/404');
    navigator.pushNamed('/bottom-sheet-text-field');
    await tester.pumpAndSettle();
    final editor = find.byType(EditableText);
    await tester.enterText(editor, '테스트 이름');
    await tester.pump();
    final controller = tester.widget<EditableText>(editor).controller;
    final focus = tester.widget<EditableText>(editor).focusNode;
    expect(focus.hasFocus, isTrue);
    await tester.tap(find.widgetWithText(SeedButton, '제출'));
    await tester.pump();
    void listener() {}
    expect(editor, findsOneWidget);
    expect(() => controller.addListener(listener), returnsNormally);
    controller.removeListener(listener);
    expect(() => focus.addListener(listener), returnsNormally);
    focus.removeListener(listener);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(editor, findsNothing);
    expect(() => controller.addListener(listener), throwsFlutterError);
    expect(() => focus.addListener(listener), throwsFlutterError);
    expect(find.text('입력한 이름: 테스트 이름'), findsOneWidget);
    expect(find.text('404 Not Found'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the focused chat field survives the header close transition', (
    tester,
  ) async {
    final navigator = await _start(tester, path: '/404');
    navigator.pushNamed('/bottom-sheet-input-focus');
    await tester.pumpAndSettle();
    await tester.tap(find.text('실거주 인증 채팅방'));
    await tester.pumpAndSettle();
    final editor = find.byType(EditableText);
    final editable = tester.widget<EditableText>(editor);
    final focus = editable.focusNode;
    final controller = editable.controller;
    expect(focus.hasFocus, isTrue);
    await tester.tap(find.bySemanticsLabel('닫기'));
    await tester.pump();
    void listener() {}
    expect(editor, findsOneWidget);
    expect(() => focus.addListener(listener), returnsNormally);
    focus.removeListener(listener);
    expect(() => controller.addListener(listener), returnsNormally);
    controller.removeListener(listener);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(editor, findsNothing);
    expect(() => focus.addListener(listener), throwsFlutterError);
    expect(() => controller.addListener(listener), throwsFlutterError);
    expect(find.text('404 Not Found'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, semanticsEnabled: true);

  testWidgets(
    'Android dark app uses dark status icons on the PluginBasicUI bar',
    (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      tester.view.padding = const FakeViewPadding(top: 32, left: 44);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final styles = <Map<Object?, Object?>>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemChrome.setSystemUIOverlayStyle') {
          styles.add(call.arguments as Map<Object?, Object?>);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final navigator = await _start(tester, path: '/404');
      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        Brightness.light,
      );
      navigator.pushNamed('/plugin-basic-ui');
      await tester.pumpAndSettle();
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
      expect(scaffold.backgroundColor, Colors.white);
      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        Brightness.dark,
      );
      expect(styles.last['statusBarIconBrightness'], 'Brightness.dark');
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text('404 Not Found'), findsOneWidget);
      expect(styles.last['statusBarIconBrightness'], 'Brightness.light');
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );

  for (final (path, label) in [
    ('/bottom-sheet-with-alert-dialog-step', 'Open BottomSheet'),
    ('/alert-dialog-activity', 'ActivityAlertDialog를 Push'),
    ('/alert-dialog-step', 'Alert Dialog 열기'),
    ('/menu-sheet-step', 'Menu Sheet 열기'),
    ('/menu-sheet-activity', 'ActivityMenuSheetSimple을 Push'),
  ]) {
    testWidgets('$path launch is bounded and centered on a wide display', (
      tester,
    ) async {
      await _start(tester, path: path, size: const Size(1000, 640));
      final rect = tester.getRect(find.widgetWithText(SeedButton, label));
      expect(rect.width, lessThanOrEqualTo(600));
      expect(rect.center.dx, closeTo(500, 1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Dialog overflow switch keeps its mark and label together', (
    tester,
  ) async {
    await _start(tester, path: '/dialog', size: const Size(1000, 640));
    final control = find.widgetWithText(SeedSwitch, '긴 본문 (오버플로)');
    final row = tester.widget<Row>(
      find.descendant(of: control, matching: find.byType(Row)).first,
    );
    final track = tester.getRect(find.byWidget(row.children.first));
    final label = tester.getRect(find.text('긴 본문 (오버플로)'));
    expect(label.left - track.right, inInclusiveRange(0.0, 12.0));
    await tester.tap(find.text('긴 본문 (오버플로)'));
    await tester.pumpAndSettle();
    expect(tester.widget<SeedSwitch>(control).checked, isFalse);
  });

  testWidgets('BottomSheet Modal Prop title and content share a leading axis', (
    tester,
  ) async {
    await _start(tester, path: '/bottom-sheet-modal-test');
    final title = find.text('BottomSheet Modal Prop 테스트');
    final toggle = find.widgetWithText(SeedSwitch, 'modal prop 토글');
    final description = find
        .textContaining('이 화면은 BottomSheet의 modal prop을')
        .last;
    double textStart(Finder finder) {
      final paragraph = tester.renderObject<RenderParagraph>(finder);
      final firstGlyph = paragraph
          .getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: 1),
          )
          .single;
      return paragraph.localToGlobal(firstGlyph.toRect().topLeft).dx;
    }

    expect(textStart(description), closeTo(textStart(title), 1));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<SeedSwitch>(toggle).checked, isFalse);
    expect(tester.takeException(), isNull);
  });
}
