import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/main.dart'
    show canonicalizeShowcaseLocation;
import 'package:seed_design_example/stackflow_spa/spa_history.dart';
import 'package:seed_design_example/stackflow_spa/spa_paths.dart';
import 'package:seed_design_example/stackflow_spa/spa_types.dart'
    show spaModalActivities;
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

// Implemented routes that are not part of the themed SPA tour, checked
// separately below.
const _notFoundActivity = 'ActivityNotFound';

const _e2eActivity = 'ActivityE2ETextareaAutoresizeScroll';

const _unsupportedText = '구현되지 않은 예제입니다.';

const _notFoundText = '404 Not Found';

Object? _argumentsFor(String activity) => switch (activity) {
  'ActivityDetail' => <String, Object>{
    'title': 'Route smoke test',
    'body': 'Opened through Navigator.pushNamed.',
  },
  'ActivityDemoArticleDetail' => 1,
  'ActivityTransitionStyle' => <String, String>{
    'transitionStyle': 'slideFromRightIOS',
  },
  _ => null,
};

Future<void> _openRoute(
  WidgetTester tester,
  String path, {
  Object? arguments,
  Brightness brightness = Brightness.light,
}) async {
  // Size the app like a phone. Avoid pumpAndSettle: some demo activities
  // intentionally animate, schedule delayed work, or open modal routes.
  tester.view.physicalSize = const Size(440, 960);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pump();

  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  navigator.pushNamed(path, arguments: arguments);

  // A fixed, short window runs the route transition and its post-frame
  // overlay opener without waiting for demo timers or looping animations.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();

  expect(
    tester.takeException(),
    isNull,
    reason: '$path threw while navigating or building.',
  );
}

Future<void> _disposeRoute(WidgetTester tester, String path) async {
  // Release route-owned controllers and timers before the next activity.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  expect(tester.takeException(), isNull, reason: '$path failed to dispose.');
}

void _expectActiveRouteTheme(
  String activity,
  String path, {
  required Brightness brightness,
}) {
  final opensModal = spaModalActivities.contains(activity);
  const pagesWithCustomNavigation = {
    'ActivityDemoHome',
    'ActivitySideNavigation',
  };
  final expectsAppBar =
      !opensModal && !pagesWithCustomNavigation.contains(activity);
  // SEED rootage 3.5.0: layer-default is gray-00 in light mode and
  // gray-100 in dark mode. Keep these values independent of the app theme.
  final isDark = brightness == Brightness.dark;
  final expectedSurface = isDark
      ? const Color(0xff16171b)
      : const Color(0xffffffff);
  final surfaces = find.byElementPredicate((element) {
    final isSurface = opensModal
        ? switch (element.widget) {
            SeedDialog() ||
            SeedAlertDialog() ||
            SeedSidePanel() ||
            SeedBottomSheet() ||
            SeedMenuSheet() => true,
            _ => false,
          }
        : element.widget is Scaffold;
    return isSurface && ModalRoute.isCurrentOf(element) == true;
  });
  expect(surfaces, findsWidgets, reason: '$path has no active themed surface.');
  final appBars = find.byElementPredicate(
    (element) =>
        element.widget is SeedTopNavigation &&
        ModalRoute.isCurrentOf(element) == true,
  );
  if (expectsAppBar) {
    expect(appBars, findsWidgets, reason: '$path has no active app bar.');
  }
  final themedElements = [
    ...surfaces.evaluate(),
    if (expectsAppBar) ...appBars.evaluate(),
  ];
  for (final surface in themedElements) {
    final reason = '$path (${surface.widget.runtimeType})';
    final material = Theme.of(surface);
    expect(
      material.brightness,
      brightness,
      reason: '$reason Material brightness',
    );
    final seed = material.extension<SeedColorScheme>();
    expect(seed, isNotNull, reason: '$reason SEED color scheme');
    expect(seed!.isDark, isDark, reason: '$reason SEED dark mode');
    expect(
      seed.bg.layerDefault,
      expectedSurface,
      reason: '$reason SEED layerDefault',
    );
    expect(
      material.colorScheme.surface,
      expectedSurface,
      reason: '$reason Material surface',
    );
  }
}

