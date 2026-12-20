import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/navigation_pages.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../support/showcase_route.dart';

class _LinkLauncher extends UrlLauncherPlatform {
  final urls = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    urls.add(url);
    return true;
  }
}

/// Mount the real Activity without the unrelated SPA Home layout so viewport
/// height, intrinsic feed extent and the vertical scroll owner are observable.
Future<void> _mountSwipeableTabs(
  WidgetTester tester, {
  required Size viewport,
  required double scale,
}) async {
  tester.view.physicalSize = viewport;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      locale: const Locale('ko'),
      supportedLocales: const [Locale('ko'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        appBar: const PreferredSize(
          preferredSize: Size.fromHeight(56),
          child: SizedBox(height: 56),
        ),
        body: Builder(
          builder: (context) => buildNavigationPage(
            'ActivitySwipeableTabs',
            context,
            navigate: (_, {arguments}) {},
            goBack: () {},
          )!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<TestGesture> _pullDown(WidgetTester tester, Offset start) async {
  final gesture = await tester.startGesture(start);
  for (final dy in [40.0, 60.0, 70.0, 80.0]) {
    await gesture.moveBy(Offset(0, dy));
    await tester.pump(const Duration(milliseconds: 20));
  }
  return gesture;
}

Future<Finder> _openListButtonPage(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .pushNamed('/list-item-button');
  await tester.pumpAndSettle();
  return find.byKey(const ValueKey('none-title-buttons'));
}

Finder _suffixes(Finder row) =>
    find.descendant(of: row, matching: find.byType(SeedButton));

Future<Finder> _openSuffix(WidgetTester tester, int suffixIndex) async {
  tester.view.physicalSize = const Size(800, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/list-item');
  await tester.pumpAndSettle();

  final row = find.byKey(const ValueKey('none-title-buttons'));
  expect(row, findsOneWidget);
  final suffixes = find.descendant(of: row, matching: find.byType(SeedButton));
  expect(suffixes, findsNWidgets(2));
  final first = suffixes.first;
  final second = suffixes.last;
  expect(tester.widget<SeedButton>(first).label, '라벨');
  expect(tester.widget<SeedButton>(first).size, SeedButtonSize.xsmall);
  expect(tester.widget<SeedButton>(first).onPressed, isNotNull);

  // Each original actor independently targets its named suffix position.
  final firstCenter = tester.getCenter(first);
  final secondCenter = tester.getCenter(second);
  expect(firstCenter.dx, lessThan(secondCenter.dx));
  expect(firstCenter.dx, inInclusiveRange(600, 800));
  expect(firstCenter.dy, inInclusiveRange(175, 325));

  // Keep the actual accessible action and label, not only the visible text.
  final semantics = tester.getSemantics(first);
  expect(semantics.label, '라벨');
  expect(semantics.flagsCollection.isButton, true);
  final target = suffixes.at(suffixIndex);
  expect(tester.getSemantics(target).label, '라벨');
  expect(tester.getSemantics(target).flagsCollection.isButton, true);
  return target;
}

Future<NavigatorState> _open(
  WidgetTester tester,
  String path,
  double width,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, width == 390 ? 844 : 800);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  final nav = tester.state<NavigatorState>(find.byType(Navigator));
  nav.pushNamed(path);
  await tester.pumpAndSettle();
  return nav;
}

/// Mount the actual Activity directly, avoiding the unrelated SPA Home screen's
/// negative-width layout error at textScale=2.0.
Future<void> _mountSideNav(
  WidgetTester tester, {
  required double width,
  double scale = 1,
}) async {
  // Keep the full two group rows laid out even with large typography; the
  // viewport-width assertions are unaffected by test height.
  tester.view.physicalSize = Size(width, scale == 2 ? 1600 : 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: Scaffold(
        body: Material(
          type: MaterialType.transparency,
          child: Builder(
            builder: (context) => buildNavigationPage(
              'ActivitySideNavigation',
              context,
              navigate: (_, {arguments}) {},
              goBack: () {},
            )!,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _groups() => find.byType(SeedSelectBoxGroup);

/// Mount the real pagination Activity as a named route, rather than rendering
/// SPA Home first: the independent Home index has a known negative-width bug
/// at high text scales which would conceal the pagination layout evidence.
Future<void> _openPagination(
  WidgetTester tester, {
  required double width,
  required double scale,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      locale: const Locale('ko'),
      supportedLocales: const [Locale('ko'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      initialRoute: '/pagination',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      routes: {
        '/pagination': (context) => Scaffold(
          body: Builder(
            builder: (context) => buildNavigationPage(
              'ActivityPagination',
              context,
              navigate: (_, {arguments}) {},
              goBack: () {},
            )!,
          ),
        ),
      },
    ),
  );
  await tester.pumpAndSettle();
}

Finder get _tables => find.byType(SeedTablePagination);

Future<NavigatorState> open(
  WidgetTester tester,
  String route, {
  Size size = const Size(440, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  navigator.pushNamed(route);
  await tester.pumpAndSettle();
  return navigator;
}

Semantics _listRadio(WidgetTester tester, String label) =>
    tester.widget<Semantics>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            (widget.properties.label == label ||
                widget.properties.label?.startsWith('$label\n') == true),
      ),
    );

Color _renderedTextColor(WidgetTester tester, Finder label) => tester
    .widget<RichText>(
      find.descendant(of: label, matching: find.byType(RichText)),
    )
    .text
    .style!
    .color!;

double _contrastRatio(Color foreground, Color background) {
  final a = foreground.computeLuminance();
  final b = background.computeLuminance();
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}

Future<void> _tapText(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'sheet tab samples keep independent selections and close together',
    (tester) async {
      await pushShowcaseRoute(
        tester,
        '/tabs-in-bottom-sheet',
        width: 390,
        height: 844,
      );
      expect(find.text('탭 1 콘텐츠'), findsNWidgets(2));
      for (var i = 0; i < 3; i++) {
        final labels = find.text('라벨 ${i + 1}');
        expect(labels, findsNWidgets(2));
        for (final label in [labels.first, labels.last]) {
          expect(
            tester.getCenter(label).dx,
            closeTo(16 + (i + .5) * (390 - 32) / 3, 1),
          );
        }
      }
      await tester.tap(find.text('라벨 3').last);
      await tester.pumpAndSettle();
      expect(find.text('탭 1 콘텐츠'), findsOneWidget);
      expect(find.text('탭 3 콘텐츠'), findsOneWidget);
      await tester.tap(find.text('라벨 2').first);
      await tester.pumpAndSettle();
      expect(find.text('탭 2 콘텐츠'), findsOneWidget);
      expect(find.text('탭 3 콘텐츠'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Tabs in Bottom Sheet'), findsNothing);
    },
  );

  group('Tabs and SwipeableTabs', () {
    testWidgets(
      'Chip tabs honor the swipe switch after resizing and adding tabs',
      (tester) async {
        await open(
          tester,
          '/chip-tabs-swipe-disabled',
          size: const Size(390, 844),
        );
        expect(find.text('ChipTabs swipeable'), findsOneWidget);
        final firstChip = find.widgetWithText(SeedPressable, 'Tab 1');
        expect(tester.getTopLeft(firstChip).dx, 16);
        final pages = find.descendant(
          of: find.byType(SeedTabsView),
          matching: find.byType(PageView),
        );

        Future<void> action(String label) async {
          await tester.tap(find.text(label).hitTestable());
          await tester.pumpAndSettle();
        }

        Future<void> swipeTo(int expected) async {
          await tester.drag(pages, const Offset(-280, 0));
          await tester.pumpAndSettle();
          expect(find.text('Selected tab: $expected'), findsOneWidget);
        }

        expect(tester.getSize(pages).height, 232);
        await swipeTo(1);
        await action('Change height');
        expect(tester.getSize(pages).height, 432);
        await swipeTo(1);
        await action('Add tab');
        await swipeTo(1);
        await action('Swipeable: off');
        await swipeTo(2);
        await action('Swipeable: on');
        await action('Change height');
        await swipeTo(2);
        await tester.tap(
          find.descendant(
            of: find.byType(SeedTabs),
            matching: find.text('Tab 4'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Selected tab: 4'), findsOneWidget);
      },
    );

    testWidgets('Animated Tabs panels keep their inline text inset', (
      tester,
    ) async {
      await pushShowcaseRoute(tester, '/animated-tabs');
      final tabsLeft = tester.getTopLeft(find.byType(SeedTabs)).dx;
      const borderAndPadding = 1 + SeedDimension.x2;
      expect(
        tester.getTopLeft(find.text('Tab 1 content')).dx - tabsLeft,
        closeTo(borderAndPadding, 0.1),
      );

      await tester.tap(find.text('Tab 2'));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Tab 2 content')).dx - tabsLeft,
        closeTo(borderAndPadding, 0.1),
      );
    });

    for (final brightness in Brightness.values) {
      testWidgets(
        'Animated Tabs uses the disabled label token in $brightness',
        (tester) async {
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          await pushShowcaseRoute(tester, '/animated-tabs');

          final disabled = find.text('Disabled');
          final fill = find.ancestor(
            of: disabled,
            matching: find.byType(ColoredBox),
          );
          final foreground = _renderedTextColor(tester, disabled);
          final background = tester.widget<ColoredBox>(fill.first).color;
          final dark = brightness == Brightness.dark;
          expect(
            foreground,
            dark ? SeedPalette.gray500Dark : SeedPalette.gray500Light,
          );
          expect(
            background,
            dark ? SeedPalette.gray100Dark : SeedPalette.gray00Light,
          );
          expect(
            _contrastRatio(foreground, background),
            closeTo(dark ? 2.84 : 1.50, 0.01),
          );

          await tester.tap(disabled);
          await tester.pumpAndSettle();
          expect(find.text('Tab 1 content'), findsOneWidget);
          expect(find.text('Tab 2 content'), findsNothing);
        },
      );

      for (final route in ['/chip-tabs-scroll-fog', '/tabs-auto-height-lazy']) {
        testWidgets(
          '$route selected panels use SEED colors and hug content in $brightness',
          (tester) async {
            tester.platformDispatcher.platformBrightnessTestValue = brightness;
            addTearDown(
              tester.platformDispatcher.clearPlatformBrightnessTestValue,
            );
            await pushShowcaseRoute(tester, route, width: 390, height: 844);
            final colors = brightness == Brightness.dark
                ? const SeedColorScheme.dark()
                : const SeedColorScheme.light();
            final bg = colors.bg;
            final fg = colors.fg;
            final note = find.textContaining(
              route == '/chip-tabs-scroll-fog'
                  ? 'Check 1 (DES-1532)'
                  : 'Bug: Tab 2/4',
            );
            expect(_renderedTextColor(tester, note), fg.neutralMuted);

            Future<void> select(String title) async {
              final trigger = find.text(title);
              await tester.ensureVisible(trigger);
              await tester.pumpAndSettle();
              await tester.tap(trigger.hitTestable());
              await tester.pumpAndSettle();
            }

            void checkPanel(
              String text,
              double height,
              Color background,
              Color foreground, {
              double? minimumContrast,
            }) {
              final label = find.text(text);
              expect(label.hitTestable(), findsOneWidget);
              final fill = find
                  .ancestor(of: label, matching: find.byType(ColoredBox))
                  .first;
              final actualBackground = tester.widget<ColoredBox>(fill).color;
              final actualForeground = _renderedTextColor(tester, label);
              expect(actualBackground, background, reason: text);
              if (minimumContrast != null) {
                expect(
                  _contrastRatio(actualForeground, actualBackground),
                  greaterThanOrEqualTo(minimumContrast),
                  reason: text,
                );
              }
              expect(actualForeground, foreground, reason: text);
              expect(
                tester.getSize(find.byType(PageView)).height,
                closeTo(height, 0.05),
              );
            }

            checkPanel(
              'Tab 1: Immediate (100px)',
              132,
              bg.informativeSolid,
              SeedPalette.staticBlack,
              minimumContrast: 4.5,
            );
            await select('Async');
            expect(find.text('Loading...'), findsOneWidget);
            await tester.pump(const Duration(seconds: 1));
            await tester.pumpAndSettle();
            checkPanel(
              'Tab 2: Async loaded (500px, 1s delay)',
              532,
              bg.criticalSolid,
              fg.criticalContrast,
            );
            await select('Immediate 2');
            checkPanel(
              'Tab 3: Immediate (200px)',
              232,
              bg.positiveSolid,
              fg.positiveContrast,
            );
            await select('Suspense');
            expect(find.text('Suspense loading...'), findsOneWidget);
            await tester.pump(const Duration(milliseconds: 1500));
            await tester.pumpAndSettle();
            checkPanel(
              'Lazy loaded content (400px tall, 1500ms delay)',
              432,
              bg.criticalSolid,
              fg.criticalContrast,
            );
            await select('Immediate 3');
            checkPanel(
              'Tab 5: Immediate (150px)',
              182,
              bg.warningSolid,
              fg.warningContrast,
            );
            if (route == '/chip-tabs-scroll-fog') {
              for (var n = 6; n <= 10; n++) {
                await select('라벨$n');
                checkPanel(
                  'Tab $n: Immediate (120px)',
                  152,
                  Colors.transparent,
                  fg.neutral,
                );
              }
            }
          },
        );
      }
    }

    group('dynamic-height lazy tabs', () {
      // /tabs-auto-height-lazy: a lazy, dynamic-height carousel whose tabs load
      // immediately, after a 1s timer (Async) or after 1.5s (Suspense).
      Future<({Finder header, Finder carousel})> openLazyTabs(
        WidgetTester tester,
        Size size,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        tester
            .state<NavigatorState>(find.byType(Navigator))
            .pushNamed('/tabs-auto-height-lazy');
        await tester.pumpAndSettle();

        final tabs = find.byType(SeedTabsView);
        expect(tabs, findsOneWidget);
        final view = tester.widget<SeedTabsView>(tabs);
        expect(view.defaultValue, '1');
        expect(view.carousel, isTrue);
        expect(view.dynamicHeight, isTrue);
        expect(view.lazyMount, isTrue);
        expect(find.text('Tab 1: Immediate (100px)'), findsOneWidget);
        return (
          header: find.descendant(of: tabs, matching: find.byType(SeedTabs)),
          carousel: find.descendant(of: tabs, matching: find.byType(PageView)),
        );
      }

      double heightOf(WidgetTester tester, Finder carousel) =>
          tester.getSize(carousel).height;

      for (final route in ['/tabs-auto-height-lazy', '/chip-tabs-scroll-fog']) {
        testWidgets('$route keeps loading Suspense after leaving the page', (
          tester,
        ) async {
          final nav = await _open(tester, route, 800);
          Future<void> select(String label) async {
            await tester.ensureVisible(find.text(label));
            await tester.pumpAndSettle();
            await tester.tap(find.text(label).hitTestable());
            await tester.pumpAndSettle();
          }

          await select('Async');
          await tester.pump(const Duration(seconds: 1));
          await tester.pumpAndSettle();
          expect(
            find.text('Tab 2: Async loaded (500px, 1s delay)'),
            findsOneWidget,
          );
          await select('Suspense');
          expect(find.text('Suspense loading...'), findsOneWidget);
          nav.pop();
          await tester.pumpAndSettle();
          expect(
            find.text('Suspense loading...', skipOffstage: false),
            findsNothing,
          );
          await tester.pump(const Duration(milliseconds: 1500));
          nav.pushNamed(route);
          await tester.pumpAndSettle();
          await select('Suspense');
          expect(find.text('Suspense loading...'), findsNothing);
          expect(
            find.text('Lazy loaded content (400px tall, 1500ms delay)'),
            findsOneWidget,
          );
          await select('Async');
          expect(find.text('Loading...'), findsOneWidget);
          await tester.pump(const Duration(seconds: 1));
          await tester.pumpAndSettle();
        });
      }

      for (final size in [const Size(390, 844), const Size(800, 800)]) {
        final width = size.width.toInt();

        testWidgets(
          'Async tab grows after loading and keeps it on return $width',
          (tester) async {
            final (:header, :carousel) = await openLazyTabs(tester, size);
            expect(heightOf(tester, carousel), closeTo(132, 0.05));
            const loaded = 'Tab 2: Async loaded (500px, 1s delay)';

            await tester.tap(find.text('Async').hitTestable());
            await tester.pumpAndSettle();
            expect(tester.widget<SeedTabs>(header).selectedIndex, 1);
            expect(find.text('Loading...'), findsOneWidget);
            if (width == 390) {
              expect(heightOf(tester, carousel), closeTo(51, 1));
            }
            expect(find.text(loaded), findsNothing);

            await tester.pump(const Duration(milliseconds: 1100));
            await tester.pumpAndSettle();
            expect(find.text(loaded), findsOneWidget);
            expect(heightOf(tester, carousel), closeTo(532, 0.05));

            // Returning to the first tab shrinks back; re-entering Async keeps the
            // loaded content alive instead of loading again.
            await tester.tap(find.text('Immediate'));
            await tester.pumpAndSettle();
            expect(heightOf(tester, carousel), closeTo(132, 0.05));
            await tester.tap(find.text('Async'));
            await tester.pumpAndSettle();
            expect(find.text('Loading...'), findsNothing);
            expect(find.text(loaded), findsOneWidget);
            expect(heightOf(tester, carousel), closeTo(532, 0.05));
            expect(tester.takeException(), isNull);
          },
        );

        testWidgets('taller immediate tab grows the carousel at $width', (
          tester,
        ) async {
          final (:header, :carousel) = await openLazyTabs(tester, size);
          expect(heightOf(tester, carousel), closeTo(132, 0.05));

          await tester.tap(find.text('Immediate 2').hitTestable());
          await tester.pumpAndSettle();
          expect(tester.widget<SeedTabs>(header).selectedIndex, 2);
          expect(find.text('Tab 3: Immediate (200px)'), findsOneWidget);
          expect(heightOf(tester, carousel), closeTo(232, 0.05));
          expect(tester.takeException(), isNull);
        });

        testWidgets(
          'Suspense tab resolves after its delay and grows at $width',
          (tester) async {
            final (:header, :carousel) = await openLazyTabs(tester, size);
            expect(heightOf(tester, carousel), closeTo(132, 0.05));
            const loaded = 'Lazy loaded content (400px tall, 1500ms delay)';

            await tester.ensureVisible(find.text('Suspense'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Suspense').hitTestable());
            await tester.pumpAndSettle();
            expect(tester.widget<SeedTabs>(header).selectedIndex, 3);
            expect(find.text('Suspense loading...'), findsOneWidget);
            expect(find.text(loaded), findsNothing);

            await tester.pump(const Duration(milliseconds: 1850));
            await tester.pumpAndSettle();
            expect(find.text('Suspense loading...'), findsNothing);
            expect(find.text(loaded), findsOneWidget);
            expect(heightOf(tester, carousel), closeTo(432, 0.05));
            expect(tester.takeException(), isNull);
          },
        );
      }
    });
    group('SwipeableTabs gestures', () {
      for (final (viewport, scale) in const [
        (Size(1080, 800), 1.0),
        (Size(390, 600), 1.4),
      ]) {
        testWidgets(
          'tabbing through refresh keeps the dialog trigger visible at $viewport',
          (tester) async {
            // Include the activity's Tab actions and its real app bar.
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
            await open(tester, '/swipeable-tabs', size: viewport);
            final trigger = find.text('AlertDialog (step)');
            void expectVisibleTrigger() {
              expect(Focus.of(tester.element(trigger)).hasFocus, isTrue);
              expect(trigger.hitTestable(), findsOneWidget);
              expect(tester.getTopLeft(trigger).dy, greaterThanOrEqualTo(56));
              expect(
                tester.getBottomLeft(trigger).dy,
                lessThanOrEqualTo(viewport.height),
              );
              expect(
                tester.widget<PageView>(find.byType(PageView)).controller!.page,
                0,
              );
            }

            for (var i = 0; i < 3; i++) {
              await tester.sendKeyEvent(LogicalKeyboardKey.tab);
              await tester.pumpAndSettle();
            }
            expectVisibleTrigger();
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            expect(Focus.of(tester.element(trigger)).hasFocus, isFalse);
            await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
            await tester.pumpAndSettle();
            expectVisibleTrigger();
          },
        );
      }

      testWidgets(
        'crossing halfway and reversing before release keeps the first feed',
        (tester) async {
          await _mountSwipeableTabs(
            tester,
            viewport: const Size(390, 600),
            scale: 1,
          );
          final page = tester.element(find.byType(PageView));
          final gesture = await tester.startGesture(const Offset(330, 280));
          await gesture.moveBy(const Offset(-35, 0));
          await tester.pump();
          await gesture.moveBy(const Offset(-215, 0));
          await tester.pump(const Duration(milliseconds: 200));
          expect(
            tester.widget<PageView>(find.byType(PageView)).controller!.page,
            greaterThan(.5),
          );
          expect(
            tester.widget<SeedTabs>(find.byType(SeedTabs)).selectedIndex,
            0,
          );
          await gesture.moveBy(const Offset(220, 0));
          await tester.pump(const Duration(milliseconds: 200));
          await gesture.up();
          await tester.pumpAndSettle();
          expect(tester.element(find.byType(PageView)), same(page));
          expect(
            tester.widget<SeedTabs>(find.byType(SeedTabs)).selectedIndex,
            0,
          );
          expect(
            tester.widget<PageView>(find.byType(PageView)).controller!.page,
            0,
          );
        },
      );
      testWidgets(
        'horizontal inner scrolling does not switch tabs; page edge swipe does',
        (tester) async {
          await _mountSwipeableTabs(
            tester,
            viewport: const Size(390, 600),
            scale: 1,
          );
          final horizontal = find.ancestor(
            of: find.text('Scrolling Area'),
            matching: find.byType(SingleChildScrollView),
          );
          expect(horizontal, findsNWidgets(2));
          final horizontalScroll = tester.state<ScrollableState>(
            find
                .descendant(
                  of: horizontal.first,
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.drag(horizontal.first, const Offset(-150, 0));
          await tester.pumpAndSettle();
          expect(horizontalScroll.position.pixels, greaterThan(0));
          expect(
            tester
                .widget<SeedPullToRefresh>(find.byType(SeedPullToRefresh))
                .enabled,
            isTrue,
          );

          final innerOffset = horizontalScroll.position.pixels;
          final screen = tester
              .widget<SingleChildScrollView>(horizontal.last)
              .controller!;
          final extent = screen.position.maxScrollExtent;
          screen.jumpTo(120);
          await tester.pumpAndSettle();
          await tester.dragFrom(const Offset(330, 280), const Offset(-300, 0));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 80));
          expect(
            tester.widget<SeedTabs>(find.byType(SeedTabs)).selectedIndex,
            2,
          );
          await tester.pumpAndSettle();
          expect(find.byType(SeedPullToRefresh), findsNothing);
          expect(
            tester
                .widget<SeedPullToRefresh>(
                  find.byType(SeedPullToRefresh, skipOffstage: false),
                )
                .enabled,
            isFalse,
          );
          expect(screen.offset, 120);
          expect(screen.position.maxScrollExtent, extent);
          await tester.dragFrom(const Offset(60, 280), const Offset(300, 0));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 80));
          expect(
            tester.widget<SeedTabs>(find.byType(SeedTabs)).selectedIndex,
            0,
          );
          await tester.pumpAndSettle();
          expect(find.byType(SeedPullToRefresh), findsOneWidget);
          expect(horizontalScroll.position.pixels, innerOffset);
          expect(screen.offset, 120);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'strip pulls stay inert and reversing a feed pull resumes screen scroll',
        (tester) async {
          await _mountSwipeableTabs(
            tester,
            viewport: const Size(390, 600),
            scale: 1,
          );
          final tabs = find.byType(SeedTabs);
          final strip = tester.getRect(tabs);
          final feed = find.text('Scrolling Area');
          final indicator = find.byType(SeedProgressCircle);
          final headerDrag = await _pullDown(tester, strip.center);
          expect(tester.getTopLeft(feed).dy, strip.bottom);
          await headerDrag.up();
          await tester.pumpAndSettle();
          expect(tester.widget<SeedProgressCircle>(indicator).value, 0);

          final drag = await _pullDown(tester, const Offset(200, 220));
          expect(tester.getTopLeft(feed).dy, greaterThan(strip.bottom));
          await drag.moveBy(const Offset(0, -40));
          await tester.pump();
          expect(tester.getRect(tabs), strip);
          expect(tester.getTopLeft(feed).dy, greaterThan(strip.bottom));
          await drag.moveBy(const Offset(0, -200));
          await tester.pump();
          await drag.moveBy(const Offset(0, -70));
          await tester.pump();
          expect(tester.getTopLeft(tabs).dy, lessThan(strip.top));
          expect(tester.getTopLeft(feed).dy, tester.getBottomLeft(tabs).dy);
          await drag.up();
          await tester.pumpAndSettle();
          expect(tester.widget<SeedProgressCircle>(indicator).value, 0);
        },
      );

      testWidgets(
        'first tab PTR awaits a one-second refresh and then settles',
        (tester) async {
          await _mountSwipeableTabs(
            tester,
            viewport: const Size(390, 600),
            scale: 1,
          );
          final tabs = find.byType(SeedTabs);
          final strip = tester.getRect(tabs);
          final feed = find.text('Scrolling Area');
          expect(strip.top, 56);
          expect(tester.getTopLeft(feed).dy, strip.bottom);
          final gesture = await _pullDown(tester, const Offset(220, 175));
          expect(tester.getRect(tabs), strip);
          expect(tester.getTopLeft(feed).dy, greaterThan(strip.bottom));
          await gesture.up();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 550));
          final indicator = find.byType(SeedProgressCircle);
          expect(indicator, findsOneWidget);
          expect(tester.widget<SeedProgressCircle>(indicator).value, isNull);
          expect(tester.getRect(tabs), strip);
          expect(
            tester.widget<SeedProgressCircle>(indicator).tone,
            SeedProgressCircleTone.brand,
          );
          expect(tester.getSize(indicator), const Size.square(24));
          expect(
            tester.getCenter(indicator),
            strip.bottomCenter + const Offset(0, 44),
          );
          expect(tester.getTopLeft(feed).dy, strip.bottom + 88);
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pumpAndSettle();
          expect(tester.widget<SeedProgressCircle>(indicator).value, 0);
          expect(tester.getTopLeft(feed).dy, strip.bottom);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'disabled tab stays inert; keyboard activates Tab 2 and back',
        (tester) async {
          await _mountSwipeableTabs(
            tester,
            viewport: const Size(390, 600),
            scale: 1.5,
          );
          final tabs = find.byType(SeedTabs);
          await tester.tap(find.text('Disabled'));
          await tester.pumpAndSettle();
          expect(tester.widget<SeedTabs>(tabs).selectedIndex, 0);
          final second = tester.widget<SeedPressable>(
            find
                .ancestor(
                  of: find.text('Tab 2'),
                  matching: find.byType(SeedPressable),
                )
                .first,
          );
          second.focusNode!.requestFocus();
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(tester.widget<SeedTabs>(tabs).selectedIndex, 2);
          expect(find.byType(SeedPullToRefresh), findsNothing);
          expect(
            tester
                .widget<SeedPullToRefresh>(
                  find.byType(SeedPullToRefresh, skipOffstage: false),
                )
                .enabled,
            isFalse,
          );
          final first = tester.widget<SeedPressable>(
            find
                .ancestor(
                  of: find.text('Tab 1'),
                  matching: find.byType(SeedPressable),
                )
                .first,
          );
          first.focusNode!.requestFocus();
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(tester.widget<SeedTabs>(tabs).selectedIndex, 0);
          expect(
            tester
                .widget<SeedPullToRefresh>(find.byType(SeedPullToRefresh))
                .enabled,
            isTrue,
          );
          expect(tester.takeException(), isNull);
        },
      );
    });
  });

  testWidgets('List link and both suffix buttons have separate tap targets', (
    tester,
  ) async {
    final previous = UrlLauncherPlatform.instance;
    final launcher = _LinkLauncher();
    UrlLauncherPlatform.instance = launcher;
    addTearDown(() => UrlLauncherPlatform.instance = previous);
    await _open(tester, '/list-item-link', 390);
    const label = 'none-title-buttons';
    final row = find.byKey(const ValueKey(label));
    final link = tester.getSemantics(find.text(label));
    expect(link.flagsCollection.isLink, isTrue);
    expect(link.getSemanticsData().linkUrl, Uri.parse('https://example.com'));
    final buttons = _suffixes(row);
    expect(buttons, findsNWidgets(2));
    final item = find.descendant(of: row, matching: find.byType(SeedListItem));
    SeedInteractionState interaction() =>
        SeedInteractionState.maybeOf(tester.element(item))!;
    final padding = tester.getRect(item).centerLeft + const Offset(3, 0);
    for (final target in [padding, tester.getCenter(find.text(label))]) {
      final press = await tester.startGesture(target);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(interaction().pressed, isTrue);
      await press.cancel();
      await tester.pumpAndSettle();
      expect(interaction().pressed, isFalse);
    }
    final held = await tester.startGesture(tester.getCenter(buttons.first));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    expect(interaction().pressed, isFalse);
    await held.cancel();
    await tester.pumpAndSettle();
    for (final button in [buttons.first, buttons.last]) {
      final node = tester.getSemantics(button);
      expect(node.flagsCollection.isButton, isTrue);
      for (var parent = node.parent; parent != null; parent = parent.parent) {
        expect(parent.flagsCollection.isLink, isFalse);
      }
      await tester.tap(button);
      tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
        node.id,
        ui.SemanticsAction.tap,
      );
      await tester.pumpAndSettle();
      expect(launcher.urls, isEmpty);
    }
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    expect(launcher.urls, ['https://example.com']);
    await tester.tapAt(padding);
    await tester.pumpAndSettle();
    expect(launcher.urls, List.filled(2, 'https://example.com'));

    final pressable = tester.widget<SeedPressable>(
      find
          .ancestor(of: find.text(label), matching: find.byType(SeedPressable))
          .first,
    );
    pressable.focusNode!.requestFocus();
    await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(interaction().focusVisible, isTrue);
    expect(pressable.paintFocusRing, isFalse);
    final ring = find
        .ancestor(
          of: item,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.position == DecorationPosition.foreground &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).border != null,
          ),
        )
        .first;
    expect(tester.getRect(ring), tester.getRect(item));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(launcher.urls, List.filled(3, 'https://example.com'));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(interaction().focusVisible, isFalse);
  });

  group('ListButtonItem suffix', () {
    testWidgets(
      'suffix buttons are accessible and inert; the row opens its dialog',
      (tester) async {
        final alerts = <String>[];
        debugListItemNativeAlert = alerts.add;
        addTearDown(() => debugListItemNativeAlert = null);
        final semantics = tester.ensureSemantics();
        final row = await _openListButtonPage(tester);
        expect(row, findsOneWidget);
        final route = ModalRoute.of(tester.element(row));
        final buttons = _suffixes(row);
        expect(buttons, findsNWidgets(2));
        expect(
          tester.getCenter(buttons.first).dx,
          lessThan(tester.getCenter(buttons.last).dx),
        );

        for (var index = 0; index < 2; index++) {
          final button = buttons.at(index);
          final widget = tester.widget<SeedButton>(button);
          expect(widget.label, '라벨');
          expect(widget.size, SeedButtonSize.xsmall);
          expect(widget.variant, SeedButtonVariant.neutralWeak);
          expect(widget.onPressed, isNotNull);
          final node = tester.getSemantics(button);
          expect(node.label, '라벨');
          expect(node.flagsCollection.isButton, isTrue);

          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(find.byType(SeedSnackbar), findsNothing);
          expect(find.byType(SeedAlertDialog), findsNothing);
          expect(alerts, isEmpty);
          expect(ModalRoute.of(tester.element(row)), same(route));
          expect(route?.isCurrent, isTrue);
        }
        semantics.dispose();

        await tester.tapAt(Offset(85, tester.getCenter(buttons.first).dy));
        await tester.pumpAndSettle();
        expect(find.byType(SeedAlertDialog), findsOneWidget);
        expect(find.text('consectetur'), findsOneWidget);
        await tester.tap(find.widgetWithText(SeedButton, '닫기').last);
        await tester.pumpAndSettle();
        expect(find.byType(SeedAlertDialog), findsNothing);
        expect(ModalRoute.of(tester.element(row)), same(route));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('suffix buttons do not replace or renew an existing snackbar', (
      tester,
    ) async {
      final alerts = <String>[];
      debugListItemNativeAlert = alerts.add;
      addTearDown(() => debugListItemNativeAlert = null);
      final row = await _openListButtonPage(tester);
      final route = ModalRoute.of(tester.element(row));
      final buttons = _suffixes(row);
      expect(buttons, findsNWidgets(2));
      var closeCount = 0;
      SeedSnackbarProvider.of(tester.element(row)).show(
        child: const SeedSnackbar(message: 'Button clicked'),
        duration: const Duration(milliseconds: 1200),
        onClose: () => closeCount++,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      for (var index = 0; index < 2; index++) {
        await tester.tap(buttons.at(index));
        await tester.pump();
        expect(closeCount, 0);
        expect(find.byType(SeedSnackbar), findsOneWidget);
        expect(find.byType(SeedAlertDialog), findsNothing);
        expect(alerts, isEmpty);
        expect(ModalRoute.of(tester.element(row)), same(route));
      }
      await tester.pump(const Duration(milliseconds: 1250));
      await tester.pumpAndSettle();
      expect(closeCount, 1);
      expect(find.byType(SeedSnackbar), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('list item native alert', () {
    for (final suffixIndex in [0, 1]) {
      final position = suffixIndex == 0 ? 'first' : 'second';
      testWidgets(
        '800 $position suffix sends one native alert message without modal, snackbar or route change',
        (tester) async {
          final handle = tester.ensureSemantics();
          final messages = <String>[];
          debugListItemNativeAlert = messages.add;
          addTearDown(() {
            debugListItemNativeAlert = null;
          });

          final first = await _openSuffix(tester, suffixIndex);
          final route = ModalRoute.of(tester.element(first));
          expect(route?.isCurrent, true);

          await tester.tap(first);
          await tester.pumpAndSettle();

          expect(messages, ['Button clicked']);
          expect(find.byType(SeedAlertDialog), findsNothing);
          expect(find.byType(SeedSnackbar), findsNothing);
          expect(ModalRoute.of(tester.element(first)), same(route));
          expect(route?.isCurrent, true);
          expect(tester.takeException(), isNull);
          handle.dispose();
        },
      );

      testWidgets(
        '800 $position suffix native Flutter keeps accessible modal fallback when no browser alert exists',
        (tester) async {
          final handle = tester.ensureSemantics();
          debugListItemNativeAlert = null;
          addTearDown(() {
            debugListItemNativeAlert = null;
          });

          final first = await _openSuffix(tester, suffixIndex);
          final route = ModalRoute.of(tester.element(first));
          await tester.tap(first);
          await tester.pumpAndSettle();

          expect(find.byType(SeedAlertDialog), findsOneWidget);
          expect(find.text('Button clicked'), findsOneWidget);
          expect(find.byType(SeedSnackbar), findsNothing);

          await tester.tap(find.widgetWithText(SeedButton, '확인').last);
          await tester.pumpAndSettle();
          expect(find.byType(SeedAlertDialog), findsNothing);
          expect(ModalRoute.of(tester.element(first)), same(route));
          expect(route?.isCurrent, true);
          expect(tester.takeException(), isNull);
          handle.dispose();
        },
        // A real browser shows window.alert instead of the native fallback.
        skip: kIsWeb,
      );
    }
  });

  group('ImageFrame, PullToRefresh list, SideNavigation and Pagination', () {
    for (final width in [390.0, 800.0]) {
      testWidgets(
        'image list retains six configured variants after scroll return $width',
        (tester) async {
          await _open(tester, '/list-image-frame', width);
          final list = find.byType(ListView).last;
          final first = find.text('ratio=1, width=96');
          final last = find.text('ratio=3/4, width=120');
          expect(first, findsOneWidget);
          await tester.scrollUntilVisible(
            last,
            160,
            scrollable: find
                .descendant(of: list, matching: find.byType(Scrollable))
                .first,
          );
          await tester.pumpAndSettle();
          expect(last, findsOneWidget);
          final listState = tester.state<ScrollableState>(
            find.descendant(of: list, matching: find.byType(Scrollable)).first,
          );
          expect(listState.position.pixels, greaterThan(0));
          listState.position.jumpTo(0);
          await tester.pumpAndSettle();
          expect(first, findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'list starts nonzero then one continuous contact returns to zero and arms PTR $width',
        (tester) async {
          await _open(tester, '/list-image-frame', width);
          final list = find.byType(ListView).last;
          final scrollable = find
              .descendant(of: list, matching: find.byType(Scrollable))
              .first;
          final position = tester.state<ScrollableState>(scrollable).position;
          expect(position.maxScrollExtent, greaterThan(0));
          position.jumpTo(math.min(80, position.maxScrollExtent));
          await tester.pumpAndSettle();
          expect(position.pixels, greaterThan(0));

          final listRect = tester.getRect(list);
          final origin = Offset(listRect.center.dx, listRect.top + 120);
          final gesture = await tester.startGesture(origin, pointer: 12);
          for (var i = 0; i < 24; i++) {
            await gesture.moveBy(const Offset(0, 15));
            await tester.pump(const Duration(milliseconds: 16));
          }
          expect(position.pixels, closeTo(0, 0.01));
          expect(
            tester
                .widget<SeedProgressCircle>(find.byType(SeedProgressCircle))
                .value,
            1,
          );
          await gesture.up();
          await tester.pump(const Duration(milliseconds: 16));
          expect(
            tester
                .widget<SeedProgressCircle>(find.byType(SeedProgressCircle))
                .value,
            isNull,
          );
          // A second contact during the original in-flight refresh must leave
          // the first Future in control. A follow-up pull after settlement can
          // still become ready from the same visible list.
          final retry = await tester.startGesture(origin, pointer: 13);
          for (var i = 0; i < 12; i++) {
            await retry.moveBy(const Offset(0, 20));
            await tester.pump(const Duration(milliseconds: 16));
          }
          expect(
            tester
                .widget<SeedProgressCircle>(find.byType(SeedProgressCircle))
                .value,
            isNull,
          );
          await retry.up();
          await tester.pump(const Duration(milliseconds: 1100));
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<SeedProgressCircle>(find.byType(SeedProgressCircle))
                .value,
            0,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
    Finder gridViewport(Finder group) => find
        .ancestor(of: group, matching: find.byType(SingleChildScrollView))
        .first;

    Future<void> selectCard(WidgetTester tester, String value) async {
      final card = find.byKey(ValueKey('side-nav-grid-card-$value'));
      await Scrollable.ensureVisible(tester.element(card), alignment: .5);
      await tester.pumpAndSettle();
      expect(card.hitTestable(), findsOneWidget);
      await tester.tap(card);
    }

    testWidgets(
      'Side navigation lets users pan to the end of the settings grid',
      (tester) async {
        await _mountSideNav(tester, width: 390);
        final tone = _groups().first;
        final viewport = gridViewport(tone);
        final first = find.byKey(const ValueKey('side-nav-grid-card-neutral'));
        final last = find.byKey(
          const ValueKey('side-nav-grid-card-transparent'),
        );
        expect(tester.getSize(first).width, tester.getSize(last).width);
        expect(tester.getRect(last).left - tester.getRect(first).right, 12);
        expect(tester.getRect(first).left, tester.getRect(viewport).left);
        await tester.drag(viewport, const Offset(-600, 0));
        await tester.pumpAndSettle();
        expect(
          tester.getRect(last).right,
          closeTo(tester.getRect(viewport).right, .1),
        );
        await tester.tapAt(tester.getCenter(viewport));
        await tester.pumpAndSettle();
        expect(tester.widget<SeedSelectBoxGroup>(tone).value, 'transparent');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('320px narrow grid retains selectable radio semantics', (
      tester,
    ) async {
      await _mountSideNav(tester, width: 320);
      final tone = _groups().first;
      expect(tester.widget<SeedSelectBoxGroup>(tone).value, 'neutral');
      await selectCard(tester, 'transparent');
      await tester.pumpAndSettle();
      expect(tester.widget<SeedSelectBoxGroup>(tone).value, 'transparent');
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      '320 → 600 → 390 responsive selection persists across grid resizing',
      (tester) async {
        await _mountSideNav(tester, width: 320);
        final tone = find.byWidgetPredicate(
          (w) => w is SeedSelectBoxGroup && w.value == 'neutral',
        );
        await selectCard(tester, 'transparent');
        await tester.pumpAndSettle();
        final transparent = find.byWidgetPredicate(
          (w) => w is SeedSelectBoxGroup && w.value == 'transparent',
        );
        expect(transparent, findsOneWidget);
        expect(
          tester.getSize(gridViewport(transparent)).width,
          closeTo(48, .1),
        );

        tester.view.physicalSize = const Size(600, 844);
        await tester.pumpAndSettle();
        expect(transparent, findsOneWidget);
        expect(
          tester.getSize(gridViewport(transparent)).width,
          closeTo(328, .1),
        );

        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();
        expect(transparent, findsOneWidget);
        expect(
          tester.getSize(gridViewport(transparent)).width,
          closeTo(118, .1),
        );
        expect(
          find.byKey(const ValueKey('side-nav-grid-card-neutral')),
          findsOneWidget,
        );
        await selectCard(tester, 'neutral');
        await tester.pumpAndSettle();
        expect(tone, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '320px textScale2 density cards retain full labels and selectable radios',
      (tester) async {
        await _mountSideNav(tester, width: 320, scale: 2);
        final density = find.byWidgetPredicate(
          (w) => w is SeedSelectBoxGroup && w.value == 'medium',
        );
        if (density.evaluate().isEmpty) {
          final scrollable = find
              .ancestor(
                of: find.text('Side Navigation Tone'),
                matching: find.byType(Scrollable),
              )
              .first;
          await tester.scrollUntilVisible(
            density,
            400,
            scrollable: scrollable,
            maxScrolls: 16,
          );
          await tester.pumpAndSettle();
        }
        expect(density, findsOneWidget);
        final high = find.byKey(const ValueKey('side-nav-grid-card-high'));
        expect(high, findsOneWidget);
        expect(tester.getSize(gridViewport(density)).width, closeTo(48, .1));
        expect(tester.getSize(high).width, greaterThan(58));
        final label = find
            .descendant(of: high, matching: find.byType(RichText))
            .first;
        expect(
          tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
          isFalse,
        );
        await selectCard(tester, 'high');
        await tester.pumpAndSettle();
        expect(
          find.byWidgetPredicate(
            (w) => w is SeedSelectBoxGroup && w.value == 'high',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets('390px controlled range Select and page-size update status', (
      tester,
    ) async {
      await _openPagination(tester, width: 390, scale: 1.5);
      final known = _tables.first;
      final selects = find.descendant(
        of: known,
        matching: find.byType(SeedSelect<int>),
      );
      expect(selects, findsNWidgets(2));
      await tester.ensureVisible(selects.last);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: selects.last,
          matching: find.byType(SeedInputButton),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('76-100').last);
      await tester.pumpAndSettle();
      expect(find.text('4페이지 · 페이지당 25개'), findsOneWidget);

      await tester.ensureVisible(selects.first);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: selects.first,
          matching: find.byType(SeedInputButton),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('50개').last);
      await tester.pumpAndSettle();
      expect(find.text('1페이지 · 페이지당 50개'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('SwipeableTabs refresh', () {
    testWidgets('Swipeable tabs only refresh the first feed', (tester) async {
      await open(tester, '/swipeable-tabs');
      await tester.tap(find.text('Tab 2'));
      await tester.pumpAndSettle();
      expect(find.byType(SeedPullToRefresh), findsNothing);
      final row = find.text('독서 습관 만들기').first;
      final initial = tester.getTopLeft(row);
      final drag = await _pullDown(tester, const Offset(200, 200));
      expect(tester.getTopLeft(row), initial);
      await drag.up();
      await tester.pump(const Duration(milliseconds: 550));
      expect(find.byType(SeedProgressCircle), findsNothing);
      expect(tester.getTopLeft(row), initial);
      expect(tester.takeException(), isNull);
    });
  });

  group('tabs, SideNavigation and list keyboard', () {
    testWidgets(
      'Sticky tab list pins below AppBar while its introduction scrolls away',
      (tester) async {
        await pushShowcaseRoute(tester, '/tabs');
        expect(find.text('Sticky Tablist'), findsOneWidget);
        await tester.drag(
          find.byType(CustomScrollView).last,
          const Offset(0, -350),
        );
        await tester.pumpAndSettle();
        expect(find.text('Sticky Tablist').hitTestable(), findsNothing);
        expect(tester.getTopLeft(find.byType(SeedTabs)).dy, 56);
        await tester.tap(find.text('Tab 2'));
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(find.text('Tab 2 content'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SideNavigation collapses and expands without layout overflow',
      (tester) async {
        await pushShowcaseRoute(tester, '/side-navigation');
        expect(tester.getTopLeft(find.byType(SeedSideNavigation)).dy, 0);
        await tester.tap(find.byTooltip('사이드바 닫기'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byType(SeedSideNavigation)).width, 56);
        await tester.tap(find.byTooltip('사이드바 열기'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byType(SeedSideNavigation)).width, 240);
      },
    );

    testWidgets('the footer tooltip only appears after the sidebar collapses', (
      tester,
    ) async {
      await pushShowcaseRoute(tester, '/side-navigation');
      final footer = find.bySemanticsLabel('알림');
      final bubble = find.byWidgetPredicate(
        (w) => w is SeedHelpBubbleTooltip && w.title == '알림',
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(footer));
      addTearDown(mouse.removePointer);
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();
      expect(find.text('알림'), findsOneWidget);
      expect(find.byTooltip('알림'), findsNothing);
      expect(bubble, findsNothing);

      await mouse.moveTo(const Offset(380, 200));
      await tester.tap(find.byTooltip('사이드바 닫기'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(bubble, findsNothing);
      await tester.pumpAndSettle();
      expect(
        tester.widget<SeedHelpBubbleTooltip>(bubble).side,
        SeedOverlaySide.right,
      );
      expect(find.text('알림'), findsNothing);
      final target = tester.getRect(bubble);
      await mouse.moveTo(target.center);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('알림')).dx, greaterThan(target.right));
      await mouse.moveTo(const Offset(380, 200));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('알림'), findsNothing);
      await tester.tap(find.byTooltip('사이드바 열기'));
      await tester.pumpAndSettle();
      expect(bubble, findsNothing);
      expect(footer, findsOneWidget);
    });

    for (final width in [390.0, 800.0]) {
      testWidgets('ListRadio ArrowDown chooses next enabled item at $width', (
        tester,
      ) async {
        await pushShowcaseRoute(
          tester,
          '/list-item-radio',
          width: width,
          height: width == 390 ? 280 : 800,
        );
        const second = 'prefix-title-unchecked-suffix-icon-info';
        const third = 'prefix-title-unchecked-suffix-icon-chevron';
        final secondRow = find.text(second);
        await tester.ensureVisible(secondRow);
        await tester.pumpAndSettle();
        await tester.tap(secondRow);
        await tester.pumpAndSettle();
        Semantics radio(String label) => _listRadio(tester, label);
        expect(radio(second).properties.checked, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(radio(second).properties.checked, isFalse);
        expect(radio(third).properties.checked, isTrue);
        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          'ListRadio $third',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(radio(second).properties.checked, isTrue);
        expect(radio(third).properties.checked, isFalse);
        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          'ListRadio $second',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(radio(third).properties.checked, isTrue);
        // Three consecutive disabled radio rows must be skipped as one group.
        const following = 'prefix-title-detail-unchecked-suffix-none';
        final followingRow = find.text(following).hitTestable();
        if (width == 390) expect(followingRow, findsNothing);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(followingRow, findsOneWidget);
        expect(radio(following).properties.checked, isTrue);
        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          'ListRadio $following',
        );
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
      'ListRadio wraps to an offscreen row and back with the keyboard',
      (tester) async {
        await pushShowcaseRoute(tester, '/list-item-radio', width: 390);
        const first = 'prefix-title-unchecked-suffix-none';
        const last = 'suffix-title-detail-highlighted-unchecked-prefix-avatar';
        await tester.tap(find.text(first));
        await tester.pumpAndSettle();
        expect(find.text(last).hitTestable(), findsNothing);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(find.text(last).hitTestable(), findsOneWidget);
        expect(_listRadio(tester, last).properties.checked, isTrue);
        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          'ListRadio $last',
        );
        expect(find.text(first).hitTestable(), findsNothing);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(find.text(first).hitTestable(), findsOneWidget);
        expect(_listRadio(tester, first).properties.checked, isTrue);
        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          'ListRadio $first',
        );
      },
    );

    testWidgets(
      'ListRadio uses a single Tab stop and Space selects a focused row',
      (tester) async {
        await pushShowcaseRoute(tester, '/list-item-radio', width: 390);
        const first = 'prefix-title-unchecked-suffix-none';
        const second = 'prefix-title-unchecked-suffix-icon-info';
        String? focusedLabel() =>
            FocusManager.instance.primaryFocus?.debugLabel;
        for (var attempt = 0; attempt < 12; attempt++) {
          if (focusedLabel() == 'ListRadio $first') break;
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
        }
        expect(focusedLabel(), 'ListRadio $first');

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(focusedLabel(), isNot(startsWith('ListRadio ')));
        final secondRow = find
            .ancestor(
              of: find.text(second),
              matching: find.byType(SeedPressable),
            )
            .first;
        tester.widget<SeedPressable>(secondRow).focusNode!.requestFocus();
        await tester.pumpAndSettle();
        expect(focusedLabel(), 'ListRadio $second');
        expect(_listRadio(tester, first).properties.checked, isTrue);
        expect(_listRadio(tester, second).properties.checked, isFalse);
        if (kIsWeb) {
          final unselected = tester
              .getSemantics(find.text(second))
              .getSemanticsData();
          expect(unselected.flagsCollection.isFocused, ui.Tristate.none);
          expect(unselected.hasAction(ui.SemanticsAction.tap), isTrue);
        } else {
          expect(_listRadio(tester, second).properties.focused, isTrue);
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(_listRadio(tester, second).properties.checked, isFalse);

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(_listRadio(tester, first).properties.checked, isFalse);
        expect(_listRadio(tester, second).properties.checked, isTrue);
        expect(focusedLabel(), 'ListRadio $second');
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(
          focusedLabel(),
          'ListRadio prefix-title-unchecked-suffix-icon-chevron',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(focusedLabel(), isNot(startsWith('ListRadio ')));
      },
    );

    for (final route in ['/list-item-check', '/list-item-radio']) {
      testWidgets('$route mark follows mouse hover without a press', (
        tester,
      ) async {
        await pushShowcaseRoute(tester, route, width: 390);
        const label = 'prefix-title-unchecked-suffix-none';
        final row = find.byKey(const ValueKey(label));
        final colors = tester.element(row).seedColor;
        void checkHover(bool hovered) {
          if (route == '/list-item-check') {
            final mark = find.descendant(
              of: row,
              matching: find.byType(SeedCheckmark),
            );
            expect(tester.widget<SeedCheckmark>(mark).pressed, hovered);
          } else {
            final circle = find.descendant(
              of: row,
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Container &&
                    w.constraints?.maxWidth == 24 &&
                    w.decoration is BoxDecoration &&
                    (w.decoration! as BoxDecoration).shape == BoxShape.circle,
              ),
            );
            final decoration =
                tester.widget<Container>(circle).decoration! as BoxDecoration;
            expect(
              decoration.color,
              hovered ? colors.bg.brandSolidPressed : colors.bg.brandSolid,
            );
            expect(decoration.border, isNull);
          }
        }

        checkHover(false);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(find.text(label)));
        await tester.pumpAndSettle();
        checkHover(true);
        await mouse.removePointer();
        await tester.pumpAndSettle();
        checkHover(false);
      });
    }

    testWidgets(
      'Switch rows keep keyboard focus on the row in both positions',
      (tester) async {
        await pushShowcaseRoute(tester, '/list-item-switch', width: 390);
        for (final label in [
          'prefix-title-unchecked-suffix-none',
          'suffix-title-unchecked-prefix-none',
        ]) {
          final title = find.text(label);
          await tester.scrollUntilVisible(
            title,
            400,
            maxScrolls: 50,
            scrollable: find
                .descendant(
                  of: find.byType(SeedPullToRefresh).last,
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pumpAndSettle();
          Focus.of(tester.element(title)).requestFocus();
          await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pumpAndSettle();
          expect(
            SeedInteractionState.maybeOf(tester.element(title))?.focusVisible,
            isTrue,
          );
          final mark = find.descendant(
            of: find.byKey(ValueKey(label)),
            matching: find.byType(SeedSwitchMark),
          );
          expect(
            SeedInteractionState.maybeOf(tester.element(mark))?.focusVisible,
            isFalse,
          );
        }
      },
    );

    for (final route in ['/list-item-check', '/list-item-switch']) {
      testWidgets('$route avatar keeps the row control name, role and action', (
        tester,
      ) async {
        await pushShowcaseRoute(tester, route, width: 390);
        const label = 'suffix-title-unchecked-prefix-avatar';
        final title = find.text(label);
        await tester.scrollUntilVisible(
          title,
          400,
          maxScrolls: 50,
          scrollable: find
              .descendant(
                of: find.byType(SeedPullToRefresh).last,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        final node = tester.getSemantics(title);
        expect(node.label, label);
        expect(node.flagsCollection.isImage, isFalse);
        expect(
          node.getSemanticsData().hasAction(ui.SemanticsAction.tap),
          isTrue,
        );
        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey(label)),
            matching: find.byType(SeedAvatar),
          ),
        );
        await tester.pumpAndSettle();
        final flags = tester.getSemantics(title).flagsCollection;
        if (route == '/list-item-switch') {
          expect(flags.isToggled, ui.Tristate.isTrue);
        } else {
          expect(flags.isChecked, ui.CheckedState.isTrue);
        }
      });
    }

    for (final width in [390.0, 800.0]) {
      for (final (route, isSwitch) in [
        ('/list-item-check', false),
        ('/list-item-switch', true),
      ]) {
        testWidgets('$route activates with Space, not Enter at $width', (
          tester,
        ) async {
          await pushShowcaseRoute(tester, route, width: width);
          const label = 'prefix-title-unchecked-suffix-none';
          final rowFinder = find.byKey(const ValueKey(label));
          bool value() {
            final row = tester.widget<SeedListItem>(rowFinder);
            return (isSwitch ? row.toggled : row.checked) ?? false;
          }

          expect(value(), isFalse);
          await tester.tap(find.text(label), kind: PointerDeviceKind.mouse);
          await tester.pumpAndSettle();
          expect(value(), isTrue);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(
            value(),
            isTrue,
            reason: 'React native checkbox/switch ignores Enter',
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pumpAndSettle();
          expect(
            value(),
            isFalse,
            reason: 'React native checkbox/switch toggles on Space',
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('Navigation Menu', () {
    testWidgets('standalone menu and collapsed sidebar select items', (
      tester,
    ) async {
      await open(tester, '/navigation-menu', size: const Size(440, 960));
      final sidebar = find.byType(SeedSideNavigation);
      final preview = find.text('선택: 프로젝트');
      expect(
        tester.getTopLeft(preview).dy,
        greaterThan(tester.getBottomLeft(sidebar).dy),
      );
      await _tapText(tester, '작업');
      await _tapText(tester, '작업 내역');
      expect(find.text('선택: 작업 내역'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('워크스페이스'));
      await tester.pumpAndSettle();
      await _tapText(tester, '팀 목록');
      expect(find.text('선택: 팀 목록'), findsOneWidget);
    });

    testWidgets('wide navigation menu shows selected content beside the rail', (
      tester,
    ) async {
      await open(tester, '/navigation-menu', size: const Size(800, 960));
      final sidebar = find.byType(SeedSideNavigation);
      final initialPreview = find.text('선택: 프로젝트');
      final rail = tester.getRect(sidebar);
      final preview = tester.getRect(initialPreview);
      expect(preview.left, greaterThan(rail.right));
      expect(preview.top, inInclusiveRange(rail.top, rail.bottom));

      await _tapText(tester, '작업');
      await _tapText(tester, '작업 내역');
      final workPreview = find.text('선택: 작업 내역');
      expect(tester.getTopLeft(workPreview), preview.topLeft);
      expect(find.text('최근 작업과 변경 내역을 확인합니다.'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('워크스페이스'));
      await tester.pumpAndSettle();
      await _tapText(tester, '팀 목록');
      expect(tester.getTopLeft(find.text('선택: 팀 목록')), preview.topLeft);
      expect(find.text('워크스페이스의 팀과 구성원을 확인합니다.'), findsOneWidget);
    });
  });
}
