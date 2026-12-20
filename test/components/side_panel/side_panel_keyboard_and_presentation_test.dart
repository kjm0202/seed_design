import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

const _footer = ValueKey('side-panel-footer');
const _panelTitle = 'Settings panel';

Widget _trigger(BuildContext context, bool open, VoidCallback toggle) =>
    TextButton(onPressed: toggle, child: const Text('Open panel'));

Widget _panel(BuildContext context) =>
    const SeedSidePanel(title: _panelTitle, body: SizedBox());

void _wideViewport(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(900, 700);
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('traversal across the pinned footer reveals the body controls', (
    tester,
  ) async {
    _wideViewport(tester);
    final first = FocusNode();
    final last = FocusNode();
    final save = FocusNode();
    addTearDown(first.dispose);
    addTearDown(last.dispose);
    addTearDown(save.dispose);
    Widget button(FocusNode focus, String label) =>
        TextButton(focusNode: focus, onPressed: () {}, child: Text(label));
    await tester.pumpWidget(
      seedAppCentered(
        SeedSidePanel(
          title: 'Details',
          body: Column(
            children: [
              button(first, 'First'),
              const SizedBox(height: 1200),
              button(last, 'Last'),
            ],
          ),
          footer: button(save, 'Save'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final scroll = find.descendant(
      of: find.byType(SeedScrollArea),
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(scroll).position;
    final footer = tester.getRect(find.text('Save'));
    Future<void> tab({bool reverse = false}) async {
      if (reverse) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      if (reverse) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('Save')), footer);
    }

    save.requestFocus();
    await tester.pumpAndSettle();
    expect(position.pixels, 0);
    await tab(reverse: true);
    expect(last.hasPrimaryFocus, isTrue);
    void expectLastAboveFog() {
      expect(find.text('Last').hitTestable(), findsOneWidget);
      expect(
        tester.getBottomLeft(find.text('Last')).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(SeedScrollFog)).dy),
      );
    }

    expectLastAboveFog();
    await tab(reverse: true);
    expect(first.hasPrimaryFocus, isTrue);
    expect(find.text('First').hitTestable(), findsOneWidget);
    await tab();
    expect(last.hasPrimaryFocus, isTrue);
    expectLastAboveFog();
    await tab();
    expect(save.hasPrimaryFocus, isTrue);
  });

  testWidgets(
    'tabbing across the pinned panel keeps the range ring above the fade',
    (tester) async {
      _wideViewport(tester);
      final first = FocusNode();
      addTearDown(first.dispose);
      await tester.pumpWidget(
        seedAppCentered(
          SeedSidePanel(
            title: 'Budget',
            body: Column(
              children: [
                TextButton(
                  focusNode: first,
                  onPressed: () {},
                  child: const Text('First'),
                ),
                const SizedBox(height: 900),
                const SeedSlider.range(defaultValues: RangeValues(20, 60)),
                const SizedBox(height: 200),
              ],
            ),
          ),
        ),
      );
      first.requestFocus();
      await tester.pumpAndSettle();
      final track = find.byType(RangeSlider);
      final fade = tester.getTopLeft(find.byType(SeedScrollFog)).dy;
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable).last)
          .position;
      scroll.jumpTo(tester.getTopLeft(track).dy - fade);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(track).dy, closeTo(fade, 0.01));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(find.text('20'), findsOneWidget);
      expect(tester.getBottomLeft(track).dy + 1, lessThanOrEqualTo(fade));
    },
  );

  testWidgets('panel fade does not scroll a nested viewport on Tab', (
    tester,
  ) async {
    _wideViewport(tester);
    final inner = ScrollController();
    final first = FocusNode();
    final target = FocusNode();
    addTearDown(inner.dispose);
    addTearDown(first.dispose);
    addTearDown(target.dispose);
    await tester.pumpWidget(
      seedAppCentered(
        SeedSidePanel(
          title: 'Settings',
          body: Column(
            children: [
              SizedBox(
                height: 128,
                child: SingleChildScrollView(
                  controller: inner,
                  child: Column(
                    children: [
                      Focus(
                        focusNode: first,
                        child: const SizedBox(width: 80, height: 80),
                      ),
                      Focus(
                        focusNode: target,
                        child: const SizedBox(width: 80, height: 40),
                      ),
                      const SizedBox(height: 200),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 900),
            ],
          ),
        ),
      ),
    );
    first.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(target.hasPrimaryFocus, isTrue);
    expect(inner.offset, 0);
  });

  testWidgets('panel keeps a clicked control under the mouse', (tester) async {
    _wideViewport(tester);
    final focus = FocusNode();
    addTearDown(focus.dispose);
    const key = ValueKey('panel-mouse-control');
    await tester.pumpWidget(
      seedAppCentered(
        SeedSidePanel(
          title: 'Settings',
          body: Column(
            children: [
              const SizedBox(height: 900),
              Focus(
                focusNode: focus,
                child: Listener(
                  key: key,
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (_) => focus.requestFocus(),
                  child: const SizedBox(width: 80, height: 40),
                ),
              ),
              const SizedBox(height: 200),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final control = find.byKey(key);
    final fade = tester.getTopLeft(find.byType(SeedScrollFog)).dy;
    final scroll = tester
        .state<ScrollableState>(find.byType(Scrollable).last)
        .position;
    scroll.jumpTo(tester.getCenter(control).dy - fade);
    await tester.pumpAndSettle();
    final center = tester.getCenter(control);
    final mouse = await tester.startGesture(
      center,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(tester.getCenter(control), center);
    await mouse.up();
  });

  for (final helper in [true, false]) {
    testWidgets(
      'persistent panel owns Escape and shields its dialog backdrop (helper=$helper)',
      (tester) async {
        _wideViewport(tester);
        final trigger = FocusNode();
        addTearDown(trigger.dispose);
        final dialog = SeedDialog(
          title: 'Parent',
          content: SeedSidePanelTrigger(
            modal: false,
            triggerBuilder: (_, open, toggle) => TextButton(
              focusNode: trigger,
              onPressed: toggle,
              child: const Text('Show panel'),
            ),
            builder: (_) => const SeedSidePanel(
              title: 'Child',
              width: 240,
              body: SizedBox(),
            ),
          ),
        );
        await tester.pumpWidget(
          seedApp(
            helper
                ? Builder(
                    builder: (context) => _trigger(
                      context,
                      false,
                      () =>
                          showSeedDialog<void>(context: context, child: dialog),
                    ),
                  )
                : SeedDialogTrigger(
                    triggerBuilder: _trigger,
                    builder: (_) => dialog,
                  ),
          ),
        );
        await tester.tap(find.text('Open panel'));
        await tester.pumpAndSettle();
        trigger.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('Child'), findsOneWidget);
        expect(trigger.hasFocus, isFalse);
        expect(
          Focus.of(tester.element(find.byType(SeedSidePanel))).hasFocus,
          isTrue,
        );
        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();
        expect(find.text('Parent'), findsOneWidget);
        expect(find.text('Child'), findsOneWidget);
        trigger.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Child'), findsNothing);
        expect(find.text('Parent'), findsOneWidget);
        expect(trigger.hasPrimaryFocus, isTrue);
      },
    );
  }

  for (final modal in [true, false]) {
    testWidgets(
      'panel exit lasts 300ms and reports completion (modal=$modal)',
      (tester) async {
        _wideViewport(tester);
        final transitions = <bool>[];
        final controller = SeedOverlayController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          seedApp(
            SeedSidePanelTrigger(
              controller: controller,
              sidePanelModal: modal,
              onAnimationEnd: transitions.add,
              triggerBuilder: _trigger,
              builder: _panel,
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        expect(
          find.byType(AnimatedModalBarrier),
          modal ? findsOneWidget : findsNothing,
        );
        expect(transitions, [true]);
        controller.close();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 225));
        expect(find.byType(SeedSidePanel), findsOneWidget);
        expect(transitions, [true]);
        await tester.pumpAndSettle();
        expect(transitions, [true, false]);
      },
    );
  }

  for (final entry in ['responsive trigger', 'persistent trigger', 'helper']) {
    testWidgets('$entry keeps its fixed footer above the keyboard', (
      tester,
    ) async {
      _wideViewport(tester);
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      tester.view.padding = const FakeViewPadding(bottom: 34);
      final fieldFocus = FocusNode();
      addTearDown(fieldFocus.dispose);
      var saves = 0;
      final body = TextField(focusNode: fieldFocus);
      final footer = SizedBox(
        key: _footer,
        height: 40,
        child: TextButton(
          onPressed: () => saves++,
          child: const Text('Save draft'),
        ),
      );
      await tester.pumpWidget(
        seedApp(
          entry == 'helper'
              ? Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showSeedSidePanel<void>(
                      context: context,
                      title: _panelTitle,
                      body: body,
                      footer: footer,
                    ),
                    child: const Text('Open panel'),
                  ),
                )
              : SeedSidePanelTrigger(
                  modal: entry != 'persistent trigger',
                  triggerBuilder: _trigger,
                  builder: (_) => SeedSidePanel(
                    title: _panelTitle,
                    body: body,
                    footer: footer,
                  ),
                ),
        ),
      );
      await tester.tap(find.text('Open panel'));
      await tester.pumpAndSettle();
      final footerFinder = find.byKey(_footer);
      final baseline = tester.getRect(footerFinder);
      expect(baseline.bottom, 642);
      await tester.tap(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'draft');
      expect(fieldFocus.hasPrimaryFocus, isTrue);

      tester.view.padding = const FakeViewPadding();
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();
      expect(tester.getRect(footerFinder).bottom, 416);
      expect(tester.getRect(footerFinder).width, baseline.width);
      await tester.tap(find.text('Save draft'));
      expect(saves, 1);

      if (entry == 'responsive trigger') {
        tester.view.physicalSize = const Size(500, 700);
        await tester.pumpAndSettle();
        expect(find.byType(SeedBottomSheet), findsOneWidget);
        expect(tester.getRect(footerFinder).bottom, lessThanOrEqualTo(440));
        expect(find.text('draft'), findsOneWidget);
        tester.view.physicalSize = const Size(900, 700);
        await tester.pumpAndSettle();
        expect(find.byType(SeedSidePanel), findsOneWidget);
        expect(tester.getRect(footerFinder).bottom, 416);
      }
      tester.view.viewInsets = const FakeViewPadding();
      tester.view.padding = const FakeViewPadding(bottom: 34);
      await tester.pumpAndSettle();
      expect(tester.getRect(footerFinder), baseline);
      expect(tester.takeException(), isNull);
    });
  }

  for (final initialModal in [true, false]) {
    testWidgets(
      'mode changes keep and then close the mounted layer $initialModal',
      (tester) async {
        _wideViewport(tester);
        final mode = ValueNotifier(initialModal);
        final controller = SeedOverlayController();
        final reasons = <SeedOverlayDismissReason>[];
        addTearDown(mode.dispose);
        addTearDown(controller.dispose);
        var backgroundTaps = 0;
        await tester.pumpWidget(
          seedApp(
            Column(
              children: [
                TextButton(
                  onPressed: () => backgroundTaps++,
                  child: const Text('Background action'),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: mode,
                  builder: (_, modal, _) => SeedSidePanelTrigger(
                    modal: modal,
                    controller: controller,
                    triggerBuilder: _trigger,
                    builder: _panel,
                    onOpenChange: (open, reason) {
                      if (!open) reasons.add(reason);
                    },
                  ),
                ),
              ],
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        final panel = find.byType(SeedSidePanel);
        final barrier = find.byType(AnimatedModalBarrier);
        final mountedPanel = tester.state(panel);
        expect(barrier, initialModal ? findsOneWidget : findsNothing);

        mode.value = !initialModal;
        await tester.pumpAndSettle();
        expect(tester.state(panel), same(mountedPanel));
        expect(barrier, initialModal ? findsOneWidget : findsNothing);

        controller.close();
        await tester.pumpAndSettle();
        expect(controller.isOpen, isFalse);
        expect(panel, findsNothing);
        expect(barrier, findsNothing);
        await tester.tap(find.text('Background action'));
        expect(backgroundTaps, 1);

        controller.open();
        await tester.pumpAndSettle();
        expect(barrier, initialModal ? findsNothing : findsOneWidget);
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(reasons, [SeedOverlayDismissReason.closeButton]);
        expect(panel, findsNothing);
      },
    );

    testWidgets(
      'slide transitions do not allocate status listeners $initialModal',
      (tester) async {
        _wideViewport(tester);
        final curves = <CurvedAnimation>[];
        void recordAllocation(ObjectEvent event) {
          final object = event.object;
          if (event is ObjectCreated && object is CurvedAnimation) {
            curves.add(object);
          }
        }

        FlutterMemoryAllocations.instance.addListener(recordAllocation);
        try {
          await tester.pumpWidget(
            seedApp(
              SeedSidePanelTrigger(
                modal: initialModal,
                triggerBuilder: _trigger,
                builder: _panel,
              ),
            ),
          );
          final panel = find.byType(SeedSidePanel);
          final slideParents = <Animation<double>>{};
          for (var i = 0; i < 4; i++) {
            await tester.tap(find.text('Open panel'));
            await tester.pumpAndSettle();
            expect(panel, findsOneWidget);
            expect(tester.getRect(panel).right, 900);
            // Keep each slide's animation chain through dismissal so a
            // short-lived curve on the same controller is caught too.
            final slide = tester.widget<SlideTransition>(
              find
                  .ancestor(of: panel, matching: find.byType(SlideTransition))
                  .first,
            );
            Object animation = slide.position;
            expect(animation, isA<AnimationWithParentMixin<double>>());
            while (animation is AnimationWithParentMixin<double>) {
              slideParents.add(animation.parent);
              animation = animation.parent;
            }
            await tester.tap(find.byIcon(Icons.close));
            await tester.pumpAndSettle();
            expect(panel, findsNothing);
          }
          expect(
            curves.where((curve) => slideParents.contains(curve.parent)),
            isEmpty,
          );
        } finally {
          FlutterMemoryAllocations.instance.removeListener(recordAllocation);
        }
      },
    );
  }

  testWidgets(
    'switching to a route while the portal exits removes the portal',
    (tester) async {
      _wideViewport(tester);
      final mode = ValueNotifier(false);
      final controller = SeedOverlayController();
      addTearDown(mode.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        seedApp(
          ValueListenableBuilder<bool>(
            valueListenable: mode,
            builder: (_, modal, _) => SeedSidePanelTrigger(
              modal: modal,
              controller: controller,
              triggerBuilder: _trigger,
              builder: _panel,
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      mode.value = true;
      await tester.pumpAndSettle();
      controller.close();
      controller.open();
      await tester.pumpAndSettle();
      expect(find.byType(AnimatedModalBarrier), findsOneWidget);
      expect(find.byType(SeedSidePanel, skipOffstage: false), findsOneWidget);
      controller.close();
      await tester.pumpAndSettle();
      expect(find.byType(SeedSidePanel, skipOffstage: false), findsNothing);
    },
  );

  testWidgets(
    'background Escape respects shortcuts, policies and overlay order',
    (tester) async {
      _wideViewport(tester);
      final focus = FocusNode();
      final popupFocus = FocusNode();
      final panel = SeedOverlayController();
      final menu = SeedOverlayController();
      final dialog = SeedOverlayController();
      final escapeEnabled = ValueNotifier(false);
      addTearDown(focus.dispose);
      addTearDown(popupFocus.dispose);
      addTearDown(panel.dispose);
      addTearDown(menu.dispose);
      addTearDown(dialog.dispose);
      addTearDown(escapeEnabled.dispose);
      var localShortcut = false;
      var shortcutCalls = 0;
      var veto = false;
      final closeReasons = <SeedOverlayDismissReason>[];
      await tester.pumpWidget(
        seedApp(
          Column(
            children: [
              Focus(
                onKeyEvent: (_, event) {
                  if (localShortcut &&
                      event is KeyDownEvent &&
                      event.logicalKey == LogicalKeyboardKey.escape) {
                    shortcutCalls++;
                    return KeyEventResult.handled;
                  }
                  return KeyEventResult.ignored;
                },
                child: TextButton(
                  focusNode: focus,
                  onPressed: () {},
                  child: const Text('Background action'),
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: escapeEnabled,
                builder: (_, enabled, _) => SeedSidePanelTrigger(
                  modal: false,
                  controller: panel,
                  dismissible: false,
                  closeOnEscape: enabled,
                  canClose: (_) => !veto,
                  onOpenChange: (open, reason) {
                    if (!open) closeReasons.add(reason);
                  },
                  triggerBuilder: _trigger,
                  builder: _panel,
                ),
              ),
              SeedPopoverTrigger(
                controller: menu,
                autoFocus: false,
                triggerBuilder: (_, _, toggle) =>
                    TextButton(onPressed: toggle, child: const Text('Popover')),
                builder: (_) => SeedPopover(
                  body: TextButton(
                    focusNode: popupFocus,
                    onPressed: () {},
                    child: const Text('Popup content'),
                  ),
                ),
              ),
              SeedDialogTrigger(
                controller: dialog,
                triggerBuilder: (_, _, _) => const SizedBox(),
                builder: (_) => const SeedDialog(
                  title: 'Covering dialog',
                  content: SizedBox(),
                ),
              ),
            ],
          ),
        ),
      );
      Future<void> escape() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }

      panel.open();
      await tester.pumpAndSettle();
      focus.requestFocus();
      await tester.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isTrue);
      await escape();
      expect(panel.isOpen, isTrue);
      veto = true;
      escapeEnabled.value = true;
      await tester.pumpAndSettle();
      await escape();
      expect(panel.isOpen, isTrue);
      expect(closeReasons, isEmpty);

      veto = false;
      localShortcut = true;
      await escape();
      expect(shortcutCalls, 1);
      expect(panel.isOpen, isTrue);
      localShortcut = false;

      menu.open();
      await tester.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isTrue);
      await escape();
      expect(menu.isOpen, isFalse);
      expect(panel.isOpen, isTrue);
      menu.open();
      await tester.pumpAndSettle();
      popupFocus.requestFocus();
      await tester.pumpAndSettle();
      expect(popupFocus.hasPrimaryFocus, isTrue);
      await escape();
      expect(menu.isOpen, isFalse);
      expect(panel.isOpen, isTrue);

      dialog.open();
      await tester.pumpAndSettle();
      await escape();
      expect(dialog.isOpen, isFalse);
      expect(panel.isOpen, isTrue);
      expect(closeReasons, isEmpty);

      focus.requestFocus();
      await tester.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isTrue);
      await escape();
      expect(panel.isOpen, isFalse);
      expect(find.byType(SeedSidePanel), findsNothing);
      expect(closeReasons, [SeedOverlayDismissReason.escapeKey]);
      expect(focus.hasPrimaryFocus, isTrue);
    },
  );

  testWidgets('background Escape closes one persistent panel at a time', (
    tester,
  ) async {
    _wideViewport(tester);
    final focus = FocusNode();
    final lower = SeedOverlayController();
    final upper = SeedOverlayController();
    addTearDown(focus.dispose);
    addTearDown(lower.dispose);
    addTearDown(upper.dispose);
    final closed = <String>[];
    SeedSidePanelTrigger layer(
      String title,
      SeedOverlayController controller,
    ) => SeedSidePanelTrigger(
      controller: controller,
      modal: false,
      triggerBuilder: (_, _, _) => const SizedBox(),
      builder: (_) => SeedSidePanel(title: title, body: const SizedBox()),
      onOpenChange: (open, reason) {
        if (!open && reason == SeedOverlayDismissReason.escapeKey) {
          closed.add(title);
        }
      },
    );
    await tester.pumpWidget(
      seedApp(
        Column(
          children: [
            TextButton(
              focusNode: focus,
              onPressed: () {},
              child: const Text('Background action'),
            ),
            layer('Lower panel', lower),
            layer('Upper panel', upper),
          ],
        ),
      ),
    );
    lower.open();
    upper.open();
    await tester.pumpAndSettle();
    // Initial focus enters the new panel. Move back to the background
    // explicitly to exercise Escape while neither panel has focus.
    expect(focus.hasPrimaryFocus, isFalse);
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(closed, ['Upper panel']);
    expect(find.text('Upper panel'), findsNothing);
    expect(find.text('Lower panel'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(closed, ['Upper panel', 'Lower panel']);
    expect(find.text('Lower panel'), findsNothing);
  });

  testWidgets('a nested Navigator route shields the outer persistent panel', (
    tester,
  ) async {
    _wideViewport(tester);
    final navigator = GlobalKey<NavigatorState>();
    final background = FocusNode();
    final panel = SeedOverlayController();
    addTearDown(background.dispose);
    addTearDown(panel.dispose);
    await tester.pumpWidget(
      seedApp(
        Column(
          children: [
            TextButton(
              focusNode: background,
              onPressed: () {},
              child: const Text('Outer background'),
            ),
            SeedSidePanelTrigger(
              controller: panel,
              modal: false,
              triggerBuilder: _trigger,
              builder: _panel,
            ),
            Expanded(
              child: Navigator(
                key: navigator,
                onGenerateRoute: (_) =>
                    MaterialPageRoute<void>(builder: (_) => const SizedBox()),
              ),
            ),
          ],
        ),
      ),
    );
    panel.open();
    await tester.pumpAndSettle();
    navigator.currentState!.push<void>(
      DialogRoute<void>(
        context: navigator.currentContext!,
        barrierDismissible: false,
        builder: (_) => const AlertDialog(title: Text('Nested dialog')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Nested dialog'), findsOneWidget);
    expect(panel.isOpen, isTrue);

    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    background.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(panel.isOpen, isFalse);
  });

  group('Headerless panel safe area', () {
    testWidgets('a headerless SidePanel keeps its body below the top inset', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(402, 874);
      tester.view.padding = const FakeViewPadding(top: 62, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(top: 62, bottom: 34);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        seedApp(
          SeedSidePanelTrigger(
            responsive: false,
            skipAnimation: true,
            triggerBuilder: _sidePanelSafeAreaTrigger,
            builder: (_) => const SeedSidePanel(
              title: '',
              showCloseButton: false,
              bodyPadding: EdgeInsets.zero,
              body: Text('Panel body'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(SeedSidePanel)).dy, 0);
      expect(tester.getTopLeft(find.text('Panel body')).dy, 62);
    });
  });
}

Widget _sidePanelSafeAreaTrigger(
  BuildContext context,
  bool open,
  VoidCallback toggle,
) => TextButton(onPressed: toggle, child: const Text('Open'));
