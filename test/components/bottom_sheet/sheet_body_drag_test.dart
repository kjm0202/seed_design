import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';
import 'sheet_drag_timing.dart';

void main() {
  group('snap release from the body', () {
    Future<SeedSheetController> open(
      WidgetTester tester, {
      bool sequential = false,
      ValueChanged<int>? onRequest,
      SeedSheetReleaseResolver? resolveRelease,
    }) async {
      final controller = SeedSheetController(
        initialIndex: 2,
        onSnapRequest: onRequest,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        seedApp(
          SeedSnappingBottomSheet(
            controller: controller,
            dismissible: false,
            snapToSequentialPoint: sequential,
            resolveRelease: resolveRelease,
            snapPoints: const [
              SeedSheetSnapPoint.fraction(.6),
              SeedSheetSnapPoint.fraction(.4),
              SeedSheetSnapPoint.fraction(.4),
              SeedSheetSnapPoint.fraction(.8),
              SeedSheetSnapPoint.fraction(.2),
            ],
            sheet: const SeedBottomSheet(
              showCloseButton: false,
              content: SizedBox(height: 1200),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return controller;
    }

    Future<void> swipe(
      WidgetTester tester,
      double dy,
      int ms, {
      bool cancel = false,
    }) async {
      await pumpPastWebDragLock(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(SeedBottomSheet)),
      );
      final duration = Duration(milliseconds: ms);
      if (cancel) {
        await gesture.moveBy(Offset(0, dy / 2), timeStamp: duration ~/ 2);
        await gesture.moveBy(Offset(0, dy / 2), timeStamp: duration);
        await gesture.cancel(timeStamp: duration);
      } else {
        await gesture.moveBy(Offset(0, dy), timeStamp: duration);
        await gesture.up(timeStamp: duration);
      }
      await tester.pumpAndSettle();
    }

    testWidgets('one move selects physical stops in the original index space', (
      tester,
    ) async {
      final controller = await open(tester);
      await swipe(tester, -40, 100);
      expect(controller.index, 2);
      await swipe(tester, -50, 100);
      expect(controller.index, 0);
      await swipe(tester, -50, 20);
      expect(controller.index, 3);
      await swipe(tester, 50, 20);
      expect(controller.index, 4);
    });

    testWidgets(
      'sequential requests respect cancellation and owner rejection',
      (tester) async {
        final requests = <int>[];
        final controller = await open(
          tester,
          sequential: true,
          onRequest: requests.add,
        );
        await swipe(tester, -180, 50, cancel: true);
        expect(requests, isEmpty);
        await swipe(tester, -50, 20);
        expect(requests, [0]);
        expect(controller.index, 2);
        expect(
          tester.getSize(find.byType(SeedBottomSheet)).height,
          closeTo(240, .01),
        );
      },
    );

    testWidgets('a custom target takes precedence over a fast swipe', (
      tester,
    ) async {
      final controller = await open(
        tester,
        resolveRelease: (_) => const SeedSheetReleaseDecision.snap(4),
      );
      await swipe(tester, -50, 20);
      expect(controller.index, 4);
    });
  });

  for (final handleOnly in [false, true]) {
    testWidgets(
      'custom release selects a stop for a ${handleOnly ? "handle" : "body"} drag',
      (tester) async {
        final controller = SeedSheetController(initialIndex: 1);
        addTearDown(controller.dispose);
        final releases = <SeedSheetReleaseInfo>[];
        await tester.pumpWidget(
          seedApp(
            SeedSnappingBottomSheet(
              controller: controller,
              handleOnly: handleOnly,
              flingEnabled: false,
              resolveRelease: (info) {
                releases.add(info);
                return const SeedSheetReleaseDecision.snap(0);
              },
              sheet: const SeedBottomSheet(
                showHandle: true,
                showCloseButton: false,
                content: SizedBox(height: 1200),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await pumpPastWebDragLock(tester);
        final bounds = tester.getRect(find.byType(SeedBottomSheet));
        await tester.dragFrom(
          bounds.topCenter + Offset(0, handleOnly ? 8 : 100),
          const Offset(0, -100),
        );
        await tester.pumpAndSettle();
        expect(releases.single.index, 1);
        expect(releases.single.delta, greaterThan(0));
        expect(
          releases.single.offset,
          closeTo(300 + releases.single.delta, .001),
        );
        expect(releases.single.canceled, isFalse);
        expect(controller.index, 0);
        expect(
          tester.getSize(find.byType(SeedBottomSheet)).height,
          closeTo(60, .01),
        );
      },
    );
  }

  testWidgets('no-drag region retains taps and prevents resizing', (
    tester,
  ) async {
    var taps = 0;
    final releases = <SeedSheetReleaseInfo>[];
    await tester.pumpWidget(
      seedApp(
        SeedSnappingBottomSheet(
          initialSnapIndex: 1,
          resolveRelease: (info) {
            releases.add(info);
            return null;
          },
          sheet: SeedBottomSheet(
            showCloseButton: false,
            content: SeedBottomSheetNoDrag(
              child: GestureDetector(
                onTap: () => taps++,
                behavior: HitTestBehavior.opaque,
                child: const SizedBox(width: 300, height: 200),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await pumpPastWebDragLock(tester);
    final region = find.byType(SeedBottomSheetNoDrag);
    await tester.tap(region);
    await tester.drag(region, const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(releases, isEmpty);
    expect(tester.getSize(find.byType(SeedBottomSheet)).height, 300);
  });

  for (final menu in [false, true]) {
    final name = menu ? 'MenuSheet' : 'BottomSheet';
    final surface = find.byType(menu ? SeedMenuSheet : SeedBottomSheet);

    Future<void> open(
      WidgetTester tester, {
      bool enableDrag = true,
      bool isDismissible = true,
      bool? dragDismissible,
    }) async {
      await tester.pumpWidget(
        fontApp(
          Builder(
            builder: (context) => SeedButton(
              label: 'Open',
              onPressed: () {
                if (menu) {
                  showSeedMenuSheet<void>(
                    context: context,
                    enableDrag: enableDrag,
                    isDismissible: isDismissible,
                    showHandle: false,
                    closeOnSelect: false,
                    groups: [
                      SeedMenuGroupData(
                        items: List.generate(
                          30,
                          (index) => SeedMenuItemData(label: 'Item $index'),
                        ),
                      ),
                    ],
                  );
                } else {
                  showSeedBottomSheet<void>(
                    context: context,
                    enableDrag: enableDrag,
                    isDismissible: isDismissible,
                    dragDismissible: dragDismissible,
                    child: SeedBottomSheet(
                      title: 'Title',
                      content: Column(
                        children: List.generate(
                          30,
                          (index) => SizedBox(
                            height: 56,
                            width: double.infinity,
                            child: Text('Item $index'),
                          ),
                        ),
                      ),
                    ),
                  );
                }
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await pumpPastWebDragLock(tester);
    }

    final scrollView = find.descendant(
      of: surface,
      matching: find.byType(SingleChildScrollView),
    );
    ScrollPosition position(WidgetTester tester) => tester
        .state<ScrollableState>(
          find.descendant(of: scrollView, matching: find.byType(Scrollable)),
        )
        .position;

    testWidgets('$name follows a downward body drag from the top', (
      tester,
    ) async {
      // BottomSheet backdrop dismissal and drag dismissal are independent.
      await open(tester, isDismissible: menu);
      final rect = tester.getRect(surface);
      final start = tester.getCenter(find.text('Item 3'));
      final route = ModalRoute.of(tester.element(surface))!;
      final initialAlpha = route.barrierColor!.a;
      expect(position(tester).pixels, 0);
      expect(position(tester).maxScrollExtent, greaterThan(0));

      final gesture = await tester.startGesture(start);
      await gesture.moveBy(
        const Offset(0, 40),
        timeStamp: const Duration(milliseconds: 200),
      );
      await gesture.moveBy(
        const Offset(0, 25),
        timeStamp: const Duration(milliseconds: 450),
      );
      await tester.pump();
      expect(tester.getTopLeft(surface).dy, closeTo(rect.top + 65, .01));
      expect(position(tester).pixels, 0);
      expect(route.barrierColor!.a, lessThan(initialAlpha));
      await gesture.up(timeStamp: const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(tester.getRect(surface), rect);
      expect(route.barrierColor!.a, initialAlpha);

      await tester.timedDragFrom(
        start,
        Offset(0, rect.height * .32 + 20),
        const Duration(seconds: 2),
      );
      await tester.pumpAndSettle();
      expect(surface, findsNothing);
    });

    testWidgets('$name body keeps an upward or mid-scroll drag', (
      tester,
    ) async {
      await open(tester);
      final rect = tester.getRect(surface);
      final start = tester.getCenter(find.text('Item 3'));
      await tester.timedDragFrom(
        start,
        const Offset(0, -140),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(position(tester).pixels, greaterThan(0));
      expect(tester.getRect(surface), rect);

      // Keep this gesture in the scroll view even once it reaches the top.
      final gesture = await tester.startGesture(tester.getCenter(scrollView));
      await gesture.moveBy(
        const Offset(0, 200),
        timeStamp: const Duration(milliseconds: 200),
      );
      await gesture.moveBy(
        const Offset(0, 240),
        timeStamp: const Duration(milliseconds: 400),
      );
      await tester.pump();
      expect(position(tester).pixels, 0);
      expect(tester.getRect(surface), rect);
      await gesture.up(timeStamp: const Duration(milliseconds: 450));
      await tester.pumpAndSettle();
      expect(surface, findsOneWidget);
    });

    testWidgets('$name body swipe uses the release velocity rule', (
      tester,
    ) async {
      await open(tester);
      expect(tester.getSize(surface).height * .25, greaterThan(65));

      Future<void> swipe(Duration releaseTime) async {
        final gesture = await tester.startGesture(
          tester.getCenter(find.text('Item 3')),
        );
        await gesture.moveBy(
          const Offset(0, 40),
          timeStamp: const Duration(milliseconds: 25),
        );
        await gesture.moveBy(
          const Offset(0, 25),
          timeStamp: const Duration(milliseconds: 50),
        );
        await gesture.up(timeStamp: releaseTime);
        await tester.pumpAndSettle();
      }

      await swipe(const Duration(milliseconds: 400));
      expect(surface, findsOneWidget);
      await swipe(const Duration(milliseconds: 55));
      expect(surface, findsNothing);
    });

    testWidgets('$name body at mid-scroll cannot drag by mouse', (
      tester,
    ) async {
      await open(tester);
      position(tester).jumpTo(150);
      await tester.pumpAndSettle();
      final rect = tester.getRect(surface);
      final gesture = await tester.startGesture(
        tester.getCenter(scrollView),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveBy(
        const Offset(0, 50),
        timeStamp: const Duration(milliseconds: 100),
      );
      await gesture.moveBy(
        const Offset(0, 250),
        timeStamp: const Duration(milliseconds: 150),
      );
      await tester.pump();
      expect(tester.getRect(surface), rect);
      await gesture.up(timeStamp: const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(surface, findsOneWidget);
    });

    for (final disableSwipe in [true, false]) {
      testWidgets(
        '$name respects ${disableSwipe ? 'disabled swiping' : 'disabled drag dismissal'}',
        (tester) async {
          await open(
            tester,
            enableDrag: !disableSwipe,
            isDismissible: !menu || disableSwipe,
            dragDismissible: disableSwipe ? null : false,
          );
          final rect = tester.getRect(surface);
          final gesture = await tester.startGesture(
            tester.getCenter(find.text('Item 3')),
          );
          await gesture.moveBy(
            const Offset(0, 200),
            timeStamp: const Duration(milliseconds: 100),
          );
          await gesture.moveBy(
            const Offset(0, 50),
            timeStamp: const Duration(milliseconds: 200),
          );
          await tester.pump();
          expect(tester.getRect(surface), rect);
          await gesture.up(timeStamp: const Duration(milliseconds: 250));
          await tester.pumpAndSettle();
          expect(surface, findsOneWidget);
        },
      );
    }
  }

  group('Handle removal during a drag', () {
    for (final cancel in [false, true]) {
      testWidgets(
        'a late pointer ${cancel ? 'cancel' : 'up'} after removing the handle is ignored',
        (tester) async {
          var showHandle = true;
          late StateSetter update;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: StatefulBuilder(
                  builder: (_, setState) {
                    update = setState;
                    return Align(
                      alignment: Alignment.bottomCenter,
                      child: SeedBottomSheet(
                        content: const SizedBox(height: 180),
                        showHandle: showHandle,
                      ),
                    );
                  },
                ),
              ),
            ),
          );
          final surface = find.byType(SeedBottomSheet);
          final gesture = await tester.startGesture(
            tester.getRect(surface).topCenter + const Offset(0, 8),
          );
          await tester.pump();
          update(() => showHandle = false);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          if (cancel) {
            await gesture.cancel();
          } else {
            await gesture.up();
          }
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(surface, findsOneWidget);
        },
      );
    }
  });

  group('Drag release', () {
    for (final (description, distance, moveTime, pause, dismisses) in [
      ('short drag held for one second', 80.0, 80, 1000, false),
      ('short drag released immediately', 80.0, 80, 0, true),
      ('short slow drag', 80.0, 400, 0, false),
      ('long drag held for one second', 140.0, 80, 1000, true),
    ]) {
      testWidgets('ordinary BottomSheet: $description', (tester) async {
        var completions = 0;
        const header = ValueKey('sheet-header');
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: TargetPlatform.iOS),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    await showSeedBottomSheet<void>(
                      context: context,
                      child: const SeedBottomSheet(
                        expand: true,
                        maxHeight: 400,
                        showCloseButton: false,
                        header: SizedBox(key: header, height: 40, width: 200),
                        content: Text('Sheet body'),
                      ),
                    );
                    completions++;
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        await pumpPastWebDragLock(tester);
        final sheet = find.byType(SeedBottomSheet);
        final initialRect = tester.getRect(sheet);
        expect(initialRect.height, 400);
        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(header)),
        );
        final step = Duration(milliseconds: moveTime ~/ 4);
        for (var i = 1; i <= 4; i++) {
          await tester.pump(step);
          await gesture.moveBy(Offset(0, distance / 4), timeStamp: step * i);
        }
        await tester.pump();
        final draggedRect = tester.getRect(sheet);
        expect(draggedRect.top, greaterThan(initialRect.top));
        final hold = Duration(milliseconds: pause);
        if (hold > Duration.zero) {
          await tester.pump(hold);
          expect(tester.getRect(sheet), draggedRect);
        }
        expect(completions, 0);

        await gesture.up(timeStamp: step * 4 + hold);
        await tester.pumpAndSettle();
        expect(completions, dismisses ? 1 : 0);
        expect(sheet, dismisses ? findsNothing : findsOneWidget);
        if (!dismisses) expect(tester.getRect(sheet), initialRect);
      });
    }
  });
}
