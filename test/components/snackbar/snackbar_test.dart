import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

void main() {
  testWidgets('provider label alone closes and exposes exit and queue state', (
    tester,
  ) async {
    final controller = SeedSnackbarController(
      strategy: SeedSnackbarStrategy.queued,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller: controller));
    const first = SeedSnackbar(message: 'First', actionLabel: 'Okay');
    const next = SeedSnackbar(message: 'Next');
    controller.show(child: first, duration: const Duration(seconds: 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    controller.show(child: next);
    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.visible, isTrue);
    expect(controller.queue, [next]);
    await tester.tap(find.text('Okay'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(controller.visible, isFalse);
    expect(controller.currentSnackbar, same(first));
    controller.show(child: const SeedSnackbar(message: 'Last'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(controller.currentSnackbar, same(first));
    await tester.pump(const Duration(milliseconds: 100));
    expect(controller.currentSnackbar, same(next));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('pointer leave resumes the timeout while action stays focused', (
    tester,
  ) async {
    final controller = SeedSnackbarController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller: controller));
    controller.show(
      child: const SeedSnackbar(message: 'Message', actionLabel: 'Okay'),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(find.text('Okay')));
    await tester.pump(const Duration(seconds: 5));
    expect(controller.visible, isTrue);
    await mouse.moveTo(Offset.zero);
    await tester.pump(const Duration(seconds: 4));
    expect(controller.visible, isFalse);
    await mouse.removePointer();
    await tester.pump(const Duration(milliseconds: 200));
  });

  testWidgets('moving between card controls pauses again after pointer exit', (
    tester,
  ) async {
    final controller = SeedSnackbarController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller: controller));
    controller.show(
      child: const SeedSnackbar(message: 'Message', actionLabel: 'Okay'),
    );
    await tester.pumpAndSettle();
    Future<void> tab() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }

    await tab();
    _expectCardFocus(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    for (var i = 0; i < 2; i++) {
      await mouse.moveTo(tester.getCenter(find.text('Okay')));
      await tester.pump();
      await mouse.moveTo(Offset.zero);
      await tester.pump(const Duration(seconds: 1));
      final previous = FocusManager.instance.primaryFocus;
      await tab();
      expect(FocusManager.instance.primaryFocus, isNot(same(previous)));
      await tester.pump(const Duration(seconds: 5));
      expect(controller.visible, isTrue, reason: 'Tab to child ${i + 1}');
    }
    expect(
      tester.getSemantics(find.bySemanticsLabel('Close')),
      isSemantics(isButton: true, isFocused: true, hasTapAction: true),
    );
    await mouse.removePointer();
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    expect(controller.visible, isFalse);
    await tester.pumpAndSettle();
  });

  testWidgets('card honors safe insets, icon spacing and multiline padding', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 600);
    tester.view.padding = const FakeViewPadding(left: 24, right: 12);
    addTearDown(tester.view.reset);
    final controller = SeedSnackbarController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(controller: controller));
    controller.show(
      child: const SeedSnackbar(
        message: 'A\nB',
        actionLabel: 'Okay',
        variant: SeedSnackbarVariant.positive,
      ),
    );
    await tester.pumpAndSettle();
    final card = tester.getRect(find.byType(SeedSnackbar));
    final message = tester.getRect(find.text('A\nB'));
    expect(card.left, 32);
    expect(card.right, 380);
    expect(tester.getRect(find.byType(Icon)).left, card.left + 10);
    expect(message.left, card.left + 42);
    expect(message.top - card.top, 10);
    expect(card.bottom - message.bottom, 10);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('avoidance includes the eight pixel margins on both sides', (
    tester,
  ) async {
    final controller = SeedSnackbarController();
    addTearDown(controller.dispose);
    const obstacle = SeedSnackbarAvoidOverlap(
      child: SizedBox(width: 48, height: 48),
    );
    await tester.pumpWidget(
      _providerApp(
        controller,
        const Stack(children: [Positioned(bottom: 56, child: obstacle)]),
      ),
    );
    await _show(tester, controller, 'Snack');
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(SeedSnackbar)).bottom,
      tester.getRect(find.byWidget(obstacle)).top - 8,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  group('Card actions and keyboard dismissal', () {
    for (final (key, label) in [
      (LogicalKeyboardKey.enter, 'Enter'),
      (LogicalKeyboardKey.space, 'Space'),
    ]) {
      testWidgets('Tab reaches the hidden close and $label closes', (
        tester,
      ) async {
        final controller = SeedSnackbarController(
          strategy: SeedSnackbarStrategy.queued,
        );
        final pageFocus = FocusNode();
        addTearDown(controller.dispose);
        addTearDown(pageFocus.dispose);
        await tester.pumpWidget(
          _host(
            controller: controller,
            child: Focus(
              focusNode: pageFocus,
              autofocus: true,
              child: const SizedBox.expand(),
            ),
          ),
        );

        var closes = 0;
        await _show(
          tester,
          controller,
          'Informational notice',
          onClose: () {
            closes++;
          },
        );
        controller.show(child: const SeedSnackbar(message: 'Next notice'));
        expect(pageFocus.hasPrimaryFocus, isTrue);
        expect(find.text('Close'), findsNothing);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        _expectCardFocus(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(pageFocus.hasPrimaryFocus, isFalse);
        final close = find.bySemanticsLabel('Close');
        expect(
          tester.getSemantics(close),
          isSemantics(isButton: true, isFocused: true, hasTapAction: true),
        );
        await tester.pump(const Duration(seconds: 5));
        expect(find.text('Informational notice'), findsOneWidget);

        await tester.sendKeyEvent(key);
        await tester.pump();
        expect(
          tester.semantics.simulatedAccessibilityTraversal().map(
            (node) => node.label,
          ),
          isNot(contains('Close')),
        );
        expect(pageFocus.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(key);
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(closes, 1);
        expect(find.text('Informational notice'), findsNothing);
        expect(find.text('Next notice'), findsOneWidget);
        expect(pageFocus.hasPrimaryFocus, isTrue);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    testWidgets('hidden close is available alongside the visible action', (
      tester,
    ) async {
      final controller = SeedSnackbarController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(controller: controller));
      var actions = 0;
      var closes = 0;
      controller.show(
        child: SeedSnackbar(
          message: 'Notice with action',
          actionLabel: 'Run',
          onAction: () => actions++,
        ),
        onClose: () => closes++,
      );
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      _expectCardFocus(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        tester.getSemantics(find.bySemanticsLabel('Run')),
        isSemantics(isButton: true, isFocused: true, hasTapAction: true),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final close = tester.getSemantics(find.bySemanticsLabel('Close'));
      expect(
        close,
        isSemantics(isButton: true, isFocused: true, hasTapAction: true),
      );
      close.owner!.performAction(close.id, SemanticsAction.tap);
      await tester.pump();
      expect(
        tester.semantics.simulatedAccessibilityTraversal().map(
          (node) => node.label,
        ),
        isNot(contains('Close')),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(actions, 0);
      expect(closes, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a provider action fires once during exit', (tester) async {
      final controller = SeedSnackbarController(
        strategy: SeedSnackbarStrategy.queued,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          SeedSnackbarProvider(
            controller: controller,
            child: const SizedBox.expand(),
          ),
        ),
      );

      var actions = 0;
      var closes = 0;
      final snackbar = SeedSnackbar(
        message: 'Action notice',
        actionLabel: 'Run',
        onAction: () => actions++,
      );
      controller.show(child: snackbar, onClose: () => closes++);
      controller.show(child: snackbar);
      await tester.pumpAndSettle();

      final run = find.text('Run');
      Iterable<SemanticsNode> actionNodes() => tester.semantics
          .simulatedAccessibilityTraversal()
          .where((node) => node.label == 'Run');
      expect(actionNodes(), hasLength(1));
      await tester.tap(run);
      expect(actions, 1);
      await tester.pump();
      expect(run, findsOneWidget, reason: 'the card is still animating out');
      await tester.tap(run, warnIfMissed: false);
      expect(actions, 1);
      expect(actionNodes(), isEmpty);
      expect(closes, 0, reason: 'onClose still waits for removal');

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(closes, 1);
      await tester.tap(run);
      expect(actions, 2, reason: 'a new entry can run the same action');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a closing card releases its keyboard action', (tester) async {
      final controller = SeedSnackbarController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          SeedSnackbarProvider(
            controller: controller,
            child: const SizedBox.expand(),
          ),
        ),
      );
      var actions = 0;
      final dismiss = controller.show(
        child: SeedSnackbar(
          message: 'Keyboard notice',
          actionLabel: 'Run',
          onAction: () => actions++,
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      _expectCardFocus(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        tester.getSemantics(find.bySemanticsLabel('Run')),
        isSemantics(isButton: true, isFocused: true, hasTapAction: true),
      );

      dismiss();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(actions, 0, reason: 'keyboard events can precede the next build');
      await tester.pump();
      expect(find.text('Run'), findsOneWidget);
      expect(
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<SeedSnackbar>(),
        isNull,
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a standalone action card wraps and keeps its tap target', (
      tester,
    ) async {
      var actions = 0;
      for (final dark in [false, true]) {
        for (final height in [200.0, 400.0]) {
          await tester.pumpWidget(
            _app(
              Center(
                child: SizedBox(
                  width: 320,
                  height: height,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: SeedSnackbar(
                      message: 'Saved',
                      actionLabel: 'Undo',
                      onAction: () => actions++,
                    ),
                  ),
                ),
              ),
              dark: dark,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.getSize(find.byType(SeedSnackbar)).height, 44);
          final action = tester.getRect(find.byType(SeedPressable));
          expect(action.height, 44);
          await tester.tapAt(Offset(action.center.dx, action.top + 1));
        }
      }
      expect(actions, 4);
    });
  });

  group('Pause on hover and focus', () {
    testWidgets('actual mouse hover holds timer; leave expires once', (
      tester,
    ) async {
      final controller = SeedSnackbarController();
      addTearDown(controller.dispose);
      var notifications = 0;
      var closed = 0;
      controller.addListener(() => notifications++);
      await tester.pumpWidget(_host(controller: controller));

      await _show(tester, controller, 'hover-public', onClose: () => closed++);
      expect(find.text('hover-public'), findsOneWidget);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(1, 1));
      await mouse.moveTo(tester.getCenter(find.text('hover-public')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 7));
      await tester.pump();
      expect(find.text('hover-public'), findsOneWidget);
      expect(closed, 0);

      await mouse.moveTo(const Offset(1, 1));
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('hover-public'), findsNothing);
      expect(closed, 1);
      expect(notifications, greaterThanOrEqualTo(2));
      // Capture observer count without relying on private queue/timer fields.
      await mouse.removePointer();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('focus holds; unfocus releases public controller timer', (
      tester,
    ) async {
      final controller = SeedSnackbarController();
      final focus = FocusNode(debugLabel: 'snackbar-action');
      addTearDown(() {
        focus.dispose();
        controller.dispose();
      });
      var closes = 0;
      await tester.pumpWidget(_host(controller: controller));
      controller.show(
        child: Focus(focusNode: focus, child: const Text('focus-public')),
        onClose: () => closes++,
        duration: const Duration(seconds: 2),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 330));
      focus.requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(find.text('focus-public'), findsOneWidget);
      expect(closes, 0);
      focus.unfocus();
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('focus-public'), findsNothing);
      expect(closes, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
      'snackbar pauses while hovered and preserves explicit queued strategy',
      (tester) async {
        final controller = SeedSnackbarController(
          strategy: SeedSnackbarStrategy.queued,
        );
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          koreanApp(
            SeedSnackbarProvider(
              controller: controller,
              child: const SizedBox.expand(),
            ),
          ),
        );
        controller.show(
          child: const SeedSnackbar(message: 'One'),
          duration: const Duration(seconds: 1),
        );
        controller.show(child: const SeedSnackbar(message: 'Two'));
        await tester.pumpAndSettle();
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: tester.getCenter(find.text('One')));
        await tester.pump(const Duration(seconds: 2));
        expect(find.text('One'), findsOneWidget);
        await mouse.moveTo(const Offset(0, 0));
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(find.text('One'), findsNothing);
        expect(find.text('Two'), findsOneWidget);
        await mouse.removePointer();
      },
    );

    for (final external in [false, true]) {
      testWidgets('turning pause off resumes under hover ($external)', (
        tester,
      ) async {
        final supplied = external
            ? SeedSnackbarController(
                strategy: SeedSnackbarStrategy.queued,
                pauseOnInteraction: true,
              )
            : null;
        if (supplied != null) addTearDown(supplied.dispose);
        late SeedSnackbarController controller;
        Widget host({required bool pauseOnInteraction}) => _app(
          SeedSnackbarProvider(
            controller: supplied,
            strategy: SeedSnackbarStrategy.queued,
            pauseOnInteraction: pauseOnInteraction,
            child: Builder(
              builder: (context) {
                controller = SeedSnackbarProvider.of(context);
                return const SizedBox.expand();
              },
            ),
          ),
        );

        await tester.pumpWidget(host(pauseOnInteraction: true));
        var closes = 0;
        controller.show(
          child: const SeedSnackbar(message: 'First'),
          duration: const Duration(seconds: 2),
          onClose: () => closes++,
        );
        controller.show(child: const SeedSnackbar(message: 'Second'));
        await tester.pumpAndSettle();
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: tester.getCenter(find.text('First')));
        await tester.pump(const Duration(seconds: 3));
        expect(find.text('First'), findsOneWidget);
        expect(closes, 0);

        if (supplied != null) {
          supplied.pauseOnInteraction = false;
        } else {
          await tester.pumpWidget(host(pauseOnInteraction: false));
        }
        await tester.pump(const Duration(milliseconds: 1999));
        expect(find.text('First'), findsOneWidget);
        expect(find.text('Second'), findsNothing);
        await tester.pump(const Duration(milliseconds: 1));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        expect(find.text('First'), findsNothing);
        expect(find.text('Second'), findsOneWidget);
        expect(closes, 1);
        await mouse.removePointer();
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    testWidgets('hovering beside the card lets the queue advance', (
      tester,
    ) async {
      final controller = SeedSnackbarController(
        strategy: SeedSnackbarStrategy.queued,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          SeedSnackbarProvider(
            controller: controller,
            child: const SizedBox.expand(),
          ),
        ),
      );
      controller.show(
        child: const SeedSnackbar(message: 'First'),
        duration: const Duration(seconds: 1),
      );
      controller.show(child: const SeedSnackbar(message: 'Second'));
      await tester.pumpAndSettle();
      final card = tester.getRect(find.byType(SeedSnackbar));
      final blankStrip = Offset(card.left - 20, card.center.dy);
      expect(blankStrip.dx, greaterThan(8));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(1, 1));
      await mouse.moveTo(blankStrip);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('First'), findsNothing);
      expect(find.text('Second'), findsOneWidget);
      await mouse.removePointer();
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('Queue ordering and exit', () {
    setUpAll(loadSeedTestFonts);

    testWidgets('explicit queued vs immediate override: two real entries', (
      tester,
    ) async {
      final controller = SeedSnackbarController(
        strategy: SeedSnackbarStrategy.queued,
      );
      addTearDown(controller.dispose);
      final closed = <String>[];
      var updates = 0;
      controller.addListener(() => updates++);
      await tester.pumpWidget(_host(controller: controller));
      await _show(
        tester,
        controller,
        'queued-A',
        onClose: () => closed.add('queued-A'),
      );
      await _show(
        tester,
        controller,
        'queued-B',
        onClose: () => closed.add('queued-B'),
      );
      expect(find.text('queued-A'), findsOneWidget);
      expect(find.text('queued-B'), findsNothing);
      controller.close();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 330));
      expect(find.text('queued-A'), findsNothing);
      expect(find.text('queued-B'), findsOneWidget);
      expect(closed, ['queued-A']);

      await _show(
        tester,
        controller,
        'immediate-C',
        strategy: SeedSnackbarStrategy.immediate,
        onClose: () => closed.add('immediate-C'),
      );
      expect(find.text('queued-B'), findsNothing);
      expect(find.text('immediate-C'), findsOneWidget);
      expect(closed, ['queued-A', 'queued-B']);
      controller.close();
      await tester.pump(const Duration(milliseconds: 200));
      expect(closed, ['queued-A', 'queued-B', 'immediate-C']);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('immediate request during exit replaces the waiting entry', (
      tester,
    ) async {
      final controller = SeedSnackbarController();
      addTearDown(controller.dispose);
      final closed = <String>[];
      await tester.pumpWidget(_host(controller: controller));
      await _show(tester, controller, 'A', onClose: () => closed.add('A'));
      // B is requested, so A starts its 200ms exit; C arrives inside it.
      controller.show(
        child: const SeedSnackbar(message: 'B'),
        onClose: () => closed.add('B'),
      );
      await tester.pump(const Duration(milliseconds: 50));
      controller.show(
        child: const SeedSnackbar(message: 'C'),
        onClose: () => closed.add('C'),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 330));
      expect(find.text('C'), findsOneWidget);
      expect(find.text('B'), findsNothing);

      controller.close();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 330));
      expect(find.text('B'), findsNothing);
      expect(closed, ['B', 'A', 'C']);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('immediate exits the current one before the next enters', (
      tester,
    ) async {
      final controller = SeedSnackbarController();
      addTearDown(controller.dispose);
      final closed = <String>[];
      await tester.pumpWidget(
        fontApp(
          SeedSnackbarProvider(
            controller: controller,
            child: const SizedBox.expand(),
          ),
        ),
      );
      controller.show(
        child: const SeedSnackbar(message: 'A'),
        onClose: () => closed.add('A'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 330));
      controller.show(
        child: const SeedSnackbar(message: 'B'),
        onClose: () => closed.add('B'),
      );
      await tester.pump();
      expect(closed, isEmpty, reason: 'onClose waits for removeDelay');
      await tester.pump(const Duration(milliseconds: 199));
      expect(find.text('B'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      expect(closed, ['A']);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 330));
      expect(find.text('B'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
      'snackbars retain each message for its duration in FIFO order',
      (tester) async {
        late BuildContext context;
        await tester.pumpWidget(
          koreanAppCentered(
            Builder(
              builder: (value) {
                context = value;
                return const SizedBox();
              },
            ),
          ),
        );
        final first = showSeedSnackbar(context: context, message: 'First');
        await tester.pumpAndSettle();
        showSeedSnackbar(context: context, message: 'Second');
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('First'), findsOneWidget);
        expect(find.text('Second'), findsNothing);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        expect(await first.closed, SnackBarClosedReason.timeout);
        expect(find.text('Second'), findsOneWidget);
      },
    );

    testWidgets('immediate from onClose bypasses the pending exit delay', (
      tester,
    ) async {
      final controller = SeedSnackbarController(
        strategy: SeedSnackbarStrategy.queued,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          SeedSnackbarProvider(
            controller: controller,
            child: const SizedBox.expand(),
          ),
        ),
      );

      final callbacks = <String>[];
      controller.show(
        child: const Text('First'),
        duration: const Duration(milliseconds: 100),
        onClose: () {
          callbacks.add('first close');
          controller.show(
            child: const Text('Urgent'),
            strategy: SeedSnackbarStrategy.immediate,
          );
        },
      );
      controller.show(
        child: const Text('Pending'),
        removeDelay: const Duration(minutes: 30),
        onDiscard: () => callbacks.add('pending discard'),
        onClose: () => callbacks.add('pending close'),
      );
      await tester.pump();
      expect(find.text('First'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 199));
      expect(callbacks, isEmpty);
      expect(find.text('Urgent'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pumpAndSettle();
      expect(callbacks, ['first close', 'pending discard', 'pending close']);
      expect(find.text('Urgent'), findsOneWidget);
      expect(find.text('Pending'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('Close and discard callbacks', () {
    for (final attachFirst in [false, true]) {
      testWidgets('discard first unseen entry (attached=$attachFirst)', (
        tester,
      ) async {
        final controller = SeedSnackbarController();
        addTearDown(controller.dispose);
        final callbacks = <String>[];
        if (attachFirst) {
          await tester.pumpWidget(
            _providerApp(controller, const SizedBox.expand()),
          );
        }
        controller.show(
          child: const Text('first'),
          onDiscard: () => callbacks.add('discard'),
          onClose: () => callbacks.add('close'),
        );
        controller.show(child: const Text('second'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(callbacks, ['discard', 'close']);
        if (!attachFirst) {
          await tester.pumpWidget(
            _providerApp(controller, const SizedBox.expand()),
          );
        }
        await tester.pump();
        expect(find.text('second'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    testWidgets('a displayed entry closes without discard', (tester) async {
      final controller = SeedSnackbarController();
      addTearDown(controller.dispose);
      final callbacks = <String>[];
      await tester.pumpWidget(
        _providerApp(controller, const SizedBox.expand()),
      );
      controller.show(
        child: const Text('shown'),
        onDiscard: () => callbacks.add('discard'),
        onClose: () => callbacks.add('close'),
      );
      await tester.pump();
      controller.show(child: const Text('next'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(callbacks, ['close']);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the final onClose can dispose its controller', (tester) async {
      final controller = SeedSnackbarController();
      var closes = 0;
      addTearDown(() {
        if (closes == 0) controller.dispose();
      });
      final dismiss = controller.show(
        child: const Text('Last entry'),
        onClose: () {
          closes++;
          controller.dispose();
        },
      );

      dismiss();
      await tester.pump(const Duration(milliseconds: 200));
      expect(closes, 1);
      expect(tester.takeException(), isNull);
    });
  });

  group('Provider attachment and disposal', () {
    testWidgets('root provider survives route change and new submission', (
      tester,
    ) async {
      final controller = SeedSnackbarController();
      addTearDown(controller.dispose);
      final routes = <String>[];
      final closed = <String>[];
      final navigator = GlobalKey<NavigatorState>();
      var notifications = 0;
      controller.addListener(() => notifications++);
      Widget route(String label) =>
          Scaffold(body: Center(child: Text('route-$label')));
      await tester.pumpWidget(
        MaterialApp(
          theme: SeedThemeData.light().toThemeData(),
          navigatorKey: navigator,
          builder: (context, child) =>
              SeedSnackbarProvider(controller: controller, child: child!),
          onGenerateRoute: (settings) {
            final name = settings.name ?? '/';
            routes.add(name);
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => route(name == '/' ? 'form' : 'home'),
            );
          },
        ),
      );
      await _show(
        tester,
        controller,
        'route-A',
        duration: const Duration(seconds: 5),
        strategy: SeedSnackbarStrategy.immediate,
        onClose: () => closed.add('route-A'),
      );
      expect(find.text('route-A'), findsOneWidget);
      navigator.currentState!.pushReplacementNamed('/home');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('route-home'), findsOneWidget);
      // Provider is above Navigator; route changes do NOT dispose it.
      expect(find.text('route-A'), findsOneWidget);
      await _show(
        tester,
        controller,
        'route-B',
        duration: const Duration(seconds: 5),
        strategy: SeedSnackbarStrategy.immediate,
        onClose: () => closed.add('route-B'),
      );
      expect(find.text('route-A'), findsNothing);
      expect(find.text('route-B'), findsOneWidget);
      expect(closed, ['route-A']);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('route-B'), findsNothing);
      expect(closed, ['route-A', 'route-B']);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('disposing page-scoped provider detaches visible entry', (
      tester,
    ) async {
      final controller = SeedSnackbarController();
      addTearDown(controller.dispose);
      var closed = 0;
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          theme: SeedThemeData.light().toThemeData(),
          navigatorKey: nav,
          onGenerateRoute: (settings) => MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => settings.name == '/away'
                ? const Scaffold(body: Text('away-page'))
                : SeedSnackbarProvider(
                    controller: controller,
                    child: const Scaffold(body: Text('form-page')),
                  ),
          ),
        ),
      );
      await _show(
        tester,
        controller,
        'page-only',
        duration: const Duration(seconds: 5),
        onClose: () => closed++,
      );
      expect(find.text('page-only'), findsOneWidget);
      nav.currentState!.pushReplacementNamed('/away');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('away-page'), findsOneWidget);
      expect(find.text('page-only'), findsNothing);
      // Detaching provider is NOT equivalent to dismiss/onClose.
      expect(closed, 0);
      controller.close();
      await tester.pump(const Duration(milliseconds: 200));
      expect(closed, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('retained dismiss handles tolerate provider disposal', (
      tester,
    ) async {
      late SeedSnackbarController controller;
      var closes = 0;
      var discards = 0;
      await tester.pumpWidget(
        _app(
          SeedSnackbarProvider(
            strategy: SeedSnackbarStrategy.queued,
            child: Builder(
              builder: (context) {
                controller = SeedSnackbarProvider.of(context);
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );
      final dismissVisible = controller.show(
        child: const SeedSnackbar(message: 'Visible'),
        onClose: () => closes++,
      );
      final dismissQueued = controller.show(
        child: const SeedSnackbar(message: 'Waiting'),
        onClose: () => closes++,
        onDiscard: () => discards++,
      );
      await tester.pumpAndSettle();
      expect(find.text('Visible'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(dismissVisible, returnsNormally);
      expect(dismissQueued, returnsNormally);
      await tester.pump(const Duration(seconds: 5));
      expect(closes, 0);
      expect(discards, 0);
    });

    for (final hover in [false, true]) {
      testWidgets('a shared timer survives one detach (hover=$hover)', (
        tester,
      ) async {
        final controller = SeedSnackbarController();
        addTearDown(controller.dispose);
        Widget host({required bool first}) => _app(
          Row(
            children: [
              if (first)
                Expanded(
                  key: const ValueKey('first'),
                  child: SeedSnackbarProvider(
                    controller: controller,
                    child: const SizedBox.expand(),
                  ),
                ),
              Expanded(
                key: const ValueKey('second'),
                child: SeedSnackbarProvider(
                  controller: controller,
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        );

        var closes = 0;
        await tester.pumpWidget(host(first: true));
        controller.show(
          child: const SeedSnackbar(message: 'Shared'),
          duration: const Duration(seconds: 2),
          removeDelay: Duration.zero,
          onClose: () => closes++,
        );
        await tester.pumpAndSettle();
        final cards = find.byType(SeedSnackbar);
        expect(cards, findsNWidgets(2));
        if (hover) {
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          final card = tester.getRect(cards.first);
          await mouse.addPointer(
            location: Offset(card.left + 12, card.center.dy),
          );
          await tester.pump(const Duration(seconds: 2));
          expect(closes, 0);
          // After removal the pointer is outside the remaining card.
          await tester.pumpWidget(host(first: false));
          await mouse.removePointer();
        } else {
          await tester.pumpWidget(host(first: false));
        }
        expect(cards, findsOneWidget);
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(closes, 1);
        expect(cards, findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    testWidgets('the last detach pauses until a provider returns', (
      tester,
    ) async {
      final controller = SeedSnackbarController();
      addTearDown(controller.dispose);
      final host = _app(
        SeedSnackbarProvider(
          controller: controller,
          child: const SizedBox.expand(),
        ),
      );

      var closes = 0;
      await tester.pumpWidget(host);
      controller.show(
        child: const SeedSnackbar(message: 'Shared'),
        duration: const Duration(seconds: 2),
        removeDelay: Duration.zero,
        onClose: () => closes++,
      );
      await tester.pumpAndSettle();
      expect(find.text('Shared'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 3));
      expect(closes, 0);

      await tester.pumpWidget(host);
      await tester.pumpAndSettle();
      expect(find.text('Shared'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(closes, 1);
      expect(find.text('Shared'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('Overlap avoidance', () {
    testWidgets('tracks an obstacle moved without rebuilding or resizing it', (
      tester,
    ) async {
      final controller = SeedSnackbarController();
      addTearDown(controller.dispose);
      final bottom = ValueNotifier<double>(300);
      addTearDown(bottom.dispose);
      const obstacle = SeedSnackbarAvoidOverlap(
        child: SizedBox(key: ValueKey('obstacle'), width: 200, height: 80),
      );
      await tester.pumpWidget(
        _providerApp(
          controller,
          Scaffold(
            body: ValueListenableBuilder<double>(
              valueListenable: bottom,
              child: obstacle,
              builder: (context, value, child) => Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 300),
                    left: 0,
                    right: 0,
                    bottom: value,
                    child: child!,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      bottom.value = 0;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      controller.show(child: const SeedSnackbar(message: 'moved obstacle'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        tester
            .getRect(find.byType(SeedSnackbar))
            .overlaps(tester.getRect(find.byKey(const ValueKey('obstacle')))),
        isFalse,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('snackbar avoids a floating region after a controller swap', (
      tester,
    ) async {
      final first = SeedSnackbarController();
      final second = SeedSnackbarController();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      const obstacle = Key('obstacle');
      const message = Key('message');
      Future<void> mount(SeedSnackbarController controller) =>
          tester.pumpWidget(
            seedAppTopLeft(
              SeedSnackbarProvider(
                controller: controller,
                child: const Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned(
                      bottom: 10,
                      left: 10,
                      right: 10,
                      child: SeedSnackbarAvoidOverlap(
                        child: SizedBox(key: obstacle, height: 90),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
      await mount(first);
      first.show(child: const SizedBox(key: message, width: 120, height: 50));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(message)).bottom,
        lessThanOrEqualTo(tester.getRect(find.byKey(obstacle)).top),
      );
      await mount(second);
      second.show(child: const SizedBox(key: message, width: 120, height: 50));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(message)).bottom,
        lessThanOrEqualTo(tester.getRect(find.byKey(obstacle)).top),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('only a visible kept-alive tab moves the snackbar', (
      tester,
    ) async {
      final controller = SeedSnackbarController();
      final tabs = SeedTabsController();
      addTearDown(controller.dispose);
      addTearDown(tabs.dispose);
      var presses = 0;
      await tester.pumpWidget(
        _app(
          SeedSnackbarProvider(
            controller: controller,
            // Keep the snackbar at the screen edge as the tab view hugs its
            // selected panel. The hidden FAB still lies within these bounds.
            child: Align(
              alignment: Alignment.topCenter,
              child: SeedTabsView(
                controller: tabs,
                items: const [
                  SeedTabItem(label: 'Home'),
                  SeedTabItem(label: 'Orders'),
                ],
                children: [
                  SizedBox(
                    height: 535,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned(
                          bottom: 12,
                          right: 16,
                          child: SeedSnackbarAvoidOverlap(
                            child: FloatingActionButton(
                              onPressed: () => presses++,
                              child: const Text('Add'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Center(child: Text('Order history')),
                ],
              ),
            ),
          ),
        ),
      );
      controller.show(
        child: const SeedSnackbar(message: 'Saved'),
        duration: const Duration(minutes: 2),
      );
      await tester.pumpAndSettle();
      final snackbar = find.byType(SeedSnackbar);
      final fab = find.byType(FloatingActionButton);
      final tabView = find.byType(SeedTabsView);
      final provider = find.byType(SeedSnackbarProvider);
      final homeHeight = tester.getSize(tabView).height;
      final baseBottom = tester.getRect(provider).bottom - 8;
      final raised = tester.getRect(snackbar);
      final fabPosition = tester.getRect(fab);
      expect(raised.bottom, lessThanOrEqualTo(fabPosition.top));
      expect(raised.bottom, lessThan(baseBottom));

      await tester.tap(find.text('Orders'));
      await tester.pumpAndSettle();
      expect(find.text('Order history'), findsOneWidget);
      expect(tester.getSize(tabView).height, lessThan(homeHeight));
      expect(fab, findsNothing);
      expect(
        find.byType(FloatingActionButton, skipOffstage: false),
        findsOneWidget,
      );
      expect(tester.getRect(snackbar).bottom, closeTo(baseBottom, 0.01));

      final home = find.text('Home').hitTestable();
      expect(home, findsOneWidget);
      await tester.tap(home);
      await tester.pumpAndSettle();
      expect(tabs.index, 0);
      expect(tester.getSize(tabView).height, homeHeight);
      expect(tester.getRect(fab), fabPosition);
      expect(tester.getRect(snackbar), raised);
      await tester.tap(fab.hitTestable());
      expect(presses, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('an already visible snackbar repositions as its text grows', (
      tester,
    ) async {
      final controller = SeedSnackbarController();
      final expanded = ValueNotifier(false);
      addTearDown(controller.dispose);
      addTearDown(expanded.dispose);
      var presses = 0;
      await tester.pumpWidget(
        _app(
          SeedSnackbarProvider(
            controller: controller,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  bottom: 90,
                  left: 340,
                  child: SeedSnackbarAvoidOverlap(
                    child: FloatingActionButton(
                      onPressed: () => presses++,
                      child: const Text('Add'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      controller.show(
        child: ValueListenableBuilder<bool>(
          valueListenable: expanded,
          builder: (context, grown, _) => SeedSnackbar(
            message: grown ? 'One\nTwo\nThree\nFour\nFive\nSix\nSeven' : 'One',
          ),
        ),
      );
      await tester.pumpAndSettle();
      final card = find.byType(SeedSnackbar);
      final fab = find.byType(FloatingActionButton);
      final before = tester.getRect(card);
      expect(before.top, greaterThan(tester.getRect(fab).bottom));

      expanded.value = true;
      await tester.pumpAndSettle();
      final grown = tester.getRect(card);
      expect(grown.height, greaterThan(before.height));
      expect(grown.bottom, lessThanOrEqualTo(tester.getRect(fab).top));
      await tester.tap(fab);
      expect(presses, 1);

      expanded.value = false;
      await tester.pumpAndSettle();
      expect(tester.getRect(card), before);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('avoidance samples while a snackbar is on screen', (
      tester,
    ) async {
      final controller = SeedSnackbarController();
      addTearDown(controller.dispose);
      final movement = AnimationController(vsync: tester);
      addTearDown(movement.dispose);
      const areaCount = 20;
      const movingObstacle = Key('moving obstacle');
      var conversions = 0;
      await tester.pumpWidget(
        _app(
          SeedSnackbarProvider(
            controller: controller,
            child: Stack(
              fit: StackFit.expand,
              children: [
                for (var index = 1; index < areaCount; index++)
                  Positioned(
                    top: index * 10.0,
                    left: 30,
                    child: SeedSnackbarAvoidOverlap(
                      child: _CoordinateProbe(
                        onConversion: () => conversions++,
                        child: const SizedBox(width: 100, height: 10),
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: AnimatedBuilder(
                    animation: movement,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(0, 100 * (1 - movement.value)),
                      child: child,
                    ),
                    child: SeedSnackbarAvoidOverlap(
                      child: _CoordinateProbe(
                        onConversion: () => conversions++,
                        child: const SizedBox(key: movingObstacle, height: 60),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
      conversions = 0;
      movement.animateTo(1, duration: const Duration(milliseconds: 70));
      for (var frame = 0; frame < 6; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(conversions, 0, reason: 'six frames with 20 idle regions');
      expect(tester.binding.hasScheduledFrame, isFalse);

      final dismiss = controller.show(
        child: const SeedSnackbar(message: 'Avoid obstacle'),
        removeDelay: Duration.zero,
      );
      await tester.pumpAndSettle();
      expect(conversions, greaterThanOrEqualTo(areaCount));
      final card = find.byType(SeedSnackbar);
      final obstacle = find.byKey(movingObstacle);
      final avoidedCardBottom = tester.getRect(card).bottom;
      expect(
        avoidedCardBottom,
        lessThanOrEqualTo(tester.getRect(obstacle).top),
      );
      expect(tester.binding.hasScheduledFrame, isFalse);
      movement.value = 0;
      await tester.pumpAndSettle();
      expect(tester.getRect(card).bottom, greaterThan(avoidedCardBottom));
      expect(
        tester.getRect(card).bottom,
        lessThanOrEqualTo(tester.getRect(obstacle).top),
      );

      dismiss();
      conversions = 0;
      await tester.pump();
      movement.value = 1;
      await tester.pump(const Duration(milliseconds: 16));
      expect(card, findsOneWidget, reason: 'the exit is still visible');
      expect(conversions, greaterThanOrEqualTo(areaCount));
      await tester.pumpAndSettle();
      conversions = 0;
      movement.value = 0;
      await tester.pump();
      expect(conversions, 0, reason: 'sampling stops after removal');
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('Card text styles', () {
    for (final dark in [false, true]) {
      for (final variant in SeedSnackbarVariant.values) {
        testWidgets(
          'provider snackbar text dark=$dark variant=${variant.name}',
          (tester) async {
            final controller = SeedSnackbarController();
            addTearDown(controller.dispose);
            final seedTheme = dark
                ? SeedThemeData.dark()
                : SeedThemeData.light();
            await tester.pumpWidget(
              MaterialApp(
                theme: seedTheme.toThemeData(),
                // Match app-root placement, outside the page's Material surface.
                home: SeedSnackbarProvider(
                  controller: controller,
                  child: const Scaffold(body: SizedBox.shrink()),
                ),
              ),
            );
            var actions = 0;
            controller.show(
              child: SeedSnackbar(
                message: '키워드 알림이 설정되었습니다.',
                actionLabel: '설정확인',
                onAction: () => actions++,
                variant: variant,
              ),
            );
            await tester.pumpAndSettle();

            for (final (label, color) in [
              ('키워드 알림이 설정되었습니다.', seedTheme.colorScheme.fg.onNeutralSolid),
              ('설정확인', seedTheme.colorScheme.fg.brand),
            ]) {
              final paragraph = tester.renderObject<RenderParagraph>(
                find.descendant(
                  of: find.text(label),
                  matching: find.byType(RichText),
                ),
              );
              final style = paragraph.text.style!;
              expect(
                style.decoration ?? TextDecoration.none,
                TextDecoration.none,
              );
              expect(style.color, color);
            }

            await tester.tap(find.text('설정확인'));
            await tester.pumpAndSettle();
            expect(actions, 1);
            expect(find.byType(SeedSnackbar), findsNothing);
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox.shrink());
          },
        );
      }
    }
  });
}

void _expectCardFocus(WidgetTester tester) {
  final card = tester.element(find.byType(SeedSnackbar));
  expect(Focus.of(card, createDependency: false).hasPrimaryFocus, isTrue);
}

Widget _host({
  required SeedSnackbarController controller,
  Widget? child,
  Key? providerKey,
}) => MaterialApp(
  theme: SeedThemeData.light().toThemeData(),
  home: SeedSnackbarProvider(
    key: providerKey,
    controller: controller,
    child: Scaffold(body: child ?? const SizedBox.expand()),
  ),
);

Future<void> _show(
  WidgetTester tester,
  SeedSnackbarController controller,
  String payload, {
  Duration duration = const Duration(seconds: 4),
  SeedSnackbarStrategy? strategy,
  void Function()? onClose,
}) async {
  controller.show(
    child: SeedSnackbar(message: payload),
    duration: duration,
    strategy: strategy,
    onClose: onClose,
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 330));
}

Widget _providerApp(SeedSnackbarController controller, Widget child) =>
    MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      home: SeedSnackbarProvider(controller: controller, child: child),
    );

Widget _app(Widget child, {bool dark = false}) => MaterialApp(
  theme: (dark ? SeedThemeData.dark() : SeedThemeData.light()).toThemeData(),
  home: Scaffold(body: child),
);

class _CoordinateProbe extends SingleChildRenderObjectWidget {
  const _CoordinateProbe({required this.onConversion, required super.child});

  final VoidCallback onConversion;

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _CoordinateRenderBox(onConversion);
}

class _CoordinateRenderBox extends RenderProxyBox {
  _CoordinateRenderBox(this.onConversion);

  final VoidCallback onConversion;

  @override
  Offset localToGlobal(Offset point, {RenderObject? ancestor}) {
    onConversion();
    return super.localToGlobal(point, ancestor: ancestor);
  }
}
