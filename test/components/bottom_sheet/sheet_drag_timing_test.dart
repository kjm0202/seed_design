import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design/src/components/overlay/seed_sheet_drag.dart';

import 'sheet_drag_timing.dart';

void main() {
  for (final handleOnly in [false, true]) {
    testWidgets(
      'a held sheet press can drag after opening (handleOnly=$handleOnly)',
      (tester) async {
        final progress = <double>[];
        final releases = <bool>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showSeedBottomSheet<void>(
                    context: context,
                    handleOnly: handleOnly,
                    skipAnimation: true,
                    onDrag: progress.add,
                    onRelease: releases.add,
                    child: const SeedBottomSheet(
                      showHandle: true,
                      content: SizedBox(height: 340),
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        final gesture = await tester.startGesture(tester.getCenter(handle));
        if (kIsWeb) {
          await gesture.moveBy(const Offset(0, 40));
          await tester.pump();
          expect(progress, isEmpty);
        }
        await tester.pump(const Duration(milliseconds: 150));
        await gesture.moveBy(const Offset(0, 30));
        await gesture.moveBy(const Offset(0, 150));
        expect(progress.last, greaterThan(.25));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(releases, [false]);
        expect(find.byType(SeedBottomSheet), findsNothing);
      },
    );
  }

  for (final disableRetry in [false, true]) {
    testWidgets(
      'body retries after a sheet reset respect the web delay (disabled=$disableRetry)',
      (tester) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        final progress = <double>[];
        final releases = <bool>[];
        final sheet = SeedBottomSheet(
          showHandle: true,
          scrollController: scroll,
          content: const SizedBox(height: 1200),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: disableRetry
                  ? SeedBottomSheetTrigger(
                      scrollLockTimeout: Duration.zero,
                      skipAnimation: true,
                      onDrag: progress.add,
                      onRelease: releases.add,
                      triggerBuilder: (_, open, toggle) => TextButton(
                        onPressed: toggle,
                        child: const Text('Open'),
                      ),
                      builder: (_) => sheet,
                    )
                  : Builder(
                      builder: (context) => TextButton(
                        onPressed: () => showSeedBottomSheet<void>(
                          context: context,
                          skipAnimation: true,
                          onDrag: progress.add,
                          onRelease: releases.add,
                          child: sheet,
                        ),
                        child: const Text('Open'),
                      ),
                    ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        final body = tester.getCenter(find.byType(SingleChildScrollView));
        final handleCenter = tester.getCenter(handle);

        Future<void> pull(Offset target) async {
          final gesture = await tester.startGesture(target);
          await gesture.moveBy(const Offset(0, 40));
          await gesture.moveBy(const Offset(0, 20));
          await gesture.up(timeStamp: const Duration(milliseconds: 400));
        }

        Future<void> scrollAndReturnToTop() async {
          scroll.jumpTo(160);
          await tester.pump();
          await pull(body);
          expect(scroll.offset, inExclusiveRange(0, 160));
          expect(progress, isEmpty);
          expect(releases, isEmpty);
          scroll.jumpTo(0);
          await tester.pump();
        }

        // Before the first reset there is no explicit CSS transform.
        await scrollAndReturnToTop();
        await pull(body);
        expect(progress, isNotEmpty);
        expect(releases, [true]);
        await tester.pumpAndSettle();
        progress.clear();
        releases.clear();

        await scrollAndReturnToTop();
        if (kIsWeb && !disableRetry) {
          // Both the body and the handle renew the same retry window.
          await tester.pump(const Duration(milliseconds: 99));
          await pull(body);
          await tester.pump(const Duration(milliseconds: 99));
          await pull(handleCenter);
          await tester.pump(const Duration(milliseconds: 99));
          await pull(body);
          expect(progress, isEmpty);
          expect(releases, isEmpty);
          await tester.pump(const Duration(milliseconds: 100));
        }
        await pull(body);
        expect(progress, isNotEmpty);
        expect(releases, [true]);
        await tester.pumpAndSettle();
      },
    );
  }

  testWidgets(
    'the opening guard leaves scrolling intact and never replays a released pull',
    (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final releases = <bool>[];
      final progress = <double>[];
      var opening = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SeedSheetDragDismiss(
              isOpening: () => opening,
              onDrag: progress.add,
              onRelease: releases.add,
              restoreAfterDismissRequest: true,
              onDismiss: () {},
              child: SizedBox(
                height: 400,
                child: Column(
                  children: [
                    const ColoredBox(
                      key: ValueKey('header'),
                      color: Colors.blue,
                      child: SizedBox(width: 200, height: 60),
                    ),
                    Expanded(
                      child: SeedSheetDragDismiss.scrollBody(
                        controller: scroll,
                        child: const SizedBox(width: 200, height: 900),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final body = find.byType(SingleChildScrollView);
      await tester.drag(body, const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(0));
      scroll.jumpTo(0);
      await tester.pump();
      final header = tester.getCenter(find.byKey(const ValueKey('header')));
      final early = await tester.startGesture(header);
      await early.moveBy(const Offset(0, 180));
      opening = false;
      await early.up();
      await tester.pumpAndSettle();
      expect(progress, isEmpty);
      expect(releases, isEmpty);

      opening = true;
      final held = await tester.startGesture(header);
      await held.moveBy(const Offset(0, 80));
      expect(progress, isEmpty);
      opening = false;
      await held.moveBy(const Offset(0, 30));
      expect(progress.last, closeTo(.275, .001));
      await held.cancel();
      await tester.pumpAndSettle();
      expect(releases, [true]);

      opening = true;
      final pull = await tester.startGesture(tester.getCenter(body));
      opening = false;
      await pull.moveBy(const Offset(0, 120));
      await pull.up();
      await tester.pumpAndSettle();
      expect(releases, [true, false]);
      expect(scroll.offset, 0);
    },
  );
}
