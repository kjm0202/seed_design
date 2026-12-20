import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

Finder get _surface => find.byType(SeedBottomSheet);
Finder get _handle => find.descendant(
  of: _surface,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is AnimatedContainer && widget.constraints?.maxWidth == 36,
  ),
);

Widget _sheet({
  bool handleOnly = true,
  int initialIndex = 1,
  ValueChanged<int>? changed,
  ValueChanged<bool>? released,
  bool dismissible = true,
}) => seedApp(
  SeedSnappingBottomSheet(
    handleOnly: handleOnly,
    dismissible: dismissible,
    initialSnapIndex: initialIndex,
    flingEnabled: false,
    snapPoints: const [
      SeedSheetSnapPoint.pixels(200),
      SeedSheetSnapPoint.pixels(480),
    ],
    onSnapChanged: changed,
    onRelease: released,
    sheet: const SeedBottomSheet(
      showHandle: true,
      content: SizedBox(height: 800, width: double.infinity),
    ),
  ),
);

void main() {
  for (final (stop, delay) in [
    (1.0, const Duration(milliseconds: 140)),
    (1.0, Duration.zero),
    (.9, const Duration(milliseconds: 140)),
  ]) {
    testWidgets(
      'a full stop shares its web retry delay with the handle ($stop, $delay)',
      (tester) async {
        final controller = SeedSheetController(initialIndex: 1);
        addTearDown(controller.dispose);
        final releases = <bool>[];
        await tester.pumpWidget(
          seedApp(
            SeedBottomSheetTrigger(
              open: true,
              skipAnimation: true,
              snapController: controller,
              snapPoints: [
                const SeedSheetSnapPoint.fraction(.3),
                SeedSheetSnapPoint.fraction(stop),
              ],
              scrollLockTimeout: delay,
              onRelease: releases.add,
              triggerBuilder: (_, _, _) => const SizedBox(),
              builder: (_) => const SeedBottomSheet(
                showHandle: true,
                content: SizedBox(height: 1200, width: double.infinity),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 550));
        final scrollable = find.descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byType(Scrollable),
        );
        final scroll = tester.state<ScrollableState>(scrollable).position;
        final scrollDrag = await tester.startGesture(
          tester.getCenter(_surface),
        );
        await scrollDrag.moveBy(const Offset(0, -40));
        await scrollDrag.moveBy(const Offset(0, -80));
        await scrollDrag.up(timeStamp: const Duration(milliseconds: 300));
        await tester.pump();
        expect(scroll.pixels, greaterThan(0));
        scroll.jumpTo(0);
        await tester.pump();
        releases.clear();
        Future<void> pull() async {
          final gesture = await tester.startGesture(tester.getCenter(_handle));
          await gesture.moveBy(const Offset(0, 50));
          await gesture.moveBy(const Offset(0, 40));
          await gesture.up(timeStamp: const Duration(milliseconds: 110));
          await tester.pump();
        }

        if (kIsWeb && stop == 1 && delay > Duration.zero) {
          for (var i = 0; i < 2; i++) {
            await tester.pump(const Duration(milliseconds: 139));
            await pull();
            expect(releases, isEmpty);
            expect(controller.index, 1);
          }
          await tester.pump(delay);
        }
        await pull();
        await tester.pumpAndSettle();
        expect(releases, [true]);
        expect(controller.index, 0);
      },
    );
  }

  for (final body in [false, true]) {
    testWidgets(
      'a held ${body ? "body" : "handle"} drag continues after opening protection',
      (tester) async {
        final changes = <int>[];
        await tester.pumpWidget(
          _sheet(handleOnly: !body, changed: changes.add),
        );
        await tester.pump(const Duration(milliseconds: 400));
        final drag = await tester.startGesture(
          tester.getCenter(body ? _surface : _handle),
        );
        await drag.moveBy(const Offset(0, 30));
        await drag.moveBy(const Offset(0, 40));
        await tester.pump();
        final height = tester.getSize(_surface).height;
        if (kIsWeb) {
          expect(height, closeTo(480, .01));
        } else {
          expect(height, lessThan(480));
        }
        await tester.pump(const Duration(milliseconds: 150));
        await drag.moveBy(const Offset(0, 120));
        await tester.pump();
        expect(
          tester.getSize(_surface).height,
          closeTo(kIsWeb ? 290 : height - 120, .01),
        );
        await drag.up();
        await tester.pumpAndSettle();
        expect(changes, [0]);
        expect(tester.getSize(_surface).height, closeTo(200, .01));
      },
    );
  }

  testWidgets(
    'lifting after the lock cannot revive a protected pull at the lowest stop',
    (tester) async {
      final releases = <bool>[];
      await tester.pumpWidget(
        _sheet(handleOnly: false, initialIndex: 0, released: releases.add),
      );
      await tester.pump(const Duration(milliseconds: 400));
      final drag = await tester.startGesture(tester.getCenter(_surface));
      await drag.moveBy(const Offset(0, 30));
      await drag.moveBy(const Offset(0, 30));
      await tester.pump(const Duration(milliseconds: 150));
      await drag.up();
      await tester.pumpAndSettle();
      expect(releases, hasLength(kIsWeb ? 0 : 1));
      expect(tester.getSize(_surface).height, closeTo(200, .01));
    },
  );

  testWidgets(
    'returning to the last snap protects once without duplicate index changes',
    (tester) async {
      final changes = <int>[];
      final releases = <bool>[];
      Widget build(bool dismissible) => _sheet(
        changed: changes.add,
        released: releases.add,
        dismissible: dismissible,
      );
      await tester.pumpWidget(build(true));
      await tester.pump(const Duration(milliseconds: 550));
      final first = await tester.startGesture(tester.getCenter(_handle));
      await first.moveBy(const Offset(0, 50));
      await tester.pump(const Duration(milliseconds: 300));
      await first.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));
      expect(tester.getSize(_surface).height, closeTo(480, .01));
      expect(changes, isEmpty);
      expect(releases, [true]);

      final second = await tester.startGesture(tester.getCenter(_handle));
      await second.moveBy(const Offset(0, 160));
      await tester.pump();
      expect(tester.getSize(_surface).height, closeTo(kIsWeb ? 480 : 320, .01));
      await second.cancel();
      await tester.pumpWidget(build(false));
      await tester.pump(const Duration(milliseconds: 350));
      expect(releases, hasLength(kIsWeb ? 1 : 2));
      expect(changes, isEmpty);

      await tester.drag(_handle, const Offset(0, 180));
      await tester.pumpAndSettle();
      expect(changes, [0]);
    },
  );
}
