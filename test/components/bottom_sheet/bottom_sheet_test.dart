import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart' show PointerDeviceKind, kPressTimeout;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design/src/components/overlay/seed_sheet_viewport.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';
import 'sheet_drag_timing.dart';

Finder get surface => find.descendant(
  of: find.byType(SeedBottomSheet),
  matching: find.byWidgetPredicate(
    (widget) => widget is Material && widget.clipBehavior == Clip.antiAlias,
  ),
);

Finder get closeButton => find.descendant(
  of: find.byType(SeedBottomSheet),
  matching: find.byWidgetPredicate(
    (widget) => widget is SeedPressable && widget.semanticsLabel == '닫기',
  ),
);

Future<void> mount(
  WidgetTester tester,
  SeedBottomSheet sheet, {
  Size size = const Size(360, 800),
  EdgeInsets padding = EdgeInsets.zero,
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  final seed = SeedThemeData.light(fontFamily: seedTestFontFamily);
  await tester.pumpWidget(
    MaterialApp(
      supportedLocales: const [Locale('en'), Locale('ko')],
      locale: const Locale('ko'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: seed.toThemeData(),
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          padding: padding,
          viewPadding: padding,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: KeyedSubtree(key: UniqueKey(), child: sheet),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> openSheet(
  WidgetTester tester, {
  Widget? sheet,
  bool isDismissible = true,
  bool enableDrag = true,
  bool disableAnimations = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      supportedLocales: const [Locale('en'), Locale('ko')],
      locale: const Locale('ko'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: SeedThemeData.light(fontFamily: seedTestFontFamily).toThemeData(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: disableAnimations),
        child: child!,
      ),
      home: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showSeedBottomSheet<void>(
              context: context,
              isDismissible: isDismissible,
              enableDrag: enableDrag,
              child:
                  sheet ??
                  const SeedBottomSheet(
                    title: '제목',
                    content: SizedBox(height: 200),
                  ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

// React bottom-sheet.css:28-45 sets max-height 90%; :64-86 the title and
// description keep their font tokens; :88-130 body alone scrolls ordinarily
// and footer remains a separate fixed region.
const _description =
    'md 이상에서는 Side Panel, sm 이하에서는 Bottom Sheet로 표시됩니다. '
    '뷰포트를 줄여서 자동 전환을 확인해보세요.';

Future<void> frames(WidgetTester tester, {int count = 400}) async {
  await tester.pump();
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 1));
  }
}

Future<void> openSnappingSheet(
  WidgetTester tester,
  SeedSheetController controller,
  List<int> changes, {
  List<double> points = const [.75, .25, .75],
  bool handleOnly = false,
}) async {
  await tester.pumpWidget(
    scaledApp(
      SeedBottomSheetTrigger(
        snapController: controller,
        snapPoints: [
          for (final point in points) SeedSheetSnapPoint.fraction(point),
        ],
        onSnapChanged: changes.add,
        handleOnly: handleOnly,
        triggerBuilder: (_, open, toggle) =>
            TextButton(onPressed: toggle, child: const Text('Open')),
        builder: (_) => const SeedBottomSheet(
          title: 'Sheet',
          showHandle: true,
          content: SizedBox(height: 1000, child: Text('Scroll body')),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

Finder get sheetHandle => find
    .descendant(
      of: find.byType(SeedSnappingBottomSheet),
      matching: find.byWidgetPredicate(
        (widget) => widget is GestureDetector && widget.onTap != null,
      ),
    )
    .first;

Future<void> mountInViewport(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(900, 700),
  EdgeInsets padding = EdgeInsets.zero,
  bool dark = false,
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  final theme = dark
      ? SeedThemeData.dark(fontFamily: seedTestFontFamily)
      : SeedThemeData.light(fontFamily: seedTestFontFamily);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('ko'),
      supportedLocales: const [Locale('en'), Locale('ko')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: theme.toThemeData(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: padding,
          viewPadding: padding,
          textScaler: TextScaler.linear(scale),
        ),
        child: child!,
      ),
      home: Scaffold(body: child),
    ),
  );
  await tester.pumpAndSettle();
}

final menuGroups = [
  SeedMenuGroupData(
    items: [
      SeedMenuItemData(
        label: '끌어올리기',
        prefixIcon: const Icon(Icons.arrow_upward),
      ),
      SeedMenuItemData(
        label: '숨기기',
        prefixIcon: const Icon(Icons.visibility_off),
      ),
      SeedMenuItemData(label: '삭제하기', isDestructive: true),
    ],
  ),
];

Future<void> _openPixelSnappingSheet(
  WidgetTester tester, {
  double min = 240,
  bool handleOnly = false,
  bool dismissible = true,
  int index = 0,
}) async {
  await tester.pumpWidget(
    seedApp(
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showSeedBottomSheet<void>(
            context: context,
            snapPoints: [
              SeedSheetSnapPoint.pixels(min),
              const SeedSheetSnapPoint.pixels(480),
            ],
            initialSnapIndex: index,
            snapContentHeightFraction: 1,
            handleOnly: handleOnly,
            dragDismissible: dismissible,
            child: SeedBottomSheet(
              showHandle: handleOnly,
              showCloseButton: false,
              content: const SizedBox(height: 1800, width: double.infinity),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  await pumpPastWebDragLock(tester);
}

Finder get _bottomSheet => find.byType(SeedBottomSheet);
Offset _snapDragStart(WidgetTester tester, {bool handle = false}) =>
    tester.getRect(_bottomSheet).topCenter +
    Offset(handle ? 0 : -60, handle ? 10 : 42);

Widget _sheetLauncher(void Function(BuildContext) open) => seedApp(
  Builder(
    builder: (context) => TextButton(
      onPressed: () => open(context),
      child: const Text('Open sheet'),
    ),
  ),
);

void main() {
  if (!kIsWeb) setUpAll(loadSeedTestFonts);

  testWidgets('final snap keeps a capped sheet footer fully tappable', (
    tester,
  ) async {
    var pressed = false;
    await tester.pumpWidget(
      _sheetLauncher(
        (context) => showSeedBottomSheet<void>(
          context: context,
          snapPoints: const [SeedSheetSnapPoint.fraction(1)],
          child: SeedBottomSheet(
            maxHeight: 160,
            content: const SizedBox(height: 1000),
            footer: SizedBox(
              height: 48,
              child: TextButton(
                onPressed: () => pressed = true,
                child: const Text('Confirm'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    expect(tester.getSize(surface).height, closeTo(160, .01));
    expect(
      tester.getBottomLeft(find.byType(TextButton).last).dy,
      closeTo(tester.getBottomLeft(surface).dy - 16, .01),
    );
    await tester.tap(find.text('Confirm'));
    expect(pressed, isTrue);
    expect(find.byType(SeedScrollFog), findsNothing);
  });

  testWidgets('description can stand alone with an explicit dialog name', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    await mount(
      tester,
      const SeedBottomSheet(
        semanticsLabel: 'Review',
        description: 'Check these details',
        content: Text('Body'),
      ),
    );
    expect(find.text('Check these details'), findsOneWidget);
    expect(find.bySemanticsLabel('Review'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text('Check these details')).dy,
      lessThan(tester.getTopLeft(find.text('Body')).dy),
    );
  });

  testWidgets('Android back dismisses even with outside and drag disabled', (
    tester,
  ) async {
    await openSheet(tester, isDismissible: false, enableDrag: false);
    await tester.tapAt(const Offset(1, 1));
    await tester.pumpAndSettle();
    expect(surface, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(surface, findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  for (final fraction in [null, .7]) {
    testWidgets(
      'ordinary trigger uses closed height and respects cap $fraction',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(400, 800);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          seedApp(
            SeedBottomSheetTrigger(
              triggerBuilder: (_, _, open) =>
                  TextButton(onPressed: open, child: const Text('Open')),
              builder: (_) => SeedBottomSheet(
                maxHeightFraction: fraction,
                content: const SizedBox(height: 1200, child: TextField()),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.showKeyboard(find.byType(TextField));
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        expect(tester.getSize(surface).height, fraction == null ? 474 : 350);
        expect(tester.getBottomLeft(surface).dy, 500);
      },
    );
  }

  testWidgets(
    'fixed ordinary height stays continuous when IME covers the sheet',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _sheetLauncher(
          (context) => showSeedBottomSheet<void>(
            context: context,
            fixed: true,
            child: const SeedBottomSheet(
              content: SizedBox(height: 300, child: TextField()),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open sheet'));
      await tester.pumpAndSettle();
      await tester.showKeyboard(find.byType(TextField));
      for (final inset in [299.0, 300.0, 301.0, 800.0, 0.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: inset);
        await tester.pumpAndSettle();
        expect(
          tester.getSize(surface).height,
          inset == 0
              ? 300
              : inset == 800
              ? 0
              : 44,
        );
      }
    },
  );

  testWidgets('disabled snap drags preserve scrolling, handle taps and close', (
    tester,
  ) async {
    final controller = SeedSheetController();
    addTearDown(controller.dispose);
    var taps = 0;
    await tester.pumpWidget(
      _sheetLauncher(
        (context) => showSeedBottomSheet<void>(
          context: context,
          enableDrag: false,
          dragDismissible: true,
          snapController: controller,
          snapContentHeightFraction: 1,
          snapPoints: const [
            SeedSheetSnapPoint.pixels(240),
            SeedSheetSnapPoint.pixels(480),
          ],
          onDrag: (_) => fail('Disabled sheet reported drag progress'),
          onRelease: (_) => fail('Disabled sheet reported a release'),
          child: SeedBottomSheet(
            showHandle: true,
            showCloseButton: true,
            onHandleTap: () => taps++,
            onHandleDrag: (_) => fail('Disabled handle reported a drag'),
            onHandleDragEnd: () => fail('Disabled handle ended a drag'),
            content: const SizedBox(height: 1200, width: double.infinity),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    await pumpPastWebDragLock(tester);
    final origin = tester.getRect(_bottomSheet);
    final grip = tester.getCenter(handle);
    final body = origin.center;
    final scroll = tester
        .widget<SeedBottomSheet>(_bottomSheet)
        .scrollController!;
    for (final start in [grip, body]) {
      for (final dy in [140.0, -180.0]) {
        await tester.dragFrom(start, Offset(0, dy));
        await tester.pumpAndSettle();
        expect(tester.getRect(_bottomSheet), origin);
        expect(controller.index, 0);
      }
    }
    expect(scroll.offset, greaterThan(0));
    expect(taps, 0);
    await tester.tapAt(grip);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(controller.index, 1);
    expect(tester.getSize(_bottomSheet).height, closeTo(480, .01));
    controller.snapTo(0);
    await tester.pumpAndSettle();
    expect(tester.getRect(_bottomSheet), origin);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(_bottomSheet, findsNothing);
  });

  testWidgets('disabling a held handle restores the selected stop', (
    tester,
  ) async {
    final controller = SeedSheetController();
    addTearDown(controller.dispose);
    Future<void> render(bool enabled) => tester.pumpWidget(
      seedApp(
        SeedSnappingBottomSheet(
          controller: controller,
          enableDrag: enabled,
          handleOnly: true,
          snapPoints: const [
            SeedSheetSnapPoint.pixels(240),
            SeedSheetSnapPoint.pixels(480),
          ],
          sheet: const SeedBottomSheet(
            showHandle: true,
            content: SizedBox(height: 1200),
          ),
        ),
      ),
    );
    await render(true);
    await tester.pumpAndSettle();
    await pumpPastWebDragLock(tester);
    final drag = await tester.startGesture(tester.getCenter(handle));
    await drag.moveBy(const Offset(0, -30));
    await drag.moveBy(const Offset(0, -150));
    await tester.pump();
    expect(tester.getSize(_bottomSheet).height, greaterThan(240));
    await render(false);
    await drag.up();
    await tester.pumpAndSettle();
    expect(controller.index, 0);
    expect(tester.getSize(_bottomSheet).height, closeTo(240, .01));
    await tester.drag(handle, const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(controller.index, 0);
    await render(true);
    await tester.pumpAndSettle();
    await pumpPastWebDragLock(tester);
    await tester.drag(handle, const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(controller.index, 1);
  });

  for (final snapping in [false, true]) {
    final kind = snapping ? 'snapping' : 'ordinary';

    Future<void> startOpening(
      WidgetTester tester,
      List<double> progress,
    ) async {
      await tester.pumpWidget(
        _sheetLauncher(
          (context) => showSeedBottomSheet<void>(
            context: context,
            handleOnly: true,
            onDrag: progress.add,
            snapPoints: snapping
                ? const [SeedSheetSnapPoint.pixels(300)]
                : null,
            child: const SeedBottomSheet(
              showHandle: true,
              content: SizedBox(height: 300),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open sheet'));
      await tester.pump();
    }

    testWidgets('$kind sheet guards the first 500 ms only on web', (
      tester,
    ) async {
      Future<void> pull() async {
        final gesture = await tester.startGesture(tester.getCenter(handle));
        await gesture.moveBy(const Offset(0, 40));
        await gesture.moveBy(const Offset(0, 120));
        await gesture.up();
      }

      final progress = <double>[];
      await startOpening(tester, progress);
      await tester.pump(const Duration(milliseconds: 499));
      await pull();
      if (kIsWeb) {
        expect(progress, isEmpty);
        await tester.pump(const Duration(milliseconds: 1));
        expect(surface, findsOneWidget);
        await pull();
      }
      expect(progress.last, greaterThan(0));
      await tester.pumpAndSettle();
    });

    testWidgets('removing the $kind sheet cancels its opening timer', (
      tester,
    ) async {
      await startOpening(tester, []);
      expect(surface, findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(surface, findsNothing);
      // Leave the clock at opening time so a leaked timer fails the binding's
      // pending-timer check at the end of the test.
    });
  }

  testWidgets('canceling an accepted pull restores the ordinary backdrop', (
    tester,
  ) async {
    final progress = <double>[];
    final releases = <bool>[];
    await tester.pumpWidget(
      _sheetLauncher(
        (context) => showSeedBottomSheet<void>(
          context: context,
          handleOnly: true,
          onDrag: progress.add,
          onRelease: releases.add,
          child: const SeedBottomSheet(
            showHandle: true,
            content: SizedBox(height: 250),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    final origin = tester.getRect(surface);
    await tester.pump(const Duration(milliseconds: 500));
    final drag = await tester.startGesture(tester.getCenter(handle));
    await drag.moveBy(const Offset(0, 30));
    await drag.moveBy(const Offset(0, 160));
    await tester.pump();
    expect(progress.last, greaterThan(.5));
    await drag.cancel();
    await tester.pumpAndSettle();
    expect(releases, [true]);
    expect(tester.getRect(surface), origin);
  });

  testWidgets('ordinary drag honors a route pop veto', (tester) async {
    final releases = <bool>[];
    await tester.pumpWidget(
      _sheetLauncher(
        (context) => showSeedBottomSheet<void>(
          context: context,
          onRelease: releases.add,
          child: const SeedBottomSheet(
            title: 'Veto',
            content: PopScope<void>(
              canPop: false,
              child: SizedBox(height: 250),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    final origin = tester.getRect(surface);
    await tester.drag(find.text('Veto'), const Offset(0, 180));
    await tester.pumpAndSettle();
    expect(releases, [true]);
    expect(tester.getRect(surface), origin);
  });

  testWidgets('last snap guards immediate handle pulls only on web', (
    tester,
  ) async {
    final controller = SeedSheetController();
    addTearDown(controller.dispose);
    final releases = <SeedSheetReleaseInfo>[];
    await tester.pumpWidget(
      _sheetLauncher(
        (context) => showSeedBottomSheet<void>(
          context: context,
          handleOnly: true,
          snapContentHeightFraction: 1,
          snapController: controller,
          resolveRelease: (info) {
            releases.add(info);
            return null;
          },
          snapPoints: const [
            SeedSheetSnapPoint.pixels(200),
            SeedSheetSnapPoint.pixels(480),
          ],
          child: const SeedBottomSheet(
            showHandle: true,
            content: SizedBox(height: 700),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));
    controller.snapTo(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await gesture.moveBy(const Offset(0, 160));
    await tester.pump();
    expect(tester.getSize(surface).height, closeTo(kIsWeb ? 480 : 320, .01));
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(releases, hasLength(kIsWeb ? 0 : 1));
    if (!kIsWeb) expect(releases.single.canceled, isTrue);
    expect(controller.index, 1);
    expect(tester.getSize(surface).height, closeTo(480, .01));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.drag(handle, const Offset(0, 180));
    await tester.pumpAndSettle();
    expect(controller.index, 0);
    expect(releases.last.canceled, isFalse);
  });

  for (final onlyHandle in [true, false]) {
    testWidgets(
      'vetoed snap dismissal restores position and opacity ($onlyHandle)',
      (tester) async {
        final positions = <double>[];
        final results = <bool>[];
        final releases = <bool>[];
        final progress = <double>[];
        await tester.pumpWidget(
          _sheetLauncher(
            (context) => showSeedBottomSheet<void>(
              context: context,
              handleOnly: onlyHandle,
              snapContentHeightFraction: 1,
              onPositionChange: positions.add,
              fadeFromIndex: 0,
              onDrag: progress.add,
              onRelease: releases.add,
              snapPoints: const [
                SeedSheetSnapPoint.pixels(200),
                SeedSheetSnapPoint.pixels(480),
              ],
              child: SeedBottomSheet(
                showHandle: true,
                content: PopScope<void>(
                  canPop: false,
                  onPopInvokedWithResult: (didPop, _) => results.add(didPop),
                  child: const SizedBox(height: 800),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open sheet'));
        await tester.pumpAndSettle();
        final route = ModalRoute.of(tester.element(surface))!;
        final alpha = route.barrierColor!.a;
        final origin = tester.getRect(surface);
        await tester.pump(const Duration(milliseconds: 500));
        final gesture = await tester.startGesture(tester.getCenter(handle));
        await gesture.moveBy(const Offset(0, 80));
        await tester.pumpAndSettle();
        expect(progress.last, closeTo(.4, .001));
        expect(positions.last, closeTo(120, .01));
        await gesture.moveBy(const Offset(0, 150));
        await tester.pumpAndSettle();
        expect(progress.last, 1);
        expect(positions.last, 0);
        expect(route.barrierColor!.a, 0);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(results, [false]);
        expect(releases, [true]);
        expect(positions.last, closeTo(200, .01));
        expect(route.barrierColor!.a, alpha);
        expect(tester.getRect(surface), origin);
      },
    );
  }

  for (final fixed in [false, true]) {
    testWidgets(
      'snap position reaches zero at a full viewport inset with fixed=$fixed',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(400, 800);
        tester.view.viewPadding = const FakeViewPadding(top: 48);
        tester.view.padding = tester.view.viewPadding;
        addTearDown(tester.view.reset);
        final positions = <double>[];
        await tester.pumpWidget(
          _sheetLauncher(
            (context) => showSeedBottomSheet<void>(
              context: context,
              fixed: fixed,
              handleOnly: true,
              onPositionChange: positions.add,
              snapPoints: const [SeedSheetSnapPoint.fraction(.75)],
              child: const SeedBottomSheet(
                showHandle: true,
                content: TextField(),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open sheet'));
        await tester.pumpAndSettle();
        final origin = tester.getRect(surface);
        final editor = tester.state(find.byType(EditableText));
        tester.view.viewInsets = const FakeViewPadding(bottom: 800);
        await tester.pumpAndSettle();
        expect(positions.last, 0);
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        expect(tester.state(find.byType(EditableText)), same(editor));
        expect(tester.getRect(surface), origin);
        expect(positions.last, closeTo(origin.height, .01));
      },
    );
  }

  for (final fixed in [false, true]) {
    testWidgets(
      'keyboard uses the original ordinary height with fixed=$fixed',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(400, 800);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _sheetLauncher(
            (context) => showSeedBottomSheet<void>(
              context: context,
              fixed: fixed,
              child: SeedBottomSheet(
                content: SizedBox(
                  height: fixed ? 400 : 1200,
                  child: const TextField(),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open sheet'));
        await tester.pumpAndSettle();
        await tester.showKeyboard(find.byType(TextField));
        for (final inset in [150.0, 300.0, 0.0]) {
          tester.view.viewInsets = FakeViewPadding(bottom: inset);
          await tester.pumpAndSettle();
          expect(
            tester.getSize(surface).height,
            fixed ? 400 - inset : math.min(720, 774 - inset),
          );
          expect(tester.getBottomLeft(surface).dy, 800 - inset);
        }
      },
    );
  }

  testWidgets('ordinary handle-only drag reports progress and release', (
    tester,
  ) async {
    final releases = <bool>[];
    final progress = <double>[];
    await tester.pumpWidget(
      _sheetLauncher(
        (context) => showSeedBottomSheet<void>(
          context: context,
          handleOnly: true,
          closeThreshold: .5,
          onDrag: progress.add,
          onRelease: releases.add,
          child: const SeedBottomSheet(
            showHandle: true,
            content: SizedBox(height: 300),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    await pumpPastWebDragLock(tester);
    await tester.drag(surface, const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(progress, isEmpty);
    for (final distance in [120.0, 200.0]) {
      await tester.timedDrag(
        handle,
        Offset(0, distance),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
    }
    expect(progress.last, greaterThan(.5));
    expect(releases, [true, false]);
    expect(surface, findsNothing);
  });

  testWidgets('a short body ignores upward drags', (tester) async {
    await openSheet(
      tester,
      sheet: const SeedBottomSheet(
        content: SizedBox(height: 200, width: double.infinity),
      ),
    );
    final before = tester.getRect(surface);
    await pumpPastWebDragLock(tester);
    final gesture = await tester.startGesture(before.center);
    await gesture.moveBy(const Offset(0, -30));
    await gesture.moveBy(const Offset(0, -70));
    await tester.pump();
    expect(tester.getRect(surface), before);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a slow handle pull tracks the sheet below its first stop', (
    tester,
  ) async {
    SeedSheetReleaseInfo? info;
    await tester.pumpWidget(
      _sheetLauncher(
        (context) => showSeedBottomSheet<void>(
          context: context,
          handleOnly: true,
          snapContentHeightFraction: 1,
          resolveRelease: (release) {
            info = release;
            return null;
          },
          snapPoints: const [
            SeedSheetSnapPoint.pixels(200),
            SeedSheetSnapPoint.pixels(480),
          ],
          child: const SeedBottomSheet(
            showHandle: true,
            content: SizedBox(height: 1000),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    final origin = tester.getTopLeft(surface).dy;
    await pumpPastWebDragLock(tester);
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await gesture.moveBy(
      const Offset(0, 70),
      timeStamp: const Duration(milliseconds: 700),
    );
    await tester.pump();
    expect(tester.getTopLeft(surface).dy, closeTo(origin + 70, .01));
    await gesture.up(timeStamp: const Duration(milliseconds: 710));
    await tester.pumpAndSettle();
    expect(info!.offset, closeTo(130, .01));
    expect(info!.delta, closeTo(-70, .01));
    expect(tester.getTopLeft(surface).dy, closeTo(origin, .01));
  });

  group('snap release from the handle', () {
    Future<SeedSheetController> open(
      WidgetTester tester, {
      int start = 1,
      bool sequential = false,
      bool dismissible = true,
      bool flingEnabled = true,
    }) async {
      final controller = SeedSheetController(initialIndex: start);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _sheetLauncher(
          (context) => showSeedBottomSheet<void>(
            context: context,
            snapController: controller,
            snapToSequentialPoint: sequential,
            dragDismissible: dismissible,
            flingEnabled: flingEnabled,
            handleOnly: true,
            snapContentHeightFraction: 1,
            snapPoints: const [
              SeedSheetSnapPoint.pixels(120),
              SeedSheetSnapPoint.pixels(240),
              SeedSheetSnapPoint.pixels(360),
              SeedSheetSnapPoint.pixels(520),
            ],
            child: const SeedBottomSheet(
              showHandle: true,
              content: SizedBox(height: 1000),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open sheet'));
      await tester.pumpAndSettle();
      return controller;
    }

    Future<void> swipe(WidgetTester tester, double dy, int ms) async {
      await pumpPastWebDragLock(tester);
      final gesture = await tester.startGesture(tester.getCenter(handle));
      final duration = Duration(milliseconds: ms);
      await gesture.moveBy(Offset(0, dy), timeStamp: duration);
      await tester.pump();
      await gesture.up(timeStamp: duration);
      await tester.pumpAndSettle();
    }

    testWidgets('fast swipes reach either end when dismissal is disabled', (
      tester,
    ) async {
      final controller = await open(tester, dismissible: false);
      await swipe(tester, -50, 20);
      expect(controller.index, 3);
      await swipe(tester, 50, 20);
      expect(controller.index, 0);
      await swipe(tester, 50, 100);
      expect(controller.index, 0);
      expect(surface, findsOneWidget);
    });

    testWidgets('average speed thresholds are strict in both directions', (
      tester,
    ) async {
      final controller = await open(tester);
      await swipe(tester, -40, 100);
      expect(controller.index, 1);
      await swipe(tester, -40, 20);
      expect(controller.index, 2);
      await swipe(tester, 50, 100);
      expect(controller.index, 1);
      await swipe(tester, 40, 20);
      expect(controller.index, 0);
      await swipe(tester, 50, 100);
      expect(surface, findsNothing);
    });

    testWidgets('sequential swipes step once until 40% of the viewport', (
      tester,
    ) async {
      final controller = await open(tester, sequential: true);
      await swipe(tester, -50, 20);
      expect(controller.index, 2);
      await swipe(tester, 50, 20);
      expect(controller.index, 1);
      await swipe(tester, -239, 100);
      expect(controller.index, 2);
      await swipe(tester, 50, 100);
      expect(controller.index, 1);
      await swipe(tester, -240, 100);
      expect(controller.index, 3);
    });

    testWidgets('long drags and slow releases choose by displacement', (
      tester,
    ) async {
      final controller = await open(tester);
      await swipe(tester, -240, 200);
      expect(controller.index, 3);
      await swipe(tester, 230, 600);
      expect(controller.index, 1);
      // The first point in the supplied list wins an exact distance tie.
      await swipe(tester, 60, 200);
      expect(controller.index, 0);
    });

    testWidgets('disabling flings skips both velocity rules', (tester) async {
      final controller = await open(tester, flingEnabled: false);
      await swipe(tester, -50, 20);
      expect(controller.index, 1);
      await swipe(tester, 50, 100);
      expect(controller.index, 1);
    });
  });

  testWidgets('header resizes a middle snap and a strong fling can close it', (
    tester,
  ) async {
    await tester.pumpWidget(
      _sheetLauncher(
        (context) => showSeedBottomSheet<void>(
          context: context,
          initialSnapIndex: 1,
          snapContentHeightFraction: 1,
          snapPoints: const [
            SeedSheetSnapPoint.pixels(150),
            SeedSheetSnapPoint.pixels(400),
            SeedSheetSnapPoint.pixels(550),
          ],
          child: const SeedBottomSheet(
            title: 'Drag header',
            showHandle: true,
            content: SizedBox(height: 1000),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open sheet'));
    await tester.pumpAndSettle();
    await pumpPastWebDragLock(tester);
    final gesture = await tester.startGesture(
      tester.getTopLeft(find.text('Drag header')) + const Offset(12, 8),
    );
    await gesture.moveBy(const Offset(0, 80));
    await tester.pump();
    expect(tester.getSize(surface).height, closeTo(320, .01));
    await gesture.cancel();
    await tester.pumpAndSettle();
    await tester.timedDrag(
      handle,
      const Offset(0, 120),
      const Duration(milliseconds: 50),
    );
    await tester.pumpAndSettle();
    expect(surface, findsNothing);
  });

  for (final handleOnly in [true, false]) {
    testWidgets(
      'snap approval waits for the owner with handleOnly=$handleOnly',
      (tester) async {
        final requests = <int>[];
        final changes = <int>[];
        final controller = SeedSheetController(onSnapRequest: requests.add);
        addTearDown(controller.dispose);
        await openSnappingSheet(
          tester,
          controller,
          changes,
          points: const [.5, .9],
          handleOnly: handleOnly,
        );
        final initial = tester.getSize(surface).height;
        await tester.tap(handle);
        await tester.pump(const Duration(milliseconds: 120));
        await tester.pumpAndSettle();
        expect(requests, [1]);
        expect(controller.index, 0);
        expect(changes, isEmpty);
        expect(tester.getSize(surface).height, initial);
        await pumpPastWebDragLock(tester);
        await tester.drag(handle, const Offset(0, -220));
        await tester.pumpAndSettle();
        expect(requests, [1, 1]);
        expect(controller.index, 0);
        expect(tester.getSize(surface).height, initial);
        controller.snapTo(1);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 205));
        final moving = tester.getSize(surface).height;
        await tester.pumpAndSettle();
        expect(
          moving,
          inExclusiveRange(initial, tester.getSize(surface).height),
        );
        expect(changes, [1]);
      },
    );
  }

  testWidgets(
    'trigger reserves safe top before snapping and lifts for the keyboard',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 800);
      tester.view.viewPadding = const FakeViewPadding(top: 80);
      tester.view.padding = tester.view.viewPadding;
      addTearDown(tester.view.reset);
      final controller = SeedSheetController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        seedApp(
          SeedBottomSheetTrigger(
            snapController: controller,
            snapPoints: const [
              SeedSheetSnapPoint.fraction(.75),
              SeedSheetSnapPoint.fraction(1),
            ],
            triggerBuilder: (_, _, open) =>
                TextButton(onPressed: open, child: const Text('Show sheet')),
            builder: (_) => const SeedBottomSheet(
              maxHeightFraction: 1,
              content: SizedBox(height: 1400, child: TextField()),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Show sheet'));
      await tester.pumpAndSettle();
      final route = ModalRoute.of(tester.element(surface))!;
      expect(route.barrierColor!.a, closeTo(0, .001));
      expect(tester.getSize(surface).height, closeTo(520, .01));
      await tester.showKeyboard(find.byType(TextField));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.getRect(surface).top, closeTo(80, .01));
      expect(tester.getRect(surface).bottom, closeTo(500, .01));
      expect(controller.index, 0);
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(tester.getSize(surface).height, closeTo(520, .01));
      controller.snapTo(1);
      await tester.pumpAndSettle();
      expect(tester.getSize(surface).height, closeTo(720, .01));
      expect(route.barrierColor!.a, greaterThan(0));
    },
  );

  testWidgets('hover engages the visible handle without a press', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    await mount(
      tester,
      const SeedBottomSheet(showHandle: true, content: SizedBox(height: 300)),
    );
    Color? color() =>
        (tester.widget<AnimatedContainer>(handle).decoration! as BoxDecoration)
            .color;
    final idle = color();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    await mouse.moveTo(tester.getCenter(handle));
    await tester.pumpAndSettle();
    expect(color(), isNot(idle));
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(color(), idle);
    await mouse.removePointer();
  });

  testWidgets('fit counts description-only headers and omits empty titles', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedApp(
        const SeedSnappingBottomSheet(
          snapPoints: [SeedSheetSnapPoint.fit()],
          sheet: SeedBottomSheet(
            title: '',
            description: 'Details',
            content: SizedBox(height: 120),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(''), findsNothing);
    expect(
      tester.getSize(surface).height,
      closeTo(120 + 40 + tester.getSize(find.text('Details')).height, .01),
    );
    await tester.pumpWidget(
      seedApp(
        const SeedSnappingBottomSheet(
          snapPoints: [SeedSheetSnapPoint.fit()],
          sheet: SeedBottomSheet(title: '', content: SizedBox(height: 120)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(surface).height, closeTo(120, .01));
  });

  testWidgets('width, height and insets follow the available safe area', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    for (final (size, padding) in [
      (const Size(360, 800), const EdgeInsets.only(top: 40, bottom: 34)),
      (const Size(1024, 800), const EdgeInsets.fromLTRB(50, 0, 100, 34)),
      (const Size(360, 800), const EdgeInsets.only(top: 150)),
    ]) {
      await mount(
        tester,
        const SeedBottomSheet(
          title: '제목',
          content: SizedBox(height: 1500),
          footer: SizedBox(key: Key('footer'), height: 52),
        ),
        size: size,
        padding: padding,
      );
      final rect = tester.getRect(surface);
      final availableWidth = size.width - padding.horizontal;
      final expectedWidth = availableWidth < 480 ? availableWidth : 480.0;
      final availableHeight = size.height - padding.top;
      final expectedHeight = availableHeight < size.height * .9
          ? availableHeight
          : size.height * .9;
      expect(rect.width, expectedWidth);
      expect(rect.left, padding.left + (availableWidth - expectedWidth) / 2);
      expect(rect.height, expectedHeight);
      expect(rect.bottom, size.height);
      expect(
        rect.bottom - tester.getRect(find.byKey(const Key('footer'))).bottom,
        16 + padding.bottom,
      );
      final material = tester.widget<Material>(surface);
      expect(
        material.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(24)),
      );
      expect(
        material.color,
        SeedThemeData.light().colorScheme.bg.layerFloating,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('only the body scrolls and the fog clears at its bottom', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    for (final width in [320.0, 480.0]) {
      for (final scale in [1.0, 2.0]) {
        await mount(
          tester,
          const SeedBottomSheet(
            title: '긴 제목도 줄바꿈하여 표시해요',
            showScrollFog: true,
            description: '설명은 제목과 구분해서 표시해요.',
            showHandle: true,
            content: SizedBox(
              height: 1600,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Text('Last'),
              ),
            ),
            footer: SizedBox(key: Key('footer'), height: 52),
          ),
          size: Size(width, 800),
          textScale: scale,
        );
        final titleBefore = tester.getRect(find.text('긴 제목도 줄바꿈하여 표시해요'));
        final footerBefore = tester.getRect(find.byKey(const Key('footer')));
        expect(find.byType(SeedScrollFog), findsOneWidget);
        final scroll = tester.widget<SingleChildScrollView>(
          find.descendant(
            of: find.byType(SeedBottomSheet),
            matching: find.byType(SingleChildScrollView),
          ),
        );
        scroll.controller!.jumpTo(scroll.controller!.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(find.byType(SeedScrollFog), findsNothing);
        expect(tester.getRect(find.text('긴 제목도 줄바꿈하여 표시해요')), titleBefore);
        expect(tester.getRect(find.byKey(const Key('footer'))), footerBefore);
        expect(
          tester.getRect(find.text('Last')).bottom,
          lessThanOrEqualTo(footerBefore.top),
        );
        expect(tester.takeException(), isNull);
      }
    }
    await mount(
      tester,
      const SeedBottomSheet(title: '제목', content: Text('Short')),
    );
    expect(find.byType(SeedScrollFog), findsNothing);
  });

  testWidgets(
    'iOS web pan keeps the lifted sheet at the visible keyboard edge',
    (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(402, 714);
      ValueChanged<double>? pan;
      debugObserveSheetViewport = (onChange) {
        expect(pan, isNull);
        pan = onChange;
        return () => pan = null;
      };
      addTearDown(() => debugObserveSheetViewport = null);
      await openSheet(
        tester,
        sheet: const SeedBottomSheet(
          title: 'Name',
          content: Column(children: [TextField(), SizedBox(height: 560)]),
        ),
      );
      expect(pan, isNull);
      await tester.showKeyboard(find.byType(TextField));
      tester.view.viewInsets = const FakeViewPadding(bottom: 330);
      await tester.pumpAndSettle();
      final initial = tester.getRect(surface);
      expect(initial.bottom, 384);

      pan!(248);
      await tester.pump();
      expect(tester.getRect(surface).translate(0, -248), initial);
      pan!(400);
      await tester.pump();
      expect(tester.getRect(surface), initial.translate(0, 330));
      pan!(-1);
      await tester.pump();
      expect(tester.getRect(surface), initial);
      pan!(248);
      await tester.pump();
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(tester.getRect(surface).bottom, 714);
      expect(pan, isNull);
      tester.view.viewInsets = const FakeViewPadding(bottom: 330);
      await tester.pumpAndSettle();
      expect(tester.getRect(surface), initial);
      expect(pan, isNotNull);
      Navigator.pop(tester.element(surface));
      await tester.pumpAndSettle();
      expect(pan, isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'panned iOS web sheet keeps focus through Send down and dismisses on up',
    (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(402, 714);
      late ValueChanged<double> pan;
      debugObserveSheetViewport = (onChange) {
        pan = onChange;
        return () {};
      };
      addTearDown(() => debugObserveSheetViewport = null);
      var sends = 0;
      await tester.pumpWidget(koreanApp(const SizedBox.shrink()));
      showSeedBottomSheet<void>(
        context: tester.element(find.byType(Scaffold)),
        snapPoints: const [SeedSheetSnapPoint.fraction(.9)],
        child: SeedBottomSheet(
          title: 'Name',
          showHandle: true,
          content: const TextField(),
          footer: TextButton(
            onPressed: () => sends++,
            child: const Text('Send'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final field = find.byType(TextField);
      await tester.enterText(field, 'sample');
      tester.view.viewInsets = const FakeViewPadding(bottom: 330);
      await tester.pumpAndSettle();
      pan(248);
      await tester.pump();
      final focus = tester
          .widget<EditableText>(find.byType(EditableText))
          .focusNode;
      await pumpPastWebDragLock(tester);
      await tester.drag(handle, const Offset(0, -32));
      await tester.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isTrue);

      final send = tester.getCenter(find.text('Send'));
      final touch = await tester.startGesture(send);
      await tester.pump();
      expect(sends, 0);
      expect(focus.hasPrimaryFocus, isTrue);
      await touch.up();
      await tester.pumpAndSettle();
      expect(sends, 1);
      expect(focus.hasPrimaryFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);

      await tester.showKeyboard(field);
      await tester.pumpAndSettle();
      final cancelled = await tester.startGesture(send);
      await tester.pump();
      expect(focus.hasPrimaryFocus, isTrue);
      await cancelled.cancel();
      await tester.pumpAndSettle();
      expect(sends, 1);
      expect(focus.hasPrimaryFocus, isFalse);

      await tester.showKeyboard(field);
      await tester.pumpAndSettle();
      final interrupted = await tester.startGesture(send);
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 330);
      await tester.pumpAndSettle();
      await interrupted.cancel();
      await tester.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isTrue);

      final unpanned = await tester.startGesture(
        tester.getCenter(find.text('Send')),
      );
      await tester.pump();
      expect(focus.hasPrimaryFocus, !kIsWeb);
      await unpanned.cancel();
      await tester.pumpAndSettle();
      expect(focus.hasPrimaryFocus, !kIsWeb);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'panned sheet respects focus transfers and custom outside callbacks',
    (tester) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(402, 714);
      debugObserveSheetViewport = (onChange) {
        onChange(248);
        return () {};
      };
      addTearDown(() => debugObserveSheetViewport = null);
      final next = FocusNode();
      addTearDown(next.dispose);
      var downs = 0;
      var ups = 0;
      await openSheet(
        tester,
        sheet: SeedBottomSheet(
          title: 'Name',
          content: Column(
            children: [
              const TextField(),
              TextField(
                focusNode: next,
                onTapOutside: (_) => downs++,
                onTapUpOutside: (_) => ups++,
              ),
            ],
          ),
          footer: TextButton(
            onPressed: next.requestFocus,
            child: const Text('Next'),
          ),
        ),
      );
      await tester.showKeyboard(find.byType(TextField).first);
      tester.view.viewInsets = const FakeViewPadding(bottom: 330);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(next.hasPrimaryFocus, isTrue);
      final touch = await tester.startGesture(
        tester.getCenter(find.text('Name')),
      );
      await tester.pump();
      expect(downs, 1);
      expect(ups, 0);
      await touch.up();
      await tester.pumpAndSettle();
      expect(ups, 1);
      expect(next.hasPrimaryFocus, isTrue);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('route keeps the sheet above the keyboard with fixed actions', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    tester.view.viewPadding = const FakeViewPadding(top: 44, bottom: 34);
    tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
    await openSheet(
      tester,
      sheet: const SeedBottomSheet(
        title: '입력',
        content: SizedBox(height: 1000, child: TextField()),
        footer: SizedBox(key: Key('footer'), height: 52),
      ),
    );
    expect(tester.getRect(surface).height, 720);
    expect(
      tester.getRect(surface).bottom -
          tester.getRect(find.byKey(const Key('footer'))).bottom,
      50,
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    tester.view.padding = const FakeViewPadding(top: 44);
    await tester.pumpAndSettle();
    final rect = tester.getRect(surface);
    expect(rect.bottom, 480);
    expect(rect.top, greaterThanOrEqualTo(44));
    expect(rect.height, 436);
    expect(
      rect.bottom - tester.getRect(find.byKey(const Key('footer'))).bottom,
      16,
    );
    expect(find.byType(SeedScrollFog), findsNothing);
    expect(tester.takeException(), isNull);

    tester.view.viewInsets = const FakeViewPadding();
    tester.view.physicalSize = const Size(1024, 800);
    tester.view.viewPadding = const FakeViewPadding(
      left: 50,
      top: 150,
      right: 100,
      bottom: 34,
    );
    tester.view.padding = const FakeViewPadding(
      left: 50,
      top: 150,
      right: 100,
      bottom: 34,
    );
    await tester.pumpAndSettle();
    final wide = tester.getRect(surface);
    expect(wide.width, 480);
    expect(wide.left, 247);
    expect(wide.top, 150);
    expect(wide.bottom, 800);
    expect(tester.takeException(), isNull);
  });

  testWidgets('close, outside tap, escape and drag honor dismissal options', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    for (final method in ['close', 'outside', 'escape', 'drag']) {
      await openSheet(tester);
      switch (method) {
        case 'close':
          await tester.tap(closeButton);
        case 'outside':
          await tester.tapAt(const Offset(180, 100));
        case 'escape':
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        case 'drag':
          await pumpPastWebDragLock(tester);
          await tester.fling(find.text('제목'), const Offset(0, 400), 1200);
      }
      await tester.pumpAndSettle();
      expect(find.byType(SeedBottomSheet), findsNothing, reason: method);
      expect(tester.takeException(), isNull);
    }
    await openSheet(tester, isDismissible: false, enableDrag: false);
    await tester.tapAt(const Offset(180, 100));
    await pumpPastWebDragLock(tester);
    await tester.fling(find.text('제목'), const Offset(0, 400), 1200);
    await tester.pumpAndSettle();
    expect(find.byType(SeedBottomSheet), findsOneWidget);
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    expect(find.byType(SeedBottomSheet), findsNothing);
  });

  testWidgets('custom close callback overrides default route dismissal', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    var closeRequests = 0;
    await openSheet(
      tester,
      sheet: SeedBottomSheet(
        title: 'Keep open',
        content: const SizedBox(height: 100),
        onClosePressed: () => closeRequests++,
      ),
    );
    final route = ModalRoute.of(tester.element(find.byType(SeedBottomSheet)));
    await tester.tap(closeButton);
    await tester.pumpAndSettle();
    expect(closeRequests, 1);
    expect(find.byType(SeedBottomSheet), findsOneWidget);
    expect(
      ModalRoute.of(tester.element(find.byType(SeedBottomSheet))),
      same(route),
    );
  });

  testWidgets('route uses SEED transition timing and React snippet defaults', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    await openSheet(tester);
    final route =
        ModalRoute.of(tester.element(find.byType(SeedBottomSheet)))!
            as ModalBottomSheetRoute<void>;
    expect(route.transitionDuration, SeedDuration.d6);
    expect(route.reverseTransitionDuration, SeedDuration.d4);
    expect(route.sheetAnimationStyle!.curve, SeedCurves.enterExpressive);
    expect(
      route.sheetAnimationStyle!.reverseCurve!.transform(.4),
      SeedCurves.exit.flipped.transform(.4),
    );
    expect(route.barrierCurve.transform(.4), SeedCurves.enter.transform(.4));
    expect(route.barrierColor, SeedThemeData.light().colorScheme.bg.overlay);
    expect(handle, findsNothing);
    expect(closeButton, findsOneWidget);
    expect(tester.getSize(closeButton), const Size.square(44));
    expect(tester.widget<SeedPressable>(closeButton).focusRingInside, isTrue);
    Navigator.of(tester.element(find.byType(SeedBottomSheet))).pop();
    await tester.pump();
    expect(
      route.barrierCurve.transform(.4),
      SeedCurves.exit.flipped.transform(.4),
    );
    await tester.pumpAndSettle();
    await openSheet(tester, disableAnimations: true);
    final reducedRoute = ModalRoute.of(
      tester.element(find.byType(SeedBottomSheet)),
    )!;
    expect(reducedRoute.transitionDuration, Duration.zero);
    expect(reducedRoute.reverseTransitionDuration, Duration.zero);
  });

  testWidgets('bottom and custom headers retain independent close controls', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    await mount(
      tester,
      const SeedBottomSheet(
        title: '아래 제목',
        description: '아래 설명',
        headerPosition: SeedBottomSheetHeaderPosition.bottom,
        headerAlign: SeedBottomSheetHeaderAlign.center,
        showCloseButton: false,
        contentPadding: EdgeInsets.zero,
        content: SizedBox(key: Key('body'), height: 120),
        footer: SizedBox(key: Key('footer'), height: 52),
      ),
    );
    final body = tester.getRect(find.byKey(const Key('body')));
    final rect = tester.getRect(surface);
    expect(body.top, rect.top);
    expect(body.width, rect.width);
    expect(tester.getRect(find.text('아래 제목')).top - body.bottom, 24);
    expect(
      tester.getRect(find.byKey(const Key('footer'))).top -
          tester.getRect(find.text('아래 설명')).bottom,
      28,
    );
    expect(closeButton, findsNothing);

    await mount(
      tester,
      const SeedBottomSheet(
        header: SizedBox(key: Key('custom-header'), height: 100),
        content: SizedBox(height: 80),
        showHandle: true,
      ),
    );
    expect(
      tester.getRect(find.byKey(const Key('custom-header'))).top,
      tester.getRect(surface).top,
    );
    expect(closeButton, findsOneWidget);
    expect(handle, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  group('sheet height and safe area', () {
    for (final menu in [false, true]) {
      testWidgets(
        '${menu ? 'menu' : 'bottom'} sheet respects the route safe top and keyboard inset',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(400, 800);
          tester.view.padding = const FakeViewPadding(top: 44);
          tester.view.viewPadding = const FakeViewPadding(top: 44);
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            seedApp(
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => menu
                      ? showSeedMenuSheet<void>(
                          context: context,
                          groups: [
                            SeedMenuGroupData(
                              items: List.generate(
                                25,
                                (i) => SeedMenuItemData(label: 'item $i'),
                              ),
                            ),
                          ],
                        )
                      : showSeedBottomSheet<void>(
                          context: context,
                          child: const SeedBottomSheet(
                            content: SizedBox(height: 2000),
                          ),
                        ),
                  child: const Text('open'),
                ),
              ),
            ),
          );
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
          final surface = find.byType(menu ? SeedMenuSheet : SeedBottomSheet);
          expect(tester.getSize(surface).height, 720);
          tester.view.viewInsets = const FakeViewPadding(bottom: 320);
          await tester.pumpAndSettle();
          final keyboard = tester.getRect(surface);
          expect(keyboard.height, menu ? 432 : 436);
          expect(keyboard.top, menu ? 48 : 44);
          expect(keyboard.bottom, 480);

          tester.view.viewInsets = const FakeViewPadding();
          tester.view.physicalSize = const Size(1024, 800);
          tester.view.padding = const FakeViewPadding(top: 150);
          tester.view.viewPadding = const FakeViewPadding(top: 150);
          await tester.pumpAndSettle();
          final wide = tester.getRect(surface);
          expect(wide.height, 650);
          expect(wide.top, 150);
        },
      );
    }

    testWidgets(
      'counts the top inset once when the route SafeArea is disabled',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(400, 800);
        tester.view.padding = const FakeViewPadding(top: 44);
        tester.view.viewPadding = const FakeViewPadding(top: 44);
        addTearDown(tester.view.reset);
        for (final surface in [
          const SeedBottomSheet(content: SizedBox(height: 2000)),
          SeedMenuSheet(
            groups: [
              SeedMenuGroupData(
                items: List.generate(20, (i) => SeedMenuItemData(label: '$i')),
              ),
            ],
          ),
        ]) {
          await tester.pumpWidget(
            seedApp(
              Builder(
                builder: (context) => TextButton(
                  onPressed: () => showSeedBottomSheet<void>(
                    context: context,
                    useSafeArea: false,
                    child: surface,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          );
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
          final sheet = find.byWidget(surface);
          expect(tester.getSize(sheet).height, 720);
          Navigator.pop(tester.element(sheet));
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets('uses the nested Navigator height as the sheet layout layer', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 800);
      tester.view.padding = const FakeViewPadding(top: 20);
      tester.view.viewPadding = const FakeViewPadding(top: 20);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        seedApp(
          SizedBox(
            height: 300,
            child: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (context) => Center(
                  child: TextButton(
                    onPressed: () => showSeedBottomSheet<void>(
                      context: context,
                      child: const SeedBottomSheet(
                        content: SizedBox(height: 2000),
                      ),
                    ),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.getSize(_bottomSheet).height, 270);
    });

    testWidgets(
      'embedded bottom and menu sheets respect layer fraction and safe top',
      (tester) async {
        final menu = SeedMenuSheet(
          groups: [
            SeedMenuGroupData(
              items: List.generate(20, (i) => SeedMenuItemData(label: '$i')),
            ),
          ],
        );
        for (final surface in [
          const SeedBottomSheet(content: SizedBox(height: 1500)),
          menu,
        ]) {
          for (final top in [0.0, 50.0]) {
            await tester.pumpWidget(
              seedApp(
                Builder(
                  builder: (context) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(padding: EdgeInsets.only(top: top)),
                    child: SizedBox(
                      height: 300,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: surface,
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.getSize(find.byWidget(surface)).height,
              top == 0 ? 270 : 250,
            );
          }
        }
      },
    );

    testWidgets(
      'height overrides respect the layer safe area while expand fills it',
      (tester) async {
        for (final (sheet, expected) in [
          (const SeedBottomSheet(expand: true, content: SizedBox()), 300),
          (
            const SeedBottomSheet(
              maxHeight: 285,
              content: SizedBox(height: 1500),
            ),
            250,
          ),
          (
            const SeedBottomSheet(
              maxHeightFraction: .75,
              content: SizedBox(height: 1500),
            ),
            225,
          ),
          (
            const SeedBottomSheet(
              maxHeightFraction: 1,
              content: SizedBox(height: 1500),
            ),
            250,
          ),
        ]) {
          await tester.pumpWidget(
            seedApp(
              Builder(
                builder: (context) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(padding: const EdgeInsets.only(top: 50)),
                  child: SizedBox(height: 300, child: Align(child: sheet)),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.getSize(_bottomSheet).height, expected);
        }
      },
    );
  });

  group('compact screens and large text', () {
    for (final width in [320.0, 390.0]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
          'compact sheet description fully accessible with fixed footer '
          '$width × $scale',
          (tester) async {
            tester.view.physicalSize = Size(width, 700);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            await tester.pumpWidget(
              MaterialApp(
                theme: SeedThemeData.light().toThemeData(),
                home: MediaQuery(
                  data: MediaQueryData(
                    size: Size(width, 700),
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: SeedBottomSheet(
                      title: 'Responsive Side Panel',
                      description: _description,
                      showHandle: false,
                      content: const Text('Small / Medium / Large'),
                      footer: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SeedButton(label: '닫기', onPressed: () {}),
                          const SizedBox(height: 8),
                          SeedButton(label: '확인', onPressed: () {}),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(find.text(_description), findsOneWidget);
            expect(find.text('Responsive Side Panel'), findsOneWidget);
            final sheet = tester.getRect(find.byType(SeedBottomSheet));
            expect(sheet.height, lessThanOrEqualTo(630.1));
            final footer = tester.getRect(
              find.widgetWithText(SeedButton, '닫기'),
            );
            expect(footer.bottom, lessThanOrEqualTo(sheet.bottom + .1));
            expect(footer.top, greaterThanOrEqualTo(sheet.top));
            final headerScroll = find.ancestor(
              of: find.text(_description),
              matching: find.byType(CustomScrollView),
            );
            expect(headerScroll, findsOneWidget);
            final headerPosition = tester
                .state<ScrollableState>(
                  find
                      .descendant(
                        of: headerScroll,
                        matching: find.byType(Scrollable),
                      )
                      .first,
                )
                .position;
            if (scale == 2) {
              expect(headerPosition.maxScrollExtent, greaterThan(0));
              final stableFooter = tester.getRect(
                find.widgetWithText(SeedButton, '닫기'),
              );
              headerPosition.jumpTo(headerPosition.maxScrollExtent);
              await tester.pumpAndSettle();
              expect(
                headerPosition.pixels,
                closeTo(headerPosition.maxScrollExtent, .1),
              );
              expect(
                tester.getRect(find.widgetWithText(SeedButton, '닫기')),
                stableFooter,
              );
            } else {
              expect(headerPosition.maxScrollExtent, 0);
            }
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    for (final scale in [2.5, 3.0]) {
      testWidgets(
        '320x568 at scale $scale: oversized footer and complete header '
        'stay reachable with a readable body viewport',
        (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MaterialApp(
              theme: SeedThemeData.light().toThemeData(),
              home: MediaQuery(
                data: MediaQueryData(
                  size: const Size(320, 568),
                  textScaler: TextScaler.linear(scale),
                ),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: SeedBottomSheet(
                    title: 'Responsive Side Panel',
                    description: _description,
                    content: const Text('내용은 여기에서도 읽을 수 있습니다.'),
                    footer: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < 24; i++) Text('긴 고정 푸터 설명 $i'),
                        SeedButton(label: '마지막 동작', onPressed: () {}),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text(_description), findsOneWidget);
          expect(find.text('내용은 여기에서도 읽을 수 있습니다.'), findsOneWidget);
          expect(find.text('마지막 동작'), findsOneWidget);
          final rect = tester.getRect(find.byType(SeedBottomSheet));
          expect(rect.height, lessThanOrEqualTo(568 * .9 + .1));
          final body = find.descendant(
            of: find.byType(SeedBottomSheet),
            matching: find.byType(SingleChildScrollView),
          );
          expect(body, findsOneWidget);
          final bodyPosition = tester
              .state<ScrollableState>(
                find.descendant(of: body, matching: find.byType(Scrollable)),
              )
              .position;
          expect(bodyPosition.viewportDimension, greaterThan(0));
          final footerScroll = find.ancestor(
            of: find.text('마지막 동작'),
            matching: find.byType(CustomScrollView),
          );
          expect(footerScroll, findsOneWidget);
          final footerPosition = tester
              .state<ScrollableState>(
                find
                    .descendant(
                      of: footerScroll,
                      matching: find.byType(Scrollable),
                    )
                    .first,
              )
              .position;
          expect(footerPosition.maxScrollExtent, greaterThan(0));
          footerPosition.jumpTo(footerPosition.maxScrollExtent);
          await tester.pumpAndSettle();
          expect(
            find.widgetWithText(SeedButton, '마지막 동작').hitTestable(),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
  group('drag dismissal', () {
    testWidgets('an unsnapped sheet damps an upward drag and springs back', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedApp(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showSeedBottomSheet<void>(
                context: context,
                child: const SeedBottomSheet(
                  title: 'drag here',
                  content: SizedBox(height: 220),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final bottom = tester.getBottomLeft(_bottomSheet).dy;
      final surface = find.text('drag here');
      final origin = tester.getTopLeft(surface).dy;
      await pumpPastWebDragLock(tester);
      final gesture = await tester.startGesture(tester.getCenter(surface));
      await gesture.moveBy(const Offset(0, -20));
      await gesture.moveBy(const Offset(0, -100));
      await tester.pump();
      expect(origin - tester.getTopLeft(surface).dy, inExclusiveRange(0, 100));
      final color = tester.element(surface).seedColor.bg.layerFloating;
      final extension = find.byWidgetPredicate(
        (w) => w is ColoredBox && w.color == color,
      );
      expect(tester.getBottomLeft(extension.last).dy, bottom);
      expect(
        tester.getTopLeft(extension.last).dy,
        lessThanOrEqualTo(tester.getBottomLeft(_bottomSheet).dy),
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(surface).dy, origin);
    });

    if (!kIsWeb) setUpAll(loadSeedTestFonts);

    testWidgets('return animation tolerates a pending sheet layout', (
      tester,
    ) async {
      await openSheet(tester);
      final sheet = find.byType(SeedBottomSheet);
      final initialTop = tester.getTopLeft(surface).dy;
      final route = ModalRoute.of(tester.element(sheet))!;
      final initialAlpha = route.barrierColor!.a;

      await pumpPastWebDragLock(tester);
      await tester.timedDrag(
        find.text('제목'),
        const Offset(0, 60),
        const Duration(milliseconds: 500),
      );
      await tester.pump();
      expect(tester.getTopLeft(surface).dy, greaterThan(initialTop));
      expect(route.barrierColor!.a, lessThan(initialAlpha));

      // Reproduce a layout invalidation before the next animation tick.
      tester.renderObject<RenderBox>(sheet).markNeedsLayout();
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();

      expect(sheet, findsOneWidget);
      expect(tester.getTopLeft(surface).dy, closeTo(initialTop, .001));
      expect(route.barrierColor!.a, closeTo(initialAlpha, .001));
    });

    testWidgets('a bottom sheet closes past 25% and returns below it', (
      tester,
    ) async {
      await tester.pumpWidget(
        fontApp(
          Builder(
            builder: (context) => SeedButton(
              label: 'Open',
              onPressed: () => showSeedBottomSheet<void>(
                context: context,
                child: const SeedBottomSheet(
                  title: 'Title',
                  content: SizedBox(height: 400),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final height = tester.getSize(find.byType(SeedBottomSheet)).height;
      await pumpPastWebDragLock(tester);
      await tester.drag(find.text('Title'), Offset(0, height * .2 + 20));
      await tester.pumpAndSettle();
      expect(find.byType(SeedBottomSheet), findsOneWidget);
      await tester.drag(find.text('Title'), Offset(0, height * .3 + 20));
      await tester.pumpAndSettle();
      expect(find.byType(SeedBottomSheet), findsNothing);
    });

    testWidgets('drag progress and dismissal use the resized sheet height', (
      tester,
    ) async {
      final height = ValueNotifier(400.0);
      addTearDown(height.dispose);
      const contentKey = Key('resizable-sheet');
      await openSheet(
        tester,
        sheet: ValueListenableBuilder<double>(
          valueListenable: height,
          builder: (_, value, _) => SizedBox(
            key: contentKey,
            width: 300,
            height: value,
            child: const ColoredBox(color: Colors.white),
          ),
        ),
      );
      final content = find.byKey(contentKey);
      final route = ModalRoute.of(tester.element(content))!;
      final initialAlpha = route.barrierColor!.a;
      height.value = 160;
      await tester.pumpAndSettle();
      final initialTop = tester.getTopLeft(content).dy;

      await pumpPastWebDragLock(tester);
      final gesture = await tester.startGesture(tester.getCenter(content));
      await gesture.moveBy(const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 250));
      await gesture.moveBy(const Offset(0, 50));
      await tester.pump(const Duration(milliseconds: 250));
      final distance = tester.getTopLeft(content).dy - initialTop;
      expect(distance, greaterThanOrEqualTo(160 * .25));
      expect(distance, lessThan(400 * .25));
      expect(
        route.barrierColor!.a,
        closeTo(initialAlpha * (1 - distance / 160), .001),
      );
      await gesture.up();
      await tester.pumpAndSettle();
      expect(content, findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
  group('snap drag limits and dismissal', () {
    // React snaps slow pulls back to the nearest point. Native sheets
    // retain Lynx's extra dismissal line below the minimum height.
    Future<void> expectSlowPull(
      WidgetTester tester,
      double min, {
      bool handle = false,
    }) async {
      if (kIsWeb) {
        expect(tester.getSize(_bottomSheet).height, closeTo(min, .01));
        await tester.timedDragFrom(
          _snapDragStart(tester, handle: handle),
          const Offset(0, 90),
          const Duration(milliseconds: 120),
        );
        await tester.pumpAndSettle();
      }
      expect(_bottomSheet, findsNothing);
    }

    testWidgets(
      'handleless body dismisses after shrinking to the minimum snap point',
      (tester) async {
        await _openPixelSnappingSheet(tester, index: 1);
        await tester.timedDragFrom(
          _snapDragStart(tester),
          const Offset(0, 200),
          const Duration(seconds: 1),
        );
        await tester.pumpAndSettle();
        expect(tester.getSize(_bottomSheet).height, closeTo(240, .01));
        await tester.timedDragFrom(
          _snapDragStart(tester),
          const Offset(0, 90),
          const Duration(milliseconds: 500),
        );
        await tester.pumpAndSettle();
        await expectSlowPull(tester, 240);
      },
    );

    testWidgets(
      'body drag can dismiss after reaching both the scroll and snap limits',
      (tester) async {
        await _openPixelSnappingSheet(tester, index: 1);
        // Start at the largest stop, then scroll the body itself.
        await tester.timedDragFrom(
          _snapDragStart(tester),
          const Offset(0, -220),
          const Duration(seconds: 1),
        );
        await tester.pumpAndSettle();
        final scroll = tester
            .widget<SingleChildScrollView>(
              find.descendant(
                of: _bottomSheet,
                matching: find.byType(SingleChildScrollView),
              ),
            )
            .controller!;
        expect(scroll.offset, greaterThan(100));
        await tester.timedDragFrom(
          _snapDragStart(tester),
          const Offset(0, 100),
          const Duration(milliseconds: 500),
        );
        await tester.pumpAndSettle();
        expect(scroll.offset, greaterThan(0));
        expect(tester.getSize(_bottomSheet).height, closeTo(480, .01));
        // One continuous pull can scroll to the top and cross the minimum.
        await tester.timedDragFrom(
          _snapDragStart(tester),
          const Offset(0, 650),
          const Duration(seconds: 2),
        );
        await tester.pumpAndSettle();
        await expectSlowPull(tester, 240);
      },
    );

    testWidgets(
      'cancelling a handle pull clears distance before the next drag',
      (tester) async {
        await _openPixelSnappingSheet(tester, handleOnly: true);
        final gesture = await tester.startGesture(
          _snapDragStart(tester, handle: true),
        );
        await gesture.moveBy(const Offset(0, 20));
        await gesture.moveBy(const Offset(0, 90));
        await gesture.cancel();
        await tester.pumpAndSettle();
        expect(_bottomSheet, findsOneWidget);
        await tester.timedDragFrom(
          _snapDragStart(tester, handle: true),
          const Offset(0, 35),
          const Duration(milliseconds: 600),
        );
        await tester.pumpAndSettle();
        expect(_bottomSheet, findsOneWidget);
      },
    );

    for (final handleOnly in [false, true]) {
      final dragSurface = handleOnly ? 'handle' : 'body';
      testWidgets(
        'slow $dragSurface drag follows platform dismissal below the first stop',
        (tester) async {
          await _openPixelSnappingSheet(
            tester,
            min: 360,
            handleOnly: handleOnly,
          );
          Future<void> pull(double distance) async {
            await tester.timedDragFrom(
              _snapDragStart(tester, handle: handleOnly),
              Offset(0, distance),
              const Duration(milliseconds: 600),
            );
            await tester.pumpAndSettle();
          }

          await pull(72);
          expect(_bottomSheet, findsOneWidget);
          await pull(120);
          await expectSlowPull(tester, 360, handle: handleOnly);
        },
      );
      testWidgets(
        'a short, fast downward $dragSurface fling dismisses the sheet',
        (tester) async {
          await _openPixelSnappingSheet(tester, handleOnly: handleOnly);
          await tester.flingFrom(
            _snapDragStart(tester, handle: handleOnly),
            const Offset(0, 42),
            1000,
          );
          await tester.pumpAndSettle();
          expect(_bottomSheet, findsNothing);
        },
      );
    }
    for (final handleOnly in [true, false]) {
      final policy = handleOnly
          ? 'handle-only dragging'
          : 'disabled drag dismissal';
      testWidgets('body fling keeps the sheet open with $policy', (
        tester,
      ) async {
        await _openPixelSnappingSheet(
          tester,
          handleOnly: handleOnly,
          dismissible: handleOnly,
        );
        await tester.flingFrom(
          _snapDragStart(tester),
          const Offset(0, 120),
          1200,
        );
        await tester.pumpAndSettle();
        expect(_bottomSheet, findsOneWidget);
      });
    }

    testWidgets(
      'upward handle drag stops at the largest snap point without rubber-banding',
      (tester) async {
        await _openPixelSnappingSheet(tester, handleOnly: true, index: 1);
        final origin = tester.getTopLeft(_bottomSheet).dy;
        final gesture = await tester.startGesture(
          _snapDragStart(tester, handle: true),
        );
        await gesture.moveBy(const Offset(0, -20));
        await gesture.moveBy(const Offset(0, -100));
        await tester.pump();
        expect(tester.getTopLeft(_bottomSheet).dy, origin);
        await gesture.up();
        await tester.pumpAndSettle();
      },
    );
  });

  group('snap drag', () {
    testWidgets('a collapsed snap sheet expands again by its handle and body', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final snap = SeedSheetController(initialIndex: 1);
      addTearDown(snap.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: SeedThemeData.light().toThemeData(),
          home: Scaffold(
            body: SeedBottomSheetTrigger(
              snapController: snap,
              snapPoints: const [
                SeedSheetSnapPoint.fraction(.2),
                SeedSheetSnapPoint.fraction(.5),
                SeedSheetSnapPoint.fraction(.9),
              ],
              triggerBuilder: (_, open, toggle) => TextButton(
                onPressed: toggle,
                child: const Text('Open sheet'),
              ),
              builder: (_) => SeedBottomSheet(
                title: 'Sheet title',
                showHandle: true,
                content: Column(
                  children: List.generate(
                    20,
                    (i) => SeedListItem(titleText: 'Item $i'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open sheet'));
      await tester.pumpAndSettle();
      final handle = find.descendant(
        of: find.byType(SeedSnappingBottomSheet),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is GestureDetector && widget.onVerticalDragEnd != null,
        ),
      );
      DraggableScrollableController drag() => tester
          .widget<DraggableScrollableSheet>(
            find.byType(DraggableScrollableSheet),
          )
          .controller!;
      expect(drag().size, closeTo(.4, .01));
      await pumpPastWebDragLock(tester);
      await tester.drag(handle, const Offset(0, 200));
      await tester.pumpAndSettle();
      expect(drag().size, closeTo(.1, .01));
      await tester.drag(handle, const Offset(0, -280));
      await tester.pumpAndSettle();
      expect(drag().size, greaterThan(.35));
      await pumpPastWebDragLock(tester);
      await tester.drag(handle, const Offset(0, 220));
      await tester.pumpAndSettle();
      expect(drag().size, closeTo(.1, .01));
      final body = find.descendant(
        of: find.byType(SeedSnappingBottomSheet),
        matching: find.byType(SingleChildScrollView),
      );
      await tester.drag(body, const Offset(0, -280));
      await tester.pumpAndSettle();
      expect(drag().size, greaterThan(.35));
      expect(tester.takeException(), isNull);
    });
  });

  group('snap points, MenuSheet and keyboard', () {
    if (!kIsWeb) setUpAll(loadSeedTestFonts);

    for (final size in [const Size(800, 800), const Size(390, 844)]) {
      testWidgets('90vh snap point and default fade at $size', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);
        final snap = SeedSheetController();
        addTearDown(snap.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: SeedThemeData.light(fontFamily: seedTestFontFamily)
                .toThemeData(),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showSeedBottomSheet<void>(
                    context: context,
                    skipAnimation: true,
                    snapPoints: const [
                      SeedSheetSnapPoint.fraction(.5),
                      SeedSheetSnapPoint.fraction(.85),
                    ],
                    snapController: snap,
                    child: const SeedBottomSheet(
                      title: 'React capped sheet',
                      content: SizedBox(height: 1200),
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.pump();
        final material = find.descendant(
          of: find.byType(SeedBottomSheet),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Material && widget.clipBehavior == Clip.antiAlias,
          ),
        );
        final route =
            ModalRoute.of(tester.element(material))! as ModalBottomSheetRoute;
        final baseAlpha = SeedThemeData.light().colorScheme.bg.overlay.a;
        final first = tester.getRect(material);
        expect(first.top, closeTo(size.height * .6, 1.5));
        expect(first.height, closeTo(size.height * .4, 1.5));
        expect(first.width, closeTo(math.min(size.width, 480), 1));
        expect(route.barrierColor.a, closeTo(0, .0001));

        snap.snapTo(1);
        await tester.pumpAndSettle();
        await tester.pump();
        final last = tester.getRect(material);
        expect(last.top, closeTo(size.height * .25, 1.5));
        expect(last.height, closeTo(size.height * .75, 1.5));
        expect(route.barrierColor.a, closeTo(baseAlpha, .0001));
        expect(snap.index, 1);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('MenuSheet retains group-local label alignment', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: SeedThemeData.light(fontFamily: seedTestFontFamily)
              .toThemeData(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showSeedMenuSheet<void>(
                  context: context,
                  title: 'Actions',
                  showHandle: false,
                  showCancelButton: false,
                  groupLabelAlignments: const [
                    TextAlign.start,
                    TextAlign.center,
                  ],
                  groups: const [
                    SeedMenuGroupData(items: [SeedMenuItemData(label: 'Add')]),
                    SeedMenuGroupData(
                      items: [SeedMenuItemData(label: 'Test1')],
                    ),
                  ],
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.text('Add')).textAlign, TextAlign.start);
      expect(
        tester.widget<Text>(find.text('Test1')).textAlign,
        TextAlign.center,
      );
      expect(find.text('닫기'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    for (final configuration in <(bool, bool, double)>[
      (false, true, 600),
      (false, false, 800),
      (true, true, 600),
      (true, false, 800),
    ]) {
      final (fixed, repositionInputs, expectedBottom) = configuration;
      testWidgets('Keyboard inset fixed=$fixed reposition=$repositionInputs', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(440, 800);
        tester.view.viewInsets = const FakeViewPadding(bottom: 200);
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: SeedThemeData.light(fontFamily: seedTestFontFamily)
                .toThemeData(),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showSeedBottomSheet<void>(
                    context: context,
                    fixed: fixed,
                    repositionInputs: repositionInputs,
                    skipAnimation: true,
                    child: const SeedBottomSheet(
                      title: 'Keyboard layout',
                      content: SizedBox(height: 200),
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        final surface = find.descendant(
          of: find.byType(SeedBottomSheet),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Material && widget.clipBehavior == Clip.antiAlias,
          ),
        );
        expect(tester.getRect(surface).bottom, closeTo(expectedBottom, 1));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('snap points on resize', () {
    if (!kIsWeb) setUpAll(loadSeedTestFonts);

    testWidgets(
      'pixel snap points re-resolve on resize at 390x844 → 800x800 → 390x844',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);
        final snap = SeedSheetController();
        addTearDown(snap.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: SeedThemeData.light(fontFamily: seedTestFontFamily)
                .toThemeData(),
            home: Scaffold(
              body: SeedSnappingBottomSheet(
                handleOnly: true,
                contentHeightFraction: .9,
                controller: snap,
                snapPoints: const [
                  SeedSheetSnapPoint.pixels(360),
                  SeedSheetSnapPoint.fraction(.85),
                ],
                sheet: const SeedBottomSheet(
                  title: 'Resize snap',
                  content: SizedBox(height: 1200),
                ),
              ),
            ),
          ),
        );
        final surface = find.descendant(
          of: find.byType(SeedSnappingBottomSheet),
          matching: find.byType(AnimatedContainer),
        );

        await tester.pumpAndSettle();
        // The React max-height=90vh surface exposes 360px - 10vh at a pixel snap.
        expect(tester.getSize(surface).height, closeTo(360 - 84.4, 1));
        tester.view.physicalSize = const Size(800, 800);
        await tester.pumpAndSettle();
        expect(tester.getSize(surface).height, closeTo(360 - 80, 1));

        snap.snapTo(1);
        await tester.pumpAndSettle();
        expect(snap.index, 1);
        expect(tester.getSize(surface).height, closeTo(800 * .75, 1));
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();
        expect(tester.getSize(surface).height, closeTo(844 * .75, 1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('drag-enabled modal preserves physical pixel snap on resize', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final snap = SeedSheetController();
      addTearDown(snap.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: SeedThemeData.light(fontFamily: seedTestFontFamily)
              .toThemeData(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showSeedBottomSheet<void>(
                  context: context,
                  skipAnimation: true,
                  snapController: snap,
                  snapPoints: const [
                    SeedSheetSnapPoint.pixels(360),
                    SeedSheetSnapPoint.fraction(.85),
                  ],
                  child: const SeedBottomSheet(
                    title: 'Pixel snap',
                    content: SizedBox(height: 1200),
                  ),
                ),
                child: const Text('Open sheet'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open sheet'));
      await tester.pumpAndSettle();
      DraggableScrollableController drag() => tester
          .widget<DraggableScrollableSheet>(
            find.byType(DraggableScrollableSheet),
          )
          .controller!;
      expect(drag().size, closeTo(360 / 844 - .1, .005));
      tester.view.physicalSize = const Size(800, 800);
      await tester.pumpAndSettle();
      expect(drag().size, closeTo(360 / 800 - .1, .005));
      expect(snap.index, 0);
      expect(tester.takeException(), isNull);
    });

    for (final size in [const Size(390, 844), const Size(800, 800)]) {
      for (final swipeable in [false, true]) {
        testWidgets('MenuSheet drawer=$swipeable top spacing at $size', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            MaterialApp(
              theme: SeedThemeData.light(fontFamily: seedTestFontFamily)
                  .toThemeData(),
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showSeedMenuSheet<void>(
                      context: context,
                      title: 'Actions',
                      enableDrag: swipeable,
                      showHandle: false,
                      showCancelButton: false,
                      groups: const [
                        SeedMenuGroupData(
                          items: [SeedMenuItemData(label: 'Add')],
                        ),
                      ],
                    ),
                    child: const Text('Open menu'),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Open menu'));
          await tester.pumpAndSettle();
          final root = find
              .descendant(
                of: find.byType(SeedMenuSheet),
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is Material &&
                      widget.clipBehavior == Clip.antiAlias &&
                      widget.borderRadius is BorderRadius,
                ),
              )
              .first;
          expect(
            tester.getTopLeft(find.text('Actions')).dy -
                tester.getTopLeft(root).dy,
            closeTo(swipeable ? 24 : 16, .5),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('snap controller', () {
    if (!kIsWeb) setUpAll(loadSeedTestFonts);

    testWidgets('sheet keeps requested duplicate index throughout animation', (
      tester,
    ) async {
      final controller = SeedSheetController();
      final changes = <int>[];
      await openSnappingSheet(tester, controller, changes);
      controller.snapTo(1);
      await frames(tester);
      expect(changes, [1]);
      changes.clear();
      controller.snapTo(2);
      await frames(tester);
      expect(changes, [2]);
      expect(controller.index, 2);
      expect(
        tester
            .widget<DraggableScrollableSheet>(
              find.byType(DraggableScrollableSheet),
            )
            .controller!
            .size,
        closeTo(.65, .001),
      );
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    });

    testWidgets('superseded snaps do not emit intermediate indices', (
      tester,
    ) async {
      final controller = SeedSheetController();
      final changes = <int>[];
      await openSnappingSheet(
        tester,
        controller,
        changes,
        points: const [.25, .5, .75],
      );
      controller.snapTo(2);
      await frames(tester, count: 25);
      controller.snapTo(1);
      await frames(tester);
      expect(changes, [2, 1]);
      expect(controller.index, 1);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    });

    for (final handleOnly in [false, true]) {
      testWidgets(
        'sheet handle and drag synchronize controller ($handleOnly)',
        (tester) async {
          final controller = SeedSheetController();
          final changes = <int>[];
          await openSnappingSheet(
            tester,
            controller,
            changes,
            points: const [.25, .75],
            handleOnly: handleOnly,
          );
          await tester.tap(sheetHandle);
          await tester.pump(const Duration(milliseconds: 119));
          expect(changes, isEmpty);
          await tester.pump(const Duration(milliseconds: 1));
          await tester.pumpAndSettle();
          expect(changes, [1]);
          expect(controller.index, 1);
          await pumpPastWebDragLock(tester);
          await tester.drag(sheetHandle, const Offset(0, 260));
          await tester.pumpAndSettle();
          expect(controller.index, 0);
          expect(changes.last, 0);
          await tester.pumpWidget(const SizedBox());
          controller.dispose();
        },
      );
    }

    testWidgets(
      'sheet body drag reports only the final snap and synchronizes controller',
      (tester) async {
        final controller = SeedSheetController();
        final changes = <int>[];
        await openSnappingSheet(
          tester,
          controller,
          changes,
          points: const [.25, .5, .75],
        );
        final body = find.descendant(
          of: _bottomSheet,
          matching: find.byType(SingleChildScrollView),
        );
        await pumpPastWebDragLock(tester);
        await tester.dragFrom(tester.getCenter(body), const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(controller.index, 2);
        expect(changes, [2]);
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
      },
    );

    testWidgets(
      'sheet trigger exposes independent outside and Escape policies',
      (tester) async {
        await tester.pumpWidget(
          scaledApp(
            SeedBottomSheetTrigger(
              closeOnInteractOutside: false,
              closeOnEscape: true,
              triggerBuilder: (_, _, toggle) =>
                  TextButton(onPressed: toggle, child: const Text('Open')),
              builder: (_) =>
                  const SeedBottomSheet(content: Text('Sheet body')),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect(find.text('Sheet body'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Sheet body'), findsNothing);
      },
    );
  });

  group('programmatic snap', () {
    testWidgets(
      'sheet supports min and max programmatic snap without overflow',
      (tester) async {
        final controller = SeedSheetController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          koreanApp(
            SeedSnappingBottomSheet(
              controller: controller,
              sheet: SeedBottomSheet(
                title: 'A sheet title',
                description: 'Some description',
                footer: const Text('Footer'),
                content: Column(
                  children: List.generate(30, (i) => Text('Line $i')),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        controller.snapTo(0);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        controller.snapTo(2);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('MenuSheet layout', () {
    if (!kIsWeb) setUpAll(loadSeedTestFonts);

    testWidgets('menu sheet stays centered within safe areas on wide devices', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      for (final size in [const Size(390, 800), const Size(900, 700)]) {
        const padding = EdgeInsets.only(left: 18, right: 74, bottom: 24);
        await mountInViewport(
          tester,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showSeedMenuSheet<void>(
                context: context,
                title: '게시글 추가 옵션',
                // This layout test measures the optional visible footer.
                showCancelButton: true,
                groups: menuGroups,
              ),
              child: const Text('Open'),
            ),
          ),
          size: size,
          padding: padding,
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        final sheet = tester.getRect(find.byType(SeedMenuSheet));
        final material = find.descendant(
          of: find.byType(SeedMenuSheet),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Material &&
                w.borderRadius ==
                    const BorderRadius.vertical(top: Radius.circular(20)),
          ),
        );
        final surface = tester.getRect(material);
        expect(surface.width, (size.width - 92).clamp(0, 480));
        expect(surface.center.dx, (18 + size.width - 74) / 2);
        final close = tester.getRect(find.text('닫기'));
        expect(close.center.dx, surface.center.dx);
        final group = tester.getRect(
          find.descendant(
            of: find.byType(SeedMenuSheet),
            matching: find.byWidgetPredicate(
              (w) => w is Material && w.borderRadius == SeedBorderRadius.r4,
            ),
          ),
        );
        expect(group.left - surface.left, 16);
        expect(surface.right - group.right, 16);
        expect(sheet.bottom, lessThanOrEqualTo(size.height));
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('닫기'));
        await tester.pumpAndSettle();
      }
    });

    testWidgets(
      'long menu groups scroll while the cancel action stays visible',
      (tester) async {
        addTearDown(tester.view.reset);
        await mountInViewport(
          tester,
          SeedMenuSheet(
            title: '메뉴',
            groups: [
              SeedMenuGroupData(
                items: List.generate(
                  30,
                  (i) => SeedMenuItemData(label: '항목 $i'),
                ),
              ),
            ],
          ),
          size: const Size(390, 480),
          scale: 2,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('닫기').hitTestable(), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('항목 29'),
          250,
          scrollable: find.byType(Scrollable),
        );
        expect(find.text('항목 29').hitTestable(), findsOneWidget);
        expect(find.text('닫기').hitTestable(), findsOneWidget);
      },
    );
  });

  group('bottom sheet transition callbacks', () {
    testWidgets('reports entrance, pop result and overlay removal in order', (
      tester,
    ) async {
      final events = <String>[];
      final content = find.text('Sheet content');
      await tester.pumpWidget(
        _sheetLauncher((context) {
          showSeedBottomSheet<int>(
            context: context,
            child: const SeedBottomSheet(content: Text('Sheet content')),
            onAnimationEnd: (open) {
              expect(content.evaluate().isNotEmpty, open);
              events.add(open ? 'entered' : 'exited');
            },
          ).then((result) => events.add('pop:$result'));
        }),
      );

      await tester.tap(find.text('Open sheet'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final route = ModalRoute.of(tester.element(content))!;
      expect(route.animation!.value, allOf(greaterThan(0), lessThan(1)));
      expect(events, isEmpty);
      await tester.pumpAndSettle();
      expect(route.animation!.value, 1);
      expect(events, ['entered']);

      route.navigator!.pop(7);
      await tester.pump();
      expect(content, findsOneWidget);
      expect(events, ['entered', 'pop:7']);
      await tester.pumpAndSettle();
      expect(events, ['entered', 'pop:7', 'exited']);
    });

    for (final skipAnimation in [true, false]) {
      testWidgets(
        'skipAnimation=$skipAnimation preserves completion order when popped immediately',
        (tester) async {
          final events = <String>[];
          final content = find.text('Sheet content');
          await tester.pumpWidget(
            _sheetLauncher((context) {
              showSeedBottomSheet<int>(
                context: context,
                skipAnimation: skipAnimation,
                builder: (_) =>
                    const SeedBottomSheet(content: Text('Sheet content')),
                onAnimationEnd: (open) {
                  expect(content.evaluate().isNotEmpty, open);
                  events.add(open ? 'entered' : 'exited');
                },
              ).then((result) => events.add('pop:$result'));
            }),
          );

          await tester.tap(find.text('Open sheet'));
          await tester.pump();
          final navigator = Navigator.of(tester.element(content));
          if (skipAnimation) {
            expect(events, ['entered']);
            navigator.pop(7);
            await tester.pumpAndSettle();
            expect(events, ['entered', 'pop:7', 'exited']);
          } else {
            await tester.pump(const Duration(milliseconds: 30));
            expect(events, isEmpty);
            navigator.pop(7);
            await tester.pumpAndSettle();
            expect(events, ['pop:7', 'exited']);
          }
        },
      );
    }
  });

  group('modal toggle', () {
    testWidgets(
      'exposed close button targets its own route below a non-modal sheet',
      (tester) async {
        await tester.pumpWidget(seedApp(const SizedBox()));
        final context = tester.element(find.byType(Scaffold));
        showSeedBottomSheet<void>(
          context: context,
          child: const SeedBottomSheet(
            title: 'Lower sheet',
            content: SizedBox(height: 300),
          ),
        );
        await tester.pumpAndSettle();
        showSeedBottomSheet<void>(
          context: context,
          modal: false,
          child: const SeedBottomSheet(
            title: 'Upper sheet',
            showCloseButton: false,
            content: SizedBox(height: 60),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
        expect(find.text('Lower sheet'), findsNothing);
        expect(find.text('Upper sheet'), findsOneWidget);
      },
    );

    testWidgets(
      'BottomSheet modal changes remove barrier without remounting sheet',
      (tester) async {
        final modal = ValueNotifier(true);
        addTearDown(modal.dispose);
        var backgroundTaps = 0;
        await tester.pumpWidget(
          seedApp(
            Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => backgroundTaps++,
                    child: const Text('background'),
                  ),
                  TextButton(
                    onPressed: () => showSeedBottomSheet<void>(
                      context: context,
                      modalListenable: modal,
                      child: const SeedBottomSheet(
                        title: 'sheet',
                        content: SeedTextField(label: 'value'),
                      ),
                    ),
                    child: const Text('open'),
                  ),
                ],
              ),
            ),
          ),
        );
        final baselineBarriers = find
            .byWidgetPredicate(
              (w) => w is ModalBarrier || w is AnimatedModalBarrier,
            )
            .evaluate()
            .length;
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(EditableText), 'retained');
        final sheetContext = tester.element(find.byType(SeedBottomSheet));
        final scope = FocusScope.of(sheetContext);
        final defaultTraversal = Navigator.of(sheetContext)
            .widget
            .routeTraversalEdgeBehavior;
        expect(scope.traversalEdgeBehavior, TraversalEdgeBehavior.closedLoop);
        final barriers = find.byWidgetPredicate(
          (w) => w is ModalBarrier || w is AnimatedModalBarrier,
        );
        expect(barriers, findsWidgets);
        modal.value = false;
        await tester.pumpAndSettle();
        expect(barriers, findsNWidgets(baselineBarriers));
        expect(scope.traversalEdgeBehavior, defaultTraversal);
        expect(find.text('retained'), findsOneWidget);
        await tester.tapAt(const Offset(65, 24));
        await tester.pumpAndSettle();
        expect(backgroundTaps, 1);
        expect(find.text('sheet'), findsOneWidget);
        modal.value = true;
        await tester.pumpAndSettle();
        expect(barriers, findsWidgets);
        expect(scope.traversalEdgeBehavior, TraversalEdgeBehavior.closedLoop);
        expect(find.text('retained'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      },
    );
  });

  group('dismissal policies and snapping callbacks', () {
    Future<void> mount(
      WidgetTester tester,
      Widget child, {
      double width = 390,
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: SeedThemeData.light().toThemeData(),
          home: Scaffold(body: child),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('outside and drag policies are independent', (tester) async {
      final reasons = <SeedOverlayDismissReason>[];
      await mount(
        tester,
        SeedBottomSheetTrigger(
          closeOnInteractOutside: false,
          onOpenChange: (open, reason) {
            if (!open) reasons.add(reason);
          },
          triggerBuilder: (_, open, toggle) =>
              TextButton(onPressed: toggle, child: const Text('Open')),
          builder: (_) => const SeedBottomSheet(
            title: 'Sheet title',
            content: SizedBox(height: 300),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(20, 30));
      await tester.pumpAndSettle();
      expect(find.text('Sheet title'), findsOneWidget);
      await pumpPastWebDragLock(tester);
      await tester.fling(find.text('Sheet title'), const Offset(0, 250), 1200);
      await tester.pumpAndSettle();
      expect(find.text('Sheet title'), findsNothing);
      expect(reasons, [SeedOverlayDismissReason.drag]);
    });

    testWidgets('a rejected drag restores the open sheet position', (
      tester,
    ) async {
      await mount(
        tester,
        SeedBottomSheetTrigger(
          canClose: (reason) => reason != SeedOverlayDismissReason.drag,
          triggerBuilder: (_, open, toggle) =>
              TextButton(onPressed: toggle, child: const Text('Open')),
          builder: (_) => const SeedBottomSheet(
            title: 'Sheet title',
            content: SizedBox(height: 300),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final title = find.text('Sheet title');
      final position = tester.getTopLeft(title);
      await pumpPastWebDragLock(tester);
      await tester.fling(title, const Offset(0, 250), 1200);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(title), position);
    });

    testWidgets('only the resize handle preserves text field focus', (
      tester,
    ) async {
      final changes = <int>[];
      await mount(
        tester,
        SeedSnappingBottomSheet(
          snapPoints: const [
            SeedSheetSnapPoint.fraction(.5),
            SeedSheetSnapPoint.fraction(.85),
          ],
          initialSnapIndex: 1,
          onSnapChanged: changes.add,
          sheet: const SeedBottomSheet(
            title: 'Sheet title',
            showHandle: true,
            content: TextField(),
          ),
        ),
      );
      final field = find.byType(EditableText);
      await tester.showKeyboard(field);
      final focus = tester.widget<EditableText>(field).focusNode;
      await pumpPastWebDragLock(tester);
      await tester.drag(
        handle,
        const Offset(0, 280),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(changes, [0]);
      expect(focus.hasPrimaryFocus, isTrue);

      await tester.tapAt(
        tester.getTopLeft(surface) + const Offset(36, 36),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isFalse);
      await tester.drag(
        handle,
        const Offset(0, -280),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(changes, [0, 1]);
      expect(focus.hasFocus, isFalse);
    });

    testWidgets('snapping sheet forwards close and handle callbacks', (
      tester,
    ) async {
      var closes = 0, taps = 0, updates = 0, ends = 0;
      await mount(
        tester,
        SeedBottomSheetTrigger(
          snapPoints: const [
            SeedSheetSnapPoint.fraction(.4),
            SeedSheetSnapPoint.fraction(.8),
          ],
          handleOnly: true,
          triggerBuilder: (_, open, toggle) =>
              TextButton(onPressed: toggle, child: const Text('Open')),
          builder: (_) => SeedBottomSheet(
            title: 'Snap sheet',
            showHandle: true,
            onClosePressed: () => closes++,
            onHandleTap: () => taps++,
            onHandleDrag: (_) => updates++,
            onHandleDragEnd: () => ends++,
            content: const SizedBox(height: 100),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final sheet = find.byType(SeedBottomSheet);
      final handle = find
          .descendant(
            of: sheet,
            matching: find.byWidgetPredicate(
              (w) => w is GestureDetector && w.onVerticalDragUpdate != null,
            ),
          )
          .first;
      await tester.tap(handle);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      await pumpPastWebDragLock(tester);
      await tester.drag(handle, const Offset(0, 100));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect((closes, taps, ends), (1, 1, 1));
      expect(updates, greaterThan(0));
      expect(find.text('Snap sheet'), findsOneWidget);
    });
  });

  group('drag dismissal without backdrop dismissal', () {
    testWidgets('sheet drag can dismiss independently of the backdrop', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppTopLeft(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showSeedBottomSheet<void>(
                context: context,
                isDismissible: false,
                dragDismissible: true,
                snapPoints: const [SeedSheetSnapPoint.fraction(.5)],
                handleOnly: true,
                child: const SeedBottomSheet(
                  title: 'Snapping sheet',
                  showHandle: true,
                  content: Text('Body'),
                ),
              ),
              child: const Text('Show'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();
      final sheet = find.byType(SeedBottomSheet);
      expect(sheet, findsOneWidget);
      final handle = find
          .descendant(
            of: sheet,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is GestureDetector &&
                  widget.onVerticalDragUpdate != null,
            ),
          )
          .first;
      await pumpPastWebDragLock(tester);
      await tester.drag(handle, const Offset(0, 140));
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
    });
  });

  group('snapping sheet footer', () {
    testWidgets('a snapping sheet footer follows the body content', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: SeedThemeData.light(fontFamily: seedTestFontFamily)
              .toThemeData(),
          home: Scaffold(
            body: SeedBottomSheetTrigger(
              snapPoints: const [
                SeedSheetSnapPoint.fraction(.4),
                SeedSheetSnapPoint.fraction(1),
              ],
              triggerBuilder: (_, open, toggle) =>
                  TextButton(onPressed: toggle, child: const Text('Open')),
              builder: (_) => const SeedBottomSheet(
                title: 'Sheet',
                content: SizedBox(height: 80, child: Text('Body')),
                footer: Text('Footer note'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final body = tester.getRect(find.text('Body'));
      final footer = tester.getRect(find.text('Footer note'));
      // Body (80px box) is followed directly by the footer, not pushed to the
      // bottom of the expanded sheet viewport.
      expect(footer.top - body.top, lessThan(80 + 60));
    });
  });

  group('Close button feedback', () {
    testWidgets('close icon scales on press and stays full size on hover', (
      tester,
    ) async {
      var closes = 0;
      await tester.pumpWidget(
        seedAppCentered(
          SeedBottomSheet(
            content: const SizedBox(height: 100),
            onClosePressed: () => closes++,
          ),
        ),
      );
      final icon = find.byIcon(Icons.close_rounded);
      final center = tester.getCenter(icon);
      final width = tester.getRect(icon).width;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(center);
      await tester.pumpAndSettle();
      expect(tester.getRect(icon).width, closeTo(width, 0.01));
      await mouse.down(center);
      await tester.pump(kPressTimeout);
      await tester.pumpAndSettle();
      expect(tester.getRect(icon).width, closeTo(width * 26 / 28, 0.01));
      await mouse.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(icon).width, closeTo(width, 0.01));
      expect(closes, 1);
    });
  });

  group('Sheet footer above the keyboard', () {
    testWidgets(
      'a short lifted snap reveals the caret and retains body scroll ownership',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(914, 411);
        tester.view.viewPadding = const FakeViewPadding(top: 28);
        tester.view.padding = tester.view.viewPadding;
        addTearDown(tester.view.reset);
        final settled = <int>[];
        var submitted = false;
        await tester.pumpWidget(koreanApp(const SizedBox.shrink()));
        showSeedBottomSheet<void>(
          context: tester.element(find.byType(Scaffold)),
          snapPoints: const [
            SeedSheetSnapPoint.fraction(.5),
            SeedSheetSnapPoint.fraction(.85),
          ],
          initialSnapIndex: 1,
          onSnapChange: (index, _) => settled.add(index),
          child: SeedBottomSheet(
            title: 'Share',
            showHandle: true,
            content: const Column(
              children: [
                SizedBox(height: 180),
                TextField(),
                SizedBox(height: 60),
              ],
            ),
            footer: TextButton(
              onPressed: () => submitted = true,
              child: const Text('Send'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final initial = tester.getRect(surface);
        final field = find.byType(TextField);
        final body = Scrollable.of(tester.element(field));
        await tester.showKeyboard(field);
        tester.testTextInput.enterText('draft');
        await tester.pumpAndSettle();
        for (final inset in [60.0, 130.0, 220.0, 261.0]) {
          tester.view.viewInsets = FakeViewPadding(bottom: inset);
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pumpAndSettle();
        final editor = find.byType(EditableText);
        final state = tester.state<EditableTextState>(editor);
        expect(state.widget.focusNode.hasPrimaryFocus, isTrue);
        final render = state.renderEditable;
        final caret = render
            .getLocalRectForCaret(state.widget.controller.selection.extent)
            .shift(render.localToGlobal(Offset.zero));
        final viewport = tester.getRect(find.byWidget(body.widget));
        expect(viewport.top, greaterThanOrEqualTo(28));
        expect(viewport.bottom, lessThanOrEqualTo(150));
        expect(caret.top, greaterThanOrEqualTo(viewport.top));
        expect(caret.bottom, lessThanOrEqualTo(viewport.bottom));
        expect(editor.hitTestable(), findsOneWidget);
        expect(closeButton.hitTestable(), findsOneWidget);
        expect(handle.hitTestable(), findsOneWidget);
        expect(Scrollable.of(tester.element(field)), same(body));
        tester.testTextInput.enterText('draft continued');
        await tester.pumpAndSettle();
        expect(state.widget.controller.text, 'draft continued');
        expect(editor.hitTestable(), findsOneWidget);
        expect(state.widget.focusNode.hasPrimaryFocus, isTrue);
        await tester.tap(find.text('Send'));
        await tester.pumpAndSettle();
        expect(submitted, isTrue);
        // On Android, Flutter unfocuses the field on an outside touch only on web.
        expect(state.widget.focusNode.hasPrimaryFocus, !kIsWeb);
        body.position.jumpTo(0);
        await tester.pumpAndSettle();
        expect(body.position.pixels, 0);
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpAndSettle();
        expect(tester.getRect(surface), initial);
        expect(settled, [1]);
        expect(state.widget.focusNode.hasPrimaryFocus, !kIsWeb);
        await tester.tap(closeButton);
        await tester.pumpAndSettle();
        expect(surface, findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets(
      'lifted Android snap handle clears the system gesture inset',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(412, 864);
        tester.view.viewPadding = const FakeViewPadding(top: 50.3);
        tester.view.padding = tester.view.viewPadding;
        tester.view.systemGestureInsets = const FakeViewPadding(top: 62.5);
        addTearDown(tester.view.reset);
        final changes = <int>[];
        final settled = <int>[];
        final positions = <double>[];
        await tester.pumpWidget(const MaterialApp(home: Scaffold()));
        showSeedBottomSheet<void>(
          context: tester.element(find.byType(Scaffold)),
          snapPoints: const [
            SeedSheetSnapPoint.fraction(.5),
            SeedSheetSnapPoint.fraction(.85),
          ],
          initialSnapIndex: 1,
          onSnapChanged: changes.add,
          onSnapChange: (index, _) => settled.add(index),
          onPositionChange: positions.add,
          child: const SeedBottomSheet(showHandle: true, content: TextField()),
        );
        await tester.pumpAndSettle();
        await tester.showKeyboard(find.byType(TextField));
        tester.view.viewInsets = const FakeViewPadding(bottom: 336);
        await tester.pumpAndSettle();
        final center = tester.getCenter(handle);
        expect(center.dy, greaterThan(tester.view.systemGestureInsets.top));
        final lifted = tester.getRect(surface);
        expect(lifted.top, closeTo(62.5, .01));
        expect(lifted.bottom, closeTo(528, .01));

        final drag = await tester.startGesture(center);
        for (var i = 0; i < 6; i++) {
          await drag.moveBy(const Offset(0, 40));
          await tester.pump(const Duration(milliseconds: 40));
        }
        await drag.up();
        await tester.pumpAndSettle();
        expect(tester.getRect(surface), lifted);
        expect(positions.last, closeTo(lifted.height, .01));

        tester.view.viewInsets = const FakeViewPadding();
        await tester.pumpAndSettle();
        final low = tester.getRect(surface);
        expect(low.bottom, closeTo(864, .01));
        expect(low.height, closeTo(864 * .4, .01));
        expect(positions.last, closeTo(low.height, .01));
        expect(changes, [0]);
        expect(settled, [1, 0]);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      skip: kIsWeb,
    );

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
        'keyboard lifts snap surface without changing stops on $platform',
        (tester) async {
          final top = platform == TargetPlatform.iOS ? 54.0 : 20.0;
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(402, 800);
          tester.view.viewPadding = FakeViewPadding(top: top);
          tester.view.padding = tester.view.viewPadding;
          addTearDown(tester.view.reset);
          final focus = FocusNode();
          addTearDown(focus.dispose);
          final controller = SeedSheetController();
          addTearDown(controller.dispose);
          final changes = <int>[];
          final active = <int>[];
          final settled = <int>[];
          final positions = <double>[];
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: platform),
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showSeedBottomSheet<void>(
                      context: context,
                      snapPoints: const [
                        SeedSheetSnapPoint.fraction(.5),
                        SeedSheetSnapPoint.fraction(.85),
                      ],
                      snapController: controller,
                      onSnapChanged: changes.add,
                      onActiveSnapChange: (index, _) => active.add(index),
                      onSnapChange: (index, _) => settled.add(index),
                      onPositionChange: positions.add,
                      child: SeedBottomSheet(
                        showHandle: true,
                        content: Column(
                          children: [
                            const SizedBox(height: 180),
                            TextField(focusNode: focus),
                          ],
                        ),
                        footer: const SizedBox(height: 48, child: Text('Send')),
                      ),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          final closed = tester.getRect(surface);
          controller.snapTo(1);
          focus.requestFocus();
          await tester.pump();
          for (final inset in [40.0, 160.0, 300.0, 280.0, 300.0]) {
            tester.view.viewInsets = FakeViewPadding(bottom: inset);
            await tester.pump(const Duration(milliseconds: 40));
            final rect = tester.getRect(surface);
            expect(rect.bottom, closeTo(800 - inset, .01));
            expect(
              rect.height,
              closeTo(math.min(800 * .9, 800 - inset - math.max(26, top)), .01),
            );
          }
          await tester.pumpAndSettle();
          final lifted = tester.getRect(surface);
          expect(changes, [1]);
          expect(settled, [0, 1]);
          await pumpPastWebDragLock(tester);
          await tester.drag(handle, const Offset(0, 220));
          await tester.pumpAndSettle();
          expect(controller.index, 0);
          expect(tester.getRect(surface), lifted);
          expect(positions.last, closeTo(lifted.height, .01));
          expect(
            tester.getBottomLeft(find.byType(TextField)).dy,
            lessThan(tester.getTopLeft(find.text('Send')).dy),
          );
          expect(focus.hasFocus, isTrue);
          tester.view.viewInsets = const FakeViewPadding();
          await tester.pumpAndSettle();
          expect(tester.getRect(surface), closed);
          expect(focus.hasFocus, isTrue);
          expect(changes, [1, 0]);
          expect(active, [0, 1, 0]);
          expect(settled, [0, 1, 0]);
        },
      );
    }
    for (final (fixed, reposition, pixels, fraction, height) in [
      (false, true, 360.0, null, 360.0),
      (false, true, null, .7, 350.0),
      (true, true, null, null, 375.0),
      // Opt-out keeps the bottom anchored while the inner surface still
      // caps itself at the visible viewport height.
      (false, false, null, null, 500.0),
    ]) {
      testWidgets(
        'handle-only keyboard height respects fixed=$fixed reposition=$reposition cap=${pixels ?? fraction}',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(402, 800);
          addTearDown(tester.view.reset);
          await tester.pumpWidget(const MaterialApp(home: Scaffold()));
          showSeedBottomSheet<void>(
            context: tester.element(find.byType(Scaffold)),
            fixed: fixed,
            repositionInputs: reposition,
            handleOnly: true,
            snapPoints: const [SeedSheetSnapPoint.fraction(.85)],
            child: SeedBottomSheet(
              maxHeight: pixels,
              maxHeightFraction: fraction,
              content: const TextField(),
            ),
          );
          await tester.pumpAndSettle();
          await tester.showKeyboard(find.byType(TextField));
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          await tester.pumpAndSettle();
          final rect = tester.getRect(surface);
          expect(rect.bottom, reposition ? 500 : 800);
          expect(rect.height, closeTo(height, .01));
        },
      );
    }

    for (final snapping in [false, true]) {
      testWidgets(
        'fixed ${snapping ? 'snapping' : 'ordinary'} sheet footer stays usable above the iOS keyboard',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(402, 874);
          tester.view.viewPadding = const FakeViewPadding(top: 54, bottom: 34);
          tester.view.padding = tester.view.viewPadding;
          addTearDown(tester.view.reset);
          var actions = 0;
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: TargetPlatform.iOS),
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showSeedBottomSheet<void>(
                      context: context,
                      fixed: true,
                      skipAnimation: true,
                      snapPoints: snapping
                          ? const [SeedSheetSnapPoint.fraction(.9)]
                          : null,
                      child: SeedBottomSheet(
                        title: 'Keyboard layout',
                        content: const Column(
                          children: [TextField(), SizedBox(height: 560)],
                        ),
                        footer: TextButton(
                          onPressed: () => actions++,
                          child: const Text('Save'),
                        ),
                      ),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          final footer = find.widgetWithText(TextButton, 'Save');
          final closedBottom = tester.getBottomLeft(footer).dy;
          expect(closedBottom, greaterThan(544));
          final input = find.byType(TextField);
          await tester.showKeyboard(input);
          tester.view.padding = const FakeViewPadding(top: 54);
          tester.view.viewInsets = const FakeViewPadding(bottom: 330);
          await tester.pumpAndSettle();

          expect(tester.getBottomLeft(footer).dy, lessThanOrEqualTo(544));
          await tester.tap(footer);
          await tester.pumpAndSettle();
          expect(actions, 1);
          tester.view.viewInsets = const FakeViewPadding();
          tester.view.padding = tester.view.viewPadding;
          await tester.pumpAndSettle();
          expect(tester.getBottomLeft(footer).dy, closeTo(closedBottom, 1));
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
