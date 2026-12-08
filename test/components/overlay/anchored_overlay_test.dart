import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

const _popup = Key('popup');

void main() {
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
