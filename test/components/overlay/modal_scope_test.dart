import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

void main() {
  group('modal presentation scope', () {
    Widget host(Widget child, {double width = 320}) => MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      home: Scaffold(
        body: Center(
          child: SizedBox(width: width, child: child),
        ),
      ),
    );

    Widget trigger(BuildContext context, bool open, VoidCallback toggle) =>
        TextButton(onPressed: toggle, child: const Text('Show'));

    for (final presentation in ['dialog', 'panel', 'sheet']) {
      testWidgets('$presentation helper keeps traversal in the modal route', (
        tester,
      ) async {
        await tester.pumpWidget(host(const SizedBox()));
        final context = tester.element(find.byType(Scaffold));
        final content = TextButton(
          onPressed: () {},
          child: const Text('Inside'),
        );
        final result = switch (presentation) {
          'dialog' => showSeedDialog<void>(
            context: context,
            child: SeedDialog(content: content),
          ),
          'panel' => showSeedSidePanel<void>(
            context: context,
            title: 'Options',
            body: content,
          ),
          _ => showSeedBottomSheet<void>(
            context: context,
            child: SeedBottomSheet(title: 'Options', content: content),
          ),
        };
        await tester.pumpAndSettle();
        final scope = FocusScope.of(tester.element(find.text('Inside')));
        expect(scope.traversalEdgeBehavior, TraversalEdgeBehavior.closedLoop);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        final first = primaryFocus;
        expect(first, isNot(isA<FocusScopeNode>()));
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
        expect(primaryFocus?.nearestScope, same(scope));
        expect(primaryFocus, isNot(isA<FocusScopeNode>()));
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(primaryFocus, same(first));
        Navigator.of(context).pop();
        await tester.pumpAndSettle();
        await result;
      });
    }

    testWidgets('dialog helper respects an explicit traversal policy', (
      tester,
    ) async {
      await tester.pumpWidget(host(const SizedBox()));
      final context = tester.element(find.byType(Scaffold));
      final result = showSeedDialog<void>(
        context: context,
        traversalEdgeBehavior: TraversalEdgeBehavior.stop,
        child: const SeedDialog(content: Text('Inside')),
      );
      await tester.pumpAndSettle();
      expect(
        FocusScope.of(tester.element(find.text('Inside')))
            .traversalEdgeBehavior,
        TraversalEdgeBehavior.stop,
      );
      Navigator.of(context).pop();
      await tester.pumpAndSettle();
      await result;
    });

    double alpha(WidgetTester tester) => tester
        .widget<AnimatedModalBarrier>(find.byType(AnimatedModalBarrier))
        .color
        .value!
        .a;

    for (final menu in [false, true]) {
      testWidgets(
        'sheet helper observes backdrop taps independently of dismissal (menu=$menu)',
        (tester) async {
          await tester.pumpWidget(host(const SizedBox()));
          final context = tester.element(find.byType(Scaffold));
          for (final dismissible in [false, true]) {
            var taps = 0;
            final result = menu
                ? showSeedMenuSheet<void>(
                    context: context,
                    title: 'Options',
                    groups: const [],
                    isDismissible: dismissible,
                    onBackdropTap: () => taps++,
                  )
                : showSeedBottomSheet<void>(
                    context: context,
                    barrierColor: Colors.transparent,
                    isDismissible: dismissible,
                    onBackdropTap: () => taps++,
                    child: const SeedBottomSheet(content: Text('Options')),
                  );
            await tester.pumpAndSettle();
            await tester.tap(find.text('Options'));
            expect(taps, 0);
            await tester.tapAt(const Offset(5, 5));
            await tester.pumpAndSettle();
            expect(taps, 1);
            expect(
              find.text('Options'),
              dismissible ? findsNothing : findsOneWidget,
            );
            if (!dismissible) Navigator.of(context).pop();
            await tester.pumpAndSettle();
            await result;
            expect(taps, 1);
          }
        },
      );
    }

    for (final mode in ['sheet', 'menu', 'portal']) {
      testWidgets('backdrop taps follow the current dismissal policy ($mode)', (
        tester,
      ) async {
        final events = <String>[];
        final menu = mode == 'menu';
        var allow = true;
        Future<void> mount({
          bool outside = true,
          bool modal = true,
          bool observe = true,
        }) async {
          void onChange(bool open, SeedOverlayDismissReason reason) =>
              events.add(reason.name);
          void tapped() => events.add('tap');
          final child = menu
              ? SeedMenuSheetTrigger(
                  triggerBuilder: trigger,
                  open: true,
                  closeOnInteractOutside: outside,
                  onOpenChange: onChange,
                  canClose: (_) => allow,
                  onBackdropTap: observe ? tapped : null,
                  builder: (_) =>
                      const SeedMenuSheet(title: 'Menu', groups: []),
                )
              : SeedBottomSheetTrigger(
                  triggerBuilder: trigger,
                  open: true,
                  modal: modal,
                  closeOnInteractOutside: outside,
                  onOpenChange: onChange,
                  canClose: (_) => allow,
                  onBackdropTap: observe ? tapped : null,
                  builder: (_) =>
                      const SeedBottomSheet(content: Text('Options')),
                );
          await tester.pumpWidget(host(child));
          await tester.pumpAndSettle();
        }

        Future<void> press(List<String> expected) async {
          await tester.tapAt(const Offset(8, 8));
          await tester.pumpAndSettle();
          expect(events, expected);
          events.clear();
        }

        if (mode == 'portal') {
          await mount(modal: false);
          await press([]);
        }
        await mount(outside: false);
        await press(['tap']);
        await mount();
        allow = false;
        await press(['tap']);
        allow = true;
        await press(['outside', 'tap']);
        await mount(observe: false);
        await press(['outside']);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(events, ['escapeKey']);
      });
    }

    for (final panel in [false, true]) {
      for (final endsWide in [true, false]) {
        testWidgets(
          'exit uses the current surface duration (panel=$panel, wide=$endsWide)',
          (tester) async {
            const narrow = Size(390, 800);
            const wide = Size(1024, 800);
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = endsWide ? narrow : wide;
            addTearDown(tester.view.reset);
            final controller = SeedOverlayController();
            addTearDown(controller.dispose);
            const content = Text('body');
            await tester.pumpWidget(
              host(
                panel
                    ? SeedSidePanelTrigger(
                        controller: controller,
                        triggerBuilder: trigger,
                        builder: (_) =>
                            const SeedSidePanel(title: 'Panel', body: content),
                      )
                    : SeedDialogTrigger(
                        controller: controller,
                        triggerBuilder: trigger,
                        builder: (_) => const SeedDialog(content: content),
                      ),
              ),
            );
            await tester.tap(find.text('Show'));
            await tester.pumpAndSettle();
            tester.view.physicalSize = endsWide ? wide : narrow;
            await tester.pumpAndSettle();
            final full = alpha(tester);
            controller.close();
            await tester.pump();
            final duration = endsWide ? (panel ? 300 : 100) : 200;
            await tester.pump(Duration(milliseconds: duration - 25));
            expect(find.text('body'), findsOneWidget);
            expect(alpha(tester), inExclusiveRange(0, full));
            await tester.pump(const Duration(milliseconds: 30));
            await tester.pump();
            expect(find.text('body'), findsNothing);
          },
        );
      }

      testWidgets(
        'open breakpoint changes keep the focused editor (panel=$panel)',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(1024, 800);
          addTearDown(tester.view.reset);
          var breakpoint = SeedBreakpoint.md;
          late StateSetter update;
          await tester.pumpWidget(
            host(
              StatefulBuilder(
                builder: (_, setState) {
                  update = setState;
                  return panel
                      ? SeedSidePanelTrigger(
                          sidePanelBreakpoint: breakpoint,
                          triggerBuilder: trigger,
                          builder: (_) => const SeedSidePanel(
                            title: 'Panel',
                            body: TextField(),
                          ),
                        )
                      : SeedDialogTrigger(
                          dialogBreakpoint: breakpoint,
                          triggerBuilder: trigger,
                          builder: (_) =>
                              const SeedDialog(content: TextField()),
                        );
                },
              ),
            ),
          );
          await tester.tap(find.text('Show'));
          await tester.pumpAndSettle();
          final editor = find.byType(EditableText);
          await tester.enterText(editor, 'Draft');
          final state = tester.state(editor);
          final route = ModalRoute.of(tester.element(editor));
          for (final next in [SeedBreakpoint.lg, SeedBreakpoint.md]) {
            update(() => breakpoint = next);
            await tester.pumpAndSettle();
            final sheet = next == SeedBreakpoint.lg;
            expect(
              find.byType(SeedBottomSheet),
              sheet ? findsOneWidget : findsNothing,
            );
            expect(
              find.byType(panel ? SeedSidePanel : SeedDialog),
              sheet ? findsNothing : findsOneWidget,
            );
            expect(
              SeedModalScope.of(tester.element(editor)).shouldUseBottomSheet,
              sheet,
            );
            expect(ModalRoute.of(tester.element(editor)), same(route));
            expect(tester.state(editor), same(state));
            expect(
              tester.widget<EditableText>(editor).controller.text,
              'Draft',
            );
            expect(
              tester.widget<EditableText>(editor).focusNode.hasFocus,
              isTrue,
            );
          }
        },
      );
    }

    for (final snapping in [false, true]) {
      testWidgets(
        'the open sheet follows enableDrag without losing state (snapping=$snapping)',
        (tester) async {
          final moves = <double>[];
          final events = <SeedOverlayDismissReason>[];
          Future<void> show(bool enabled) async {
            await tester.pumpWidget(
              host(
                SeedBottomSheetTrigger(
                  triggerBuilder: trigger,
                  open: true,
                  enableDrag: enabled,
                  skipAnimation: true,
                  onDrag: moves.add,
                  onOpenChange: (_, reason) => events.add(reason),
                  snapPoints: snapping
                      ? const [
                          SeedSheetSnapPoint.pixels(240),
                          SeedSheetSnapPoint.pixels(360),
                        ]
                      : null,
                  builder: (_) => const SeedBottomSheet(
                    maxHeightFraction: 1,
                    showHandle: true,
                    content: SizedBox(height: 140, child: TextField()),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
          }

          await show(false);
          await tester.enterText(find.byType(TextField), 'draft');
          await tester.pump(const Duration(milliseconds: 550));
          final sheet = find.byType(SeedBottomSheet);
          final start = tester.getRect(sheet).topCenter + const Offset(0, 16);
          await tester.dragFrom(start, const Offset(0, 156));
          await tester.pumpAndSettle();
          expect(moves, isEmpty);
          expect(events, isEmpty);
          await show(true);
          expect(find.text('draft'), findsOneWidget);
          await tester.dragFrom(start, const Offset(0, 156));
          await tester.pumpAndSettle();
          expect(moves, isNotEmpty);
          expect(events, [SeedOverlayDismissReason.drag]);
        },
      );
    }

    for (final type in [SeedModalType.dialog, SeedModalType.sidePanel]) {
      testWidgets(
        'only the sheet presentation of $type sends drawer close requests',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(390, 800);
          addTearDown(tester.view.reset);
          final events = <String>[];
          var allow = false;
          await tester.pumpWidget(
            host(
              SeedModalTrigger(
                type: type,
                responsive: true,
                open: true,
                skipAnimation: true,
                triggerBuilder: trigger,
                canClose: (_) => allow,
                onClose: () => events.add('close'),
                onOpenChange: (_, reason) => events.add(reason.name),
                builder: (_) => type == SeedModalType.dialog
                    ? const SeedDialog(content: Text('Details'))
                    : const SeedSidePanel(
                        title: 'Panel',
                        body: Text('Details'),
                      ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          Future<void> outside() async {
            await tester.tapAt(const Offset(8, 8));
            await tester.pumpAndSettle();
          }

          await outside();
          expect(events, isEmpty);
          allow = true;
          for (final width in [390.0, 900.0, 390.0]) {
            tester.view.physicalSize = Size(width, 800);
            await tester.pumpAndSettle();
            await outside();
            expect(events, [if (width < 768) 'close', 'outside']);
            events.clear();
          }
        },
      );
    }

    for (final snapping in [true, false]) {
      testWidgets(
        'drawer callbacks distinguish close requests from actions (snapping=$snapping)',
        (tester) async {
          final events = <String>[];
          var allow = false;
          await tester.pumpWidget(
            host(
              SeedBottomSheetTrigger(
                open: true,
                skipAnimation: true,
                triggerBuilder: trigger,
                canClose: (_) => allow,
                onClose: () => events.add('close'),
                onRelease: (open) => events.add('release $open'),
                onOpenChange: (open, reason) =>
                    events.add('$open ${reason.name}'),
                snapPoints: snapping
                    ? const [SeedSheetSnapPoint.pixels(280)]
                    : null,
                builder: (_) => SeedBottomSheet(
                  showHandle: true,
                  showCloseButton: true,
                  maxHeightFraction: 1,
                  content: SizedBox(
                    height: 176,
                    child: Builder(
                      builder: (context) => TextButton(
                        onPressed: () =>
                            SeedOverlayScope.maybeOf(context)!
                                .close(SeedOverlayDismissReason.action),
                        child: const Text('Apply'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.pump(const Duration(milliseconds: 550));
          await tester.tapAt(const Offset(10, 10));
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(events, isEmpty);
          allow = true;
          await tester.tapAt(const Offset(10, 10));
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(events, [
            'close',
            'false outside',
            'close',
            'false escapeKey',
          ]);
          events.clear();
          await tester.tap(find.text('Apply'));
          await tester.pumpAndSettle();
          final surface = tester.getRect(find.byType(SeedBottomSheet));
          await tester.tap(find.byIcon(Icons.close_rounded));
          await tester.pumpAndSettle();
          expect(events, ['false action', 'false closeButton']);
          events.clear();
          final handle = surface.topCenter + const Offset(0, 9);
          if (snapping) {
            await tester.tapAt(handle);
            await tester.pump(const Duration(milliseconds: 150));
            expect(events, ['close', 'false action']);
            events.clear();
          }
          await tester.timedDragFrom(
            handle,
            const Offset(0, 180),
            const Duration(milliseconds: 70),
          );
          await tester.pumpAndSettle();
          expect(events, ['close', 'false drag', 'release $snapping']);
          expect(find.text('Apply'), findsOneWidget);
        },
      );
    }

    testWidgets(
      'closing a parent notifies its drawer but changing open alone does not',
      (tester) async {
        final parent = SeedOverlayController()..open();
        final drawer = SeedOverlayController()..open();
        addTearDown(parent.dispose);
        addTearDown(drawer.dispose);
        final events = <String>[];
        await tester.pumpWidget(
          host(
            SeedDialogTrigger(
              triggerBuilder: trigger,
              controller: parent,
              responsive: false,
              builder: (_) => SeedDialog(
                content: SeedBottomSheetTrigger(
                  triggerBuilder: trigger,
                  controller: drawer,
                  onClose: () => events.add('close'),
                  onOpenChange: (_, reason) => events.add(reason.name),
                  builder: (_) => const SeedBottomSheet(content: Text('Child')),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Child'), findsOneWidget);
        drawer.close();
        await tester.pumpAndSettle();
        expect(events, isEmpty);
        drawer.open();
        await tester.pumpAndSettle();
        parent.close();
        await tester.pumpAndSettle();
        expect(events, ['close', 'parentClosed']);
        expect(find.text('Child'), findsNothing);
      },
    );

    for (final modal in [true, false]) {
      testWidgets('sheet keyboard options update in place (modal=$modal)', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(440, 800);
        addTearDown(tester.view.reset);
        final options = ValueNotifier((false, true));
        addTearDown(options.dispose);
        await tester.pumpWidget(
          host(
            ValueListenableBuilder(
              valueListenable: options,
              builder: (_, value, _) => SeedBottomSheetTrigger(
                open: true,
                skipAnimation: true,
                triggerBuilder: trigger,
                modal: modal,
                fixed: value.$1,
                repositionInputs: value.$2,
                builder: (_) =>
                    const SeedBottomSheet(content: SizedBox(height: 400)),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final sheet = find.byType(SeedBottomSheet);
        final baseline = tester.getRect(sheet);
        final original = tester.state(sheet);
        for (final fixed in [true, false]) {
          for (final reposition in [true, false]) {
            options.value = (fixed, reposition);
            tester.view.viewInsets = const FakeViewPadding(bottom: 160);
            await tester.pumpAndSettle();
            final current = tester.getRect(sheet);
            expect(current.bottom, closeTo(reposition ? 640 : 800, 1));
            expect(
              current.top,
              closeTo(baseline.top - (reposition && !fixed ? 160 : 0), 1),
            );
            expect(tester.state(sheet), same(original));
            tester.view.resetViewInsets();
            await tester.pumpAndSettle();
            expect(
              tester.getRect(sheet),
              baseline,
              reason: "fixed=$fixed reposition=$reposition",
            );
          }
        }
      });

      testWidgets('snapping sheets report drag and release (modal=$modal)', (
        tester,
      ) async {
        final progress = <double>[];
        final releases = <bool>[];
        await tester.pumpWidget(
          host(
            SeedBottomSheetTrigger(
              modal: modal,
              triggerBuilder: trigger,
              snapPoints: const [
                SeedSheetSnapPoint.pixels(200),
                SeedSheetSnapPoint.pixels(480),
              ],
              fadeFromIndex: 0,
              onDrag: progress.add,
              onRelease: releases.add,
              canClose: (_) => false,
              builder: (_) => const SeedBottomSheet(
                showHandle: true,
                maxHeightFraction: 1,
                content: SizedBox(height: 800),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Show'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 500));
        final sheet = find.byType(SeedBottomSheet);
        final start = tester.getRect(sheet).topCenter + const Offset(0, 10);
        final gesture = await tester.startGesture(start);
        await gesture.moveBy(const Offset(0, 80));
        await tester.pumpAndSettle();
        expect(progress.last, closeTo(.4, .001));
        await gesture.moveBy(const Offset(0, 150));
        await tester.pumpAndSettle();
        expect(progress.last, 1);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(releases, [true]);
        expect(sheet, findsOneWidget);
        expect(tester.getSize(sheet).height, closeTo(200, .01));
      });

      testWidgets(
        'drag settings update without replacing the sheet body (modal=$modal)',
        (tester) async {
          var enabled = false;
          var handleOnly = true;
          late StateSetter update;
          final drags = <double>[];
          final releases = <bool>[];
          final transitions = <bool>[];
          await tester.pumpWidget(
            host(
              StatefulBuilder(
                builder: (context, setState) {
                  update = setState;
                  return SeedBottomSheetTrigger(
                    modal: modal,
                    dismissible: enabled,
                    handleOnly: handleOnly,
                    closeThreshold: .5,
                    onDrag: drags.add,
                    onRelease: releases.add,
                    onAnimationEnd: transitions.add,
                    triggerBuilder: trigger,
                    builder: (_) => SeedBottomSheet(
                      showHandle: true,
                      title: enabled ? 'Enabled' : 'Disabled',
                      content: const SizedBox(height: 300, child: TextField()),
                    ),
                  );
                },
              ),
            ),
          );
          await tester.tap(find.text('Show'));
          await tester.pumpAndSettle();
          final editor = tester.state<EditableTextState>(
            find.byType(EditableText),
          );
          final sheet = find.byType(SeedBottomSheet);
          Offset handle() =>
              tester.getRect(sheet).topCenter + const Offset(0, 10);
          await tester.dragFrom(handle(), const Offset(0, 210));
          await tester.pumpAndSettle();
          expect(drags, isEmpty);
          // The opening guard measures the presentation, not the age of
          // a newly enabled or replaced drag recognizer.
          await tester.pump(const Duration(milliseconds: 550));
          update(() => enabled = true);
          await tester.pumpAndSettle();
          expect(find.text('Enabled'), findsOneWidget);
          expect(tester.state(find.byType(EditableText)), same(editor));
          // Avoid the centered 44px handle target overlapping the title.
          final header =
              tester.getRect(sheet).topCenter + const Offset(-90, 32);
          await tester.dragFrom(header, const Offset(0, 210));
          await tester.pumpAndSettle();
          expect(drags, isEmpty);
          final full = modal ? alpha(tester) : 0;
          final gesture = await tester.startGesture(handle());
          await gesture.moveBy(const Offset(0, 30));
          await tester.pump();
          await gesture.moveBy(const Offset(0, 110));
          await tester.pump();
          expect(drags.last, inExclusiveRange(.25, .5));
          if (modal) expect(alpha(tester) / full, closeTo(1 - drags.last, .01));
          await tester.pump(const Duration(seconds: 1));
          await gesture.up(timeStamp: const Duration(seconds: 1));
          await tester.pumpAndSettle();
          expect(releases, [true]);
          if (modal) expect(alpha(tester), full);
          update(() => handleOnly = false);
          await tester.pumpAndSettle();
          expect(tester.state(find.byType(EditableText)), same(editor));
          await tester.timedDragFrom(
            header,
            const Offset(0, 260),
            const Duration(seconds: 1),
          );
          await tester.pumpAndSettle();
          expect(releases, [true, false]);
          expect(transitions, [true, false]);
          expect(sheet, findsNothing);
        },
      );

      testWidgets(
        'Android back respects canClose independently of backdrop policy (modal=$modal)',
        (tester) async {
          var allow = false;
          final requests = <SeedOverlayDismissReason>[];
          await tester.pumpWidget(
            host(
              SeedBottomSheetTrigger(
                modal: modal,
                dismissible: false,
                canClose: (_) => allow,
                onOpenChange: (open, reason) {
                  if (!open) requests.add(reason);
                },
                triggerBuilder: trigger,
                builder: (_) => const SeedBottomSheet(content: Text('Details')),
              ),
            ),
          );
          await tester.tap(find.text('Show'));
          await tester.pumpAndSettle();
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.text('Details'), findsOneWidget);
          expect(requests, isEmpty);
          allow = true;
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(requests, [SeedOverlayDismissReason.programmatic]);
          expect(find.text('Details'), findsNothing);
          expect(find.text('Show'), findsOneWidget);
        },
        variant: TargetPlatformVariant.only(TargetPlatform.android),
      );
    }

    for (final action in [
      'drag',
      'close button',
      'backdrop',
      'alert confirmation',
    ]) {
      testWidgets(
        'nested Navigator helper closes only its own route on $action',
        (tester) async {
          final requests = <SeedOverlayDismissReason>[];
          var backdropTaps = 0;
          final alert = action == 'alert confirmation';
          var completed = false;
          bool? result;
          await tester.pumpWidget(
            host(
              SeedDialogTrigger(
                open: true,
                responsive: false,
                triggerBuilder: trigger,
                onOpenChange: (_, reason) => requests.add(reason),
                builder: (_) => SeedDialog(
                  title: 'Parent',
                  scrollBody: false,
                  content: SizedBox(
                    height: 320,
                    width: 320,
                    child: Navigator(
                      onGenerateRoute: (_) => MaterialPageRoute<void>(
                        builder: (context) => Center(
                          child: TextButton(
                            onPressed: () async {
                              if (alert) {
                                result = await showSeedAlertDialog(
                                  context: context,
                                  useRootNavigator: false,
                                  title: 'Child',
                                  confirmText: 'Apply',
                                );
                              } else {
                                await showSeedBottomSheet<void>(
                                  context: context,
                                  onBackdropTap: () => backdropTaps++,
                                  child: const SeedBottomSheet(
                                    title: 'Child',
                                    showHandle: true,
                                    content: SizedBox(height: 80),
                                  ),
                                );
                              }
                              completed = true;
                            },
                            child: const Text('Open child'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final button = find.text('Open child');
          final navigator = Navigator.of(tester.element(button));
          expect(navigator.canPop(), isFalse);
          await tester.tap(button);
          await tester.pumpAndSettle();
          await tester.pump(const Duration(milliseconds: 550));
          final child = find.byType(alert ? SeedAlertDialog : SeedBottomSheet);
          final bounds = tester.getRect(child);
          expect(navigator.canPop(), isTrue);
          expect(completed, isFalse);

          switch (action) {
            case 'alert confirmation':
              await tester.tap(find.text('Apply'));
            case 'drag':
              await tester.timedDragFrom(
                bounds.topCenter + const Offset(0, 10),
                Offset(0, bounds.height / 2),
                const Duration(milliseconds: 150),
              );
            case 'close button':
              final label = SeedLocalizations.label(
                tester.element(child),
                SeedLabel.close,
              );
              await tester.tap(
                find.descendant(
                  of: child,
                  matching: find.bySemanticsLabel(label),
                ),
              );
            case 'backdrop':
              final target =
                  tester.getRect(find.byWidget(navigator.widget)).topCenter +
                  const Offset(0, 10);
              expect(target.dy, lessThan(bounds.top));
              await tester.tapAt(target);
          }
          await tester.pumpAndSettle();
          expect(requests, isEmpty);
          expect(completed, isTrue);
          if (alert) expect(result, isTrue);
          expect(navigator.canPop(), isFalse);
          expect(child, findsNothing);
          expect(find.text('Parent'), findsOneWidget);
          expect(button, findsOneWidget);
          expect(backdropTaps, action == 'backdrop' ? 1 : 0);
        },
      );
    }

    for (final nestedDialog in [false, true]) {
      testWidgets(
        nestedDialog
            ? 'Escape reaches the dialog in a managed sheet nested Navigator'
            : 'Escape requests a controlled persistent child close only once',
        (tester) async {
          final focus = FocusNode();
          addTearDown(focus.dispose);
          final parentRequests = <SeedOverlayDismissReason>[];
          final changes = <String>[];
          void record(bool open, SeedOverlayDismissReason reason) {
            changes.add('$open ${reason.name}');
          }

          final action = TextButton(
            focusNode: focus,
            onPressed: () {},
            child: const Text('Child action'),
          );
          await tester.pumpWidget(
            host(
              SeedBottomSheetTrigger(
                triggerBuilder: trigger,
                defaultOpen: true,
                canClose: (reason) {
                  parentRequests.add(reason);
                  return false;
                },
                builder: (_) => SeedBottomSheet(
                  title: 'Parent',
                  content: nestedDialog
                      ? SizedBox(
                          height: 320,
                          child: Navigator(
                            onGenerateRoute: (_) => MaterialPageRoute<void>(
                              builder: (_) => Center(
                                child: SeedDialogTrigger(
                                  useRootNavigator: false,
                                  responsive: false,
                                  triggerBuilder: trigger,
                                  onOpenChange: record,
                                  builder: (_) => SeedDialog(content: action),
                                ),
                              ),
                            ),
                          ),
                        )
                      : SeedBottomSheetTrigger(
                          modal: false,
                          open: true,
                          onOpenChange: record,
                          triggerBuilder: (_, _, _) => const Text('Trigger'),
                          builder: (_) => SeedBottomSheet(content: action),
                        ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (nestedDialog) {
            await tester.tap(
              find.descendant(
                of: find.byType(SeedBottomSheet),
                matching: find.text('Show'),
              ),
            );
            await tester.pumpAndSettle();
          }
          focus.requestFocus();
          await tester.pumpAndSettle();
          expect(focus.hasPrimaryFocus, isTrue);
          changes.clear();
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(parentRequests, isEmpty);
          expect(changes, ['false escapeKey']);
          expect(
            find.text('Child action'),
            nestedDialog ? findsNothing : findsOneWidget,
          );
          expect(find.text('Parent'), findsOneWidget);
        },
      );
    }

    testWidgets(
      'Escape closes one sheet at a time with an older persistent layer',
      (tester) async {
        final focus = FocusNode();
        addTearDown(focus.dispose);
        final requests = <SeedOverlayDismissReason>[];
        await tester.pumpWidget(
          host(
            SeedBottomSheetTrigger(
              modal: false,
              defaultOpen: true,
              triggerBuilder: trigger,
              builder: (_) => SeedBottomSheet(
                content: SeedBottomSheetTrigger(
                  defaultOpen: true,
                  onOpenChange: (open, reason) {
                    if (!open) requests.add(reason);
                  },
                  triggerBuilder: (_, _, _) => const Text('Base'),
                  builder: (_) => SeedBottomSheet(
                    content: SeedBottomSheetTrigger(
                      modal: false,
                      defaultOpen: true,
                      triggerBuilder: (_, _, _) => const Text('Parent'),
                      builder: (_) => SeedBottomSheet(
                        content: TextButton(
                          focusNode: focus,
                          onPressed: () {},
                          child: const Text('Child'),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        focus.requestFocus();
        await tester.pumpAndSettle();
        expect(focus.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Child'), findsNothing);
        expect(find.text('Parent'), findsOneWidget);
        expect(requests, isEmpty);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(requests, [SeedOverlayDismissReason.escapeKey]);
        expect(find.text('Parent'), findsNothing);
        expect(find.text('Base'), findsOneWidget);
      },
    );

    testWidgets(
      'back closes only the top persistent sheet over a managed sheet',
      (tester) async {
        await tester.pumpWidget(
          host(
            SeedBottomSheetTrigger(
              triggerBuilder: trigger,
              defaultOpen: true,
              builder: (_) => SeedBottomSheet(
                content: SeedBottomSheetTrigger(
                  modal: false,
                  defaultOpen: true,
                  triggerBuilder: (_, _, _) => const Text('Parent'),
                  builder: (_) => const SeedBottomSheet(content: Text('Child')),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Child'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Child'), findsNothing);
        expect(find.text('Parent'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Parent'), findsNothing);
      },
    );

    testWidgets(
      'menu backdrop finishes before the surface and follows a drag',
      (tester) async {
        final transitions = <bool>[];
        await tester.pumpWidget(
          host(
            SeedMenuSheetTrigger(
              triggerBuilder: trigger,
              onAnimationEnd: transitions.add,
              builder: (_) => const SeedMenuSheet(
                title: 'Actions',
                groups: [
                  SeedMenuGroupData(items: [SeedMenuItemData(label: 'Edit')]),
                ],
              ),
            ),
          ),
        );
        await tester.tap(find.text('Show'));
        await tester.pump();
        const half = Duration(milliseconds: 50);
        await tester.pump(half);
        final mid = alpha(tester);
        await tester.pump(half);
        final end = alpha(tester);
        expect(transitions, isEmpty);
        await tester.pumpAndSettle();
        expect(transitions, [true]);
        final full = alpha(tester);
        expect(mid / full, closeTo(SeedCurves.enter.transform(.5), .01));
        expect(end, closeTo(full, .001));
        await tester.pump(const Duration(milliseconds: 550));
        final sheet = find.byType(SeedMenuSheet);
        final bounds = tester.getRect(sheet);
        final gesture = await tester.startGesture(
          bounds.topCenter + const Offset(0, 8),
        );
        await gesture.moveBy(const Offset(0, 30));
        await tester.pump();
        await gesture.moveBy(const Offset(0, 12));
        await tester.pump();
        final distance = tester.getRect(sheet).top - bounds.top;
        expect(distance, greaterThan(0));
        expect(
          alpha(tester) / full,
          closeTo(1 - distance / bounds.height, .01),
        );
        await gesture.cancel();
        await tester.pumpAndSettle();
        expect(alpha(tester), full);
        Navigator.pop(tester.element(sheet));
        await tester.pump();
        await tester.pump(half);
        expect(
          alpha(tester) / full,
          closeTo(1 - SeedCurves.exit.transform(.5), .01),
        );
        await tester.pump(half);
        expect(alpha(tester), closeTo(0, .001));
        expect(transitions, [true]);
        await tester.pumpAndSettle();
        expect(transitions, [true, false]);
      },
    );

    testWidgets(
      'a rejected close during entry still reports the completed transition',
      (tester) async {
        final transitions = <bool>[];
        final requests = <SeedOverlayDismissReason>[];
        await tester.pumpWidget(
          host(
            SeedBottomSheetTrigger(
              open: true,
              triggerBuilder: trigger,
              onOpenChange: (_, reason) => requests.add(reason),
              onAnimationEnd: transitions.add,
              builder: (_) => const SeedBottomSheet(content: Text('Details')),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(requests, [SeedOverlayDismissReason.programmatic]);
        expect(transitions, [true]);
        expect(find.text('Details'), findsOneWidget);
      },
    );

    testWidgets('reopening ignores the outgoing route completion', (
      tester,
    ) async {
      final controller = SeedOverlayController();
      addTearDown(controller.dispose);
      final transitions = <bool>[];
      await tester.pumpWidget(
        host(
          SeedBottomSheetTrigger(
            controller: controller,
            triggerBuilder: trigger,
            onAnimationEnd: transitions.add,
            builder: (_) => const SeedBottomSheet(content: Text('Details')),
          ),
        ),
      );
      controller.open();
      await tester.pumpAndSettle();
      controller.close();
      controller.open();
      await tester.pumpAndSettle();
      expect(transitions, [true, true]);
      controller.close();
      await tester.pumpAndSettle();
      expect(transitions, [true, true, false]);
    });

    group('useResponsiveDialogContext and useResponsiveSidePanelContext', () {
      Future<void> open(
        WidgetTester tester, {
        required double width,
        required Widget Function(WidgetBuilder content) trigger,
      }) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: SeedThemeData.light().toThemeData(),
            home: Scaffold(
              body: trigger(
                (context) => Text(
                  SeedModalScope.of(context).shouldUseBottomSheet
                      ? 'as sheet'
                      : 'as requested',
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
      }

      Widget button(BuildContext context, bool open, VoidCallback toggle) =>
          TextButton(onPressed: toggle, child: const Text('open'));

      testWidgets('a responsive dialog reports a bottom sheet when narrow', (
        tester,
      ) async {
        Widget trigger(WidgetBuilder content) => SeedDialogTrigger(
          triggerBuilder: button,
          // The builder's own context reads the scope as well.
          builder: (context) => SeedDialog(
            title: SeedModalScope.of(context).type.name,
            content: Builder(builder: content),
          ),
        );
        await open(tester, width: 390, trigger: trigger);
        expect(find.text('as sheet'), findsOneWidget);
        expect(find.text('bottomSheet'), findsOneWidget);
      });

      testWidgets('a responsive dialog reports a dialog when wide', (
        tester,
      ) async {
        await open(
          tester,
          width: 1024,
          trigger: (content) => SeedDialogTrigger(
            triggerBuilder: button,
            builder: (context) => SeedDialog(
              title: SeedModalScope.of(context).type.name,
              content: Builder(builder: content),
            ),
          ),
        );
        expect(find.text('as requested'), findsOneWidget);
        expect(find.text('dialog'), findsOneWidget);
      });

      testWidgets(
        'a responsive side panel reports a bottom sheet when narrow',
        (tester) async {
          await open(
            tester,
            width: 390,
            trigger: (content) => SeedSidePanelTrigger(
              triggerBuilder: button,
              builder: (context) => SeedSidePanel(
                title: 'Panel',
                body: Builder(builder: content),
              ),
            ),
          );
          expect(find.text('as sheet'), findsOneWidget);
        },
      );

      testWidgets('a plain bottom sheet is not a responsive fallback', (
        tester,
      ) async {
        await open(
          tester,
          width: 390,
          trigger: (content) => SeedBottomSheetTrigger(
            triggerBuilder: button,
            builder: (context) => SeedBottomSheet(
              title: 'Sheet',
              content: Builder(builder: content),
            ),
          ),
        );
        expect(find.text('as requested'), findsOneWidget);
      });

      testWidgets('there is no scope outside modal content', (tester) async {
        await tester.pumpWidget(
          host(
            Builder(
              builder: (context) =>
                  Text('${SeedModalScope.maybeOf(context) == null}'),
            ),
          ),
        );
        expect(find.text('true'), findsOneWidget);
      });
    });
  });
}
