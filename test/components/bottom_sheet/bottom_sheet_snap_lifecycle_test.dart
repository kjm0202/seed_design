import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

void main() {
  const small = SeedSheetSnapPoint.fraction(.1);
  const medium = SeedSheetSnapPoint.fraction(.5);
  const large = SeedSheetSnapPoint.fraction(.9);
  const surface = SeedBottomSheet(
    content: Text('Sheet body'),
    showCloseButton: false,
  );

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
    expect(fades, [.5]);
    expect(opacity, .5);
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
    expect(
      tester.widget<AnimatedModalBarrier>(barrier).color.value!.a,
      closeTo(barrierColor.a * (.4 - .01) / (.8 - .01), .001),
    );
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
