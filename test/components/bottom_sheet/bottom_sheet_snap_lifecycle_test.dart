import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

class _CustomStop extends SeedSheetSnapPoint {
  const _CustomStop() : super.fraction(.5);

  @override
  double resolve(double height) => super.resolve(height) / 2;
}

void main() {
  const small = SeedSheetSnapPoint.fraction(.1);
  const medium = SeedSheetSnapPoint.fraction(.5);
  const large = SeedSheetSnapPoint.fraction(.9);
  const surface = SeedBottomSheet(
    content: Text('Sheet body'),
    showCloseButton: false,
  );

  testWidgets('snap layout honors a consumer override of resolve(height)', (
    tester,
  ) async {
    final settled = <double>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SeedSnappingBottomSheet(
            sheet: surface,
            snapPoints: const [_CustomStop(), medium],
            onSnapChange: (_, height) => settled.add(height),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(settled, [150.0]);
  });

  for (final handleOnly in [false, true]) {
    testWidgets(
      'snap callbacks follow rendered height and skip interrupted stops ($handleOnly)',
      (tester) async {
        final controller = SeedSheetController();
        addTearDown(controller.dispose);
        final active = <(int, double)>[];
        final settled = <(int, double)>[];
        final heights = <double>[];
        final fades = <double>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SeedSnappingBottomSheet(
                sheet: surface,
                controller: controller,
                handleOnly: handleOnly,
                snapPoints: const [medium, large, small],
                fadeFromIndex: 1,
                onActiveSnapChange: (i, h) => active.add((i, h)),
                onSnapChange: (i, h) => settled.add((i, h)),
                onPositionChange: heights.add,
                onFadeChanged: fades.add,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(active, [(0, 300.0)]);
        expect(settled, active);
        expect(heights, [300.0]);
        expect(fades, [0]);
        controller.snapTo(1);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        expect(active.last, (1, 540.0));
        expect(heights.last, inExclusiveRange(300, 540));
        expect(fades.last, closeTo((heights.last - 300) / 240, .001));
        controller.snapTo(2);
        await tester.pumpAndSettle();
        expect(heights.last, closeTo(60, .01));
        expect(active.last, (2, 60.0));
        expect(settled, [(0, 300.0), (2, 60.0)]);
        expect(fades.last, 0);
      },
    );

    testWidgets(
      'fit stop measures changing content once and applies both limits ($handleOnly)',
      (tester) async {
        final height = ValueNotifier(40.0);
        addTearDown(height.dispose);
        final active = <int>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SeedSnappingBottomSheet(
                handleOnly: handleOnly,
                snapPoints: const [
                  SeedSheetSnapPoint.fit(
                    min: SeedSheetSnapPoint.pixels(160),
                    max: medium,
                  ),
                  large,
                ],
                onActiveSnapChange: (i, h) => active.add(i),
                sheet: SeedBottomSheet(
                  showCloseButton: false,
                  header: const SizedBox(height: 40),
                  footer: const SizedBox(height: 20),
                  content: ValueListenableBuilder(
                    valueListenable: height,
                    builder: (_, h, _) => SizedBox(height: h),
                  ),
                ),
              ),
            ),
          ),
        );
        for (final (body, expected) in [
          (40.0, 160),
          (150.0, 238),
          (400.0, 300),
          (42.0, 160),
        ]) {
          height.value = body;
          await tester.pumpAndSettle();
          expect(
            tester.getSize(find.byType(SeedBottomSheet)).height,
            closeTo(expected, .01),
          );
          expect(tester.binding.hasScheduledFrame, isFalse);
        }
        expect(active, [0]);
      },
    );
  }

  testWidgets('route reports visible heights through entrance and exit', (
    tester,
  ) async {
    final positions = <double>[];
    final settled = <double>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showSeedBottomSheet<void>(
                context: context,
                snapPoints: const [medium, large],
                snapContentHeightFraction: 1,
                onPositionChange: positions.add,
                onSnapChange: (_, h) => settled.add(h),
                child: surface,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(positions.last, inExclusiveRange(0, 300));
    expect(settled, isEmpty);
    await tester.pumpAndSettle();
    expect(positions.last, 300);
    expect(settled, [300.0]);
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(positions.last, inExclusiveRange(0, 300));
    await tester.pumpAndSettle();
    expect(settled, [300.0]);
    expect(positions.last, 0);
  });

  testWidgets('replaced controller reports the new stop after layout', (
    tester,
  ) async {
    final first = SeedSheetController();
    final second = SeedSheetController(initialIndex: 1);
    final third = SeedSheetController(initialIndex: 2);
    final fourth = SeedSheetController();
    final sameStop = SeedSheetController();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    addTearDown(third.dispose);
    addTearDown(fourth.dispose);
    addTearDown(sameStop.dispose);
    var controller = first;
    var points = const [small, medium];
    var displayed = 0;
    final changes = <(int, SchedulerPhase)>[];
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return Column(
                children: [
                  Text('Selected $displayed'),
                  Expanded(
                    child: SeedSnappingBottomSheet(
                      sheet: surface,
                      snapPoints: points,
                      controller: controller,
                      onSnapChanged: (index) {
                        changes.add((index, tester.binding.schedulerPhase));
                        setState(() => displayed = index);
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    expect(changes, isEmpty);

    update(() => controller = second);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(changes, [(1, SchedulerPhase.postFrameCallbacks)]);
    expect(find.text('Selected 1'), findsOneWidget);

    update(() {
      controller = third;
      points = const [small, medium, large];
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(changes, [
      (1, SchedulerPhase.postFrameCallbacks),
      (2, SchedulerPhase.postFrameCallbacks),
    ]);
    expect(find.text('Selected 2'), findsOneWidget);
    expect(third.index, 2);
    final scrollable = tester.widget<DraggableScrollableSheet>(
      find.byType(DraggableScrollableSheet),
    );
    expect(scrollable.controller!.size, closeTo(.9, .001));

    first.snapTo(1);
    second.snapTo(0);
    await tester.pumpAndSettle();
    expect(changes, hasLength(2));
    expect(third.index, 2);

    update(() {
      controller = fourth;
      points = const [medium];
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(changes, [
      (1, SchedulerPhase.postFrameCallbacks),
      (2, SchedulerPhase.postFrameCallbacks),
      (0, SchedulerPhase.postFrameCallbacks),
    ]);
    expect(scrollable.controller!.size, closeTo(.5, .001));

    update(() => controller = sameStop);
    await tester.pumpAndSettle();
    expect(changes, hasLength(3));
  });

  testWidgets('same fade leaves the parent and frame scheduler idle', (
    tester,
  ) async {
    final controller = SeedSheetController(initialIndex: 1);
    addTearDown(controller.dispose);
    var builds = 0;
    var opacity = -1.0;
    final fades = <double>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              builds++;
              return SeedSnappingBottomSheet(
                sheet: surface,
                snapPoints: const [small, medium, large],
                controller: controller,
                fadeFromIndex: 2,
                onFadeChanged: (value) {
                  fades.add(value);
                  setState(() => opacity = value);
                },
              );
            },
          ),
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(fades, [0]);
    expect(opacity, 0);
    expect(builds, 2);
    expect(tester.binding.hasScheduledFrame, isFalse);

    controller.snapTo(2);
    await tester.pumpAndSettle();
    expect(fades.last, 1);
    final reportsAtLastStop = fades.length;
    controller.snapTo(2);
    await tester.pumpAndSettle();
    expect(fades, hasLength(reportsAtLastStop));
    controller.snapTo(0);
    await tester.pumpAndSettle();
    expect(fades.last, 0);
    for (var i = 1; i < fades.length; i++) {
      expect(fades[i], isNot(fades[i - 1]));
    }
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  for (final fraction in [.005, .01]) {
    testWidgets('snap route accepts a height fraction of $fraction', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 640);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showSeedBottomSheet<void>(
                  context: context,
                  snapContentHeightFraction: fraction,
                  snapPoints: const [medium],
                  skipAnimation: true,
                  child: surface,
                ),
                child: const Text('Open sheet'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open sheet'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final sheet = find.byType(SeedBottomSheet);
      expect(sheet, findsOneWidget);
      expect(tester.getSize(sheet).height, closeTo(640 * fraction, .001));
    });
  }

  testWidgets('empty snap list recovers while the sheet stays mounted', (
    tester,
  ) async {
    final controller = SeedSheetController();
    addTearDown(controller.dispose);
    var points = const [medium];
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return SeedSnappingBottomSheet(
                sheet: surface,
                snapPoints: points,
                controller: controller,
              );
            },
          ),
        ),
      ),
    );
    final sheet = find.byType(SeedBottomSheet);
    final state = tester.state(sheet);
    double extent() => tester
        .widget<DraggableScrollableSheet>(find.byType(DraggableScrollableSheet))
        .controller!
        .size;
    expect(extent(), .5);

    update(() => points = const []);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.state(sheet), same(state));
    expect(extent(), closeTo(.1, .001));
    controller.snapTo(2);
    await tester.pumpAndSettle();
    expect(extent(), closeTo(.9, .001));

    update(() => points = const [medium]);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.state(sheet), same(state));
    expect(extent(), closeTo(.5, .001));
    expect(controller.index, 0);
  });

  testWidgets('route opens with empty snap points and can still snap', (
    tester,
  ) async {
    final controller = SeedSheetController(initialIndex: 1);
    const barrierColor = Color(0x99000000);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showSeedBottomSheet<void>(
                context: context,
                snapPoints: const [],
                snapController: controller,
                barrierColor: barrierColor,
                skipAnimation: true,
                child: surface,
              ),
              child: const Text('Open sheet'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(SeedBottomSheet), findsOneWidget);
    final modal = tester.widget<SeedSnappingBottomSheet>(
      find.byType(SeedSnappingBottomSheet),
    );
    expect(modal.fadeFromIndex, 2);
    final barrier = find.byType(AnimatedModalBarrier);
    // The middle point is the last transparent stop before index 2.
    final route = ModalRoute.of(tester.element(find.byType(SeedBottomSheet)))!;
    expect(route.barrierColor?.a, 0);
    expect(barrier, findsNothing);
    controller.snapTo(2);
    await tester.pumpAndSettle();
    final scrollable = tester.widget<DraggableScrollableSheet>(
      find.byType(DraggableScrollableSheet),
    );
    expect(scrollable.controller!.size, closeTo(.8, .001));
    expect(
      tester.widget<AnimatedModalBarrier>(barrier).color.value!.a,
      closeTo(barrierColor.a, .001),
    );
  });
}
