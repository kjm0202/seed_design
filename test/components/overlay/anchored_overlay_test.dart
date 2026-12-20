import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

const _popup = Key('popup');

void main() {
  for (final sheet in [false, true]) {
    final surface = sheet ? 'bottom sheet' : 'side panel';
    testWidgets(
      'non-modal $surface and sibling popover respect opening order',
      (tester) async {
        final drawer = SeedOverlayController();
        final popup = SeedOverlayController();
        addTearDown(drawer.dispose);
        addTearDown(popup.dispose);
        final requests = <SeedOverlayDismissReason>[];
        var taps = 0;
        final action = TextButton(
          onPressed: () => taps++,
          child: const Text('Drawer action'),
        );
        await tester.pumpWidget(
          seedAppTopLeft(
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SeedPopoverTrigger(
                  controller: popup,
                  closeOnFocusOut: false,
                  onOpenChange: (open, reason) {
                    if (!open) requests.add(reason);
                  },
                  triggerBuilder: (_, _, _) => const Text('Anchor'),
                  builder: (_) => const SeedPopover(body: Text('Popup')),
                ),
                if (sheet)
                  SeedBottomSheetTrigger(
                    controller: drawer,
                    modal: false,
                    triggerBuilder: (_, _, _) => const Text('Sheet'),
                    builder: (_) => SeedBottomSheet(content: action),
                  )
                else
                  SeedSidePanelTrigger(
                    controller: drawer,
                    modal: false,
                    triggerBuilder: (_, _, _) => const Text('Panel'),
                    builder: (_) =>
                        SeedSidePanel(title: 'Details', body: action),
                  ),
              ],
            ),
          ),
        );

        Future<void> escape() async {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
        }

        popup.open();
        await tester.pumpAndSettle();
        drawer.open();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Drawer action'));
        await tester.pumpAndSettle();
        expect(taps, 1);
        expect(requests, isEmpty);
        expect(popup.isOpen, isTrue);
        expect(drawer.isOpen, isTrue);
        await escape();
        expect(drawer.reason, SeedOverlayDismissReason.escapeKey);
        expect(popup.isOpen, isTrue);
        await tester.tapAt(const Offset(12, 450));
        await tester.pumpAndSettle();
        expect(requests, [SeedOverlayDismissReason.outside]);
        expect(popup.isOpen, isFalse);

        drawer.open();
        await tester.pumpAndSettle();
        popup.open();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Drawer action'));
        await tester.pumpAndSettle();
        expect(taps, 2);
        expect(requests, List.filled(2, SeedOverlayDismissReason.outside));
        expect(popup.isOpen, isFalse);
        expect(drawer.isOpen, isTrue);
        popup.open();
        await tester.pumpAndSettle();
        await escape();
        expect(requests.last, SeedOverlayDismissReason.escapeKey);
        expect(requests, hasLength(3));
        expect(popup.isOpen, isFalse);
        expect(drawer.isOpen, isTrue);
        await escape();
        expect(drawer.reason, SeedOverlayDismissReason.escapeKey);
      },
    );
  }

  testWidgets('retained popover leaves no closed portal over adjacent inputs', (
    tester,
  ) async {
    final controller = SeedOverlayController();
    addTearDown(controller.dispose);
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    await tester.pumpWidget(
      seedAppCentered(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const TextField(),
            ValueListenableBuilder<bool>(
              valueListenable: visible,
              builder: (_, show, child) =>
                  Visibility.maintain(visible: show, child: child!),
              child: SeedPopoverTrigger(
                controller: controller,
                closeOnFocusOut: false,
                triggerBuilder: (_, _, _) => const Text('Trigger'),
                builder: (_) => const Material(
                  child: SizedBox(width: 220, child: TextField(key: _popup)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    void expectNoPortal() {
      final owner = tester.binding.renderViews.single.owner!.semanticsOwner!;
      void visit(SemanticsNode node) {
        if (node.traversalChildIdentifier != null) {
          expect(node.rect.isEmpty, isTrue, reason: node.toString());
        }
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(owner.rootSemanticsNode!);
    }

    final field = find.byKey(_popup, skipOffstage: false);
    final state = tester.state(field);
    expect(tester.getSize(field).width, 220);
    expectNoPortal();
    controller.open();
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(_popup), 'draft');
    controller.close();
    await tester.pumpAndSettle();
    expectNoPortal();
    expect(tester.state(field), same(state));
    controller.open();
    await tester.pumpAndSettle();
    expect(find.text('draft'), findsOneWidget);
    visible.value = false;
    await tester.pumpAndSettle();
    expect(controller.isOpen, isTrue);
    expectNoPortal();
    expect(tester.state(field), same(state));
    visible.value = true;
    await tester.pumpAndSettle();
    expect(find.text('draft'), findsOneWidget);
  });

  group('safe area and keyboard placement', () {
    for (final nested in [false, true]) {
      final layer = nested ? 'nested' : 'root';
      testWidgets(
        'consumed safe area and keyboard constrain the $layer overlay',
        (tester) async {
          tester.view.devicePixelRatio = 2;
          tester.view.physicalSize = const Size(800, 1200);
          tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
            bottom: 68,
          );
          addTearDown(tester.view.reset);
          final anchor = SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: SeedAnchoredOverlay(
                open: true,
                flip: false,
                overflowPadding: 8,
                triggerBuilder: (_, _, _) =>
                    const SizedBox(width: 40, height: 20),
                overlayBuilder: (_) =>
                    const SizedBox(key: _popup, width: 60, height: 800),
              ),
            ),
          );
          await tester.pumpWidget(
            MaterialApp(
              home: nested
                  ? Padding(
                      padding: const EdgeInsets.only(top: 80, bottom: 60),
                      child: Overlay(
                        initialEntries: [OverlayEntry(builder: (_) => anchor)],
                      ),
                    )
                  : Scaffold(body: anchor),
            ),
          );
          await tester.pumpAndSettle();
          // The nested layer ends at 540, already above the home indicator at 566.
          expect(
            tester.getBottomRight(find.byKey(_popup)).dy,
            nested ? 532 : 558,
          );
          tester.view.viewInsets = const FakeViewPadding(bottom: 240);
          tester.view.padding = FakeViewPadding.zero;
          await tester.pumpAndSettle();
          expect(tester.getBottomRight(find.byKey(_popup)).dy, 472);
        },
      );
    }
  });

  group('menu and popover transitions', () {
    for (final menu in [false, true]) {
      testWidgets(
        '${menu ? 'Menu' : 'Popover'} fades with the shared enter and exit curves',
        (tester) async {
          final controller = SeedOverlayController();
          addTearDown(controller.dispose);
          Widget trigger(BuildContext _, bool _, VoidCallback _) =>
              const SizedBox.square(dimension: 32);
          Widget popup(BuildContext _) =>
              const SizedBox.square(key: _popup, dimension: 64);
          await tester.pumpWidget(
            seedAppCentered(
              menu
                  ? SeedMenuTrigger(
                      controller: controller,
                      triggerBuilder: trigger,
                      builder: popup,
                    )
                  : SeedPopoverTrigger(
                      controller: controller,
                      triggerBuilder: trigger,
                      builder: popup,
                    ),
            ),
          );
          await tester.pumpAndSettle();
          double opacity() => tester
              .widget<FadeTransition>(
                find
                    .ancestor(
                      of: find.byKey(_popup),
                      matching: find.byType(FadeTransition),
                    )
                    .first,
              )
              .opacity
              .value;
          controller.open();
          await tester.pump();
          await tester.pump(SeedDuration.d3 ~/ 2);
          expect(opacity(), closeTo(SeedCurves.enter.transform(.5), .005));
          await tester.pumpAndSettle();
          controller.close();
          await tester.pump();
          await tester.pump(SeedDuration.d2 ~/ 2);
          expect(opacity(), closeTo(1 - SeedCurves.exit.transform(.5), .005));
          await tester.pumpAndSettle();
        },
      );
    }
  });
}
