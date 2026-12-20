import 'dart:async';
import 'dart:ui' show SemanticsAction, SemanticsRole;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/spa_history.dart';
import 'package:seed_design_example/stackflow_spa/spa_types.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

import '../support/example_test_fonts.dart';
import '../support/showcase_route.dart';

Future<NavigatorState> _open(
  WidgetTester tester,
  String route, {
  Size size = const Size(440, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  navigator.pushNamed(route);
  await tester.pumpAndSettle();
  return navigator;
}

Future<void> _waitForPlaygroundDrag(WidgetTester tester) async {
  // Web guards dragging after mount and after reaching the last snap.
  // pumpAndSettle can finish while the timer is still active.
  if (kIsWeb) await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _tapPlaygroundHandle(WidgetTester tester) async {
  final sheet = tester.getRect(find.byType(SeedBottomSheet));
  await tester.tapAt(sheet.topCenter + const Offset(0, 8));
  // The handle waits for a second tap without scheduling animation frames.
  await tester.pump(const Duration(milliseconds: 120));
  await tester.pumpAndSettle();
}

Future<void> _openDirect(
  WidgetTester tester,
  String path, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.binding.platformDispatcher.defaultRouteNameTestValue = path;
  addTearDown(tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
}

// Official JSX contracts:
// ActivitySidePanel.tsx:160-169 and
// ActivityResponsiveSidePanel.tsx:54-63.
// Both "확인" buttons have no onClick and therefore leave the panel open.
Future<void> _openNested(
  WidgetTester tester, {
  required String path,
  required double width,
}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  tester.state<NavigatorState>(find.byType(Navigator).first).pushNamed(path);
  await tester.pumpAndSettle();
}

Future<void> _openAsRoot(WidgetTester tester, String path) async {
  tester.view.physicalSize = const Size(800, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();

  final done = Completer<void>();
  tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(
      MethodCall('pushRouteInformation', {'location': path, 'state': null}),
    ),
    (_) => done.complete(),
  );
  await tester.pump();
  await done.future;
  await tester.pumpAndSettle();
}

Future<void> openOverlaySizingActivity(
  WidgetTester tester,
  String route, {
  Size viewport = const Size(800, 800),
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  tester.state<NavigatorState>(find.byType(Navigator)).pushNamed(route);
  await tester.pumpAndSettle();
}

Future<void> _directNested(WidgetTester tester) async {
  final completed = Completer<void>();
  tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(
      const MethodCall('pushRouteInformation', {
        'location': '/nested-bottom-sheet',
        'state': null,
      }),
    ),
    (_) => completed.complete(),
  );
  await tester.pump();
  await completed.future;
  await tester.pumpAndSettle();
}

Future<void> _enterDirectResponsive(WidgetTester tester) async {
  final completed = Completer<void>();
  tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(
      const MethodCall('pushRouteInformation', {
        'location': '/responsive-side-panel',
        'state': null,
      }),
    ),
    (_) => completed.complete(),
  );
  await tester.pump();
  await completed.future;
  await tester.pumpAndSettle();
}

Future<void> _visitDirect(WidgetTester tester) async {
  final delivered = Completer<void>();
  tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(
      const MethodCall('pushRouteInformation', {
        'location': '/responsive-side-panel',
        'state': null,
      }),
    ),
    (_) => delivered.complete(),
  );
  await tester.pump();
  await delivered.future;
  await tester.pumpAndSettle();
}

Future<void> _route(
  WidgetTester tester,
  String route, {
  Object? arguments,
}) async {
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  tester
      .state<NavigatorState>(find.byType(Navigator).first)
      .pushNamed(route, arguments: arguments);
  await tester.pumpAndSettle();
}

Future<void> _direct(WidgetTester tester, String route) async {
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  final done = Completer<void>();
  tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(
      MethodCall('pushRouteInformation', {'location': route, 'state': null}),
    ),
    (_) => done.complete(),
  );
  await tester.pump();
  await done.future;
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

void main() {
  group('sheets, dialogs and popovers', () {
    for (final path in [
      '/menu-sheet',
      '/swipeable-menu-sheet',
      '/menu-sheet-activity/simple',
    ]) {
      Future<void> closeMenu(WidgetTester tester) async {
        if (path == '/menu-sheet') {
          await tester.tap(find.text('닫기'));
          return;
        }
        final hiddenClose = find.descendant(
          of: find.byType(SeedMenuSheet),
          matching: find.bySemanticsLabel('닫기'),
        );
        final node = tester.getSemantics(hiddenClose);
        node.owner!.performAction(node.id, SemanticsAction.tap);
      }

      testWidgets(
        'direct $path keeps its menu stationary on selection, close and Back',
        (tester) async {
          await _openDirect(tester, path);
          final sheet = find.byType(SeedMenuSheet);
          final menu = tester.widget<SeedMenuSheet>(sheet);
          expect(menu.swipeable, path != '/menu-sheet');
          expect(menu.handleDragDismissible, isFalse);
          expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
          if (path.endsWith('/simple')) {
            expect(find.byIcon(Icons.delete_outline), findsOneWidget);
          }
          final route = ModalRoute.of(tester.element(sheet))!;
          final add = find.text(path.endsWith('/simple') ? '추가' : 'Add');
          final position = tester.getTopLeft(add);

          Future<void> expectStationary() async {
            await tester.pump();
            for (var frame = 0; frame < 20; frame++) {
              await tester.pump(const Duration(milliseconds: 16));
              expect(sheet, findsOneWidget);
              expect(tester.getTopLeft(add), position);
              expect(ModalRoute.of(tester.element(sheet)), same(route));
            }
          }

          await tester.tap(add);
          await expectStationary();
          if (path != '/menu-sheet') {
            expect(find.textContaining('선택한 액션: add'), findsWidgets);
          }
          await closeMenu(tester);
          await expectStationary();
          await tester.binding.handlePopRoute();
          await expectStationary();
          await tester.pumpWidget(const SizedBox());
        },
      );

      testWidgets('pushed $path closes without a selection', (tester) async {
        final navigator = await _open(tester, '/action-button');
        final result = navigator.pushNamed(path);
        await tester.pumpAndSettle();
        await closeMenu(tester);
        await tester.pumpAndSettle();
        expect(find.byType(SeedMenuSheet), findsNothing);
        expect(await result, isNull);
      });
    }

    testWidgets('MenuSheet Simple is swipeable and selection notifies parent', (
      tester,
    ) async {
      final navigator = await _open(tester, '/menu-sheet-activity');
      final result = navigator.pushNamed('/menu-sheet-activity/simple');
      await tester.pumpAndSettle();
      final route = ModalRoute.of(tester.element(find.byType(SeedMenuSheet)))!;
      expect(route, isA<ModalBottomSheetRoute>());
      final widget = tester.widget<SeedMenuSheet>(find.byType(SeedMenuSheet));
      expect(widget.showCancelButton, isFalse);
      expect(find.text('닫기'), findsNothing);
      await tester.tap(find.text('수정'));
      await tester.pumpAndSettle();
      expect(find.byType(SeedMenuSheet), findsNothing);
      expect(await result, {'action': 'edit'});
      expect(find.textContaining('선택한 액션: edit'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('MenuSheet Simple handle drag dismisses its activity', (
      tester,
    ) async {
      final navigator = await _open(tester, '/menu-sheet-activity');
      navigator.pushNamed('/menu-sheet-activity/simple');
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byType(SeedMenuSheet));
      await tester.timedDragFrom(
        Offset(rect.center.dx, rect.top + 8),
        const Offset(0, 400),
        const Duration(milliseconds: 320),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SeedMenuSheet), findsNothing);
      expect(tester.takeException(), isNull);
    });

    for (final (path, label, type) in [
      ('/alert-dialog-step', 'Alert Dialog 열기', SeedAlertDialog),
      ('/bottom-sheet-step', 'Bottom Sheet 열기', SeedBottomSheet),
      ('/menu-sheet-step', 'Menu Sheet 열기', SeedMenuSheet),
    ]) {
      testWidgets('$path opens from its padded trigger', (tester) async {
        await _openDirect(tester, path);
        final button = tester.getRect(find.widgetWithText(SeedButton, label));
        await tester.tapAt(button.topCenter - const Offset(0, 10));
        await tester.pumpAndSettle();
        expect(find.byType(type), findsOneWidget);
        if (type == SeedBottomSheet) {
          final close = tester.getRect(find.widgetWithText(SeedButton, '닫기'));
          final push = tester.getRect(find.widgetWithText(SeedButton, 'Push'));
          expect(push.left - close.right, 8);
          expect(push.width, greaterThan(close.width));
        }
      });
    }

    testWidgets(
      'AlertDialog keeps the same content through active mount toggles',
      (tester) async {
        await _open(tester, '/alert-dialog');
        final dialog = find.byType(SeedAlertDialog);
        final original = tester.element(dialog);
        for (var i = 0; i < 2; i++) {
          await tester.tap(find.text('Push 이후에도 AlertDialog 마운트 유지'));
          await tester.pump();
          expect(tester.element(dialog), same(original));
          expect(find.text('Push').hitTestable(), findsOneWidget);
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets('Nested AlertDialog ignores outside tap but confirms close', (
      tester,
    ) async {
      await _open(tester, '/nested-bottom-sheet');
      final open = tester.getRect(
        find.widgetWithText(SeedButton, 'Open AlertDialog'),
      );
      final close = tester.getRect(find.widgetWithText(SeedButton, '닫기'));
      expect(close.top - open.bottom, 8);
      await tester.tap(find.widgetWithText(SeedButton, 'Open AlertDialog'));
      await tester.pumpAndSettle();
      expect(find.byType(SeedAlertDialog), findsOneWidget);
      await tester.tapAt(const Offset(10, 380));
      await tester.pumpAndSettle();
      expect(find.byType(SeedAlertDialog), findsOneWidget);
      await tester.tap(find.widgetWithText(SeedButton, '확인').last);
      await tester.pumpAndSettle();
      expect(find.byType(SeedAlertDialog), findsNothing);
      expect(find.byType(SeedBottomSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final width in [390.0, 1000.0]) {
      testWidgets('Responsive SidePanel confirm preserves layer at $width', (
        tester,
      ) async {
        await _open(tester, '/responsive-side-panel', size: Size(width, 900));
        expect(
          width < 768
              ? find.byType(SeedBottomSheet)
              : find.byType(SeedSidePanel),
          findsOneWidget,
        );
        await tester.tap(find.widgetWithText(SeedButton, '확인').last);
        await tester.pumpAndSettle();
        expect(
          width < 768
              ? find.byType(SeedBottomSheet)
              : find.byType(SeedSidePanel),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Popover in a sheet fits its short footer and closes alone', (
      tester,
    ) async {
      await tester.runAsync(loadExampleTestFonts);
      await _openDirect(tester, '/popover');
      final sheetButton = find.text('BottomSheet 안에서');
      await tester.scrollUntilVisible(
        sheetButton,
        240,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(sheetButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text('popover 열기'));
      await tester.pumpAndSettle();
      final card = find.byType(SeedPopover);
      // The browser widget test font gives every letter a full em. With the
      // bundled font the title fits at the minimum card width.
      expect(tester.getSize(card).width, kIsWeb ? 390 - 2 * 16 : 320);
      await tester.tap(find.descendant(of: card, matching: find.text('확인')));
      await tester.pumpAndSettle();
      expect(card, findsNothing);
      expect(find.text('popover 열기'), findsOneWidget);
    });

    testWidgets('Popover mounts on first open and respects unmountOnExit', (
      tester,
    ) async {
      // Keep all triggers in the ListView mounted throughout the test.
      await _openDirect(tester, '/popover', size: const Size(800, 3200));
      final allInputs = find.byType(EditableText, skipOffstage: false);
      final input = find.byType(EditableText);
      expect(allInputs, findsNothing);
      expect(find.byType(SeedPopover, skipOffstage: false), findsOneWidget);
      expect(find.text('선마운트', skipOffstage: false), findsOneWidget);
      expect(find.text('선마운트'), findsNothing);

      Future<void> tap(String label) async {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }

      await tap('기본 (유지)');
      await tester.enterText(input, 'keep');
      await tap('확인');
      expect(allInputs, findsOneWidget);
      await tap('기본 (유지)');
      expect(tester.widget<EditableText>(input).controller.text, 'keep');
      await tap('확인');

      await tap('unmountOnExit');
      await tester.enterText(input, 'discard');
      expect(allInputs, findsNWidgets(2));
      await tap('확인');
      expect(allInputs, findsOneWidget);
      expect(tester.widget<EditableText>(allInputs).controller.text, 'keep');
      await tap('unmountOnExit');
      expect(tester.widget<EditableText>(input).controller.text, isEmpty);
      await tap('확인');
    });

    for (final width in [340.0, 390.0, 920.0]) {
      testWidgets('Popover memo cards fit the viewport at $width', (
        tester,
      ) async {
        await _openDirect(tester, '/popover', size: Size(width, 844));
        await tester.scrollUntilVisible(
          find.text('기본 (유지)'),
          240,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();

        for (final label in ['기본 (유지)', 'unmountOnExit']) {
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
          final card = tester.getRect(find.byType(SeedPopover));
          expect(card.size, Size(width < 352 ? width - 32 : 320, 229));
          expect(card.left, greaterThanOrEqualTo(16));
          expect(card.right, lessThanOrEqualTo(width - 16));

          final input = find.byType(EditableText);
          await tester.enterText(input, 'memo');
          await tester.pumpAndSettle();
          expect(tester.widget<EditableText>(input).controller.text, 'memo');
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('확인'));
          await tester.pumpAndSettle();
        }
      });
    }

    testWidgets('Popover keeps the memo after scrolling to the top and back', (
      tester,
    ) async {
      await _openDirect(tester, '/popover');
      final trigger = find.text('기본 (유지)');
      final input = find.byType(EditableText);
      final scrollable = find.byType(Scrollable).last;

      Future<void> scrollToTrigger() async {
        await tester.scrollUntilVisible(trigger, 240, scrollable: scrollable);
        await tester.pumpAndSettle();
      }

      Future<void> openAndFocus() async {
        await tester.tap(trigger);
        await tester.pumpAndSettle();
        await tester.showKeyboard(input);
      }

      await scrollToTrigger();
      await openAndFocus();
      await tester.enterText(input, 'keep123');
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      await openAndFocus();
      expect(tester.widget<EditableText>(input).controller.text, 'keep123');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(input, findsNothing);

      Scrollable.of(tester.element(trigger)).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(trigger, findsNothing);
      await scrollToTrigger();
      await openAndFocus();
      expect(tester.widget<EditableText>(input).controller.text, 'keep123');
    });

    testWidgets('Popover stays open when the positioning switches take focus', (
      tester,
    ) async {
      await _openDirect(tester, '/popover', size: const Size(800, 2400));
      await tester.tap(find.text('옵션 적용 popover'));
      await tester.pumpAndSettle();
      expect(find.text('flip true / slide true'), findsOneWidget);
      for (final (label, text) in [
        ('flip', 'flip false / slide true'),
        ('slide', 'flip false / slide false'),
      ]) {
        final toggle = find.widgetWithText(SeedSwitch, label);
        final point = tester.getRect(toggle).centerLeft + const Offset(12, 0);
        await tester.tapAt(point, kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
        expect(find.text(text), findsOneWidget);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(SeedPopover), findsNothing);
    });

    for (final width in [320.0, 390.0, 768.0]) {
      testWidgets('Popover placement keeps the action usable at $width', (
        tester,
      ) async {
        await tester.runAsync(loadExampleTestFonts);
        await _openDirect(tester, '/popover', size: Size(width, 844));
        final choose = find.widgetWithText(SeedButton, 'right-start');
        await tester.scrollUntilVisible(
          choose,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(choose);
        await tester.pumpAndSettle();
        final trigger = find.widgetWithText(
          SeedButton,
          'placement=right-start',
        );
        await tester.ensureVisible(trigger);
        await tester.pumpAndSettle();
        await tester.tap(trigger);
        await tester.pumpAndSettle();
        final button = find.widgetWithText(SeedButton, '확인');
        final card = tester.getRect(find.byType(SeedPopover));
        final anchor = tester.getRect(trigger);
        final action = tester.getRect(button);
        expect(
          tester.getSize(find.text('요청 placement: right-start')).width,
          greaterThan(0),
        );
        expect(card.contains(action.centerLeft), isTrue);
        expect(card.right, greaterThanOrEqualTo(action.right));
        // The web test font can make the anchor much wider than WantedSans.
        // Compare the actual space past the gutter and viewport inset.
        if (width - anchor.right - 8 - 16 < action.width) {
          expect(
            card.bottom <= anchor.top || card.top >= anchor.bottom,
            isTrue,
          );
        } else {
          expect(card.left, greaterThanOrEqualTo(anchor.right));
        }
        await tester.tapAt(action.centerLeft + const Offset(5, 0));
        await tester.pumpAndSettle();
        expect(find.byType(SeedPopover), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Tab follows placement buttons even under the open card', (
      tester,
    ) async {
      await tester.runAsync(loadExampleTestFonts);
      // Keep all three columns even with the wider browser test font.
      await _openDirect(tester, '/popover', size: const Size(680, 844));
      final trigger = find.widgetWithText(SeedButton, 'placement=bottom');
      await tester.scrollUntilVisible(
        trigger,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(tester.element(trigger), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(SeedButton, 'top'),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(find.text('요청 placement: top'), findsOneWidget);
      for (final value in ['top-start', 'top-end', 'bottom']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('요청 placement: $value'), findsOneWidget);
      }
    });

    testWidgets('Popover remains open while placement changes', (tester) async {
      await _open(tester, '/popover', size: const Size(800, 800));
      final trigger = find.widgetWithText(SeedButton, 'placement=bottom');
      await tester.ensureVisible(trigger);
      await tester.pumpAndSettle();
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      expect(find.text('요청 placement: bottom'), findsOneWidget);

      final left = find.widgetWithText(SeedButton, 'left');
      // Exercising the same onPressed callback avoids an offscreen hit-test in
      // the widget harness while the floating popover remains open.
      tester.widget<SeedButton>(left).onPressed?.call();
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SeedButton, 'placement=left'), findsOneWidget);
      expect(find.text('요청 placement: left'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'playground reselecting single dismisses the keyboard and keeps the editor',
      (tester) async {
        await _open(tester, '/bottom-sheet-keyboard-playground');
        final input = find.byType(EditableText);
        await tester.enterText(input, 'sample');
        final editor = tester.state<EditableTextState>(input);
        const selection = TextSelection(baseOffset: 1, extentOffset: 4);
        editor.widget.controller.selection = selection;
        tester.view.viewInsets = const FakeViewPadding(bottom: 320);
        await tester.pumpAndSettle();
        expect(tester.testTextInput.isVisible, isTrue);

        final single = find.text('single');
        await tester.ensureVisible(single);
        await tester.tap(single);
        await tester.pumpAndSettle();
        expect(tester.testTextInput.isVisible, isFalse);
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(tester.state<EditableTextState>(input), same(editor));
        expect(editor.widget.controller.text, 'sample');
        expect(editor.widget.controller.selection, selection);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );

    testWidgets('canceling a sheet pull restores the activity backdrop', (
      tester,
    ) async {
      await _open(tester, '/bottom-sheet');
      await tester.pump(const Duration(milliseconds: 500));
      double opacity() => tester
          .widget<AnimatedOpacity>(
            find.byKey(const ValueKey('activity-backdrop')),
          )
          .opacity;
      final title = find.text('정보 입력');
      final origin = tester.getCenter(title);
      final gesture = await tester.startGesture(origin);
      await gesture.moveBy(const Offset(0, 30));
      await gesture.moveBy(const Offset(0, 100));
      await tester.pump();
      expect(opacity(), inExclusiveRange(0, 1));
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(opacity(), 1);
      expect(tester.getCenter(title), origin);
    });

    testWidgets('playground unsnapped handle dismisses a pushed sheet', (
      tester,
    ) async {
      await _open(tester, '/bottom-sheet-keyboard-playground');
      final sheet = find.byType(SeedBottomSheet);
      await tester.timedDragFrom(
        tester.getRect(sheet).topCenter + const Offset(0, 8),
        const Offset(0, 350),
        const Duration(milliseconds: 450),
      );
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
    });

    testWidgets(
      'playground editable starts with text and reports a covered bottom',
      (tester) async {
        await _open(tester, '/bottom-sheet-keyboard-playground');
        await tester.tap(find.text('editable'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .controller
              .text,
          'contentEditable — tap to focus',
        );
        expect(find.textContaining('(keyboard down)'), findsOneWidget);
        await tester.tap(find.text('repositionInputs: on'));
        await tester.pumpAndSettle();
        tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        await tester.pumpAndSettle();
        expect(find.textContaining('NOT ON KEYBOARD'), findsOneWidget);
      },
    );

    testWidgets(
      'playground remeasures growing textarea without inset changes',
      (tester) async {
        await _open(
          tester,
          '/bottom-sheet-keyboard-playground',
          size: const Size(480, 1200),
        );
        await tester.tap(find.text('textarea'));
        await tester.pumpAndSettle();
        final sheet = find.byType(SeedBottomSheet);
        final initial = tester.getSize(sheet).height;
        await tester.enterText(find.byType(EditableText), 'a\nb\nc\nd\ne\nf');
        await tester.pumpAndSettle();
        final height = tester.getSize(sheet).height;
        expect(height, greaterThan(initial));
        expect(
          find.textContaining('height ${height.round()}px'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'playground expanded fixed snap holds its top above the keyboard',
      (tester) async {
        await _open(
          tester,
          '/bottom-sheet-keyboard-playground',
          size: const Size(480, 1200),
        );
        for (final toggle in ['fixed: off', 'snapPoints: off']) {
          await tester.tap(find.text(toggle));
          await tester.pumpAndSettle();
        }
        final sheet = find.byType(SeedBottomSheet);
        expect(tester.getSize(sheet).height, closeTo(360, .001));
        await _tapPlaygroundHandle(tester);
        final closed = tester.getRect(sheet);
        expect(closed.height, greaterThan(360));
        tester.view.viewInsets = const FakeViewPadding(bottom: 160);
        await tester.pumpAndSettle();
        expect(tester.getRect(sheet).top, closeTo(closed.top, 1));
        expect(tester.getRect(sheet).bottom, 1040);
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(tester.getRect(sheet), closed);
      },
    );

    testWidgets('playground remounts when a panel option changes', (
      tester,
    ) async {
      await _open(tester, '/bottom-sheet-keyboard-playground');
      final input = find.byType(EditableText);
      Future<void> select(String label) async {
        final option = find.text(label);
        await tester.ensureVisible(option);
        await tester.tap(option);
        await tester.pumpAndSettle();
      }

      await tester.enterText(input, 'sample');
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pumpAndSettle();
      for (final label in [
        'fixed: off',
        'tall',
        'textarea',
        'snapPoints: off',
        'repositionInputs: on',
      ]) {
        final editor = tester.state<EditableTextState>(input);
        expect(editor.widget.controller.text, 'sample', reason: label);
        expect(tester.testTextInput.isVisible, isTrue, reason: label);
        await select(label);
        expect(
          tester.state<EditableTextState>(input),
          isNot(same(editor)),
          reason: label,
        );
        expect(
          tester.widget<EditableText>(input).controller.text,
          isEmpty,
          reason: label,
        );
        expect(tester.testTextInput.isVisible, isFalse, reason: label);
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        await tester.ensureVisible(input);
        await tester.enterText(input, 'sample');
        await tester.pumpAndSettle();
      }
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(find.byType(SeedBottomSheet)).dy, 900);
    });

    for (final fixed in [false, true]) {
      testWidgets(
        'playground fixed=$fixed lifts the footer and reveals the focused field',
        (tester) async {
          tester.view.padding = const FakeViewPadding(top: 44, bottom: 24);
          await _open(
            tester,
            '/bottom-sheet-keyboard-playground',
            size: const Size(412, 914),
          );
          if (fixed) {
            await tester.tap(find.text('fixed: off'));
            await tester.pumpAndSettle();
          }
          final sheet = find.byType(SeedBottomSheet);
          final input = find.byType(EditableText);
          final closed = tester.getRect(sheet);
          await tester.enterText(input, 'sample');
          for (final inset in [140.0, 338.0, 480.0, 300.0]) {
            tester.view.padding = const FakeViewPadding(top: 44);
            tester.view.viewInsets = FakeViewPadding(bottom: inset);
            await tester.pumpAndSettle();
            final rect = tester.getRect(sheet);
            expect(rect.bottom, 914 - inset);
            expect(rect.top, greaterThanOrEqualTo(44));
            if (fixed && inset <= 338) {
              expect(rect.top, closeTo(closed.top, 1));
            } else if (!fixed) {
              expect(
                rect.height,
                closeTo(closed.height.clamp(0, 914 - inset - 44), 1),
              );
            }
            expect(
              tester.getBottomLeft(find.text('Close')).dy,
              lessThan(rect.bottom),
            );
            expect(input.hitTestable(), findsOneWidget);
            expect(find.text('sample'), findsOneWidget);
          }
          tester.view.resetViewInsets();
          tester.view.padding = const FakeViewPadding(top: 44, bottom: 24);
          await tester.pumpAndSettle();
          expect(tester.getRect(sheet), closed);
        },
      );
    }

    testWidgets('playground keeps a snapped field visible on short screens', (
      tester,
    ) async {
      tester.view.padding = const FakeViewPadding(top: 32);
      await _open(
        tester,
        '/bottom-sheet-keyboard-playground',
        size: const Size(360, 620),
      );
      for (final label in ['fixed: off', 'snapPoints: off']) {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }
      final input = find.byType(EditableText);
      final sheet = find.byType(SeedBottomSheet);
      expect(tester.getSize(sheet).height, closeTo(360, .001));
      await tester.ensureVisible(input);
      await tester.enterText(input, 'sample');
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await tester.pumpAndSettle();
      expect(tester.getRect(sheet).top, greaterThanOrEqualTo(32));
      expect(tester.getRect(sheet).bottom, 300);
      expect(find.text('Close').hitTestable(), findsOneWidget);
      expect(input.hitTestable(), findsOneWidget);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(tester.getSize(sheet).height, closeTo(360, .001));
    });

    testWidgets('playground non-text controls keep the keyboard closed', (
      tester,
    ) async {
      await _open(tester, '/bottom-sheet-keyboard-playground');
      await tester.tap(find.text('no-keyboard'));
      await tester.pumpAndSettle();
      final sheet = find.byType(SeedBottomSheet);
      final closed = tester.getRect(sheet);
      for (final label in [
        'checkbox (no keyboard)',
        'button input (no keyboard)',
      ]) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(tester.testTextInput.isVisible, isFalse);
        expect(tester.getRect(sheet), closed);
      }
    });

    testWidgets('playground restores its backdrop when snap points turn off', (
      tester,
    ) async {
      await _open(
        tester,
        '/bottom-sheet-keyboard-playground',
        size: const Size(440, 1200),
      );
      double opacity() => tester
          .widget<AnimatedOpacity>(
            find.byKey(const ValueKey('activity-backdrop')),
          )
          .opacity;
      expect(opacity(), 1);
      await tester.tap(find.text('snapPoints: off'));
      await tester.pumpAndSettle();
      final route = ModalRoute.of(
        tester.element(find.byType(SeedBottomSheet)),
      )!;
      expect(route.barrierColor, Colors.transparent);
      expect(opacity(), closeTo(0, .001));
      await tester.ensureVisible(find.text('snapPoints: on'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('snapPoints: on'));
      await tester.pumpAndSettle();
      expect(find.byType(SeedSnappingBottomSheet), findsNothing);
      expect(opacity(), 1);
      await tester.tap(find.text('snapPoints: off'));
      await tester.pumpAndSettle();
      expect(opacity(), closeTo(0, .001));
      await _tapPlaygroundHandle(tester);
      expect(opacity(), closeTo(1, .001));
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.byType(SeedBottomSheet), findsNothing);
    });

    testWidgets('Keyboard playground uses pixel snap and fixed is anchoring', (
      tester,
    ) async {
      await _open(tester, '/bottom-sheet-keyboard-playground');
      await tester.tap(find.text('fixed: off'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SeedBottomSheet>(find.byType(SeedBottomSheet)).expand,
        isFalse,
      );
      final snapToggle = find.text('snapPoints: off');
      await tester.ensureVisible(snapToggle);
      await tester.tap(snapToggle);
      await tester.pumpAndSettle();
      final sheet = tester.widget<SeedSnappingBottomSheet>(
        find.byType(SeedSnappingBottomSheet),
      );
      expect(sheet.snapPoints.first.pixels, 360);
      expect(sheet.snapPoints.last.fraction, 1);
      expect(tester.takeException(), isNull);
    });
    for (final direct in [true, false]) {
      testWidgets(
        'keyboard playground drag ${direct ? "preserves root form" : "dismisses pushed activity at the release threshold"}',
        (tester) async {
          const path = '/bottom-sheet-keyboard-playground';
          if (direct) {
            await _openDirect(tester, path);
          } else {
            await _open(tester, path, size: const Size(390, 844));
          }
          await tester.tap(find.text('snapPoints: off'));
          await tester.pumpAndSettle();
          final sheet = find.byType(SeedBottomSheet);
          Offset handle() =>
              tester.getRect(sheet).topCenter + const Offset(0, 8);
          final input = find.byType(EditableText);
          await tester.ensureVisible(input);
          await tester.enterText(input, 'draft');
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();

          await _waitForPlaygroundDrag(tester);
          await tester.timedDragFrom(
            handle(),
            const Offset(0, 520),
            const Duration(milliseconds: 480),
          );
          await tester.pumpAndSettle();
          if (kIsWeb && !direct) {
            // React Drawer chooses the nearest stop for a drag exceeding
            // 40% of the viewport below the 2 px/ms fast-swipe threshold.
            // From that first stop a shorter swipe over 0.4 px/ms closes.
            expect(tester.getSize(sheet).height, closeTo(360, .001));
            expect(tester.widget<EditableText>(input).controller.text, 'draft');
            await tester.timedDragFrom(
              handle(),
              const Offset(0, 210),
              const Duration(milliseconds: 240),
            );
            await tester.pumpAndSettle();
          }
          if (!direct) {
            expect(sheet, findsNothing);
            expect(find.text('Keyboard playground'), findsNothing);
            return;
          }

          void expectDraft() {
            expect(find.text('snapPoints: on'), findsOneWidget);
            expect(tester.widget<EditableText>(input).controller.text, 'draft');
          }

          expectDraft();
          expect(tester.getSize(sheet).height, closeTo(360, .001));
          await _tapPlaygroundHandle(tester);
          final expanded = tester.getRect(sheet);
          expect(expanded.height, greaterThan(360));
          await _tapPlaygroundHandle(tester);
          expect(tester.getRect(sheet), expanded);
          expectDraft();
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expectDraft();
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expectDraft();
        },
      );
    }

    testWidgets(
      'playground lifts the first snap and restores it after editing',
      (tester) async {
        await _openDirect(tester, '/bottom-sheet-keyboard-playground');
        final sheet = find.byType(SeedBottomSheet);
        final natural = tester.getSize(sheet).height;
        await tester.tap(find.text('snapPoints: off'));
        await tester.pumpAndSettle();
        expect(tester.getSize(sheet).height, closeTo(360, .001));
        final input = find.byType(EditableText);
        await tester.ensureVisible(input);
        await tester.enterText(input, 'draft');
        tester.view.viewInsets = const FakeViewPadding(bottom: 150);
        await tester.pumpAndSettle();
        expect(
          tester.getSize(sheet).height,
          closeTo(natural.clamp(0, 668), .01),
        );
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(tester.getSize(sheet).height, closeTo(360, .001));
        expect(find.text('draft'), findsOneWidget);
      },
    );

    for (final mode in ['short', 'scroll', 'tall']) {
      testWidgets(
        'playground $mode upper snap fits the natural sheet and footer',
        (tester) async {
          await _openDirect(tester, '/bottom-sheet-keyboard-playground');
          if (mode != 'short') {
            await tester.tap(find.text(mode));
            await tester.pumpAndSettle();
          }
          final sheet = find.byType(SeedBottomSheet);
          final close = find.text('Close');
          final natural = tester.getRect(sheet);
          final footer = tester.getRect(close);
          await tester.ensureVisible(find.text('snapPoints: off'));
          await tester.tap(find.text('snapPoints: off'));
          await tester.pumpAndSettle();
          expect(tester.getSize(sheet).height, closeTo(360, .001));
          Offset handle() =>
              tester.getRect(sheet).topCenter + const Offset(0, 8);
          await _waitForPlaygroundDrag(tester);
          await tester.dragFrom(handle(), const Offset(0, -520));
          await tester.pumpAndSettle();
          expect(tester.getRect(sheet), natural);
          expect(tester.getRect(close), footer);

          final input = find.byType(EditableText);
          await tester.ensureVisible(input);
          await tester.enterText(input, 'draft');
          tester.view.viewInsets = const FakeViewPadding(bottom: 410);
          await tester.pumpAndSettle();
          expect(tester.getRect(sheet).bottom, 434);
          expect(tester.getRect(sheet).top, 26);
          expect(tester.getSize(sheet).height, 408);
          expect(input.hitTestable(), findsOneWidget);
          expect(tester.getRect(close), footer.translate(0, -410));
          tester.view.resetViewInsets();
          await tester.pumpAndSettle();
          expect(tester.getRect(sheet), natural);
          FocusManager.instance.primaryFocus?.unfocus();
          tester.view.physicalSize = const Size(480, 1000);
          await tester.pumpAndSettle();
          expect(tester.getRect(close), footer.translate(45, 156));
          if (mode != 'tall') {
            expect(tester.getSize(sheet).height, lessThan(natural.height));
          }
          tester.view.physicalSize = const Size(390, 844);
          await tester.pumpAndSettle();
          expect(tester.getRect(sheet), natural);
          await _waitForPlaygroundDrag(tester);
          await tester.dragFrom(handle(), const Offset(0, 520));
          await tester.pumpAndSettle();
          expect(tester.getSize(sheet).height, closeTo(360, .001));
          await _tapPlaygroundHandle(tester);
          expect(tester.getRect(sheet), natural);
          expect(tester.widget<EditableText>(input).controller.text, 'draft');
        },
      );
    }

    testWidgets(
      'playground readout follows handle drags, snaps and IME changes',
      (tester) async {
        await _open(tester, '/bottom-sheet-keyboard-playground');
        await tester.tap(find.text('snapPoints: off'));
        await tester.pumpAndSettle();
        final sheet = find.byType(SeedBottomSheet);

        void expectReadout() {
          final rect = tester.getRect(sheet);
          expect(
            find.text(
              'sheet top ${rect.top.round()}px · bottom ${rect.bottom.round()}px · height ${rect.height.round()}px',
            ),
            findsOneWidget,
          );
        }

        expectReadout();
        await _waitForPlaygroundDrag(tester);
        final collapsed = tester.getRect(sheet);
        final gesture = await tester.startGesture(
          collapsed.topCenter + const Offset(0, 8),
        );
        await gesture.moveBy(const Offset(0, -30));
        await gesture.moveBy(const Offset(0, -160));
        await tester.pump();
        await tester.pump();
        final dragging = tester.getSize(sheet).height;
        expect(dragging, greaterThan(collapsed.height));
        expectReadout();
        await gesture.moveBy(const Offset(0, -220));
        await gesture.up();
        await tester.pumpAndSettle();
        final expanded = tester.getRect(sheet);
        expect(expanded.height, greaterThan(dragging));
        expectReadout();

        tester.view.viewInsets = const FakeViewPadding(bottom: 250);
        await tester.pumpAndSettle();
        expect(tester.getRect(sheet).bottom, expanded.bottom - 250);
        expectReadout();
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(tester.getRect(sheet), expanded);
        expectReadout();

        await _waitForPlaygroundDrag(tester);
        await tester.dragFrom(
          expanded.topCenter + const Offset(0, 8),
          Offset(0, expanded.height - collapsed.height),
        );
        await tester.pumpAndSettle();
        expect(tester.getRect(sheet), collapsed);
        expectReadout();
      },
    );

    testWidgets('a directly entered sheet stays open like its React root', (
      tester,
    ) async {
      await _openDirect(tester, '/bottom-sheet');
      expect(find.byType(SeedBottomSheet), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(SeedBottomSheet), findsOneWidget);
      await tester.tapAt(const Offset(195, 40));
      await tester.pumpAndSettle();
      expect(find.byType(SeedBottomSheet), findsOneWidget);
      await tester.tap(find.text('닫기'));
      await tester.pumpAndSettle();
      expect(find.byType(SeedBottomSheet), findsOneWidget);
    });
  });

  group('SidePanel', () {
    testWidgets(
      'dragging selects article text without selecting the panel controls',
      (tester) async {
        await _openNested(tester, path: '/side-panel', width: 1200);
        final article = find.textContaining('Exercitation sint voluptate');
        expect(article, findsOneWidget);
        final text = tester.renderObject<RenderParagraph>(
          find.descendant(of: article, matching: find.byType(RichText)),
        );
        final origin = tester.getTopLeft(article) + const Offset(2, 8);
        final gesture = await tester.startGesture(
          origin,
          kind: PointerDeviceKind.mouse,
        );
        await gesture.moveBy(const Offset(70, 0));
        await tester.pump();
        await gesture.moveBy(const Offset(50, 0));
        await gesture.up();
        await tester.pump();
        expect(text.selections, hasLength(1));
        expect(text.selections.single.isCollapsed, isFalse);
        expect(
          find.descendant(
            of: find.byType(SelectionArea),
            matching: find.byType(SeedSwitch),
          ),
          findsNothing,
        );
      },
    );

    testWidgets('SidePanel exits by its own width after switching to Left', (
      tester,
    ) async {
      await _openNested(tester, path: '/side-panel', width: 1200);
      final panel = find.byType(SeedSidePanel);
      await tester.ensureVisible(find.text('Left'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Left'));
      await tester.pumpAndSettle();
      final rect = tester.getRect(panel);
      expect(rect.left, 0);
      expect(rect.width, 720);

      await tester.tap(find.widgetWithText(SeedButton, '닫기'));
      await tester.pump();
      await tester.pump(SeedDuration.d3);
      expect(
        tester.getTopLeft(panel).dx,
        closeTo(-rect.width * SeedCurves.exitExpressive.transform(.5), 1),
      );
      await tester.pumpAndSettle();
      expect(panel, findsNothing);
    });

    for (final width in [390.0, 800.0]) {
      testWidgets('SidePanel confirming is inert at ${width.toInt()}px', (
        tester,
      ) async {
        await _openNested(tester, path: '/side-panel', width: width);
        expect(find.byType(SeedSidePanel), findsOneWidget);
        expect(find.widgetWithText(SeedButton, '확인'), findsOneWidget);

        // React has no onClick on this button. The existing open Activity and
        // controls must remain mounted after an actual pointer activation.
        await tester.tap(find.widgetWithText(SeedButton, '확인'));
        await tester.pumpAndSettle();

        expect(
          find.byType(SeedSidePanel),
          findsOneWidget,
          reason: 'React ActivitySidePanel confirm has no onClick/pop action',
        );
        expect(find.widgetWithText(SeedSwitch, '푸터 표시'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'nested SidePanel footer close still pops at ${width.toInt()}px',
        (tester) async {
          await _openNested(tester, path: '/side-panel', width: width);
          expect(find.byType(SeedSidePanel), findsOneWidget);
          await tester.tap(find.widgetWithText(SeedButton, '닫기'));
          await tester.pumpAndSettle();

          expect(find.byType(SeedSidePanel), findsNothing);
          expect(find.byType(CustomScrollView), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'ResponsiveSidePanel confirming is inert at ${width.toInt()}px',
        (tester) async {
          await _openNested(
            tester,
            path: '/responsive-side-panel',
            width: width,
          );
          if (width < 768) {
            expect(find.byType(SeedBottomSheet), findsOneWidget);
          } else {
            expect(find.byType(SeedSidePanel), findsOneWidget);
          }

          await tester.tap(find.widgetWithText(SeedButton, '확인'));
          await tester.pumpAndSettle();

          expect(find.widgetWithText(SeedButton, '확인'), findsOneWidget);
          expect(
            width < 768
                ? find.byType(SeedBottomSheet)
                : find.byType(SeedSidePanel),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'root SidePanel retains its size if only the dialog route pops',
      (tester) async {
        await _openDirect(tester, '/side-panel', size: const Size(900, 844));
        final panel = find.byType(SeedSidePanel);
        final controls = find.byWidgetPredicate(
          (w) =>
              w is SeedSegmentedControl<String> && w.semanticsLabel == '패널 크기',
        );
        tester.widget<SeedSegmentedControl<String>>(controls).onValueChange!(
          'large',
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<SeedSidePanel>(panel).size,
          SeedSidePanelSize.large,
        );
        Navigator.of(tester.element(panel)).pop();
        await tester.pumpAndSettle();
        expect(
          tester.widget<SeedSidePanel>(panel).size,
          SeedSidePanelSize.large,
        );
      },
    );

    for (final closeTarget in ['footer', 'header']) {
      testWidgets(
        'root SidePanel $closeTarget close preserves local controls',
        (tester) async {
          await _openAsRoot(tester, '/side-panel');
          expect(find.byType(SeedSidePanel), findsOneWidget);

          final sizeControl = tester.widget<SeedSegmentedControl<String>>(
            find.byWidgetPredicate(
              (w) =>
                  w is SeedSegmentedControl<String> &&
                  w.semanticsLabel == '패널 크기',
            ),
          );
          sizeControl.onValueChange?.call('small');
          await tester.pumpAndSettle();
          expect(
            tester.widget<SeedSidePanel>(find.byType(SeedSidePanel)).size,
            SeedSidePanelSize.small,
          );

          // Root Stackflow activity cannot pop. React's onOpenChange(false) and
          // footer close both run pop(), preserving React useState on a root.
          final close = closeTarget == 'footer'
              ? find.widgetWithText(SeedButton, '닫기')
              : find.descendant(
                  of: find.byType(SeedSidePanel),
                  matching: find.byIcon(Icons.close),
                );
          await tester.tap(close);
          await tester.pumpAndSettle();

          expect(find.byType(SeedSidePanel), findsOneWidget);
          expect(
            tester.widget<SeedSidePanel>(find.byType(SeedSidePanel)).size,
            SeedSidePanelSize.small,
            reason: 'Root React pop() is inert and preserves useState',
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
    group('header slots', () {
      testWidgets(
        'SidePanel omits the entire header when all three slots hide',
        (tester) async {
          await openOverlaySizingActivity(tester, '/side-panel');
          final panel = find.byType(SeedSidePanel);
          expect(panel, findsOneWidget);
          final article = find.textContaining('Exercitation sint voluptate');
          expect(article, findsOneWidget);
          final panelTop = tester.getTopLeft(panel).dy;
          final initialBodyTop = tester.getTopLeft(article).dy - panelTop;
          expect(initialBodyTop, greaterThanOrEqualTo(70));

          for (final label in ['제목 표시', '설명 표시', '닫기 버튼 표시']) {
            final control = find.widgetWithText(SeedSwitch, label);
            expect(control, findsOneWidget);
            tester.widget<SeedSwitch>(control).onCheckedChange?.call(false);
            await tester.pumpAndSettle();
          }

          final hiddenPanel = tester.widget<SeedSidePanel>(panel);
          expect(hiddenPanel.title, isEmpty);
          expect(hiddenPanel.description, isNull);
          expect(hiddenPanel.showCloseButton, isFalse);
          final hiddenBodyTop =
              tester.getTopLeft(article).dy - tester.getTopLeft(panel).dy;
          expect(hiddenBodyTop, closeTo(0, 0.5));
          expect(initialBodyTop - hiddenBodyTop, greaterThanOrEqualTo(70));

          // A description-only header must appear without the title/description gap.
          tester
              .widget<SeedSwitch>(find.widgetWithText(SeedSwitch, '설명 표시'))
              .onCheckedChange
              ?.call(true);
          await tester.pumpAndSettle();
          final description = find.text('Side Panel 컴포넌트 데모입니다.');
          expect(description, findsOneWidget);
          expect(
            tester.getTopLeft(description).dy - tester.getTopLeft(panel).dy,
            closeTo(24, 1),
          );

          // Re-enable the title and confirm the ordinary header keeps its reserve.
          tester
              .widget<SeedSwitch>(find.widgetWithText(SeedSwitch, '제목 표시'))
              .onCheckedChange
              ?.call(true);
          await tester.pumpAndSettle();
          expect(
            tester.getTopLeft(article).dy - tester.getTopLeft(panel).dy,
            greaterThanOrEqualTo(70),
          );
          expect(tester.takeException(), isNull);
        },
      );
    });
  });

  group('nested modals', () {
    for (final width in [390.0, 800.0]) {
      for (final closeActor in ['footer', 'header']) {
        testWidgets(
          'direct root nested sheet retains content on $closeActor close $width',
          (tester) async {
            tester.view.physicalSize = Size(width, 844);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            await tester.pumpWidget(const StackflowSpaApp());
            await tester.pumpAndSettle();
            await _directNested(tester);
            final close = closeActor == 'footer'
                ? find.widgetWithText(SeedButton, '닫기')
                : find.byWidgetPredicate(
                    (w) =>
                        w is SeedPressable &&
                        w.semanticsLabel == '닫기' &&
                        !w.enableScale,
                  );
            expect(close.hitTestable(), findsOneWidget);
            await tester.tap(close);
            await tester.pumpAndSettle();
            expect(
              find.byType(SeedBottomSheet),
              findsOneWidget,
              reason: 'React pop() does nothing for a directly entered root Activity',
            );
            expect(
              find.widgetWithText(SeedButton, 'Open AlertDialog').hitTestable(),
              findsOneWidget,
            );
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await tester.pumpAndSettle();
            expect(find.byType(SeedBottomSheet), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }

      testWidgets('nested modal paints retained parent beneath child $width', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        await _directNested(tester);
        expect(find.byType(SeedBottomSheet), findsOneWidget);
        final parentRect = tester.getRect(find.byType(SeedBottomSheet));
        await tester.tap(find.widgetWithText(SeedButton, 'Open AlertDialog'));
        await tester.pumpAndSettle();
        expect(find.byType(SeedAlertDialog), findsOneWidget);
        expect(
          find.byType(SeedBottomSheet),
          findsOneWidget,
          reason:
              'Mounted offstage content cannot paint the React parent sheet',
        );
        expect(tester.getRect(find.byType(SeedBottomSheet)), parentRect);
        final navigator = Navigator.of(
          tester.element(find.byType(SeedAlertDialog)),
        );
        final childActivity =
            navigator.widget.onGenerateRoute!(
                  const RouteSettings(name: '/alert-dialog'),
                )!
                as PageRoute<dynamic>;
        expect(childActivity.opaque, isFalse);
        childActivity.dispose();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(SeedAlertDialog), findsNothing);
        expect(find.byType(SeedBottomSheet), findsOneWidget);
        expect(
          find.widgetWithText(SeedButton, 'Open AlertDialog').hitTestable(),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('ResponsiveSidePanel at 390', () {
    testWidgets('dragging the title of a pushed sheet returns to Home once', (
      tester,
    ) async {
      final nav = await _open(
        tester,
        '/responsive-side-panel',
        size: const Size(390, 844),
      );
      final sheet = find.byType(SeedBottomSheet);
      final history = SpaHistoryDelegate.of(tester.element(sheet));
      expect(tester.widget<SeedBottomSheet>(sheet).showHandle, isFalse);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.timedDrag(
        find.descendant(
          of: sheet,
          matching: find.text('Responsive Side Panel'),
        ),
        Offset(0, tester.getSize(sheet).height / 2),
        const Duration(milliseconds: 800),
      );
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(history.currentConfiguration.activities.map((r) => r.name), ['/']);
      expect(nav.canPop(), isFalse);
    });

    testWidgets('a resized panel exits vertically as a sheet in 200ms', (
      tester,
    ) async {
      await _openNested(tester, path: '/responsive-side-panel', width: 768);
      expect(find.byType(SeedSidePanel), findsOneWidget);
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      final sheet = find.byType(SeedBottomSheet);
      final rect = tester.getRect(sheet);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      await tester.pump(SeedDuration.d2);
      final halfway = tester.getRect(sheet);
      expect(halfway.left, rect.left);
      expect(
        halfway.top,
        closeTo(rect.top + rect.height * SeedCurves.exit.transform(.5), 1),
      );
      await tester.pump(SeedDuration.d3);
      await tester.pump();
      expect(sheet, findsNothing);
      await tester.pumpAndSettle();
    });

    testWidgets(
      '390 direct responsive BottomSheet keeps root and size on X, drag and footer Close',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final routeUpdates = <Map<dynamic, dynamic>>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.navigation,
          (call) async {
            if (call.method == 'routeInformationUpdated') {
              routeUpdates.add(
                Map<dynamic, dynamic>.from(call.arguments as Map),
              );
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.navigation,
            null,
          ),
        );

        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        await _enterDirectResponsive(tester);

        final sheet = find.byType(SeedBottomSheet);
        final segmented = find.byType(SeedSegmentedControl<String>);
        final host = find.byType(SpaOwnScaffold);
        expect(sheet, findsOneWidget);
        expect(find.byType(SeedSidePanel), findsNothing);
        expect(segmented, findsOneWidget);
        expect(find.text('Responsive Side Panel'), findsOneWidget);
        expect(find.widgetWithText(SeedButton, '닫기'), findsOneWidget);
        expect(find.widgetWithText(SeedButton, '확인'), findsOneWidget);
        final history = SpaHistoryDelegate.of(tester.element(sheet));
        expect(history.currentConfiguration.activities.map((r) => r.name), [
          '/responsive-side-panel',
        ], reason: 'Fresh direct URL has no predecessor Stackflow Activity');
        final modal = ModalRoute.of(tester.element(sheet));
        expect(modal?.isCurrent, isTrue);
        expect(
          ModalRoute.of(tester.element(host))?.settings.name,
          '/responsive-side-panel',
        );
        expect(
          tester.widget<SeedSegmentedControl<String>>(segmented).value,
          'medium',
        );
        final sheetRect = tester.getRect(sheet);
        expect(sheetRect.left, closeTo(0, .01));
        expect(sheetRect.right, closeTo(390, .01));
        expect(sheetRect.bottom, closeTo(844, .01));

        // Original browser actors hit real Large and Small radio/segments.
        await tester.tap(find.text('Large'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<SeedSegmentedControl<String>>(segmented).value,
          'large',
        );
        expect(sheet, findsOneWidget);
        await tester.tap(find.text('Small'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<SeedSegmentedControl<String>>(segmented).value,
          'small',
        );
        expect(sheet, findsOneWidget);

        final changesBeforeClose = routeUpdates.length;
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
        expect(ModalRoute.of(tester.element(sheet)), same(modal));
        await tester.timedDrag(
          find.text('Responsive Side Panel'),
          Offset(0, sheetRect.height / 2),
          const Duration(milliseconds: 800),
        );
        await tester.pumpAndSettle();
        expect(ModalRoute.of(tester.element(sheet)), same(modal));
        expect(tester.getRect(sheet), sheetRect);
        await tester.tap(find.widgetWithText(SeedButton, '닫기'));
        await tester.pumpAndSettle();
        // React's useFlow().pop() cannot pop a direct root Activity: the modal,
        // Small selection and original URL remain after footer Close.
        expect(sheet, findsOneWidget);
        expect(find.byType(SeedSidePanel), findsNothing);
        expect(
          tester.widget<SeedSegmentedControl<String>>(segmented).value,
          'small',
        );
        expect(ModalRoute.of(tester.element(sheet)), same(modal));
        expect(modal?.isCurrent, isTrue);
        expect(history.currentConfiguration.activities.map((r) => r.name), [
          '/responsive-side-panel',
        ]);
        expect(
          ModalRoute.of(tester.element(host))?.settings.name,
          '/responsive-side-panel',
        );
        expect(
          routeUpdates.skip(changesBeforeClose).where((u) => u['uri'] == '/'),
          isEmpty,
          reason: 'Direct root Close must never publish Home',
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '390 Home-pushed responsive BottomSheet still closes to the Home Activity',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        final nav = tester.state<NavigatorState>(find.byType(Navigator));
        nav.pushNamed('/responsive-side-panel');
        await tester.pumpAndSettle();

        final sheet = find.byType(SeedBottomSheet);
        final segmented = find.byType(SeedSegmentedControl<String>);
        expect(sheet, findsOneWidget);
        expect(find.byType(SeedSidePanel), findsNothing);
        final history = SpaHistoryDelegate.of(tester.element(sheet));
        expect(history.currentConfiguration.activities.map((r) => r.name), [
          '/',
          '/responsive-side-panel',
        ]);
        await tester.tap(find.text('Large'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Small'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<SeedSegmentedControl<String>>(segmented).value,
          'small',
        );
        await tester.tap(find.widgetWithText(SeedButton, '닫기'));
        await tester.pumpAndSettle();

        expect(find.byType(SeedBottomSheet), findsNothing);
        expect(history.currentConfiguration.activities.last.name, '/');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '390 fresh direct-route document remount resets Small back to Medium',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        await _enterDirectResponsive(tester);
        final segmented = find.byType(SeedSegmentedControl<String>);
        expect(
          tester.widget<SeedSegmentedControl<String>>(segmented).value,
          'medium',
        );
        await tester.tap(find.text('Large'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Small'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<SeedSegmentedControl<String>>(segmented).value,
          'small',
        );

        // Original native browser Back left the document (about:blank) and
        // Forward loaded a new document. This is only a VM remount model.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        await _enterDirectResponsive(tester);
        expect(find.byType(SeedBottomSheet), findsOneWidget);
        expect(find.byType(SeedSidePanel), findsNothing);
        expect(
          tester
              .widget<SeedSegmentedControl<String>>(
                find.byType(SeedSegmentedControl<String>),
              )
              .value,
          'medium',
        );
        expect(
          SpaHistoryDelegate.of(tester.element(find.byType(SeedBottomSheet)))
              .currentConfiguration
              .activities
              .last
              .name,
          '/responsive-side-panel',
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('ResponsiveSidePanel at 800', () {
    testWidgets(
      '800 direct root ResponsiveSidePanel Large→Small→footer Close preserves root, external Forward resets Medium',
      (tester) async {
        tester.view.physicalSize = const Size(800, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final platformUpdates = <Map<dynamic, dynamic>>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.navigation,
          (call) async {
            if (call.method == 'routeInformationUpdated') {
              platformUpdates.add(
                Map<dynamic, dynamic>.from(call.arguments as Map),
              );
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.navigation,
            null,
          ),
        );

        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        await _visitDirect(tester);

        final panel = find.byType(SeedSidePanel);
        final sizeControl = find.byType(SeedSegmentedControl<String>);
        final routeHost = find.byType(SpaOwnScaffold);
        expect(panel, findsOneWidget);
        expect(sizeControl, findsOneWidget);
        expect(find.byType(SeedBottomSheet), findsNothing);
        expect(
          tester.widget<SeedSegmentedControl<String>>(sizeControl).value,
          'medium',
        );
        expect(
          tester.widget<SeedSidePanel>(panel).size,
          SeedSidePanelSize.medium,
        );
        final history = SpaHistoryDelegate.of(tester.element(panel));
        expect(
          history.currentConfiguration.activities.map((route) => route.name),
          ['/responsive-side-panel'],
          reason: 'Direct entry has no prior in-app Stackflow Activity to pop',
        );
        expect(
          history.currentConfiguration.activities.last.name,
          '/responsive-side-panel',
        );
        expect(
          ModalRoute.of(tester.element(routeHost))?.settings.name,
          '/responsive-side-panel',
        );
        expect(tester.getRect(panel).width, closeTo(640, 0.01));

        await tester.tap(find.text('Large'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<SeedSegmentedControl<String>>(sizeControl).value,
          'large',
        );
        expect(
          tester.widget<SeedSidePanel>(panel).size,
          SeedSidePanelSize.large,
        );
        expect(tester.getRect(panel).width, closeTo(640, 0.01));

        await tester.tap(find.text('Small'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<SeedSegmentedControl<String>>(sizeControl).value,
          'small',
        );
        expect(
          tester.widget<SeedSidePanel>(panel).size,
          SeedSidePanelSize.small,
        );
        expect(tester.getRect(panel).width, closeTo(480, 0.01));

        // Official ActivityResponsiveSidePanel.tsx calls useFlow().pop().
        // On a DIRECT root entry Stackflow has no earlier Activity; its footer
        // click is observed to leave the root panel visible and Small selected.
        final emittedBeforeClose = platformUpdates.length;
        final footerClose = find.widgetWithText(SeedButton, '닫기');
        expect(footerClose, findsOneWidget);
        await tester.tap(footerClose);
        await tester.pumpAndSettle();

        expect(find.byType(SeedSidePanel), findsOneWidget);
        expect(find.text('Responsive Side Panel'), findsOneWidget);
        expect(find.byType(SeedBottomSheet), findsNothing);
        expect(
          tester.widget<SeedSegmentedControl<String>>(sizeControl).value,
          'small',
        );
        expect(
          tester.widget<SeedSidePanel>(panel).size,
          SeedSidePanelSize.small,
        );
        expect(
          ModalRoute.of(tester.element(routeHost))?.settings.name,
          '/responsive-side-panel',
        );
        expect(
          history.currentConfiguration.activities.last.name,
          '/responsive-side-panel',
        );
        expect(
          platformUpdates
              .skip(emittedBeforeClose)
              .where((e) => e['uri'] == '/'),
          isEmpty,
          reason:
              'Direct root close cannot publish Home as a new/replace entry',
        );
        expect(tester.takeException(), isNull);

        // The original real Chrome Back left the document (about:blank), then
        // Forward loaded a NEW document at the same /responsive-side-panel.
        // Model only that known new-document behavior by remounting the app;
        // do not pretend pushRouteInformation equals a Chrome document reload.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        await _visitDirect(tester);
        expect(find.byType(SeedSidePanel), findsOneWidget);
        expect(
          tester
              .widget<SeedSegmentedControl<String>>(
                find.byType(SeedSegmentedControl<String>),
              )
              .value,
          'medium',
        );
        expect(
          tester.getRect(find.byType(SeedSidePanel)).width,
          closeTo(640, 0.01),
        );
        expect(
          ModalRoute.of(tester.element(find.byType(SpaOwnScaffold)))
              ?.settings
              .name,
          '/responsive-side-panel',
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '800 Home-pushed responsive panel remains dismissible after Large→Small',
      (tester) async {
        tester.view.physicalSize = const Size(800, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.pushNamed('/responsive-side-panel');
        await tester.pumpAndSettle();

        final panel = find.byType(SeedSidePanel);
        final control = find.byType(SeedSegmentedControl<String>);
        expect(panel, findsOneWidget);
        final history = SpaHistoryDelegate.of(tester.element(panel));
        expect(
          history.currentConfiguration.activities.map((route) => route.name),
          ['/', '/responsive-side-panel'],
          reason: 'Home-pushed panel has a genuine in-app predecessor',
        );
        await tester.tap(find.text('Large'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Small'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<SeedSegmentedControl<String>>(control).value,
          'small',
        );

        await tester.tap(find.widgetWithText(SeedButton, '닫기'));
        await tester.pumpAndSettle();
        expect(find.byType(SeedSidePanel), findsNothing);
        expect(history.currentConfiguration.activities.last.name, '/');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '800 fresh document at the original responsive URL initializes Medium',
      (tester) async {
        tester.view.physicalSize = const Size(800, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        await _visitDirect(tester);
        final control = find.byType(SeedSegmentedControl<String>);
        expect(
          tester.widget<SeedSegmentedControl<String>>(control).value,
          'medium',
        );
        await tester.tap(find.text('Large'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Small'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<SeedSegmentedControl<String>>(control).value,
          'small',
        );

        // The real original browser goes Back to about:blank, then Forward
        // to a new document. A remount checks only Flutter state initialization.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        await _visitDirect(tester);
        expect(find.byType(SeedSidePanel), findsOneWidget);
        expect(
          tester
              .widget<SeedSegmentedControl<String>>(
                find.byType(SeedSegmentedControl<String>),
              )
              .value,
          'medium',
        );
        expect(
          SpaHistoryDelegate.of(tester.element(find.byType(SeedSidePanel)))
              .currentConfiguration
              .activities
              .last
              .name,
          '/responsive-side-panel',
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Chat sheet', () {
    const path = '/bottom-sheet-input-focus';
    final close = find.byWidgetPredicate(
      (widget) => widget is SeedPressable && widget.semanticsLabel == '닫기',
    );

    Future<void> enterDraft(WidgetTester tester) async {
      await tester.tap(find.text('Fufuf'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(EditableText), 'parity');
      await tester.pumpAndSettle();
    }

    for (final action in ['close', 'Back', 'Escape']) {
      testWidgets('direct root keeps room and draft on $action', (
        tester,
      ) async {
        await _openDirect(tester, path);
        await enterDraft(tester);
        final sheet = find.byType(SeedBottomSheet);
        final expanded = tester.getRect(sheet);

        switch (action) {
          case 'close':
            await tester.tap(close);
          case 'Back':
            await tester.binding.handlePopRoute();
          case 'Escape':
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        }
        await tester.pumpAndSettle();

        expect(sheet, findsOneWidget);
        expect(tester.getRect(sheet), expanded);
        expect(find.text('Fufuf에 보낼 메시지'), findsOneWidget);
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .controller
              .text,
          'parity',
        );
      });
    }

    testWidgets('pushed header close returns to Home', (tester) async {
      await _open(tester, path, size: const Size(390, 844));
      await enterDraft(tester);
      final history = SpaHistoryDelegate.of(tester.element(close));
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.byType(SeedBottomSheet), findsNothing);
      expect(history.currentConfiguration.activities.single.name, '/');
    });
  });

  group('HelpBubble and BottomSheetTextField', () {
    testWidgets('HelpBubble sheet explains both dismissal paths', (
      tester,
    ) async {
      await _openDirect(tester, '/help-bubble');
      await tester.tap(find.text('BottomSheet 안에서 테스트'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          '왼쪽 말풍선은 Escape나 바깥 탭 한 번에 말풍선만 닫히고 시트는 남아 있어야 해요. '
          '오른쪽 말풍선은 바깥 탭으로 닫히지 않으니, 열어둔 채 시트 닫기를 누르면 시트와 함께 닫혀야 해요.',
        ),
        findsOneWidget,
      );
    });

    for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
      testWidgets(
        'HelpBubble sheet blank ${kind.name} tap restarts Tab at the first action',
        (tester) async {
          await _openDirect(tester, '/help-bubble');
          Future<void> press(Finder target) async {
            await tester.tap(target, kind: kind);
            await tester.pumpAndSettle();
          }

          Future<void> key(LogicalKeyboardKey key) async {
            await tester.sendKeyEvent(key);
            await tester.pumpAndSettle();
          }

          await press(find.text('BottomSheet 안에서 테스트'));
          final sheet = find.byType(SeedBottomSheet);
          final basic = find.descendant(of: sheet, matching: find.text('기본'));
          final persistent = find.descendant(
            of: sheet,
            matching: find.text('바깥 탭 무시'),
          );
          const title = 'sheet 위의 help bubble';
          await key(LogicalKeyboardKey.tab);
          await key(LogicalKeyboardKey.enter);
          expect(find.text(title), findsOneWidget);
          await key(LogicalKeyboardKey.escape);
          expect(find.text(title), findsNothing);

          await press(basic);
          expect(find.text(title), findsOneWidget);
          await tester.tapAt(
            tester.getRect(sheet).centerLeft + const Offset(8, 0),
            kind: kind,
          );
          await tester.pumpAndSettle();
          expect(find.text(title), findsNothing);
          expect(sheet, findsOneWidget);
          await key(LogicalKeyboardKey.enter);
          expect(find.text(title), findsNothing);
          expect(sheet, findsOneWidget);
          await key(LogicalKeyboardKey.tab);
          await key(LogicalKeyboardKey.enter);
          expect(find.text(title), findsOneWidget);
          await key(LogicalKeyboardKey.escape);
          await key(LogicalKeyboardKey.enter);
          expect(find.text(title), findsOneWidget);
          await press(persistent);
          expect(find.text('closeOnInteractOutside=false'), findsOneWidget);
          expect(find.text(title), findsNothing);
          await press(find.text('시트 닫기'));
          expect(sheet, findsNothing);
        },
      );
    }

    for (final width in [390.0, 800.0]) {
      testWidgets('HelpBubble dynamic trigger fills fractional width $width', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await _route(tester, '/help-bubble');

        await tester.scrollUntilVisible(
          find.text('Trigger 너비: 40%'),
          350,
          scrollable: find.byType(Scrollable).last,
          maxScrolls: 25,
        );
        await tester.pumpAndSettle();
        final slider = tester.widget<SeedSlider>(find.byType(SeedSlider));
        expect(slider.semanticsLabel, 'Trigger 너비');
        expect(slider.hideValueIndicator, isFalse);
        final changeTriggerWidth = tester
            .widget<Slider>(find.byType(Slider).first)
            .onChanged!;
        for (final percentage in [40, 96, 26]) {
          if (percentage != 40) {
            // Exercise the real demo slider callback while isolating geometry
            // from the unrelated browser/pointer event delivery contract.
            changeTriggerWidth(percentage.toDouble());
            await tester.pumpAndSettle();
          }
          final trigger = find.widgetWithText(SeedButton, '너비 $percentage%');
          expect(trigger, findsOneWidget);
          await tester.ensureVisible(trigger);
          await tester.pumpAndSettle();
          final fractional = find
              .ancestor(
                of: trigger,
                matching: find.byType(FractionallySizedBox),
              )
              .first;
          final parentWidth = tester.getSize(fractional).width;
          final factor = tester
              .widget<FractionallySizedBox>(fractional)
              .widthFactor;
          expect(factor, closeTo(percentage / 100, .0001));
          expect(
            tester.getSize(trigger).width,
            closeTo(parentWidth * factor!, 1),
            reason: 'React dynamically stretches the HelpBubble trigger',
          );
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'Root BottomSheetTextField preserves typed value after Escape $width',
        (tester) async {
          tester.view.physicalSize = Size(width, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await _direct(tester, '/bottom-sheet-text-field');
          expect(find.byType(SeedBottomSheet), findsOneWidget);
          final input = find.byType(EditableText).first;
          await tester.enterText(input, 'RootName42');
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(
            find.byType(SeedBottomSheet),
            findsOneWidget,
            reason: 'React root Stackflow pop() has no predecessor',
          );
          await tester.tapAt(Offset(width / 2, 18));
          await tester.pumpAndSettle();
          expect(find.byType(SeedBottomSheet), findsOneWidget);
          expect(
            tester
                .widget<EditableText>(find.byType(EditableText).first)
                .controller
                .text,
            'RootName42',
          );
          await tester.tap(find.widgetWithText(SeedButton, '제출'));
          await tester.pumpAndSettle();
          expect(find.byType(SeedBottomSheet), findsOneWidget);
          expect(
            tester
                .widget<EditableText>(find.byType(EditableText).first)
                .controller
                .text,
            'RootName42',
          );
          expect(tester.takeException(), isNull);
        },
      );
      testWidgets(
        'Pushed BottomSheetTextField allows Escape to pop activity $width',
        (tester) async {
          tester.view.physicalSize = Size(width, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await _route(tester, '/bottom-sheet-text-field');
          expect(find.byType(SeedBottomSheet), findsOneWidget);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(find.byType(SeedBottomSheet), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('results, keepMounted and resize', () {
    for (final route in ['/responsive-dialog', '/responsive-side-panel']) {
      testWidgets('$route changes surface while open on viewport resize', (
        tester,
      ) async {
        await open(tester, route);
        expect(find.byType(SeedBottomSheet), findsOneWidget);
        tester.view.physicalSize = const Size(1000, 900);
        await tester.pumpAndSettle();
        expect(find.byType(SeedBottomSheet), findsNothing);
        expect(
          route == '/responsive-dialog'
              ? find.byType(SeedDialog)
              : find.byType(SeedSidePanel),
          findsOneWidget,
        );
        tester.view.physicalSize = const Size(440, 900);
        await tester.pumpAndSettle();
        expect(find.byType(SeedBottomSheet), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
    for (final route in ['/menu-sheet', '/swipeable-menu-sheet']) {
      testWidgets('$route returns the selected action to its caller', (
        tester,
      ) async {
        final navigator = await open(tester, '/action-button');
        final result = navigator.pushNamed(route);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add'));
        await tester.pumpAndSettle();
        expect(await result, {'action': 'add'});
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets(
      'keyboard playground Next keeps the sheet open and edits Second',
      (tester) async {
        await open(tester, '/bottom-sheet-keyboard-playground');
        await tester.tap(find.text('multiple'));
        await tester.pumpAndSettle();

        final fields = find.byType(EditableText);
        await tester.enterText(fields.first, 'first');
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();

        final sheet = find.byType(SeedBottomSheet);
        final bounds = tester.getRect(sheet);
        expect(bounds.bottom, 600);
        final first = tester.widget<EditableText>(fields.first);
        final second = tester.widget<EditableText>(fields.last);
        final ime = tester.testTextInput;
        expect(ime.setClientArgs!['inputAction'], 'TextInputAction.next');
        ime.log.clear();
        await ime.receiveAction(TextInputAction.next);
        await tester.pumpAndSettle();

        expect(first.focusNode.hasFocus, isFalse);
        expect(second.focusNode.hasPrimaryFocus, isTrue);
        expect(ime.isVisible, isTrue);
        expect(
          ime.log.map((call) => call.method),
          isNot(contains('TextInput.hide')),
        );
        expect(tester.getRect(sheet), bounds);
        expect(ime.setClientArgs!['inputAction'], 'TextInputAction.done');
        ime.enterText('next');
        await tester.pumpAndSettle();
        expect(first.controller.text, 'first');
        expect(second.controller.text, 'next');

        await ime.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(second.focusNode.hasFocus, isFalse);
        expect(ime.isVisible, isFalse);
      },
    );

    testWidgets(
      'keyboard playground options change sheet geometry and use live insets',
      (tester) async {
        await open(tester, '/bottom-sheet-keyboard-playground');
        final fixed = find.text('fixed: off');
        await tester.ensureVisible(fixed);
        await tester.tap(fixed);
        await tester.pumpAndSettle();
        expect(
          tester.widget<SeedBottomSheet>(find.byType(SeedBottomSheet)).expand,
          isFalse,
          reason:
              'React fixed controls keyboard anchoring; it does not request '
              'an expanded sheet (useDrawer fixed + repositionInputs contract).',
        );
        await tester.ensureVisible(find.text('snapPoints: off'));
        await tester.tap(find.text('snapPoints: off'));
        await tester.pumpAndSettle();
        expect(find.byType(SeedSnappingBottomSheet), findsOneWidget);
        tester.view.viewInsets = const FakeViewPadding(bottom: 250);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        expect(find.textContaining('keyboard 250px'), findsOneWidget);
        expect(find.textContaining('sheet top'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
    for (final keep in [false, true]) {
      testWidgets(
        'BottomSheet keepMounted=$keep controls uncontrolled input lifetime',
        (tester) async {
          final navigator = await open(tester, '/bottom-sheet');
          await tester.enterText(find.byType(EditableText), 'saved name');
          if (keep) {
            final toggle = find.text('Push 이후에도 BottomSheet 마운트 유지');
            await tester.ensureVisible(toggle);
            await tester.tap(toggle);
            await tester.pumpAndSettle();
          }
          await tester.ensureVisible(find.text('ActivityDetail'));
          await tester.tap(find.text('ActivityDetail'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          if (keep) {
            expect(find.byType(SeedBottomSheet), findsOneWidget);
          }
          await tester.pumpAndSettle();
          navigator.pop();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 16));
          final firstTop = tester.getTopLeft(find.byType(SeedBottomSheet)).dy;
          await tester.pumpAndSettle();
          final finalTop = tester.getTopLeft(find.byType(SeedBottomSheet)).dy;
          expect(firstTop, keep ? closeTo(finalTop, 1) : greaterThan(finalTop));
          expect(
            tester
                .widget<EditableText>(find.byType(EditableText))
                .controller
                .text,
            keep ? 'saved name' : '',
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }

    testWidgets('AlertDialog returns hello to the activity caller', (
      tester,
    ) async {
      final navigator = await open(tester, '/action-button');
      final result = navigator.pushNamed('/alert-dialog');
      await tester.pumpAndSettle();
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(await result, {'message': 'hello'});
      expect(tester.takeException(), isNull);
    });
  });

  group('responsive overlays, Menu and Popover', () {
    testWidgets(
      'ResponsiveSidePanel 767/768 retains React compact layout on resize',
      (tester) async {
        await pushShowcaseRoute(tester, '/responsive-side-panel', width: 767);
        final modal = ModalRoute.of(
          tester.element(find.byType(SeedBottomSheet)),
        );
        final sheet = tester.widget<SeedBottomSheet>(
          find.byType(SeedBottomSheet),
        );
        expect(sheet.showHandle, isFalse);
        expect(find.text('패널 크기'), findsNothing);
        final cancel = find.widgetWithText(SeedButton, '닫기');
        final confirm = find.widgetWithText(SeedButton, '확인');
        expect(tester.getTopLeft(cancel).dy, tester.getTopLeft(confirm).dy);
        expect(
          tester.getTopLeft(cancel).dx,
          lessThan(tester.getTopLeft(confirm).dx),
        );

        await tester.tap(find.text('Large'));
        await tester.pumpAndSettle();
        tester.view.physicalSize = const Size(768, 800);
        await tester.pumpAndSettle();
        expect(find.byType(SeedBottomSheet), findsNothing);
        expect(find.byType(SeedSidePanel), findsOneWidget);
        expect(
          tester
              .widget<SeedSegmentedControl<String>>(
                find.byType(SeedSegmentedControl<String>),
              )
              .value,
          'large',
        );
        expect(find.text('패널 크기'), findsNothing);
        expect(tester.getTopLeft(cancel).dy, tester.getTopLeft(confirm).dy);
        expect(
          tester.getTopLeft(cancel).dx,
          lessThan(tester.getTopLeft(confirm).dx),
        );
        final panel = find.byType(SeedSidePanel);
        expect(ModalRoute.of(tester.element(panel)), same(modal));
        expect(
          tester.widget<SeedSidePanel>(panel).size,
          SeedSidePanelSize.large,
        );
        await tester.tap(find.text('Small'));
        await tester.pumpAndSettle();
        tester.view.physicalSize = const Size(767, 800);
        await tester.pumpAndSettle();
        await tester.tap(confirm);
        await tester.pumpAndSettle();
        expect(
          ModalRoute.of(tester.element(find.byType(SeedBottomSheet))),
          same(modal),
        );
        expect(
          tester
              .widget<SeedSegmentedControl<String>>(
                find.byType(SeedSegmentedControl<String>),
              )
              .value,
          'small',
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ResponsiveDialog entered as root retains its selected size on Escape',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        tester
            .state<NavigatorState>(find.byType(Navigator))
            .pushReplacementNamed('/responsive-dialog');
        await tester.pumpAndSettle();
        final sizeControl = find.byType(SeedSegmentedControl<String>);
        expect(sizeControl, findsOneWidget);
        await tester.tap(find.text('Large'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<SeedSegmentedControl<String>>(sizeControl).value,
          'large',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Responsive Dialog'), findsWidgets);
        expect(sizeControl, findsOneWidget);
        expect(
          tester.widget<SeedSegmentedControl<String>>(sizeControl).value,
          'large',
        );
        await tester.tap(find.text('취소'));
        await tester.pumpAndSettle();
        expect(sizeControl, findsOneWidget);
        await tester.tap(find.text('확인'));
        await tester.pumpAndSettle();
        expect(sizeControl, findsOneWidget);
        await tester.tap(
          find
              .byWidgetPredicate(
                (widget) =>
                    widget is SeedPressable && widget.semanticsLabel == '닫기',
              )
              .last,
        );
        await tester.pumpAndSettle();
        expect(sizeControl, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ResponsiveDialog pushed from Home still dismisses with Escape',
      (tester) async {
        await pushShowcaseRoute(tester, '/responsive-dialog', width: 800);
        expect(find.byType(SeedDialog), findsOneWidget);
        await tester.tap(find.text('Large'));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(SeedDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    for (final route in ['/side-panel', '/responsive-side-panel']) {
      testWidgets('$route keeps the default 80% panel cap at desktop width', (
        tester,
      ) async {
        await pushShowcaseRoute(tester, route);
        final panel = find.byType(SeedSidePanel);
        expect(tester.getSize(panel).width, 640);
        expect(tester.getTopLeft(panel).dx, 160);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('Each app bar menu announces its trigger name', (tester) async {
      await _openDirect(tester, '/menu');
      for (final (icon, name) in [
        (Icons.notifications_none, '알림'),
        (Icons.more_vert, '더보기'),
      ]) {
        await tester.tap(find.byIcon(icon));
        await tester.pumpAndSettle();
        final menus = tester.semantics.simulatedAccessibilityTraversal().where(
          (node) => node.role == SemanticsRole.menu,
        );
        expect(menus.map((node) => node.label), [name]);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(SeedMenu), findsNothing);
      }
    });

    for (final (route, label, icon) in [
      ('/menu', 'Medium', Icons.notifications_none),
      ('/popover', '기본', Icons.help_outline),
    ]) {
      testWidgets('$route blank taps restart Tab in the tapped region', (
        tester,
      ) async {
        await _openDirect(tester, route);
        final trigger = find.text(label).last;
        final action = find.byIcon(icon);
        final body = tester.getRect(find.byType(Scrollable).last);
        final bar = tester.getRect(find.byType(SeedTopNavigation));
        bool focused(Finder target) => tester
            .widget<FocusableActionDetector>(
              find
                  .ancestor(
                    of: target,
                    matching: find.byType(FocusableActionDetector),
                  )
                  .first,
            )
            .focusNode!
            .hasPrimaryFocus;

        Future<void> tab() async {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
        }

        for (final (region, first) in [(bar, action), (body, trigger)]) {
          await tester.tap(trigger, kind: PointerDeviceKind.mouse);
          await tester.pumpAndSettle();
          await tester.tapAt(
            region.topLeft + const Offset(16, 12),
            kind: PointerDeviceKind.mouse,
          );
          await tester.pumpAndSettle();
          expect(focused(trigger), isFalse);
          expect(focused(action), isFalse);
          await tab();
          expect(focused(first), isTrue, reason: 'Tab after tapping $region');
        }

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tab();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        expect(focused(find.byIcon(Icons.home_outlined)), isTrue);
        await tab();
        expect(focused(trigger), isTrue);

        final other = find.text(route == '/menu' ? 'Small' : '닫기 버튼 없음');
        await tester.tap(other, kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
        await tester.tap(trigger, kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(focused(trigger), isTrue);
      });
    }

    testWidgets('Blank body tap preserves pinned Popover focus', (
      tester,
    ) async {
      await _openDirect(tester, '/popover');
      final trigger = find.text('바깥 클릭 무시');
      await tester.scrollUntilVisible(
        trigger,
        240,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      final body = tester.getRect(find.byType(Scrollable).last);
      await tester.tap(trigger, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      final focused = FocusManager.instance.primaryFocus;
      await tester.tapAt(
        body.topLeft + const Offset(16, 12),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(find.text('바깥 아무 데나 눌러보세요.'), findsOneWidget);
      expect(FocusManager.instance.primaryFocus, same(focused));
    });

    testWidgets(
      'Menu reports outside and Escape and preserves the last reason on Tab',
      (tester) async {
        await pushShowcaseRoute(tester, '/menu', width: 390);
        final reasonTrigger = find.text('Reason 추적');
        await tester.scrollUntilVisible(
          reasonTrigger,
          180,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        await tester.tap(reasonTrigger);
        await tester.pumpAndSettle();
        expect(find.text('마지막: trigger'), findsOneWidget);
        await tester.tapAt(const Offset(10, 95));
        await tester.pumpAndSettle();
        expect(find.text('마지막: interactOutside'), findsOneWidget);
        await tester.tap(reasonTrigger);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('마지막: escapeKeyDown'), findsOneWidget);
        await tester.tap(reasonTrigger);
        await tester.pumpAndSettle();
        expect(find.text('항목'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(find.text('항목'), findsNothing);
        expect(find.text('마지막: trigger'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Popover description has a name and long terms use consent', (
      tester,
    ) async {
      await _openDirect(tester, '/popover', size: const Size(800, 2400));
      await tester.tap(find.text('설명만'));
      await tester.pumpAndSettle();
      final description = tester.widget<SeedPopover>(
        find.byType(SeedPopover).last,
      );
      expect(description.titleText, isNull);
      expect(description.semanticsLabel, '설명 전용');
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(SeedButton, '약관 동의'));
      await tester.pumpAndSettle();
      expect(find.text('동의'), findsOneWidget);
      await tester.tap(find.text('동의'));
      await tester.pumpAndSettle();
      expect(find.text('동의'), findsNothing);
      await tester.tap(find.text('Body 높이 제한'));
      await tester.pumpAndSettle();
      final capped = tester.widget<SeedPopover>(find.byType(SeedPopover).last);
      expect(capped.bodyMaxHeight, 120);
      expect(capped.maxWidth, 360);
      expect(capped.bodyPaddingX, 24);
    });

    testWidgets('Popover headerless sample has no header and uses Apply', (
      tester,
    ) async {
      await pushShowcaseRoute(tester, '/popover', width: 390);
      await tester.tap(find.text('헤더 없음'));
      await tester.pumpAndSettle();
      final visiblePopover = tester.widget<SeedPopover>(
        find.byType(SeedPopover).last,
      );
      expect(visiblePopover.titleText, isNull);
      expect(visiblePopover.semanticsLabel, '필터');
      expect(visiblePopover.descriptionText, isNull);
      expect(visiblePopover.showCloseButton, isFalse);
      expect(find.text('적용'), findsOneWidget);
      await tester.tap(find.text('적용'));
      await tester.pumpAndSettle();
      expect(find.text('적용'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    for (final width in [390.0, 800.0]) {
      testWidgets(
        'Popover nested cascade reason labels match React at $width',
        (tester) async {
          await pushShowcaseRoute(tester, '/popover', width: width);
          final outer = find.text('바깥 popover');
          await tester.scrollUntilVisible(
            outer,
            200,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.pumpAndSettle();
          await tester.tap(outer);
          await tester.pumpAndSettle();
          await tester.tap(find.text('안쪽 popover'));
          await tester.pumpAndSettle();
          final inner = tester.widget<SeedPopover>(
            find.byWidgetPredicate(
              (w) => w is SeedPopover && w.titleText == '안쪽 레이어',
            ),
          );
          expect(
            find.descendant(
              of: find.byWidget(inner.footer!),
              matching: find.text('바깥 popover 닫기'),
            ),
            findsOneWidget,
          );
          expect(find.text('확인'), findsNothing);
          await tester.tap(find.text('바깥 popover 닫기'));
          await tester.pumpAndSettle();
          expect(find.text('outer close · -'), findsOneWidget);
          expect(find.text('nested close · cascadeDismiss'), findsOneWidget);
          expect(find.text('안쪽 레이어'), findsNothing);
          expect(find.text('바깥 레이어'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('ResponsiveDialog dismissal', () {
    const wide = Size(900, 844);
    const narrow = Size(390, 844);
    const outside = Offset(16, 180);

    testWidgets('wide backdrop is inert before and after resizing', (
      tester,
    ) async {
      final navigator = await _open(tester, '/responsive-dialog', size: wide);
      await tester.tap(find.text('Large'));
      await tester.pumpAndSettle();
      for (final viewport in [wide, narrow, wide]) {
        tester.view.physicalSize = viewport;
        await tester.pumpAndSettle();
        if (viewport == wide) {
          await tester.tapAt(outside);
          await tester.pumpAndSettle();
          expect(find.byType(SeedDialog), findsOneWidget);
          expect(
            tester.widget<SeedDialog>(find.byType(SeedDialog)).size,
            SeedDialogSize.large,
          );
        } else {
          expect(find.byType(SeedBottomSheet), findsOneWidget);
        }
        expect(
          tester
              .widget<SeedSegmentedControl<String>>(
                find.byType(SeedSegmentedControl<String>),
              )
              .value,
          'large',
        );
      }
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(navigator.canPop(), isFalse);
    });

    testWidgets('direct root retains selection on outside tap, drag and Back', (
      tester,
    ) async {
      await _openDirect(tester, '/responsive-dialog', size: narrow);
      await tester.tap(find.text('Large'));
      await tester.pumpAndSettle();
      await tester.tapAt(outside);
      await tester.pumpAndSettle();
      await tester.dragFrom(const Offset(285, 612), const Offset(0, 198));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(SeedBottomSheet), findsOneWidget);
      expect(
        tester
            .widget<SeedSegmentedControl<String>>(
              find.byType(SeedSegmentedControl<String>),
            )
            .value,
        'large',
      );
    });

    testWidgets('wide dialog still allows Back', (tester) async {
      final navigator = await _open(tester, '/responsive-dialog', size: wide);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(SeedDialog), findsNothing);
      expect(navigator.canPop(), isFalse);
    });

    for (final gesture in ['drag', 'outside tap']) {
      testWidgets('compact $gesture returns to Home after resizing', (
        tester,
      ) async {
        final navigator = await _open(
          tester,
          '/responsive-dialog',
          size: narrow,
        );
        await tester.tap(find.text('Large'));
        await tester.pumpAndSettle();
        tester.view.physicalSize = wide;
        await tester.pumpAndSettle();
        expect(
          tester.widget<SeedDialog>(find.byType(SeedDialog)).size,
          SeedDialogSize.large,
        );
        tester.view.physicalSize = narrow;
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<SeedBottomSheet>(find.byType(SeedBottomSheet))
              .showHandle,
          isFalse,
        );
        if (gesture == 'drag') {
          await tester.dragFrom(const Offset(285, 612), const Offset(0, 198));
        } else {
          await tester.tapAt(outside);
        }
        await tester.pumpAndSettle();
        expect(find.byType(SeedBottomSheet), findsNothing);
        expect(navigator.canPop(), isFalse);
      });
    }
  });

  group('ResponsiveDialog on mobile', () {
    testWidgets(
      'ResponsiveDialog mobile matches React sheet without a drag handle',
      (tester) async {
        await pushShowcaseRoute(tester, '/responsive-dialog', width: 390);
        final sheet = tester.widget<SeedBottomSheet>(
          find.byType(SeedBottomSheet),
        );
        expect(sheet.showHandle, isFalse);
        expect(find.text('Responsive Dialog'), findsWidgets);
      },
    );
  });

  testWidgets('form sheet uses neutral tones for checked controls', (
    tester,
  ) async {
    await _openDirect(tester, '/bottom-sheet');
    await tester.tap(find.text('뉴스레터 구독하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Push 이후에도 BottomSheet 마운트 유지'));
    await tester.pumpAndSettle();

    final newsletter = tester.widget<SeedCheckbox>(find.byType(SeedCheckbox));
    final keepMounted = tester.widget<SeedSwitch>(find.byType(SeedSwitch));
    expect(newsletter.checked, isTrue);
    expect(keepMounted.checked, isTrue);
    expect(keepMounted.size, SeedSwitchSize.size16);
    expect(
      [newsletter.tone, keepMounted.tone],
      [SeedControlTone.neutral, SeedControlTone.neutral],
    );
  });

  testWidgets('Back preserves the direct form sheet and its draft', (
    tester,
  ) async {
    await _openDirect(tester, '/bottom-sheet');
    final sheet = find.byType(SeedBottomSheet);
    final modal = ModalRoute.of(tester.element(sheet));
    await tester.enterText(find.byType(EditableText), 'Sam');
    await tester.pumpAndSettle();
    for (final label in [
      '뉴스레터 구독하기',
      'Push 이후에도 BottomSheet 마운트 유지',
      'fadeIn',
    ]) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    void expectDraft() {
      expect(find.text('Sam'), findsOneWidget);
      expect(
        tester.widget<SeedCheckbox>(find.byType(SeedCheckbox)).checked,
        isTrue,
      );
      expect(
        tester.widget<SeedSwitch>(find.byType(SeedSwitch)).checked,
        isTrue,
      );
      final chips = find.byType(SeedChipRadioGroup<String>);
      expect(tester.widget<SeedChipRadioGroup<String>>(chips).value, 'fadeIn');
    }

    expectDraft();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expectDraft();
    expect(ModalRoute.of(tester.element(sheet)), same(modal));
  });

  testWidgets('Back returns from a pushed form sheet to its parent', (
    tester,
  ) async {
    final navigator = await _open(tester, '/bottom-sheet');
    expect(find.byType(SeedBottomSheet), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SeedBottomSheet), findsNothing);
    expect(navigator.canPop(), isFalse);
  });

  for (final path in ['/bottom-sheet', '/bottom-sheet-text-field']) {
    testWidgets('$path focuses the sheet until Tab enters the name field', (
      tester,
    ) async {
      await _open(tester, path);
      final editor = tester.widget<EditableText>(find.byType(EditableText));
      expect(editor.focusNode.hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
      final surface = FocusManager.instance.primaryFocus;
      expect(surface, isNot(isA<FocusScopeNode>()));
      expect(editor.focusNode.ancestors, contains(surface));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(editor.focusNode.hasPrimaryFocus, isTrue);
    });
  }

  for (final pushed in [false, true]) {
    testWidgets(
      'BottomSheetTextField Done submits once and ${pushed ? 'returns Home' : 'keeps the root draft'}',
      (tester) async {
        const path = '/bottom-sheet-text-field';
        if (pushed) {
          await _open(tester, path);
        } else {
          await _openDirect(tester, path);
        }
        final field = find.byType(EditableText);
        final history = SpaHistoryDelegate.of(tester.element(field));
        await tester.enterText(field, 'Gim');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        final snackbar = tester.widget<SeedSnackbar>(find.byType(SeedSnackbar));
        expect(snackbar.variant, SeedSnackbarVariant.positive);
        expect(snackbar.message, '입력한 이름: Gim');
        expect(
          history.currentConfiguration.activities.single.name,
          pushed ? '/' : path,
        );
        if (pushed) {
          expect(find.byType(SeedBottomSheet), findsNothing);
        } else {
          expect(find.byType(SeedBottomSheet), findsOneWidget);
          expect(tester.widget<EditableText>(field).controller.text, 'Gim');
        }
      },
    );
  }

  for (final (path, name, message) in [
    ('/bottom-sheet-text-field', 'Gim', '입력한 이름: Gim'),
    ('/bottom-sheet', 'Gim', '{"name":"Gim","subscribe":null}'),
    ('/bottom-sheet', '', null),
  ]) {
    testWidgets(
      '$path root footer touch releases the editor on ${message == null ? 'validation' : 'success'}',
      (tester) async {
        await _openDirect(tester, path);
        final field = find.byType(EditableText);
        await tester.tap(field);
        await tester.pumpAndSettle();
        if (name.isNotEmpty) await tester.enterText(field, name);
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await tester.pumpAndSettle();
        final editor = tester.widget<EditableText>(field);
        final submit = find.widgetWithText(SeedButton, '제출');
        expect(editor.focusNode.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);

        final touch = await tester.startGesture(tester.getCenter(submit));
        await tester.pump();
        // With no viewport pan, EditableText blurs on outside touch down on web.
        expect(editor.focusNode.hasFocus, !kIsWeb);
        expect(tester.testTextInput.isVisible, !kIsWeb);
        expect(find.byType(SeedSnackbar), findsNothing);
        expect(find.text('이름을 입력해주세요.'), findsNothing);
        await touch.up();
        await tester.pumpAndSettle();

        expect(editor.focusNode.hasFocus, isFalse);
        expect(tester.testTextInput.isVisible, isFalse);
        expect(tester.widget<EditableText>(field).controller.text, name);
        if (message == null) {
          expect(find.text('이름을 입력해주세요.'), findsOneWidget);
          expect(find.byType(SeedSnackbar), findsNothing);
        } else {
          expect(
            tester.widget<SeedSnackbar>(find.byType(SeedSnackbar)).message,
            message,
          );
        }
      },
    );
  }

  testWidgets('root form sheet keeps the error until a valid button submit', (
    tester,
  ) async {
    await _openDirect(tester, '/bottom-sheet');
    final submit = find.text('제출');
    final error = find.text('이름을 입력해주세요.');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(error, findsOneWidget);
    expect(find.byType(SeedSnackbar), findsNothing);

    await tester.enterText(find.byType(EditableText), r'Sam"A\B');
    await tester.pumpAndSettle();
    expect(error, findsOneWidget);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(error, findsNothing);
    expect(find.text(r'{"name":"Sam\"A\\B","subscribe":null}'), findsOneWidget);
    expect(find.byType(SeedBottomSheet), findsOneWidget);
  });

  testWidgets('form sheet Done validates and submits a checked draft on pop', (
    tester,
  ) async {
    await _open(tester, '/bottom-sheet');
    final field = find.byType(EditableText);
    await tester.showKeyboard(field);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('이름을 입력해주세요.'), findsOneWidget);
    expect(find.byType(SeedSnackbar), findsNothing);

    await tester.tap(find.text('뉴스레터 구독하기'));
    await tester.pumpAndSettle();
    await tester.enterText(field, '  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byType(SeedBottomSheet), findsNothing);
    expect(find.text('{"name":"  ","subscribe":"on"}'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final dismiss in ['escape', 'button', 'backdrop']) {
    testWidgets(
      'closing the form sheet by $dismiss releases its draft safely',
      (tester) async {
        await _open(tester, '/bottom-sheet', size: const Size(390, 844));
        await tester.enterText(find.byType(EditableText), 'Draft');
        if (dismiss == 'escape') {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        } else if (dismiss == 'button') {
          await tester.tap(find.text('닫기').first);
        } else {
          await tester.tapAt(const Offset(195, 100));
        }
        await tester.pumpAndSettle();
        expect(find.byType(SeedBottomSheet), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final action in ['Close', 'Back']) {
    Future<void> toggleAndDismiss(WidgetTester tester) async {
      await tester.tap(find.text('modal prop 토글'));
      await tester.pumpAndSettle();
      expect(find.text('현재 modal: false'), findsOneWidget);

      if (action == 'Back') {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(find.text('닫기'));
      }
      await tester.pumpAndSettle();
    }

    testWidgets('direct modal sheet preserves false on $action', (
      tester,
    ) async {
      await _openDirect(tester, '/bottom-sheet-modal-test');
      await toggleAndDismiss(tester);
      expect(find.text('현재 modal: false'), findsOneWidget);
      expect(
        tester.widget<SeedSwitch>(find.byType(SeedSwitch)).checked,
        isFalse,
      );
    });

    testWidgets('pushed modal sheet returns to its parent on $action', (
      tester,
    ) async {
      final navigator = await _open(tester, '/bottom-sheet-modal-test');
      await toggleAndDismiss(tester);
      expect(find.byType(SeedBottomSheet), findsNothing);
      expect(navigator.canPop(), isFalse);
    });
  }

  for (final remodal in [false, true]) {
    testWidgets(
      remodal
          ? 'modal sheet blocks Home tabs again after switching modal back on'
          : 'non-modal sheet lets Home switch tabs without closing',
      (tester) async {
        await tester.runAsync(loadExampleTestFonts);
        await _openDirect(tester, '/');
        final drawer = find.widgetWithText(SeedChip, 'Drawer');
        final dialog = find.widgetWithText(SeedChip, 'Dialog');
        await tester.tap(drawer);
        await tester.pumpAndSettle();
        expect(tester.widget<SeedChip>(drawer).checked, isTrue);
        final dialogCenter = tester.getCenter(dialog);

        await tester.tap(find.text('Bottom Sheet modal 토글'));
        await tester.pumpAndSettle();
        final toggle = find.text('modal prop 토글');
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(find.text('현재 modal: false'), findsOneWidget);
        if (remodal) {
          await tester.tap(toggle);
          await tester.pumpAndSettle();
          expect(find.text('현재 modal: true'), findsOneWidget);
        }

        await tester.tapAt(dialogCenter);
        await tester.pumpAndSettle();
        if (!remodal) {
          expect(find.text('현재 modal: false'), findsOneWidget);
          expect(tester.widget<SeedChip>(dialog).checked, isTrue);
          await tester.tap(find.text('닫기'));
          await tester.pumpAndSettle();
        }
        expect(find.byType(SeedBottomSheet), findsNothing);
        expect(
          tester.widget<SeedChip>(remodal ? drawer : dialog).checked,
          isTrue,
        );
        expect(
          tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
          isFalse,
        );
      },
    );
  }

  testWidgets('modal sheet keeps its header centered through a toggle', (
    tester,
  ) async {
    await _open(tester, '/bottom-sheet-modal-test', size: const Size(390, 800));

    void expectLayout(bool modal) {
      final title = find.text('BottomSheet Modal Prop 테스트');
      final descriptions = find.text(
        '이 화면은 BottomSheet의 modal prop을 동적으로 변경할 때 애니메이션이 재실행되지 않는지 테스트하기 위한 화면입니다.',
      );
      expect(descriptions, findsNWidgets(2));
      expect(tester.widget<Text>(title).textAlign, TextAlign.center);
      expect(
        tester.widget<Text>(descriptions.first).textAlign,
        TextAlign.center,
      );
      expect(
        tester.widget<Text>(descriptions.last).textAlign,
        isNot(TextAlign.center),
      );
      final status = tester.getRect(find.text('현재 modal: $modal'));
      expect(
        status.top - tester.getRect(descriptions.last).bottom,
        closeTo(12, 0.1),
      );
      expect(
        tester.getRect(find.byType(SeedSwitch)).top - status.bottom,
        closeTo(8, 0.1),
      );
    }

    expectLayout(true);
    await tester.tap(find.text('modal prop 토글'));
    await tester.pumpAndSettle();
    expectLayout(false);
  });

  testWidgets(
    'modal sheet uses a compact neutral Switch and toggles both ways',
    (tester) async {
      await _open(
        tester,
        '/bottom-sheet-modal-test',
        size: const Size(390, 800),
      );
      expect(find.text('현재 modal: true'), findsOneWidget);
      expect(tester.getRect(find.text('modal prop 토글')).right, closeTo(374, 1));
      final mark = tester.widget<SeedSwitch>(find.byType(SeedSwitch));
      expect(mark.size, SeedSwitchSize.size16);
      expect(mark.tone, SeedControlTone.neutral);
      await tester.tap(find.text('modal prop 토글'));
      await tester.pumpAndSettle();
      expect(find.text('현재 modal: false'), findsOneWidget);
      await tester.tap(find.text('modal prop 토글'));
      await tester.pumpAndSettle();
      expect(find.text('현재 modal: true'), findsOneWidget);
    },
  );

  testWidgets(
    'Help Bubble side anchor stays at the safe edge and opens inward',
    (tester) async {
      tester.view.padding = const FakeViewPadding(right: 36);
      await _openDirect(tester, '/help-bubble', size: const Size(850, 460));
      final anchor = find.text('Placement=left 테스트');
      await tester.scrollUntilVisible(anchor, 220);
      await Scrollable.ensureVisible(tester.element(anchor), alignment: .45);
      await tester.pumpAndSettle();
      final trigger = find.widgetWithText(SeedButton, 'Placement=left 테스트');
      final button = tester.getRect(trigger);
      expect(button.right, closeTo(850 - 36, 1));
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      final bubble = tester.getRect(find.byType(SeedHelpBubble));
      expect(bubble.right, lessThanOrEqualTo(button.left + 1));
      expect(tester.takeException(), isNull);
    },
  );
}
