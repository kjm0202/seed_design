import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _trigger(BuildContext context, bool open, VoidCallback toggle) =>
    TextButton(onPressed: toggle, child: const Text('Open'));

Widget _host(Widget child) => MaterialApp(
  theme: SeedThemeData.light().toThemeData(),
  home: Scaffold(body: Center(child: child)),
);

Finder get _editor => find.byType(EditableText, skipOffstage: false);

void main() {
  testWidgets('a non-modal sheet may leave focus in the underlying editor', (
    tester,
  ) async {
    final origin = FocusNode();
    addTearDown(origin.dispose);
    final controller = SeedOverlayController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        Column(
          children: [
            TextField(focusNode: origin, autofocus: true),
            SeedBottomSheetTrigger(
              controller: controller,
              triggerBuilder: _trigger,
              modal: false,
              autoFocus: false,
              builder: (_) => const SeedBottomSheet(content: Text('Options')),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(origin.hasFocus, isTrue);
    controller.open();
    await tester.pumpAndSettle();
    expect(find.text('Options'), findsOneWidget);
    expect(origin.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(controller.isOpen, isFalse);
    expect(origin.hasFocus, isTrue);
  });

  for (final modal in [true, false]) {
    testWidgets(
      'snap positions follow the visible trigger sheet, modal=$modal',
      (tester) async {
        final controller = SeedOverlayController();
        addTearDown(controller.dispose);
        final settled = <double>[];
        final positions = <double>[];
        await tester.pumpWidget(
          _host(
            SeedBottomSheetTrigger(
              controller: controller,
              modal: modal,
              triggerBuilder: _trigger,
              snapPoints: const [SeedSheetSnapPoint.pixels(300)],
              onSnapChange: (_, height) => settled.add(height),
              onPositionChange: positions.add,
              builder: (_) => const SeedBottomSheet(
                maxHeightFraction: 1,
                content: Text('Sheet'),
              ),
            ),
          ),
        );
        Future<void> checkTransition() async {
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));
          final top = tester.getTopLeft(find.byType(SeedBottomSheet)).dy;
          final bottom = tester.getBottomRight(find.byType(Scaffold)).dy;
          expect(positions.last, inExclusiveRange(0, 300));
          expect(positions.last, closeTo(bottom - top, 1));
        }

        controller.open();
        await checkTransition();
        expect(settled, isEmpty);
        await tester.pumpAndSettle();
        expect(positions.last, 300);
        expect(settled, [300]);
        controller.close();
        await checkTransition();
        await tester.pumpAndSettle();
        expect(positions.last, 0);
        expect(settled, [300]);
      },
    );

    testWidgets('close cancels a retained handle tap, modal=$modal', (
      tester,
    ) async {
      final controller = SeedOverlayController();
      final requests = <int>[];
      final snaps = SeedSheetController(onSnapRequest: requests.add);
      addTearDown(controller.dispose);
      addTearDown(snaps.dispose);
      var taps = 0;
      await tester.pumpWidget(
        _host(
          SeedBottomSheetTrigger(
            controller: controller,
            modal: modal,
            skipAnimation: true,
            unmountOnExit: false,
            triggerBuilder: _trigger,
            snapController: snaps,
            snapPoints: const [
              SeedSheetSnapPoint.pixels(200),
              SeedSheetSnapPoint.pixels(300),
            ],
            builder: (_) => SeedBottomSheet(
              maxHeightFraction: 1,
              showHandle: true,
              onHandleTap: () => taps++,
              content: const Text('Sheet'),
            ),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      final sheet = find.byType(SeedBottomSheet);
      await tester.tapAt(tester.getRect(sheet).topCenter + const Offset(0, 16));
      expect(taps, 1);
      controller.close();
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 121));
      expect(requests, isEmpty);
      expect(snaps.index, 0);
      controller.open();
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getRect(sheet).topCenter + const Offset(0, 16));
      await tester.pump(const Duration(milliseconds: 121));
      expect(requests, [1]);
    });

    testWidgets('sheet modality changes in place from modal=$modal', (
      tester,
    ) async {
      final mode = ValueNotifier(modal);
      final origin = FocusNode();
      final controller = SeedOverlayController()..open();
      final snaps = SeedSheetController();
      addTearDown(mode.dispose);
      addTearDown(origin.dispose);
      addTearDown(controller.dispose);
      addTearDown(snaps.dispose);
      final transitions = <bool>[];
      final requests = <SeedOverlayDismissReason>[];
      var taps = 0;
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              TextButton(
                focusNode: origin,
                onPressed: () => taps++,
                child: const Text('Background'),
              ),
              ValueListenableBuilder(
                valueListenable: mode,
                builder: (context, value, _) => SeedBottomSheetTrigger(
                  controller: controller,
                  triggerBuilder: _trigger,
                  modal: value,
                  skipAnimation: !modal,
                  onAnimationEnd: transitions.add,
                  snapPoints: const [
                    SeedSheetSnapPoint.pixels(180),
                    SeedSheetSnapPoint.pixels(290),
                  ],
                  snapController: snaps,
                  snapToSequentialPoint: true,
                  canClose: (reason) {
                    requests.add(reason);
                    return false;
                  },
                  builder: (_) => const SeedBottomSheet(
                    maxHeightFraction: 1,
                    content: TextField(),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      snaps.snapTo(1);
      await tester.pumpAndSettle();
      final surface = find.byType(SeedSnappingBottomSheet);
      final original = tester.state(surface);
      expect(
        tester.widget<SeedSnappingBottomSheet>(surface).snapToSequentialPoint,
        isTrue,
      );
      final input = tester.state<EditableTextState>(_editor);
      await tester.enterText(_editor, 'draft');
      final target = tester.getCenter(find.text('Background'));
      for (final next in [modal, !modal, modal, !modal]) {
        mode.value = next;
        await tester.pumpAndSettle();
        expect(tester.state(surface), same(original));
        expect(tester.state(_editor), same(input));
        expect(input.widget.controller.text, 'draft');
        expect(snaps.index, 1);
        expect(
          tester.getSize(find.byType(SeedBottomSheet)).height,
          closeTo(290, 1),
        );
        expect(transitions, [true]);
        expect(
          find.semantics.byLabel('Background'),
          next ? findsNothing : findsOneWidget,
        );
        origin.requestFocus();
        await tester.pumpAndSettle();
        expect(origin.hasFocus, !next);
        requests.clear();
        final before = taps;
        await tester.tapAt(target);
        await tester.pumpAndSettle();
        expect(taps, before + (next ? 0 : 1));
        expect(requests, [if (next) SeedOverlayDismissReason.outside]);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(requests, [
          if (next) SeedOverlayDismissReason.outside,
          SeedOverlayDismissReason.escapeKey,
        ]);
      }
      controller.close();
      await tester.pumpAndSettle();
      expect(transitions, [true, false]);
      expect(find.semantics.byLabel('Background'), findsOneWidget);
    });

    testWidgets('retained snap callbacks follow visibility, modal=$modal', (
      tester,
    ) async {
      final controller = SeedOverlayController();
      addTearDown(controller.dispose);
      final active = <(int, double)>[];
      final settled = <(int, double)>[];
      final positions = <double>[];
      await tester.pumpWidget(
        _host(
          SeedBottomSheetTrigger(
            controller: controller,
            modal: modal,
            lazyMount: false,
            unmountOnExit: false,
            triggerBuilder: _trigger,
            snapPoints: const [
              SeedSheetSnapPoint.pixels(160),
              SeedSheetSnapPoint.pixels(300),
            ],
            initialSnapIndex: 1,
            onActiveSnapChange: (i, h) => active.add((i, h)),
            onSnapChange: (i, h) => settled.add((i, h)),
            onPositionChange: positions.add,
            builder: (_) => const SeedBottomSheet(
              maxHeightFraction: 1,
              content: Text('Sheet'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final sheet = find.byType(SeedSnappingBottomSheet, skipOffstage: false);
      final initial = tester.state(sheet);
      expect(active, isEmpty);
      expect(settled, isEmpty);
      expect(positions, isEmpty);

      for (var cycle = 0; cycle < 2; cycle++) {
        controller.open();
        await tester.pumpAndSettle();
        expect(tester.state(sheet), same(initial));
        expect(active, [(1, 300.0)]);
        expect(settled, active);
        expect(positions.last, 300);
        positions.clear();
        controller.close();
        await tester.pumpAndSettle();
        expect(tester.state(sheet), same(initial));
        expect(positions.last, 0);
        expect(positions.where((height) => height == 0), hasLength(1));
        expect(active, [(1, 300.0)]);
        expect(settled, active);
        active.clear();
        settled.clear();
        positions.clear();
      }
    });

    for (final lazy in [true, false]) {
      for (final unmount in [true, false]) {
        testWidgets(
          'sheet lifetime with modal=$modal, lazyMount=$lazy and unmountOnExit=$unmount',
          (tester) async {
            final controller = SeedOverlayController();
            addTearDown(controller.dispose);
            final handle = tester.ensureSemantics();
            await tester.pumpWidget(
              _host(
                SeedBottomSheetTrigger(
                  controller: controller,
                  triggerBuilder: _trigger,
                  modal: modal,
                  lazyMount: lazy,
                  unmountOnExit: unmount,
                  builder: (_) => const SeedBottomSheet(
                    title: 'Editor',
                    content: TextField(autofocus: true),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            final home = tester.element(find.text('Open'));
            final navigator = Navigator.of(home);
            expect(navigator.canPop(), isFalse);
            expect(_editor, lazy ? findsNothing : findsOneWidget);
            expect(find.text('Editor'), findsNothing);
            final initial = lazy
                ? null
                : tester.state<EditableTextState>(_editor);
            expect(initial?.widget.focusNode.hasFocus, isNot(true));
            await tester.tap(find.text('Open'));
            await tester.pumpAndSettle();
            final active = tester.state<EditableTextState>(_editor);
            if (!lazy) expect(active, same(initial));
            expect(navigator.canPop(), modal);
            await tester.enterText(_editor, 'draft');
            final focus = active.widget.focusNode;
            expect(focus.hasFocus, isTrue);
            controller.close();
            await tester.pumpAndSettle();
            expect(navigator.canPop(), isFalse);
            expect(find.text('Editor'), findsNothing);
            expect(find.semantics.byLabel('Editor'), findsNothing);
            expect(active.mounted, !unmount);
            expect(_editor, unmount ? findsNothing : findsOneWidget);
            if (!unmount) {
              focus.requestFocus();
              await tester.pump();
              expect(focus.hasFocus, isFalse);
            }
            controller.open();
            await tester.pumpAndSettle();
            final second = tester.state<EditableTextState>(_editor);
            expect(second.widget.controller.text, unmount ? isEmpty : 'draft');
            if (!unmount) expect(second, same(active));
            controller.close();
            await tester.pumpAndSettle();
            await tester.pumpWidget(const SizedBox());
            await tester.pumpAndSettle();
            expect(second.mounted, isFalse);
            handle.dispose();
          },
        );
      }
    }
  }

  for (final handleOnly in [true, false]) {
    testWidgets(
      'a retained sheet reopens at its snap point after drag dismissal (handleOnly=$handleOnly)',
      (tester) async {
        final settled = <(int, double)>[];
        final positions = <double>[];
        final dismissals = <SeedOverlayDismissReason>[];
        await tester.pumpWidget(
          _host(
            SeedBottomSheetTrigger(
              defaultOpen: true,
              unmountOnExit: false,
              handleOnly: handleOnly,
              triggerBuilder: _trigger,
              snapPoints: const [
                SeedSheetSnapPoint.pixels(240),
                SeedSheetSnapPoint.pixels(360),
              ],
              onSnapChange: (i, h) => settled.add((i, h)),
              onPositionChange: positions.add,
              onOpenChange: (open, reason) {
                if (!open) dismissals.add(reason);
              },
              builder: (_) => const SeedBottomSheet(
                maxHeightFraction: 1,
                showHandle: true,
                content: Text('Options'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 550));
        final surface = find.byType(SeedBottomSheet);
        final retained = find.byType(
          SeedSnappingBottomSheet,
          skipOffstage: false,
        );
        final original = tester.state(retained);
        final bounds = tester.getRect(surface);
        expect(positions.last, 240);
        expect(settled, [(0, 240.0)]);

        final gesture = await tester.startGesture(
          bounds.topCenter + Offset(0, handleOnly ? 10 : 100),
        );
        await gesture.moveBy(
          const Offset(0, 40),
          timeStamp: const Duration(milliseconds: 50),
        );
        await tester.pump(const Duration(milliseconds: 50));
        await gesture.moveBy(
          const Offset(0, 80),
          timeStamp: const Duration(milliseconds: 120),
        );
        await tester.pump(const Duration(milliseconds: 70));
        expect(tester.getRect(surface).top, greaterThan(bounds.top));
        await gesture.up(timeStamp: const Duration(milliseconds: 150));
        await tester.pumpAndSettle();
        expect(dismissals, [SeedOverlayDismissReason.drag]);
        expect(surface, findsNothing);
        expect(tester.state(retained), same(original));
        expect(positions.last, 0);
        expect(settled, [(0, 240.0)]);

        positions.clear();
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(tester.state(retained), same(original));
        expect(tester.getRect(surface).top, closeTo(bounds.top, .01));
        expect(positions.last, 240);
        expect(settled, [(0, 240.0), (0, 240.0)]);
      },
    );
  }
  testWidgets('an external pop can reopen a retained sheet in onOpenChange', (
    tester,
  ) async {
    final controller = SeedOverlayController()..open();
    addTearDown(controller.dispose);
    final transitions = <bool>[];
    final requests = <bool>[];
    await tester.pumpWidget(
      _host(
        SeedBottomSheetTrigger(
          controller: controller,
          triggerBuilder: _trigger,
          unmountOnExit: false,
          onAnimationEnd: transitions.add,
          onOpenChange: (open, _) {
            requests.add(open);
            if (!open) {
              controller.close();
              controller.open();
            }
          },
          builder: (_) => const SeedBottomSheet(content: TextField()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(_editor, 'draft');
    final first = tester.state<EditableTextState>(_editor);
    final navigator = Navigator.of(first.context);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(requests, [false]);
    expect(transitions, [true, true]);
    expect(tester.state(_editor), same(first));
    expect(first.widget.controller.text, 'draft');
    expect(ModalRoute.of(first.context)!.isCurrent, isTrue);
    controller.close();
    await tester.pumpAndSettle();
    expect(navigator.canPop(), isFalse);
    expect(transitions, [true, true, false]);
  });

  testWidgets('default dialog unmounts only after an uninterrupted exit', (
    tester,
  ) async {
    final controller = SeedOverlayController()..open();
    addTearDown(controller.dispose);
    final key = GlobalKey();
    await tester.pumpWidget(
      _host(
        SeedDialogTrigger(
          controller: controller,
          responsive: false,
          triggerBuilder: _trigger,
          builder: (_) => SeedDialog(
            header: Text('Editor', key: key),
            content: const TextField(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(_editor, 'draft');
    final first = tester.state<EditableTextState>(_editor);
    final header = key.currentContext!;
    controller.close();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(first.mounted, isTrue);
    controller.open();
    await tester.pumpAndSettle();
    expect(key.currentContext, same(header));
    expect(tester.state(_editor), same(first));
    expect(first.widget.controller.text, 'draft');
    controller.close();
    await tester.pumpAndSettle();
    expect(first.mounted, isFalse);
    expect(key.currentContext, isNull);
    controller.open();
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(_editor).controller.text, isEmpty);
  });

  testWidgets('a hidden dialog in a nested Navigator cannot veto outer Back', (
    tester,
  ) async {
    final controller = SeedOverlayController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (_) => SeedDialogTrigger(
              controller: controller,
              triggerBuilder: _trigger,
              useRootNavigator: false,
              lazyMount: false,
              unmountOnExit: false,
              builder: (_) => const SeedDialog(
                content: PopScope(canPop: false, child: Text('Veto')),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final inner = Navigator.of(tester.element(find.text('Open')));
    final outer = ModalRoute.of(inner.context)!;
    expect(find.text('Veto', skipOffstage: false), findsOneWidget);
    expect(outer.popDisposition, RoutePopDisposition.bubble);
    controller.open();
    await tester.pumpAndSettle();
    expect(Navigator.of(tester.element(find.text('Veto'))), same(inner));
    expect(inner.canPop(), isTrue);
    controller.close();
    await tester.pumpAndSettle();
    expect(inner.canPop(), isFalse);
    expect(find.text('Veto', skipOffstage: false), findsOneWidget);
    expect(outer.popDisposition, RoutePopDisposition.bubble);
  });

  testWidgets('a child requested during exit waits for its parent to reopen', (
    tester,
  ) async {
    final parent = SeedOverlayController()..open();
    final child = SeedOverlayController();
    addTearDown(parent.dispose);
    addTearDown(child.dispose);
    final reasons = <SeedOverlayDismissReason>[];
    await tester.pumpWidget(
      _host(
        SeedDialogTrigger(
          controller: parent,
          triggerBuilder: _trigger,
          unmountOnExit: false,
          builder: (_) => SeedDialog(
            title: 'Outer',
            content: SeedAlertDialogTrigger(
              controller: child,
              triggerBuilder: _trigger,
              onOpenChange: (_, reason) => reasons.add(reason),
              builder: (_) => const SeedAlertDialog(title: 'Inner'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final navigator = Navigator.of(tester.element(find.text('Outer')));
    parent.close();
    await tester.pump();
    expect(find.text('Outer'), findsOneWidget);
    child.open();
    await tester.pumpAndSettle();
    expect(navigator.canPop(), isFalse);
    expect(find.text('Inner'), findsNothing);
    expect(reasons, isEmpty);
    parent.open();
    await tester.pumpAndSettle();
    expect(find.text('Inner'), findsOneWidget);
    parent.close();
    await tester.pumpAndSettle();
    expect(reasons, [SeedOverlayDismissReason.parentClosed]);
    expect(navigator.canPop(), isFalse);
    parent.open();
    await tester.pumpAndSettle();
    expect(find.text('Inner'), findsNothing);
    expect(reasons, [SeedOverlayDismissReason.parentClosed]);
  });

  testWidgets(
    'an exiting persistent sheet releases taps, focus, semantics and Back',
    (tester) async {
      final controller = SeedOverlayController()..open();
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      var taps = 0;
      await tester.pumpWidget(_host(const Text('Home')));
      final navigator = Navigator.of(tester.element(find.text('Home')));
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: SeedBottomSheetTrigger(
              controller: controller,
              triggerBuilder: _trigger,
              modal: false,
              builder: (_) => SeedBottomSheet(
                content: TextButton(
                  focusNode: focus,
                  onPressed: () => taps++,
                  child: const Text('Action'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final action = find.text('Action');
      expect(find.semantics.byLabel('Action'), findsOne);
      await tester.tap(action);
      expect(taps, 1);
      focus.requestFocus();
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      controller.close();
      await tester.pump();
      await tester.tapAt(tester.getCenter(action));
      focus.requestFocus();
      await tester.pump();
      expect(taps, 1);
      expect(focus.hasFocus, isFalse);
      expect(find.semantics.byLabel('Action'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
      expect(navigator.canPop(), isFalse);
    },
  );

  for (final skip in [false, true]) {
    testWidgets(
      'retained dialog survives a fast reopen and removal, skip=$skip',
      (tester) async {
        final controller = SeedOverlayController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _host(
            SeedDialogTrigger(
              controller: controller,
              triggerBuilder: _trigger,
              unmountOnExit: false,
              skipAnimation: skip,
              builder: (_) => const SeedDialog(content: TextField()),
            ),
          ),
        );
        controller.open();
        await tester.pumpAndSettle();
        await tester.enterText(_editor, 'draft');
        final first = tester.state(_editor);
        controller.close();
        controller.open();
        await tester.pumpAndSettle();
        expect(tester.state(_editor), same(first));
        controller.close();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        controller.open();
        await tester.pumpAndSettle();
        expect(tester.state(_editor), same(first));
        final context = tester.element(_editor);
        final route = ModalRoute.of(context)!;
        Navigator.of(context).removeRoute(route);
        await tester.pumpAndSettle();
        expect(controller.isOpen, isFalse);
        expect(find.byType(EditableText), findsNothing);
        expect(tester.state(_editor), same(first));
        controller.open();
        await tester.pumpAndSettle();
        expect(tester.state(_editor), same(first));
        expect(tester.widget<EditableText>(_editor).controller.text, 'draft');
      },
    );
  }

  testWidgets('a prebuilt dialog cannot intercept Back or open nested routes', (
    tester,
  ) async {
    var vetoes = 0;
    final controller = SeedOverlayController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(
        SeedDialogTrigger(
          lazyMount: false,
          unmountOnExit: false,
          controller: controller,
          triggerBuilder: _trigger,
          builder: (_) => SeedDialog(
            title: 'Outer',
            content: PopScope(
              canPop: false,
              onPopInvokedWithResult: (popped, _) {
                if (!popped) vetoes++;
              },
              child: SeedAlertDialogTrigger(
                defaultOpen: true,
                triggerBuilder: (_, _, toggle) =>
                    TextButton(onPressed: toggle, child: const Text('Nested')),
                builder: (_) => const SeedAlertDialog(title: 'Inner'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final home = tester.element(find.text('Open'));
    final route = ModalRoute.of(home)!;
    expect(route.isCurrent, isTrue);
    expect(route.popDisposition, RoutePopDisposition.bubble);
    expect(find.text('Inner'), findsNothing);
    controller.open();
    await tester.pumpAndSettle();
    expect(find.text('Inner'), findsOneWidget);
    controller.close();
    await tester.pumpAndSettle();
    expect(route.isCurrent, isTrue);
    expect(route.popDisposition, RoutePopDisposition.bubble);
    expect(find.text('Inner'), findsNothing);
    expect(find.text('Outer'), findsNothing);
    expect(vetoes, 0);
  });

  testWidgets(
    'a closed panel follows new options and is removed with the trigger',
    (tester) async {
      var lazy = true;
      var unmount = false;
      var visible = true;
      var title = 'first';
      late StateSetter change;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (_, setState) {
              change = setState;
              return visible
                  ? SeedSidePanelTrigger(
                      triggerBuilder: _trigger,
                      lazyMount: lazy,
                      unmountOnExit: unmount,
                      builder: (_) =>
                          SeedSidePanel(title: title, body: const TextField()),
                    )
                  : const Text('Removed');
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_editor, findsNothing);
      change(() => lazy = false);
      await tester.pumpAndSettle();
      final initial = tester.state(_editor);
      change(() => title = 'updated');
      await tester.pumpAndSettle();
      expect(find.text('updated', skipOffstage: false), findsOneWidget);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.state(_editor), same(initial));
      await tester.enterText(_editor, 'draft');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.state(_editor), same(initial));
      change(() => unmount = true);
      await tester.pumpAndSettle();
      expect(initial.mounted, isFalse);
      change(() => unmount = false);
      await tester.pumpAndSettle();
      final next = tester.state(_editor);
      expect(next, isNot(same(initial)));
      change(() => visible = false);
      await tester.pumpAndSettle();
      expect(next.mounted, isFalse);
      expect(_editor, findsNothing);
    },
  );

  testWidgets(
    'closing the covered dialog keeps only its draft, not its route',
    (tester) async {
      final controller = SeedOverlayController()..open();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _host(
          SeedDialogTrigger(
            controller: controller,
            unmountOnExit: false,
            triggerBuilder: _trigger,
            builder: (_) => const SeedDialog(content: TextField()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(_editor, 'draft');
      final initial = tester.state(_editor);
      final navigator = Navigator.of(tester.element(_editor));
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => const Text('Cover')),
      );
      await tester.pumpAndSettle();
      controller.close();
      await tester.pumpAndSettle();
      expect(find.text('Cover'), findsOneWidget);
      expect(tester.state(_editor), same(initial));
      navigator.pop();
      await tester.pumpAndSettle();
      expect(navigator.canPop(), isFalse);
      expect(find.text('Open'), findsOneWidget);
      controller.open();
      await tester.pumpAndSettle();
      expect(tester.state(_editor), same(initial));
      expect(tester.widget<EditableText>(_editor).controller.text, 'draft');
    },
  );
}
