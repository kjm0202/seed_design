import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/official_spec.dart';
import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

// Official packages/css/recipes/side-panel.css:133-201:
// Header min(70+safeTop), body flex:1 overflow-y:auto with pb48,
// footer outside body with x6 horizontal / top16 / bottom24 padding.
Future<void> _mount(
  WidgetTester tester, {
  required Size size,
  required double textScale,
  required bool showHeader,
  required bool showFooter,
  required int rows,
  VoidCallback? onClose,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Align(
          alignment: Alignment.centerRight,
          child: SeedSidePanel(
            title: showHeader ? '상세 정보' : '',
            description: showHeader ? '긴 설명과 본문' : null,
            showCloseButton: showHeader,
            semanticsLabel: '패널 테스트',
            onClose: onClose,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var index = 0; index < rows; index++)
                  Text('본문 $index', style: const TextStyle(fontSize: 16)),
              ],
            ),
            footer: showFooter
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SeedButton(label: '닫기', onPressed: onClose ?? () {}),
                      const SizedBox(height: 8),
                      SeedButton(label: '확인', onPressed: () {}),
                    ],
                  )
                : null,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> mount(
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

void main() {
  setUpAll(loadOfficialSpec);
  final bodyScroll = find.ancestor(
    of: find.text('본문 0'),
    matching: find.byType(Scrollable),
  );

  for (final viewport in [390.0, 800.0, 1024.0, 1440.0]) {
    for (final size in SeedSidePanelSize.values) {
      testWidgets('SidePanel $viewport ${size.name} respects 80% cap', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(viewport, 800);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: SeedThemeData.light().toThemeData(),
            home: Align(
              alignment: Alignment.centerRight,
              child: SeedSidePanel(
                title: 'Panel',
                size: size,
                body: const Text('Content'),
              ),
            ),
          ),
        );
        expect(
          tester.getSize(find.byType(SeedSidePanel)).width,
          closeTo(math.min(size.width, viewport * .8), .01),
        );
        expect(tester.getRect(find.byType(SeedSidePanel)).right, viewport);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final fromRight in [true, false]) {
    testWidgets('SidePanel safe area and explicit maxWidth $fromRight', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 800);
      addTearDown(tester.view.reset);
      Future<void> mount(double? maxWidth) => tester.pumpWidget(
        MaterialApp(
          theme: SeedThemeData.light().toThemeData(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(800, 800),
              padding: EdgeInsets.only(left: 20, right: 40),
            ),
            child: Align(
              alignment: fromRight
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: SeedSidePanel(
                title: 'Panel',
                fromRight: fromRight,
                maxWidth: maxWidth,
                body: const Text('Content'),
              ),
            ),
          ),
        ),
      );
      await mount(null);
      expect(
        tester.getSize(find.byType(SeedSidePanel)).width,
        closeTo(740 * .8 + (fromRight ? 40 : 20), .01),
      );
      // A caller override retains the existing Flutter width contract.
      await mount(700);
      expect(
        tester.getSize(find.byType(SeedSidePanel)).width,
        closeTo(700 + (fromRight ? 40 : 20), .01),
      );
      expect(tester.takeException(), isNull);
    });
  }
  group('body scroll, close and focus', () {
    for (final width in [320.0, 390.0, 800.0]) {
      for (final scale in [1.0, 1.5, 2.0]) {
        testWidgets('only the body scrolls, footer stays fixed '
            '$width × $scale', (tester) async {
          await _mount(
            tester,
            size: Size(width, 700),
            textScale: scale,
            showHeader: true,
            showFooter: true,
            rows: 80,
          );
          final scrolls = find.descendant(
            of: find.byType(SeedSidePanel),
            matching: find.byType(Scrollable),
          );
          final positions = tester.stateList<ScrollableState>(scrolls);
          final position = tester.state<ScrollableState>(bodyScroll).position;
          expect(
            positions
                .where((state) => state.position.maxScrollExtent > 0)
                .map((state) => state.position),
            [position],
          );
          expect(position.maxScrollExtent, greaterThan(0));
          expect(position.viewportDimension, lessThan(700));
          final footer = find.widgetWithText(SeedButton, '닫기');
          final beforeFooter = tester.getRect(footer);
          final header = tester.getRect(find.text('상세 정보'));
          position.jumpTo(position.maxScrollExtent);
          await tester.pumpAndSettle();
          expect(position.pixels, closeTo(position.maxScrollExtent, .01));
          expect(tester.getRect(footer), beforeFooter);
          expect(tester.getRect(find.text('상세 정보')), header);
          expect(find.text('본문 79').hitTestable(), findsOneWidget);
          final endRow = tester.getRect(find.text('본문 79'));
          expect(endRow.bottom, lessThanOrEqualTo(beforeFooter.top));
          expect(tester.takeException(), isNull);
        });

        testWidgets('header and footer may be absent, body fills their space '
            '$width × $scale', (tester) async {
          await _mount(
            tester,
            size: Size(width, 700),
            textScale: scale,
            showHeader: false,
            showFooter: false,
            rows: 80,
          );
          final position = tester.state<ScrollableState>(bodyScroll).position;
          expect(position.viewportDimension, closeTo(700, 1));
          expect(tester.getTopLeft(find.text('본문 0')).dy, closeTo(0, .5));
          expect(find.widgetWithText(SeedButton, '닫기'), findsNothing);
          position.jumpTo(position.maxScrollExtent);
          await tester.pumpAndSettle();
          expect(find.text('본문 79').hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('short panel high text scale keeps body scrollable and '
        'does not overflow its footer', (tester) async {
      await _mount(
        tester,
        size: const Size(320, 520),
        textScale: 2,
        showHeader: true,
        showFooter: true,
        rows: 80,
      );
      final position = tester.state<ScrollableState>(bodyScroll).position;
      expect(position.viewportDimension, greaterThan(0));
      expect(
        tester.getRect(find.widgetWithText(SeedButton, '닫기')).bottom,
        lessThanOrEqualTo(520),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('oversized custom footer stays reachable in a short panel', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      var saves = 0;
      await mount(
        tester,
        SeedSidePanel(
          title: '상세 정보',
          body: Column(children: List.generate(40, (i) => Text('본문 $i'))),
          footer: Column(
            children: [
              const SizedBox(height: 280),
              SeedButton(label: '저장', onPressed: () => saves++),
            ],
          ),
          onClose: () {},
        ),
        size: const Size(850, 260),
        padding: const EdgeInsets.only(top: 12, bottom: 20),
        scale: 2,
      );

      expect(tester.takeException(), isNull);
      final bodyPosition = tester.state<ScrollableState>(bodyScroll).position;
      expect(bodyPosition.viewportDimension, greaterThan(0));
      expect(find.byIcon(Icons.close).hitTestable(), findsOneWidget);
      final save = find.widgetWithText(SeedButton, '저장');
      expect(save.hitTestable(), findsNothing);
      final bodyRect = tester.getRect(bodyScroll);
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      expect(save.hitTestable(), findsOneWidget);
      expect(tester.getRect(save).bottom, lessThanOrEqualTo(240));
      expect(tester.getRect(bodyScroll), bodyRect);
      await tester.tap(save);
      expect(saves, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'side panel close calls back and can open with fresh body focus',
      (tester) async {
        var closes = 0;
        Future<void> mount() => _mount(
          tester,
          size: const Size(390, 700),
          textScale: 1,
          showHeader: true,
          showFooter: true,
          rows: 80,
          onClose: () => closes++,
        );
        await mount();
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(closes, 1);
        await mount();
        expect(tester.state<ScrollableState>(bodyScroll).position.pixels, 0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'modal SidePanel closes and background field remains focusable',
      (tester) async {
        tester.view.physicalSize = const Size(390, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final focus = FocusNode();
        addTearDown(focus.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: SeedThemeData.light().toThemeData(),
            home: Scaffold(
              body: Column(
                children: [
                  TextField(focusNode: focus),
                  Builder(
                    builder: (context) => SeedButton(
                      label: '패널 열기',
                      onPressed: () => showSeedSidePanel<void>(
                        context: context,
                        title: '상세 정보',
                        body: const Text('읽을 수 있는 본문'),
                        footer: const Text('고정 푸터'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();
        expect(focus.hasFocus, isTrue);
        await tester.tap(find.widgetWithText(SeedButton, '패널 열기'));
        await tester.pumpAndSettle();
        expect(find.byType(SeedSidePanel), findsOneWidget);
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.byType(SeedSidePanel), findsNothing);
        // The button used to launch the modal may itself take focus on tap.
        // React does not promise restoration to a different TextField.
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();
        expect(focus.hasFocus, isTrue);
        await tester.tap(find.widgetWithText(SeedButton, '패널 열기'));
        await tester.pumpAndSettle();
        expect(find.byType(SeedSidePanel), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
  group('accessible name', () {
    testWidgets(
      'SidePanel keeps an accessible name when the title is visually hidden',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: SeedThemeData.light().toThemeData(),
              home: Scaffold(
                body: SeedSidePanel(
                  title: '',
                  semanticsLabel: 'Side Panel',
                  body: const Text('Content'),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.getSemantics(find.byType(SeedSidePanel)).label,
            'Side Panel',
          );
          expect(find.text('Side Panel'), findsNothing);
          expect(find.text('Content'), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'SidePanel derives the default accessible name from its visible title',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: SeedThemeData.light().toThemeData(),
              home: const Scaffold(
                body: SeedSidePanel(title: '설정', body: Text('Content')),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.getSemantics(find.byType(SeedSidePanel)).label, '설정');
          expect(find.text('설정'), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          semantics.dispose();
        }
      },
    );
  });

  group('width cap on resize', () {
    setUpAll(loadSeedTestFonts);

    for (final size in [const Size(390, 844), const Size(800, 800)]) {
      for (final fromRight in [true, false]) {
        testWidgets(
          'SidePanel official 80vw cap and edge at $size right=$fromRight',
          (tester) async {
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
                      onPressed: () => showSeedSidePanel<void>(
                        context: context,
                        title: 'Side Panel',
                        body: const SizedBox(height: 50),
                        size: SeedSidePanelSize.medium,
                        fromRight: fromRight,
                      ),
                      child: const Text('Open panel'),
                    ),
                  ),
                ),
              ),
            );
            await tester.tap(find.text('Open panel'));
            await tester.pumpAndSettle();
            final surface = find
                .descendant(
                  of: find.byType(SeedSidePanel),
                  matching: find.byType(Material),
                )
                .first;
            final rect = tester.getRect(surface);
            final cap = size.width * .8;
            expect(rect.width, closeTo(cap, 1));
            expect(rect.left, closeTo(fromRight ? size.width - cap : 0, 1));
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  });

  group('layout and route', () {
    setUpAll(loadSeedTestFonts);

    testWidgets('side panel uses official default width and header geometry', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      for (final size in [const Size(390, 800), const Size(1400, 900)]) {
        await mount(
          tester,
          Align(
            alignment: Alignment.centerRight,
            child: SeedSidePanel(
              title: '상세 정보',
              body: const Text('본문'),
              onClose: () {},
            ),
          ),
          size: size,
        );
        final panel = tester.getRect(find.byType(SeedSidePanel));
        expect(panel.width, (size.width * 0.8).clamp(0, 720));
        expect(panel.right, size.width);
        final title = tester.getRect(find.text('상세 정보'));
        expect(title.top - panel.top, 24);
        expect(title.left - panel.left, 24);
        expect(tester.getTopLeft(find.text('본문')).dy, 70);
        final closeIcon = tester.getRect(find.byIcon(Icons.close));
        expect(closeIcon.size, const Size(22, 22));
        expect(closeIcon.top, 28);
        expect(panel.right - closeIcon.right, 24);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('side panel shows a divider only after scrolling its body', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      for (final dark in [false, true]) {
        await mount(
          tester,
          SeedSidePanel(
            key: ValueKey(dark),
            title: '상세 정보',
            body: Column(children: List.generate(40, (i) => Text('본문 $i'))),
            footer: const Text('고정 액션'),
            onClose: () {},
          ),
          dark: dark,
        );
        final divider = find.byKey(
          const ValueKey('seed-side-panel-scroll-divider'),
        );
        expect(
          (tester.widget<AnimatedContainer>(divider).decoration
                  as BoxDecoration)
              .color,
          Colors.transparent,
        );
        final fog = find.byType(SeedScrollFog);
        expect(tester.getSize(fog).height, 48);
        final overlay = tester.widget<Container>(
          find.descendant(of: fog, matching: find.byType(Container)),
        );
        final gradient =
            (overlay.decoration! as BoxDecoration).gradient! as LinearGradient;
        expect(gradient.begin, Alignment.bottomCenter);
        expect(gradient.end, Alignment.topCenter);
        expect(gradient.colors.map((color) => color.a), [1.0, 0.0]);
        expect(gradient.stops, isNull);
        final footer = tester.getRect(find.text('고정 액션'));
        await tester.drag(bodyScroll, const Offset(0, -200));
        await tester.pumpAndSettle();
        expect(
          (tester.widget<AnimatedContainer>(divider).decoration
                  as BoxDecoration)
              .color,
          officialColor(r'$color.stroke.neutral-muted', dark: dark),
        );
        expect(tester.getRect(find.text('고정 액션')), footer);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
      'side panel routes slide by their own width and honor safe areas',
      (tester) async {
        addTearDown(tester.view.reset);
        const size = Size(1400, 900);
        const padding = EdgeInsets.fromLTRB(30, 20, 70, 24);
        for (final fromRight in [false, true]) {
          await mount(
            tester,
            Builder(
              builder: (context) => TextButton(
                onPressed: () => showSeedSidePanel<void>(
                  context: context,
                  title: '안전 영역',
                  body: const Text('본문'),
                  fromRight: fromRight,
                ),
                child: const Text('Open'),
              ),
            ),
            size: size,
            padding: padding,
          );
          await tester.tap(find.text('Open'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          final panel = find.byType(SeedSidePanel);
          final slide = tester.widget<SlideTransition>(
            find.ancestor(of: panel, matching: find.byType(SlideTransition)),
          );
          final bounds = tester.getRect(panel);
          final edgeInset = fromRight ? padding.right : padding.left;
          expect(bounds.width, 720 + edgeInset);
          final restingLeft = fromRight ? size.width - bounds.width : 0;
          expect(
            bounds.left,
            closeTo(restingLeft + slide.position.value.dx * bounds.width, 0.01),
          );
          await tester.pumpAndSettle();
          final title = tester.getRect(find.text('안전 영역'));
          expect(title.top, 24 + padding.top);
          final close = tester.getRect(find.byIcon(Icons.close));
          expect(close.top, 28 + padding.top);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(panel, findsNothing);
          expect(tester.takeException(), isNull);
        }
      },
    );
  });

  group('desktop cap', () {
    testWidgets('desktop side panel caps its preferred width at 80%', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        koreanAppCentered(
          const SeedSidePanel(title: 'Panel', width: 720, body: SizedBox()),
        ),
      );
      expect(tester.getSize(find.byType(SeedSidePanel)).width, 640);
    });
  });

  testWidgets(
    'small preset uses the mobile cap and a headerless body stays undivided',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(700, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        seedAppCentered(
          const SeedSidePanel(
            title: '',
            semanticsLabel: 'Details',
            showCloseButton: false,
            size: SeedSidePanelSize.small,
            body: SizedBox(width: double.infinity, height: 1800),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(SeedSidePanel)).width, 560);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        greaterThan(0),
      );
      final divider = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('seed-side-panel-scroll-divider')),
      );
      expect((divider.decoration! as BoxDecoration).color, Colors.transparent);
    },
  );

  group('responsive panel and swipe policy', () {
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

    testWidgets(
      'responsive panel keeps custom content and close configuration',
      (tester) async {
        var closes = 0;
        await mount(
          tester,
          SeedSidePanelTrigger(
            triggerBuilder: (_, open, toggle) =>
                TextButton(onPressed: toggle, child: const Text('Open')),
            builder: (_) => SeedSidePanel(
              title: 'Fallback',
              titleWidget: const Text('Custom title'),
              descriptionWidget: const Text('Custom description'),
              bodyPadding: const EdgeInsets.all(30),
              showCloseButton: true,
              onClose: () => closes++,
              body: const Text('Panel body'),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.text('Custom title'), findsOneWidget);
        expect(find.text('Custom description'), findsOneWidget);
        expect(
          tester
              .widget<SeedBottomSheet>(find.byType(SeedBottomSheet))
              .contentPadding,
          const EdgeInsets.all(30),
        );
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
        expect(closes, 1);
        expect(find.text('Panel body'), findsOneWidget);
      },
    );

    testWidgets(
      'responsive sheet omits a blank panel heading and remains modal',
      (tester) async {
        await mount(
          tester,
          SeedSidePanelTrigger(
            sidePanelModal: false,
            sidePanelBreakpoint: SeedBreakpoint.lg,
            defaultOpen: true,
            triggerBuilder: (_, open, toggle) => const SizedBox(),
            builder: (_) => const SeedSidePanel(
              title: '',
              semanticsLabel: 'Details',
              showCloseButton: false,
              body: Text('Body'),
            ),
          ),
          width: 1024,
        );
        final sheet = tester.widget<SeedBottomSheet>(
          find.byType(SeedBottomSheet),
        );
        expect(sheet.title, isNull);
        expect(sheet.header, isNull);
        expect(find.byType(AnimatedModalBarrier), findsOneWidget);
      },
    );

    for (final modal in [true, false]) {
      testWidgets(
        'wrapped panel updates edge, insets and drag policy (modal=$modal)',
        (tester) async {
          tester.view.padding = const FakeViewPadding(left: 32, right: 12);
          var fromRight = true;
          var dismissible = false;
          var closes = 0;
          late StateSetter update;
          await mount(
            tester,
            StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return SeedSidePanelTrigger(
                  modal: modal,
                  fromRight: fromRight,
                  dismissible: dismissible,
                  defaultOpen: true,
                  triggerBuilder: (_, _, _) => const SizedBox(),
                  builder: (_) => Builder(
                    builder: (_) => SeedSidePanel(
                      title: 'Wrapped',
                      size: SeedSidePanelSize.small,
                      onClose: () => closes++,
                      body: const TextField(),
                    ),
                  ),
                );
              },
            ),
            width: 1024,
          );
          final title = find.text('Wrapped');
          final editor = find.byType(EditableText);
          final state = tester.state(editor);
          expect(tester.getTopLeft(title).dx, 1024 - 480 - 12 + 24);
          update(() => fromRight = false);
          await tester.pumpAndSettle();
          expect(tester.getTopLeft(title).dx, 56);
          expect(tester.state(editor), same(state));
          Future<void> drag(double dx) async {
            await tester.dragFrom(const Offset(260, 42), Offset(dx, 0));
            await tester.pumpAndSettle();
          }

          await drag(180);
          await drag(-180);
          expect(closes, 0);
          update(() => dismissible = true);
          await tester.pumpAndSettle();
          await drag(180);
          expect(closes, 0);
          await drag(-180);
          expect(closes, 1);
        },
      );
    }

    testWidgets('embedded panel keeps its own edge and drag handler', (
      tester,
    ) async {
      var closes = 0;
      await mount(
        tester,
        SeedSidePanelTrigger(
          fromRight: false,
          dismissible: false,
          defaultOpen: true,
          triggerBuilder: (_, _, _) => const SizedBox(),
          builder: (_) => SeedSidePanel(
            title: 'Outer',
            body: SizedBox(
              height: 260,
              child: SeedSidePanel(
                title: 'Inner',
                onClose: () => closes++,
                body: const Text('Details'),
              ),
            ),
          ),
        ),
        width: 1024,
      );
      final inner = find.text('Inner');
      final start = tester.getTopLeft(inner);
      final gesture = await tester.startGesture(tester.getCenter(inner));
      await gesture.moveBy(const Offset(40, 0));
      await gesture.moveBy(const Offset(180, 0));
      await tester.pump();
      expect(tester.getTopLeft(inner).dx, greaterThan(start.dx));
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(closes, 0);
      expect(tester.getTopLeft(inner), start);
      await tester.drag(inner, const Offset(220, 0));
      await tester.pumpAndSettle();
      expect(closes, 1);
      expect(find.text('Outer'), findsOneWidget);
    });

    testWidgets(
      'a left panel follows a slow outward drag and closes by distance',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1024, 800);
        tester.view.padding = const FakeViewPadding(left: 32);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          seedApp(
            SeedSidePanelTrigger(
              fromRight: false,
              defaultOpen: true,
              triggerBuilder: (_, open, toggle) => const SizedBox(),
              builder: (_) => const SeedSidePanel(
                title: 'Left',
                size: SeedSidePanelSize.small,
                body: SizedBox(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final title = find.text('Left');
        expect(tester.getTopLeft(title).dx, 56);
        final gesture = await tester.startGesture(const Offset(360, 42));
        await gesture.moveBy(const Offset(-40, 0));
        await tester.pump(const Duration(milliseconds: 300));
        await gesture.moveBy(const Offset(-110, 0));
        await tester.pump(const Duration(milliseconds: 700));
        expect(tester.getTopLeft(title).dx, closeTo(56 - 150, 1));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(title, findsNothing);
      },
    );

    testWidgets('canceling a panel drag restores without a dismissal request', (
      tester,
    ) async {
      final reasons = <SeedOverlayDismissReason>[];
      await mount(
        tester,
        SeedSidePanelTrigger(
          defaultOpen: true,
          onOpenChange: (open, reason) {
            if (!open) reasons.add(reason);
          },
          triggerBuilder: (_, _, _) => const SizedBox(),
          builder: (_) => const SeedSidePanel(
            title: 'Panel',
            size: SeedSidePanelSize.small,
            body: SizedBox(),
          ),
        ),
        width: 1024,
      );
      final title = find.text('Panel');
      final start = tester.getTopLeft(title);
      double opacity() => tester
          .widget<AnimatedModalBarrier>(find.byType(AnimatedModalBarrier))
          .color
          .value!
          .a;
      final full = opacity();
      Future<TestGesture> drag() async {
        final gesture = await tester.startGesture(tester.getCenter(title));
        await gesture.moveBy(const Offset(40, 0));
        await tester.pump(const Duration(milliseconds: 300));
        await gesture.moveBy(const Offset(110, 0));
        await tester.pump(const Duration(milliseconds: 700));
        expect(tester.getTopLeft(title).dx, closeTo(start.dx + 150, 1));
        expect(opacity() / full, closeTo(1 - 150 / 480, .01));
        return gesture;
      }

      await (await drag()).cancel();
      await tester.pumpAndSettle();
      expect(reasons, isEmpty);
      expect(tester.getTopLeft(title), start);
      expect(opacity(), full);
      await (await drag()).up();
      await tester.pumpAndSettle();
      expect(reasons, [SeedOverlayDismissReason.drag]);
      expect(title, findsNothing);
    });

    testWidgets('helper backdrop follows the panel and recovers on cancel', (
      tester,
    ) async {
      await mount(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showSeedSidePanel<void>(
              context: context,
              title: 'Panel',
              size: SeedSidePanelSize.small,
              body: const SizedBox(),
            ),
            child: const Text('Open'),
          ),
        ),
        width: 1024,
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final title = find.text('Panel');
      final start = tester.getTopLeft(title);
      double opacity() => tester
          .widget<Opacity>(
            find
                .ancestor(
                  of: find.byType(AnimatedModalBarrier),
                  matching: find.byType(Opacity),
                )
                .first,
          )
          .opacity;
      final gesture = await tester.startGesture(tester.getCenter(title));
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(200, 0));
      await tester.pump();
      expect(opacity(), closeTo(.5, .01));
      await gesture.cancel();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(opacity(), greaterThan(.5));
      expect(
        opacity(),
        closeTo(1 - (tester.getTopLeft(title).dx - start.dx) / 480, .01),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(title), start);
      expect(opacity(), 1);
      await tester.tapAt(const Offset(20, 200));
      await tester.pumpAndSettle();
      expect(title, findsNothing);
    });

    testWidgets('panel swipe uses drag policy and escape remains independent', (
      tester,
    ) async {
      final reasons = <SeedOverlayDismissReason>[];
      await mount(
        tester,
        SeedSidePanelTrigger(
          responsive: false,
          closeOnInteractOutside: false,
          closeOnEscape: false,
          onOpenChange: (open, reason) {
            if (!open) reasons.add(reason);
          },
          triggerBuilder: (_, open, toggle) =>
              TextButton(onPressed: toggle, child: const Text('Open')),
          builder: (_) =>
              const SeedSidePanel(title: 'Panel', body: SizedBox(height: 150)),
        ),
        width: 1000,
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Panel'), findsOneWidget);
      await tester.fling(find.text('Panel'), const Offset(180, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.text('Panel'), findsNothing);
      expect(reasons, [SeedOverlayDismissReason.drag]);
    });
  });
}