Future<NavigatorState> _startAtRoute(
  WidgetTester tester,
  String path, {
  required Size size,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.defaultRouteNameTestValue = path;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  return tester.state<NavigatorState>(find.byType(Navigator));
}

void main() {
  group('keyboard traversal in scrollable activities', () {
    Future<FocusNode> step(WidgetTester tester, {bool reverse = false}) async {
      if (reverse) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      if (reverse) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      return FocusManager.instance.primaryFocus!;
    }

    T? focusedWidget<T extends Widget>() => FocusManager
        .instance
        .primaryFocus
        ?.context
        ?.findAncestorWidgetOfExactType<T>();

    testWidgets(
      'demo tab stays before the filters and articles while scrolling',
      (tester) async {
        await _startAtRoute(tester, '/demo/home', size: const Size(1080, 800));
        final tab = await step(tester);
        expect(focusedWidget<SeedTabs>(), isNotNull);
        final body = <FocusNode>[];
        for (var i = 0; i < 14; i++) {
          body.add(await step(tester));
        }
        expect(body.toSet(), hasLength(14));
        expect(await step(tester), same(tab));
        for (final node in body.reversed) {
          expect(await step(tester, reverse: true), same(node));
        }
        expect(await step(tester, reverse: true), same(tab));
      },
    );

    for (final (route, first, last, actions) in [
      ('/menu', 'Medium', 'AlertDialog 열기', ['알림', '더보기', 'Home']),
      ('/popover', '기본', '다음 버튼', ['도움말', 'Home']),
      ('/help-bubble', 'BottomSheet 안에서 테스트', 'Portal 트리거 테스트', ['Home']),
    ]) {
      testWidgets('$route reaches the app bar after the whole body', (
        tester,
      ) async {
        const size = Size(390, 540);
        await _startAtRoute(tester, route, size: size);
        String? button() => focusedWidget<SeedButton>()?.label;
        String? action() =>
            focusedWidget<SeedTopNavigationIconButton>()?.semanticsLabel;
        await step(tester);
        expect(button(), first);
        for (final label in actions.reversed) {
          await step(tester, reverse: true);
          expect(action(), label);
        }
        final end = await step(tester, reverse: true);
        expect(button(), last);
        expect(end.rect.bottom, lessThanOrEqualTo(size.height));
        for (final label in actions) {
          await step(tester);
          expect(action(), label);
        }
        final start = await step(tester);
        expect(button(), first);
        expect(start.rect.top, greaterThanOrEqualTo(56));
      });
    }

    for (final size in const [Size(390, 520), Size(1080, 800)]) {
      testWidgets(
        'safe area keeps focus above the fixed footer in both directions at $size',
        (tester) async {
          await _startAtRoute(tester, '/safe-area-bleed', size: size);
          final footer = find.widgetWithText(SeedButton, '확인');
          final top = tester.getTopLeft(footer).dy - 12;
          final first = await step(tester);
          expect(focusedWidget<SeedSwitch>(), isNotNull);
          bool atFooter() => focusedWidget<SeedButton>()?.label == '확인';
          void checkReaction(FocusNode node) {
            expect(focusedWidget<SeedImageFrameReactionButton>(), isNotNull);
            expect(node.rect.bottom, lessThanOrEqualTo(top + 0.1));
            expect(
              find.byType(SeedImageFrameReactionButton).hitTestable(),
              findsOneWidget,
            );
          }

          // Go through the banner and both strips of eight reorder/remove pairs.
          for (var i = 0; i < 4 + 2 * 8 * 2; i++) {
            final node = await step(tester);
            expect(atFooter(), isFalse, reason: 'body stop $i');
            expect(node.rect.bottom, lessThanOrEqualTo(top + 0.1));
          }
          checkReaction(await step(tester));
          await step(tester);
          expect(atFooter(), isTrue);
          await step(tester);
          expect(primaryFocus, same(first));
          await step(tester, reverse: true);
          expect(atFooter(), isTrue);
          checkReaction(await step(tester, reverse: true));
          for (var i = 0; i < 2 * 8 * 2; i++) {
            final node = await step(tester, reverse: true);
            expect(
              focusedWidget<SeedAttachmentField>(),
              isNotNull,
              reason: 'return $i',
            );
            expect(node.rect.bottom, lessThanOrEqualTo(top + 0.1));
          }
        },
      );
    }
    for (final route in ['/swipeable-tabs', '/attachment-field']) {
      for (final reverse in [false, true]) {
        final key = reverse ? 'Shift+Tab' : 'Tab';
        testWidgets('$route reveals the action after Home on $key', (
          tester,
        ) async {
          const size = Size(1080, 800);
          await _startAtRoute(tester, route, size: size);
          final first = await step(tester);
          expect(first.rect.top, greaterThanOrEqualTo(56));
          bool atHome() =>
              focusedWidget<SeedTopNavigationIconButton>()?.semanticsLabel ==
              'Home';
          if (reverse) {
            await step(tester, reverse: true);
          } else {
            for (var i = 0; i < 24 && !atHome(); i++) {
              await step(tester);
            }
          }
          expect(atHome(), isTrue);
          final action = await step(tester, reverse: reverse);
          expect(atHome(), isFalse);
          if (!reverse) expect(action, same(first));
          expect(action.rect.top, greaterThanOrEqualTo(56));
          expect(action.rect.bottom, lessThanOrEqualTo(size.height));
          if (route == '/swipeable-tabs') {
            expect(
              tester.widget<PageView>(find.byType(PageView)).controller!.page,
              0,
            );
          }
        });
      }
    }

    testWidgets(
      'Tab reenters the selected radio after scrolling it offscreen',
      (tester) async {
        await _startAtRoute(
          tester,
          '/list-item-radio',
          size: const Size(390, 600),
        );
        final refresh = await step(tester);
        expect(refresh.debugLabel, 'SeedPullToRefresh');
        final viewport = find
            .descendant(
              of: find.byType(SeedPullToRefresh),
              matching: find.byType(Scrollable),
            )
            .first;
        final scroll = tester.state<ScrollableState>(viewport).position;
        scroll.jumpTo(scroll.maxScrollExtent);
        await tester.pumpAndSettle();
        const selected = 'prefix-title-unchecked-suffix-none';
        expect(find.text(selected).hitTestable(), findsNothing);
        final radio = await step(tester);
        expect(radio.debugLabel, 'ListRadio $selected');
        expect(find.text(selected).hitTestable(), findsOneWidget);
        await step(tester);
        expect(
          focusedWidget<SeedTopNavigationIconButton>()?.semanticsLabel,
          'Home',
        );
      },
    );

    for (final (route, tone, last) in [
      (
        '/list-item-check',
        'ghost',
        'suffix-title-detail-highlighted-ghost-checked-prefix-avatar',
      ),
      (
        '/list-item-switch',
        'neutral',
        'suffix-title-detail-neutral-checked-prefix-avatar',
      ),
    ]) {
      testWidgets('$route traverses disabled blocks in both directions', (
        tester,
      ) async {
        await _startAtRoute(tester, route, size: const Size(390, 600));
        await step(tester); // Pull to refresh.
        Future<void> verifyRow(String label, {bool reverse = false}) async {
          await step(tester, reverse: reverse);
          expect(focusedWidget<SeedListItem>()?.key, ValueKey(label));
          expect(find.text(label).hitTestable(), findsOneWidget);
        }

        // The previous block ends with six disabled rows. None of them
        // should become a Tab stop or end traversal at the viewport edge.
        for (var i = 0; i < 12; i++) {
          await step(tester);
        }
        await verifyRow('prefix-title-detail-unchecked-suffix-none');
        await step(tester, reverse: true);
        expect(
          focusedWidget<SeedListItem>()?.key,
          ValueKey('prefix-title-$tone-checked-suffix-icon-chevron'),
        );
        for (var i = 0; i < 13; i++) {
          await step(tester, reverse: true);
        }
        expect(
          focusedWidget<SeedTopNavigationIconButton>()?.semanticsLabel,
          'Home',
        );
        await verifyRow(last, reverse: true);
      });
    }

    // Both ends pinned, just the footer pinned, then everything scrolls.
    for (final size in const [
      Size(1080, 800),
      Size(390, 360),
      Size(390, 185),
    ]) {
      testWidgets(
        'form submit follows the last agreement in both directions at $size',
        (tester) async {
          await _startAtRoute(tester, '/form', size: size);
          const label = '마케팅 수신 동의 (선택)';
          bool atMarketing() => focusedWidget<SeedCheckbox>()?.label == label;
          bool atSubmit() => focusedWidget<SeedButton>()?.label == '제출';
          final first = await step(tester);
          expect(focusedWidget<SeedSegmentedControl<String>>(), isNotNull);
          var thumbs = 0;
          for (var i = 0; i < 30 && !atMarketing(); i++) {
            expect(atSubmit(), isFalse, reason: 'Unexpected submit stop $i');
            await step(tester);
            if (focusedWidget<RangeSlider>() != null) {
              thumbs++;
              final mask = find.byType(SeedScrollFogMask).last;
              final bottom =
                  tester.getBottomLeft(mask).dy -
                  tester.widget<SeedScrollFogMask>(mask).size;
              expect(
                tester.getBottomLeft(find.byType(RangeSlider)).dy,
                lessThanOrEqualTo(bottom),
              );
            }
          }
          expect(thumbs, 2);
          expect(atMarketing(), isTrue);
          expect(find.text(label).hitTestable(), findsOneWidget);
          await step(tester);
          expect(atSubmit(), isTrue);
          expect(await step(tester), same(first));
          await step(tester, reverse: true);
          expect(atSubmit(), isTrue);
          await step(tester, reverse: true);
          expect(atMarketing(), isTrue);
          expect(find.text(label).hitTestable(), findsOneWidget);
        },
      );
    }
  });

  group('showcase browser address', () {
    for (final (location, path, title, opensStep, rewrites) in [
      ('/#/accordion', '/accordion', 'Accordion', false, true),
      (
        '/#/bottom-sheet-step?bottom-sheet=open',
        '/bottom-sheet-step?bottom-sheet=open',
        'Step',
        true,
        true,
      ),
      (
        '/bottom-sheet-step?bottom-sheet=open',
        '/bottom-sheet-step?bottom-sheet=open',
        'Step',
        true,
        false,
      ),
      ('/accordion#/animated-tabs', '/accordion', 'Accordion', false, false),
      ('/#https:/example.invalid/accordion', '/', 'Home', false, false),
      ('/#//example.invalid/accordion', '/', 'Home', false, false),
    ]) {
      testWidgets('$location opens $path', (tester) async {
        final replacements = <String>[];
        final route = canonicalizeShowcaseLocation(location, replacements.add);
        tester.platformDispatcher.defaultRouteNameTestValue = route;
        addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
        final updates = <Map<dynamic, dynamic>>[];
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.navigation, (
          call,
        ) async {
          if (call.method == 'routeInformationUpdated') {
            updates.add(call.arguments as Map<dynamic, dynamic>);
          }
          return null;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(
            SystemChannels.navigation,
            null,
          ),
        );

        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byType(SeedTopNavigation),
            matching: find.text(title),
          ),
          findsOneWidget,
        );
        expect(
          find.byType(SeedBottomSheet),
          opensStep ? findsOneWidget : findsNothing,
        );
        expect(replacements, rewrites ? [path] : isEmpty);
        expect(updates, isNotEmpty);
        expect(updates.map((entry) => entry['uri']), everyElement(path));
        expect(updates.map((entry) => entry['replace']), everyElement(isTrue));
        expect(tester.takeException(), isNull);
      });
    }
  });

  final tourRoutes = spaActivityPaths.entries
      .where(
        (entry) => entry.key != _notFoundActivity && entry.key != _e2eActivity,
      )
      .toList(growable: false);
  const darkThemeActivities = {
    'ActivityAccordion',
    'ActivityAlertDialog',
    'ActivityBottomSheet',
    'ActivityMenuSheet',
    'ActivitySidePanel',
  };

  test('route names and paths are unique; classifications are explicit', () {
    expect(
      spaActivityPaths.values.toSet().length,
      spaActivityPaths.length,
      reason: 'Each activity must have a unique browser path.',
    );
    expect(
      spaActivityPaths.keys,
      containsAll(const [_notFoundActivity, _e2eActivity]),
    );
    expect(tourRoutes, isNotEmpty);
    expect(
      tourRoutes.map((route) => route.key),
      containsAll(darkThemeActivities),
    );
    expect(tourRoutes.length + 2, spaActivityPaths.length);
  });

  final themedRoutes = [
    for (final route in tourRoutes) (route, Brightness.light),
    for (final route in tourRoutes)
      if (darkThemeActivities.contains(route.key)) (route, Brightness.dark),
  ];
  for (final (route, brightness) in themedRoutes) {
    testWidgets(
      '${route.key} opens ${route.value} without errors, fallback or 404 '
      '($brightness)',
      (tester) async {
        await _openRoute(
          tester,
          route.value,
          arguments: _argumentsFor(route.key),
          brightness: brightness,
        );

        expect(
          find.text(_notFoundText, skipOffstage: false),
          findsNothing,
          reason: '${route.key} (${route.value}) fell through to the 404 page.',
        );
        expect(
          find.text(_unsupportedText, skipOffstage: false),
          findsNothing,
          reason:
              '${route.key} (${route.value}) resolved to the generic '
              'unsupported fallback.',
        );
        _expectActiveRouteTheme(route.key, route.value, brightness: brightness);

        await _disposeRoute(tester, route.value);
      },
    );
  }

  testWidgets('$_e2eActivity opens without fallback or 404', (tester) async {
    final path = spaActivityPaths[_e2eActivity]!;
    await _openRoute(tester, path);

    expect(find.text(_unsupportedText, skipOffstage: false), findsNothing);
    expect(find.text(_notFoundText, skipOffstage: false), findsNothing);

    await _disposeRoute(tester, path);
  });

  testWidgets('the registered 404 path renders the dedicated 404 page', (
    tester,
  ) async {
    final path = spaActivityPaths[_notFoundActivity]!;
    await _openRoute(tester, path);

    expect(find.text(_notFoundText, skipOffstage: false), findsOneWidget);
    expect(find.text(_unsupportedText, skipOffstage: false), findsNothing);

    await _disposeRoute(tester, path);
  });

  testWidgets('an unknown URL renders the 404 page, not the fallback', (
    tester,
  ) async {
    const unknown = '/__unregistered-route__/nested';
    expect(spaPathActivities.containsKey(unknown), isFalse);
    await _openRoute(tester, unknown);

    expect(find.text(_notFoundText, skipOffstage: false), findsOneWidget);
    expect(find.text(_unsupportedText, skipOffstage: false), findsNothing);

    await _disposeRoute(tester, unknown);
  });

  group('Not found page', () {
    for (final brightness in Brightness.values) {
      testWidgets(
        '404 respects only the system inset in ${brightness.name} mode',
        (tester) async {
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          tester.view.padding = const FakeViewPadding(left: 30, right: 14);
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          await _startAtRoute(tester, '/404', size: const Size(800, 460));
          final message = find.text('404 Not Found');
          expect(tester.getRect(message).left, 30);
        },
      );
    }

    testWidgets('dark 404 text remains readable alongside the Dialog example', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final navigator = await _startAtRoute(
        tester,
        '/404',
        size: const Size(800, 460),
      );
      double contrast(Finder message) {
        final context = tester.element(message);
        final text = tester.widget<Text>(message);
        final foreground =
            text.style?.color ?? DefaultTextStyle.of(context).style.color!;
        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        final surface =
            scaffold.backgroundColor ??
            Theme.of(context).scaffoldBackgroundColor;
        final luminance = [
          foreground.computeLuminance(),
          surface.computeLuminance(),
        ]..sort();
        return (luminance.last + .05) / (luminance.first + .05);
      }

      final errorContrast = contrast(find.text('404 Not Found'));
      navigator.pushNamed('/dialog');
      await tester.pumpAndSettle();
      final dialogContrast = contrast(find.text('긴 본문 (오버플로)'));
      expect(dialogContrast, greaterThanOrEqualTo(4.5));
      expect(errorContrast, greaterThanOrEqualTo(4.5));
    });
  });

  group('Transition demo addresses', () {
    for (final (path, title, size, brightness) in [
      (
        '/transition-style',
        'Transition Styles',
        const Size(1000, 460),
        Brightness.light,
      ),
      (
        '/transition-style/',
        'Transition Styles',
        const Size(460, 850),
        Brightness.dark,
      ),
      (
        '/transition-style/?transitionStyle=slideFromRightIOS',
        'slideFromRightIOS',
        const Size(1000, 460),
        Brightness.light,
      ),
    ]) {
      testWidgets('$path opens the transition demo in $size', (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await _startAtRoute(tester, path, size: size);
        final bar = find.byType(SeedTopNavigation);
        expect(
          find.descendant(of: bar, matching: find.text(title)),
          findsOneWidget,
        );
        expect(find.text('Prevent Swipe Back'), findsOneWidget);
        expect(find.text('404 Not Found'), findsNothing);
        await tester.tap(find.widgetWithText(SeedButton, 'fadeIn'));
        await tester.pumpAndSettle();
        final history = SpaHistoryDelegate.of(tester.element(bar));
        expect(history.currentConfiguration.activities.last.arguments, {
          'transitionStyle': 'fadeIn',
        });
        expect(find.text('Prevent Swipe Back'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
