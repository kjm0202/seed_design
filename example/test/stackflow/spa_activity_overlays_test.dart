import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart'
    show SemanticsAction, SemanticsActionEvent;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/spa_history.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

import '../support/example_test_fonts.dart';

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
    for (final width in [390.0, 900.0]) {
      testWidgets(
        '$path launch fills the space between 20px gutters at width $width',
        (tester) async {
          await _start(tester, path: path, size: Size(width, 700));
          expect(
            tester.getRect(find.widgetWithText(SeedButton, label)),
            Rect.fromLTWH(20, 76, width - 40, 40),
          );
        },
      );
    }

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

  for (final (path, opener, footerPopsStep) in [
    ('/bottom-sheet-step', 'Bottom Sheet 열기', false),
    ('/bottom-sheet-with-alert-dialog-step', 'Open BottomSheet', true),
  ]) {
    final footerAction = footerPopsStep ? 'requests Back' : 'closes locally';
    testWidgets(
      '$path footer $footerAction and outside tap requests Back after reopening',
      (tester) async {
        var browserBacks = 0;
        await _start(tester, path: path, onBrowserBack: () => browserBacks++);
        final launch = find.text(opener);
        final history = SpaHistoryDelegate.of(tester.element(launch));
        final base = history.currentConfiguration;

        Future<void> completeBack() async {
          await history.setNewRoutePath(base);
          await tester.pumpAndSettle();
          expect(history.currentConfiguration.activities.single.name, path);
        }

        await tester.tap(launch);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(SeedButton, '닫기'));
        await tester.pumpAndSettle();
        final footerBacks = footerPopsStep ? 1 : 0;
        expect(browserBacks, footerBacks);
        if (footerPopsStep) {
          await completeBack();
        } else {
          expect(
            history.currentConfiguration.activities.single.name,
            '$path?bottom-sheet=open',
          );
        }
        expect(find.byType(SeedBottomSheet), findsNothing);

        await tester.tap(launch);
        await tester.pumpAndSettle();
        expect(find.byType(SeedBottomSheet), findsOneWidget);
        expect(
          history.currentConfiguration.activities.single.name,
          '$path?bottom-sheet=open',
        );
        await tester.tapAt(const Offset(4, 100));
        await tester.pumpAndSettle();
        expect(browserBacks, footerBacks + 1);
        await completeBack();
        expect(find.byType(SeedBottomSheet), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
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

  testWidgets(
    'playground touch moves from First to Second without hiding the keyboard',
    (tester) async {
      await _start(
        tester,
        path: '/bottom-sheet-keyboard-playground',
        size: const Size(390, 844),
      );
      await tester.tap(find.text('multiple'));
      await tester.pumpAndSettle();
      final fields = find.byType(EditableText);
      await tester.enterText(fields.first, 'draft');
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      await tester.ensureVisible(fields.last);
      await tester.pumpAndSettle();
      final ime = tester.testTextInput;
      ime.log.clear();
      await tester.tap(fields.last);
      await tester.pumpAndSettle();
      expect(
        tester.widget<EditableText>(fields.last).focusNode.hasPrimaryFocus,
        isTrue,
      );
      expect(ime.isVisible, isTrue);
      expect(
        ime.log.map((call) => call.method),
        isNot(contains('TextInput.hide')),
      );
      ime.enterText('second');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(ime.isVisible, isFalse);
      expect(
        tester.widget<EditableText>(fields.first).controller.text,
        'draft',
      );
      expect(
        tester.widget<EditableText>(fields.last).controller.text,
        'second',
      );
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('playground dismisses editing on an outside mouse down', (
    tester,
  ) async {
    await _start(
      tester,
      path: '/bottom-sheet-keyboard-playground',
      size: const Size(390, 844),
    );
    final field = find.byType(EditableText);
    await tester.enterText(field, 'draft');
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('single')),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(field).controller.text, 'draft');
  });

  testWidgets(
    'playground semantics taps end editing without waiting for a pointer up',
    (tester) async {
      await _start(
        tester,
        path: '/bottom-sheet-keyboard-playground',
        size: const Size(390, 844),
      );
      final field = find.byType(EditableText);
      await tester.enterText(field, 'draft');
      await tester.pumpAndSettle();
      final editor = tester.state<EditableTextState>(field);
      expect(editor.widget.focusNode.hasPrimaryFocus, isTrue);
      final single = tester.getSemantics(find.bySemanticsLabel('single'));
      tester.binding.platformDispatcher.onSemanticsActionEvent!(
        SemanticsActionEvent(
          type: SemanticsAction.tap,
          nodeId: single.id,
          viewId: tester.view.viewId,
        ),
      );
      await tester.pumpAndSettle();
      expect(editor.widget.focusNode.hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(tester.state<EditableTextState>(field), same(editor));
      expect(editor.widget.controller.text, 'draft');
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  for (final (path, target) in [
    ('/bottom-sheet', '뉴스레터 구독하기'),
    ('/bottom-sheet-text-field', null),
    ('/bottom-sheet-keyboard-playground', 'Close'),
    ('/bottom-sheet-input-focus', '잠실엘스'),
  ]) {
    testWidgets(
      '$path dismisses the keyboard only on a completed outside touch',
      (tester) async {
        await _start(tester, path: path, size: const Size(390, 844));
        final chat = path == '/bottom-sheet-input-focus';
        if (chat) {
          await tester.tap(find.text('Fufuf'));
          await tester.pumpAndSettle();
          expect(tester.testTextInput.isVisible, isTrue);
        }
        final field = find.byType(EditableText);
        await tester.tap(field);
        await tester.pumpAndSettle();
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await tester.pumpAndSettle();
        final editor = tester.widget<EditableText>(field);
        tester.testTextInput.enterText('draft');
        await tester.pumpAndSettle();
        final draft = editor.controller.value;
        Future<Offset> outsidePoint() async {
          if (target == null) return const Offset(20, 60); // Backdrop.
          final outside = find.text(target);
          await tester.ensureVisible(outside);
          await tester.pumpAndSettle();
          return tester.getCenter(outside.hitTestable());
        }

        final cancelled = await tester.startGesture(await outsidePoint());
        await cancelled.cancel();
        await tester.pumpAndSettle();
        expect(tester.testTextInput.isVisible, isTrue);

        // A scroll can end back where it started.
        final drag = await tester.startGesture(await outsidePoint());
        await drag.moveBy(const Offset(0, -40));
        await drag.moveBy(const Offset(0, 40));
        await drag.up();
        await tester.pumpAndSettle();
        expect(editor.focusNode.hasPrimaryFocus, isTrue);
        expect(editor.controller.value, draft);
        expect(tester.testTextInput.isVisible, isTrue);

        final tap = await tester.startGesture(await outsidePoint());
        await tester.pump();
        expect(editor.focusNode.hasPrimaryFocus, isTrue);
        await tap.up();
        await tester.pumpAndSettle();
        expect(editor.focusNode.hasFocus, isFalse);
        expect(tester.testTextInput.isVisible, isFalse);
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(tester.widget<EditableText>(field).controller.value, draft);
        if (chat) expect(find.text('잠실엘스에 보낼 메시지'), findsOneWidget);
        if (path == '/bottom-sheet') {
          expect(
            tester.widget<SeedCheckbox>(find.byType(SeedCheckbox)).checked,
            isTrue,
          );
        }
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
      skip: kIsWeb && path != '/bottom-sheet-keyboard-playground',
    );
  }

  testWidgets(
    'dragging the chat handle keeps the active keyboard and draft',
    (tester) async {
      final navigator = await _start(tester, size: const Size(390, 844));
      navigator.pushNamed('/bottom-sheet-input-focus');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fufuf'));
      await tester.pumpAndSettle();
      final editor = tester.widget<EditableText>(find.byType(EditableText));
      expect(editor.focusNode.hasPrimaryFocus, isTrue);
      tester.testTextInput.enterText('parity');
      await tester.pump();
      final draft = editor.controller.value;
      final sheet = find.byType(SeedBottomSheet);
      final top = tester.getRect(sheet).topCenter;
      await tester.dragFrom(
        top + const Offset(0, 8),
        const Offset(0, 300),
        kind: defaultTargetPlatform == TargetPlatform.macOS
            ? PointerDeviceKind.mouse
            : PointerDeviceKind.touch,
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(sheet).top, closeTo(top.dy + 844 * .35, 1));
      expect(editor.focusNode.hasPrimaryFocus, isTrue);
      expect(editor.controller.value, draft);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      tester.testTextInput.enterText('parity!');
      await tester.pump();
      expect(editor.controller.text, 'parity!');
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    }),
  );

  testWidgets(
    'changing rooms preserves the current draft without selecting it',
    (tester) async {
      final navigator = await _start(tester, path: '/404');
      navigator.pushNamed('/bottom-sheet-input-focus');
      await tester.pumpAndSettle();
      await tester.tap(find.text('실거주 인증 채팅방'));
      await tester.pumpAndSettle();
      final editor = find.byType(EditableText);
      await tester.enterText(editor, 'hello seed');
      await tester.tap(find.text('Fufuf'));
      await tester.pumpAndSettle();
      final controller = tester.widget<EditableText>(editor).controller;
      expect(controller.text, 'hello seed');
      expect(controller.selection.isCollapsed, isTrue);
    },
  );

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
    ('/bottom-sheet-activity', 'ActivityBottomSheet을 Push'),
    ('/side-panel-activity', 'ActivitySidePanel을 Push'),
    ('/menu-sheet-activity', 'ActivityMenuSheetSimple을 Push'),
  ]) {
    for (final width in [390.0, 1000.0]) {
      testWidgets('$path launcher respects gutters at width $width', (
        tester,
      ) async {
        await _start(tester, path: path, size: Size(width, 640));
        final launch = tester.getRect(find.widgetWithText(SeedButton, label));
        if (path == '/bottom-sheet-with-alert-dialog-step') {
          final callout = tester.getRect(find.byType(SeedCallout));
          expect(callout.topLeft, const Offset(36, 76));
          expect(callout.width, width - 72);
          expect(
            launch,
            Rect.fromLTWH(20, callout.bottom + 16, width - 40, 40),
          );
        } else {
          expect(launch, Rect.fromLTWH(20, 76, width - 40, 40));
          expect(
            tester.getRect(
              find.widgetWithText(SeedButton, '지금 열린 이 Activity를 Push'),
            ),
            Rect.fromLTWH(20, 132, width - 40, 40),
          );
        }
      });
    }
  }

  testWidgets('Activity launcher scrolls within short landscape safe areas', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(
      left: 44,
      right: 12,
      bottom: 24,
    );
    await _start(
      tester,
      path: '/alert-dialog-activity',
      size: const Size(1000, 150),
    );
    final second = find.widgetWithText(SeedButton, '지금 열린 이 Activity를 Push');
    await tester.drag(
      find.text('ActivityAlertDialog를 Push'),
      const Offset(0, -100),
    );
    await tester.pumpAndSettle();
    final rect = tester.getRect(second);
    expect(rect.left, 64);
    expect(rect.right, 968);
    expect(rect.bottom, lessThanOrEqualTo(126));
    expect(second.hitTestable(), findsOneWidget);
  });

  testWidgets('Dialog overflow switch fills the row between page insets', (
    tester,
  ) async {
    await _start(tester, path: '/dialog', size: const Size(1000, 640));
    final control = find.widgetWithText(SeedSwitch, '긴 본문 (오버플로)');
    final row = tester.widget<Row>(
      find.descendant(of: control, matching: find.byType(Row)).first,
    );
    final track = tester.getRect(find.byWidget(row.children.first));
    final label = tester.getRect(find.text('긴 본문 (오버플로)'));
    // ActivityDialog stretches the switch, whose root uses space-between.
    expect(track.left, 24);
    expect(label.right, 1000 - 24);
    expect(label.center.dy, closeTo(track.center.dy, 3));
    await tester.tap(find.text('긴 본문 (오버플로)'));
    await tester.pumpAndSettle();
    expect(tester.widget<SeedSwitch>(control).checked, isFalse);
  });

  testWidgets(
    'BottomSheet Modal Prop centers the title and aligns body text with the switch',
    (tester) async {
      await _start(tester, path: '/bottom-sheet-modal-test');
      final toggle = find.widgetWithText(SeedSwitch, 'modal prop 토글');
      final descriptions = find.textContaining(
        '이 화면은 BottomSheet의 modal prop을',
      );
      expect(descriptions, findsNWidgets(2));

      RenderParagraph paragraphOf(Finder text) =>
          tester.renderObject<RenderParagraph>(
            find.descendant(of: text, matching: find.byType(RichText)),
          );

      final title = paragraphOf(find.text('BottomSheet Modal Prop 테스트'));
      // Full-line selections include trailing spaces at soft wraps.
      final lines = <double, Rect>{};
      for (final word in RegExp(r'\S+').allMatches(title.text.toPlainText())) {
        final boxes = title.getBoxesForSelection(
          TextSelection(baseOffset: word.start, extentOffset: word.end),
        );
        for (final box in boxes) {
          lines.update(
            box.top,
            (bounds) => bounds.expandToInclude(box.toRect()),
            ifAbsent: box.toRect,
          );
        }
      }
      expect(lines, isNotEmpty);
      final sheetCenter = tester.getCenter(find.byType(SeedBottomSheet)).dx;
      for (final line in lines.values) {
        expect(title.localToGlobal(line.center).dx, closeTo(sheetCenter, 1));
      }

      final body = paragraphOf(descriptions.last);
      final firstGlyph = body
          .getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: 1),
          )
          .single;
      final bodyStart = body.localToGlobal(firstGlyph.toRect().topLeft).dx;
      expect(bodyStart, closeTo(tester.getRect(toggle).left, 1));
      expect(tester.widget<SeedSwitch>(toggle).checked, isTrue);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<SeedSwitch>(toggle).checked, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  group('chat room accessibility', () {
    testWidgets('Tab announces each chat room and Enter opens its draft', (
      tester,
    ) async {
      await _start(tester, path: '/bottom-sheet-input-focus');
      const rooms = ['잠실엘스', 'Fufuf', 'Rfwfwfwfaf', '실거주 인증 채팅방'];
      Future<void> step({bool reverse = false}) async {
        if (reverse) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        if (reverse) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
      }

      void checkRoom(String active) {
        for (final name in rooms) {
          final node = tester.getSemantics(
            find.bySemanticsLabel(RegExp('^$name, ')),
          );
          expect(
            node,
            isSemantics(
              isButton: true,
              isFocusable: true,
              isFocused: name == active,
            ),
            reason: name,
          );
        }
      }

      await step(); // Close
      for (final room in rooms) {
        await step();
        checkRoom(room);
      }
      for (final room in rooms.reversed.skip(1)) {
        await step(reverse: true);
        checkRoom(room);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('잠실엘스에 보낼 메시지'), findsOneWidget);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasPrimaryFocus,
        isTrue,
      );
    });

    testWidgets(
      'room buttons announce selection while keeping the draft focused',
      (tester) async {
        await _start(tester, path: '/bottom-sheet-input-focus');

        void expectRooms(String? selected) {
          for (final (name, members) in [('Fufuf', '1명'), ('잠실엘스', '145명')]) {
            final suffix = kIsWeb && selected == name ? ', 선택됨' : '';
            expect(
              tester.getSemantics(find.bySemanticsLabel(RegExp('^$name, '))),
              isSemantics(
                label: '$name, $members$suffix',
                isButton: true,
                isSelected: selected == name,
                hasToggledState: false,
                hasTapAction: true,
              ),
            );
          }
        }

        expectRooms(null);
        await tester.tap(find.text('Fufuf'));
        await tester.pumpAndSettle();
        expectRooms('Fufuf');
        final editor = find.byType(EditableText);
        expect(
          tester.widget<EditableText>(editor).focusNode.hasPrimaryFocus,
          isTrue,
        );
        await tester.enterText(editor, 'draft');
        tester.semantics.tap(find.semantics.byLabel('잠실엘스, 145명'));
        await tester.pumpAndSettle();
        expectRooms('잠실엘스');
        final editable = tester.widget<EditableText>(editor);
        expect(editable.focusNode.hasPrimaryFocus, isTrue);
        expect(editable.controller.text, 'draft');
      },
    );
  });

  group('chat room layout', () {
    setUpAll(loadExampleTestFonts);

    testWidgets('landscape keyboard leaves the focused chat draft editable', (
      tester,
    ) async {
      const ratio = 2.625;
      const size = Size(2400, 1080);
      final navigator = await _start(tester, size: size / ratio);
      const safe = FakeViewPadding(top: 74, left: 132, bottom: 63);
      tester.view.devicePixelRatio = ratio;
      tester.view.physicalSize = size;
      tester.view.viewPadding = safe;
      tester.view.padding = safe;
      navigator.pushNamed('/bottom-sheet-input-focus');
      await tester.pumpAndSettle();
      // At the low stop the landscape footer covers the room names. Expand
      // through the handle before selecting a room in the visible body.
      final sheet = find.byType(SeedBottomSheet);
      final low = tester.getRect(sheet);
      final viewport = size.height / ratio;
      expect(low.height, closeTo(viewport * .4, 1));
      // The opening animation can settle before the web drawer's drag lock ends.
      if (kIsWeb) await tester.pump(const Duration(milliseconds: 500));
      await tester.dragFrom(
        low.topCenter + const Offset(0, 8),
        Offset(0, -viewport * .35),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(sheet).height, closeTo(viewport * .75, 1));
      final room = find.text('Fufuf').hitTestable();
      expect(room, findsOneWidget);
      await tester.tap(room);
      await tester.pumpAndSettle();
      final editor = find.byType(EditableText);
      final editable = tester.widget<EditableText>(editor);
      expect(editable.focusNode.hasPrimaryFocus, isTrue);
      tester.view.padding = const FakeViewPadding(top: 74, left: 132);
      for (final inset in [120.0, 365.0, 540.0, 658.0, 687.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: inset);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
      expect(editor.hitTestable(), findsOneWidget);
      tester.testTextInput.enterText('draft');
      await tester.pumpAndSettle();
      final rect = tester.getRect(editor);
      expect(rect.bottom, lessThanOrEqualTo((size.height - 687) / ratio));
      expect(rect.top, greaterThanOrEqualTo(74 / ratio));
      expect(editor.hitTestable(), findsOneWidget);
      expect(find.textContaining('snap point로').hitTestable(), findsOneWidget);
      await tester.tap(editor);
      await tester.pumpAndSettle();
      tester.testTextInput.enterText('draft continued');
      await tester.pumpAndSettle();
      expect(editable.controller.text, 'draft continued');
      expect(editable.focusNode.hasPrimaryFocus, isTrue);
      expect(editor.hitTestable(), findsOneWidget);
    }, variant: const TargetPlatformVariant({TargetPlatform.android}));

    testWidgets(
      'iOS Done reveals the lowered chat draft once without refocusing',
      (tester) async {
        final navigator = await _start(tester, size: const Size(402, 874));
        const safe = FakeViewPadding(top: 62, bottom: 34);
        tester.view.viewPadding = safe;
        tester.view.padding = safe;
        navigator.pushNamed('/bottom-sheet-input-focus');
        await tester.pumpAndSettle();
        final sheet = find.byType(SeedBottomSheet);
        final low = tester.getRect(sheet);
        await tester.tap(find.text('Fufuf'));
        await tester.pumpAndSettle();
        tester.view.padding = const FakeViewPadding(top: 62);
        tester.view.viewInsets = const FakeViewPadding(bottom: 328);
        await tester.pumpAndSettle();
        final editor = tester.widget<EditableText>(find.byType(EditableText));
        tester.testTextInput.enterText('parity');
        await tester.pumpAndSettle();
        await tester.dragFrom(
          tester.getRect(sheet).topCenter + const Offset(0, 8),
          const Offset(0, 300),
        );
        await tester.pumpAndSettle();
        tester.testTextInput.enterText('parityx');
        await tester.pumpAndSettle();
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        expect(editor.focusNode.hasFocus, isFalse);
        for (final inset in [260.0, 120.0, 18.0, 0.0]) {
          tester.view.viewInsets = FakeViewPadding(bottom: inset);
          tester.view.padding = FakeViewPadding(
            top: 62,
            bottom: (34 - inset).clamp(0.0, 34.0),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pumpAndSettle();

        expect(tester.getRect(sheet).top, closeTo(low.top, .1));
        expect(editor.focusNode.hasFocus, isFalse);
        expect(tester.testTextInput.hasAnyClients, isFalse);
        expect(editor.controller.text, 'parityx');
        final field = find.byType(SeedTextField);
        final body = Scrollable.of(tester.element(field));
        final viewport = tester.getRect(find.byWidget(body.widget));
        expect(
          tester.getRect(field).bottom,
          lessThanOrEqualTo(viewport.bottom + .1),
        );
        expect(
          tester.getRect(field).top,
          greaterThanOrEqualTo(viewport.top - .1),
        );

        body.position.jumpTo(0);
        await tester.pumpAndSettle();
        tester.view.padding = const FakeViewPadding(top: 62, bottom: 33);
        await tester.pumpAndSettle();
        expect(body.position.pixels, 0);
      },
      variant: const TargetPlatformVariant({TargetPlatform.iOS}),
    );

    for (final height in [2400.0, 2000.0]) {
      testWidgets(
        'hiding the keyboard reveals the focused chat border at $height',
        (tester) async {
          const ratio = 2.625;
          final navigator = await _start(
            tester,
            size: Size(1080, height) / ratio,
          );
          const safe = FakeViewPadding(top: 132, bottom: 63);
          tester.view.devicePixelRatio = ratio;
          tester.view.physicalSize = Size(1080, height);
          tester.view.viewPadding = safe;
          tester.view.padding = safe;
          navigator.pushNamed('/bottom-sheet-input-focus');
          await tester.pumpAndSettle();
          final sheet = find.byType(SeedBottomSheet);
          final low = tester.getRect(sheet);
          await tester.tap(find.text('Fufuf'));
          await tester.pumpAndSettle();
          tester.view.padding = const FakeViewPadding(top: 132);
          tester.view.viewInsets = const FakeViewPadding(bottom: 885);
          await tester.pumpAndSettle();
          final editor = tester.widget<EditableText>(find.byType(EditableText));
          tester.testTextInput.enterText('parity');
          await tester.pumpAndSettle();
          final draft = editor.controller.value;
          await tester.dragFrom(
            tester.getRect(sheet).topCenter + const Offset(0, 8),
            const Offset(0, 300),
          );
          await tester.pumpAndSettle();
          tester.view.viewInsets = FakeViewPadding.zero;
          tester.view.padding = safe;
          await tester.pumpAndSettle();

          expect(tester.getRect(sheet).top, closeTo(low.top, .1));
          expect(editor.focusNode.hasPrimaryFocus, isTrue);
          expect(editor.controller.value, draft);
          final field = find.byType(SeedTextField);
          final body = Scrollable.of(tester.element(field));
          final viewport = tester.getRect(find.byWidget(body.widget));
          expect(
            tester.getRect(field).bottom,
            lessThanOrEqualTo(viewport.bottom + .1),
          );
          expect(
            tester.getRect(field).top,
            greaterThanOrEqualTo(viewport.top - .1),
          );

          body.position.jumpTo(0);
          await tester.pumpAndSettle();
          expect(body.position.pixels, 0);
        },
        variant: const TargetPlatformVariant({TargetPlatform.android}),
      );
    }

    const names = ['잠실엘스', 'Fufuf', 'Rfwfwfwfaf', '실거주 인증 채팅방'];
    for (final width in [390.0, 412.0, if (kIsWeb) 480.0]) {
      testWidgets('rooms share only spare width at $width', (tester) async {
        await _start(
          tester,
          path: '/bottom-sheet-input-focus',
          size: Size(width, 844),
        );
        final rooms = [
          for (final name in names) find.widgetWithText(InkWell, name),
        ];
        final buttons = rooms.map(tester.getRect).toList();
        // Each room must fit the 64dp avatar, name and member count.
        double basis(Finder room) {
          final labels = find.descendant(
            of: room,
            matching: find.byType(RichText),
          );
          var result = 64.0;
          for (final label in tester.renderObjectList<RenderParagraph>(
            labels,
          )) {
            final intrinsic = label.getMaxIntrinsicWidth(double.infinity);
            if (intrinsic > result) result = intrinsic;
          }
          return result;
        }

        final bases = rooms.map(basis).toList();
        final naturalWidth =
            bases.reduce((a, b) => a + b) + 12 * (rooms.length - 1);
        final spare = width - 32 - naturalWidth;
        // The web test font needs horizontal scrolling at both phone widths.
        final overflows = kIsWeb && width < 480;
        expect(spare, overflows ? lessThan(0) : greaterThan(0));
        final growth = overflows ? 0.0 : spare / rooms.length;
        expect(buttons.last.width, greaterThan(buttons.first.width));
        expect(buttons.first.left, closeTo(16, .1));
        expect(
          buttons.last.right,
          closeTo(overflows ? 16 + naturalWidth : width - 16, .1),
        );
        for (var i = 0; i < buttons.length; i++) {
          expect(buttons[i].height, closeTo(108, .1));
          expect(buttons[i].width, closeTo(bases[i] + growth, .1));
          if (!kIsWeb) {
            final nameWidth = tester.getSize(find.text(names[i])).width;
            final renderedBasis = nameWidth > 64 ? nameWidth : 64;
            expect(
              buttons[i].width - renderedBasis,
              closeTo(buttons.first.width - 64, .1),
            );
          }
          if (i > 0) {
            expect(buttons[i].left - buttons[i - 1].right, closeTo(12, .1));
          }
        }
        final footer = find.text('채팅방을 선택하면 더 큰 snap point로 확장됩니다.');
        final context = tester.element(footer);
        expect(
          tester.widget<Text>(footer).style,
          context.seedTypography.t2Regular.copyWith(
            color: context.seedColor.fg.neutralMuted,
          ),
        );
      });
    }

    for (final scale in [1.0, 1.6]) {
      testWidgets(
        'all rooms remain reachable at 320dp with text scale $scale',
        (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await _start(
            tester,
            path: '/bottom-sheet-input-focus',
            size: const Size(320, 844),
          );
          for (final name in names) {
            final label = find.text(name);
            await tester.ensureVisible(label);
            await tester.pumpAndSettle();
            expect(label.hitTestable(), findsOneWidget);
            expect(
              tester.getSize(label).height,
              closeTo(tester.getSize(find.text('Fufuf')).height, .1),
            );
          }
          await tester.tap(find.text(names.last));
          await tester.pumpAndSettle();
          expect(find.text('${names.last}에 보낼 메시지'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
