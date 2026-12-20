import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

Widget _trigger(BuildContext context, bool open, VoidCallback toggle) =>
    TextButton(onPressed: toggle, child: const Text('Open'));

void main() {
  for (final dismissible in [false, true]) {
    testWidgets('Popover handles taps on the parent Dialog scrim, '
        'dismissible=$dismissible', (tester) async {
      final popup = SeedOverlayController();
      var dialogTaps = 0;
      final dialogCloses = <SeedOverlayDismissReason>[];
      final popoverCloses = <SeedOverlayDismissReason>[];
      addTearDown(popup.dispose);
      await tester.pumpWidget(
        seedApp(
          SeedDialogTrigger(
            responsive: false,
            skipAnimation: true,
            triggerBuilder: _trigger,
            onOpenChange: (open, reason) {
              if (!open) dialogCloses.add(reason);
            },
            builder: (_) => SeedDialog(
              title: 'Parent dialog',
              content: SizedBox(
                width: 350,
                height: 160,
                child: Column(
                  children: [
                    SeedPopoverTrigger(
                      controller: popup,
                      side: SeedOverlaySide.top,
                      flip: false,
                      maxWidth: 180,
                      autoFocus: false,
                      closeOnFocusOut: false,
                      closeOnInteractOutside: dismissible,
                      onOpenChange: (open, reason) {
                        if (!open) popoverCloses.add(reason);
                      },
                      triggerBuilder: (_, _, toggle) => TextButton(
                        onPressed: toggle,
                        child: const Text('Pin popover'),
                      ),
                      builder: (_) => const SeedPopover(
                        titleText: 'Pinned content',
                        body: Text('Details'),
                      ),
                    ),
                    const Spacer(),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => dialogTaps++,
                        child: const Text('Dialog body action'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final surface = tester.getRect(
        find
            .descendant(
              of: find.byType(SeedDialog),
              matching: find.byType(Material),
            )
            .first,
      );
      final viewport = tester.getRect(find.byType(Scaffold));
      final scrimTaps = [
        Offset(surface.center.dx, (viewport.top + surface.top) / 2),
        Offset(surface.center.dx, (viewport.bottom + surface.bottom) / 2),
      ];
      for (final position in scrimTaps) {
        expect(surface.contains(position), isFalse);
        expect(viewport.contains(position), isTrue);
        if (!popup.isOpen) {
          await tester.tap(find.text('Pin popover'));
          await tester.pumpAndSettle();
        }
        final visiblePopover = tester.getRect(find.byType(SeedPopover));
        expect(visiblePopover.contains(position), isFalse);
        final pointer = await tester.startGesture(position);
        await tester.pump();
        expect(popup.isOpen, isTrue);
        await pointer.up();
        await tester.pumpAndSettle();
        expect(popup.isOpen, !dismissible);
        expect(dialogCloses, isEmpty);
        expect(find.text('Parent dialog'), findsOneWidget);
      }

      if (!dismissible) {
        final action = find.text('Dialog body action').hitTestable();
        expect(action, findsOneWidget);
        await tester.tap(action);
        expect(dialogTaps, 1);
        expect(popup.isOpen, isTrue);
        popup.close();
        await tester.pumpAndSettle();
      }
      expect(
        popoverCloses,
        dismissible
            ? List.filled(2, SeedOverlayDismissReason.outside)
            : isEmpty,
      );
      if (dismissible) {
        await tester.tap(find.text('Pin popover'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dialog body action'));
        await tester.pumpAndSettle();
        expect(dialogTaps, 1);
        expect(popup.isOpen, isFalse);
        expect(dialogCloses, isEmpty);
        expect(popoverCloses, List.filled(3, SeedOverlayDismissReason.outside));
      }
      await tester.tapAt(scrimTaps.first);
      await tester.pumpAndSettle();
      expect(dialogCloses, [SeedOverlayDismissReason.outside]);
    });
  }

  testWidgets('only a completed outside tap closes a Popover', (tester) async {
    final popup = SeedOverlayController();
    final reasons = <SeedOverlayDismissReason>[];
    var outsideTaps = 0;
    addTearDown(popup.dispose);
    await tester.pumpWidget(
      seedApp(
        Column(
          children: [
            SeedPopoverTrigger(
              controller: popup,
              autoFocus: false,
              closeOnFocusOut: false,
              triggerBuilder: _trigger,
              builder: (_) => const SeedPopover(
                titleText: 'Popover',
                body: Text('Details'),
              ),
              onOpenChange: (open, reason) {
                if (!open) reasons.add(reason);
              },
            ),
            const Spacer(),
            TextButton(
              onPressed: () => outsideTaps++,
              child: const Text('Outside button'),
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final outside = tester.getCenter(find.text('Outside button'));
    final canceled = await tester.startGesture(outside);
    await tester.pump();
    expect(popup.isOpen, isTrue);
    await canceled.cancel();
    expect(popup.isOpen, isTrue);

    final dragged = await tester.startGesture(outside);
    await dragged.moveBy(const Offset(0, -70));
    await dragged.moveBy(const Offset(0, 70));
    await dragged.up();
    await tester.pumpAndSettle();
    expect(popup.isOpen, isTrue);
    expect(reasons, isEmpty);
    expect(outsideTaps, 0);

    final tapped = await tester.startGesture(outside);
    await tester.pump();
    expect(popup.isOpen, isTrue);
    await tapped.up();
    await tester.pumpAndSettle();
    expect(popup.isOpen, isFalse);
    expect(reasons, [SeedOverlayDismissReason.outside]);
    expect(outsideTaps, 1);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final mouse = await tester.startGesture(
      outside,
      kind: PointerDeviceKind.mouse,
    );
    expect(popup.isOpen, isTrue);
    await mouse.up();
    await tester.pumpAndSettle();
    expect(popup.isOpen, isFalse);
    expect(reasons, List.filled(2, SeedOverlayDismissReason.outside));
    expect(outsideTaps, 2);
  });
}
