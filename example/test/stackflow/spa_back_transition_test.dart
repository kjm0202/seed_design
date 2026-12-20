import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart' show SeedTopNavigation;
import 'package:seed_design_example/stackflow_spa/spa_history.dart';
import 'package:seed_design_example/stackflow_spa/spa_routes.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

const _width = 400.0;
const _captureKey = ValueKey('spa transition pixels');
final _behind = _screenWith('ActivityTransparentBar');
final _top = _screenWith('Pushed screen body');

Finder _screenWith(String body) => find.ancestor(
  of: find.text(body, skipOffstage: false),
  matching: find.byType(Scaffold, skipOffstage: false),
);

// SEED 3.5.0 GlobalInteraction/animation.ts and constants.ts at c62593c1.
// Independently solved y(t) at x(t) = elapsed / 350 for (.2, .1, .21, .99).
const _frames = [
  (35, 0.130943),
  (70, 0.367129),
  (175, 0.822526),
  (280, 0.975951),
];
const _duration = 350;

Future<NavigatorState> _start(
  WidgetTester tester, {
  Brightness brightness = Brightness.dark,
  String path = '/plugin-basic-ui',
}) async {
  tester.view.physicalSize = const Size(_width, 800);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.defaultRouteNameTestValue = path;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  await tester.pumpWidget(
    const RepaintBoundary(
      key: _captureKey,
      child: StackflowSpaApp(debugBrowserUserAgentOverride: 'iPhone'),
    ),
  );
  await tester.pumpAndSettle();
  return tester.state<NavigatorState>(find.byType(Navigator));
}

void _push(NavigatorState navigator) {
  navigator.pushNamed(
    '/detail',
    arguments: {'title': 'Pushed screen', 'body': 'Pushed screen body'},
  );
}

Future<(ByteData, int)> _capture(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_captureKey),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      return (data!, image.width);
    } finally {
      image.dispose();
    }
  }))!;
}

// Plugin Basic UI retains its white surface in dark mode. The pushed Detail
// uses dark layer-default, making an early or late paint visible in the pixels.
Future<void> _expectPixels(
  WidgetTester tester,
  double openness,
  String frame,
) async {
  final edge = _width * (1 - openness);
  // rootage/color.yaml at c62593c1: overlay alpha 0x74, dark layer-default #16171b.
  final dimmed = (255 - 0x74 * openness).round();
  final probes = [
    if (edge >= 12) (4, [dimmed, dimmed, dimmed]),
    if (edge >= 12) (edge.floor() - 5, [dimmed, dimmed, dimmed]),
    if (edge <= _width - 12) (edge.ceil() + 5, [0x16, 0x17, 0x1b]),
  ];
  final (pixels, width) = await _capture(tester);
  for (final (x, channels) in probes) {
    for (final y in [650, 780]) {
      final offset = (y * width + x) * 4;
      for (var i = 0; i < 3; i++) {
        expect(
          pixels.getUint8(offset + i),
          closeTo(channels[i], 2),
          reason: '$frame at ($x, $y), channel $i',
        );
      }
      expect(pixels.getUint8(offset + 3), 255, reason: frame);
    }
  }
}

Future<void> _expectTransition(
  WidgetTester tester,
  double openness,
  String frame,
) async {
  final top = tester.getTopLeft(_top);
  final behind = tester.getTopLeft(_behind);
  expect(top.dx, closeTo(_width * (1 - openness), 0.9), reason: '$frame top');
  expect(
    behind.dx,
    closeTo(-0.30 * _width * openness, 0.9),
    reason: '$frame behind',
  );
  expect([top.dy, behind.dy], [0, 0], reason: frame);
  await _expectPixels(tester, openness, frame);
}

Future<void> _expectSettled(
  WidgetTester tester, {
  required bool pushed,
  required String frame,
}) async {
  final visible = pushed ? _top : _behind;
  expect(tester.getTopLeft(visible), Offset.zero, reason: frame);
  await _expectPixels(tester, pushed ? 1 : 0, frame);
}

Future<void> _finishTransition(
  WidgetTester tester, {
  required double from,
  required double to,
  required String transition,
}) async {
  var elapsed = 0;
  for (final (time, progress) in _frames) {
    await tester.pump(Duration(milliseconds: time - elapsed));
    await _expectTransition(
      tester,
      from + (to - from) * progress,
      '$transition at ${time}ms',
    );
    elapsed = time;
  }
  await tester.pump(Duration(milliseconds: _duration - elapsed));
  await _expectSettled(tester, pushed: to == 1, frame: '$transition at 350ms');
  await tester.pump(const Duration(milliseconds: 16));
  await _expectSettled(tester, pushed: to == 1, frame: 'after $transition');
}

double _opacity(WidgetTester tester, Finder target) => tester
    .widgetList<Opacity>(
      find.ancestor(of: target, matching: find.byType(Opacity)),
    )
    .fold(1.0, (product, widget) => product * widget.opacity);

void main() {
  for (final browser in [false, true]) {
    testWidgets(
      'iOS standard bars on push and ${browser ? "browser" : "app bar"} Back',
      (tester) async {
        final navigator = await _start(
          tester,
          path: '/transition-style',
          brightness: Brightness.light,
        );
        final previous = find.text('Transition Styles');
        final current = find.text('Pushed screen');
        final history = SpaHistoryDelegate.of(tester.element(previous));
        final base = history.currentConfiguration;
        Future<void> checkFrame(double progress) async {
          await tester.pump(const Duration(milliseconds: 70));
          final (pixels, width) = await _capture(tester);
          int red(int y) => pixels.getUint8((y * width + 4) * 4);
          expect(red(4), 255);
          expect(red(600), closeTo(255 - 0x74 * progress, 2));
          expect(
            tester.getTopLeft(_top).dx,
            closeTo(_width * (1 - progress), .9),
          );
          expect(
            tester.getCenter(previous).dx,
            closeTo(200 - 100 * progress, .5),
          );
          expect(
            tester.getCenter(current).dx,
            closeTo(300 - 100 * progress, .5),
          );
          expect(_opacity(tester, previous), closeTo(1 - progress, .002));
          expect(_opacity(tester, current), closeTo(progress, .002));
          expect(
            _opacity(tester, find.byIcon(Icons.chevron_left_rounded)),
            closeTo(progress, .002),
          );
          await tester.pumpAndSettle();
        }

        _push(navigator);
        await tester.pump();
        await checkFrame(.367129);
        if (browser) {
          await history.setNewRoutePath(base);
        } else {
          await tester.tap(find.byIcon(Icons.chevron_left_rounded));
        }
        await tester.pump();
        await checkFrame(1 - .367129);
        expect(tester.getCenter(previous).dx, 200);
        expect(current, findsNothing);
      },
    );
  }

  testWidgets(
    'standard bars follow a nested navigator without a gesture observer',
    (tester) async {
      final key = GlobalKey<NavigatorState>();
      SpaCupertinoRoute<void> page(String? title) => SpaCupertinoRoute<void>(
        builder: (context) {
          final bar = SeedTopNavigation(titleText: title);
          return Scaffold(
            appBar: PreferredSize(
              preferredSize: bar.preferredSize,
              child: spaSwipeBar(context, bar),
            ),
          );
        },
      );
      final root = page('Root');
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.iOS),
          home: Center(
            child: SizedBox(
              width: 320,
              child: Navigator(key: key, onGenerateRoute: (_) => root),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final nav = key.currentState!;
      final center = tester.getCenter(find.text('Root')).dx;
      final detail = page('Nested');
      nav.push(detail);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 70));
      expect(
        tester.getCenter(find.text('Root')).dx,
        closeTo(center - 80 * .367129, .5),
      );
      expect(
        tester.getCenter(find.text('Nested')).dx,
        closeTo(center + 80 * (1 - .367129), .5),
      );
      await tester.pumpAndSettle();
      nav.replace(oldRoute: root, newRoute: page(null));
      await tester.pumpAndSettle();
      nav.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 70));
      expect(
        tester.getCenter(find.text('Nested')).dx,
        closeTo(center + 320 * .367129, .9),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('iOS push and Back follow the SEED slide and dim', (
    tester,
  ) async {
    final navigator = await _start(tester);
    await _expectSettled(tester, pushed: false, frame: 'before push');
    _push(navigator);
    await tester.pump();
    // The first paint can precede the incoming route's onstage layout.
    await _expectPixels(tester, 0, 'first paint after push');
    await tester.pump();
    await _expectTransition(tester, 0, 'first onstage push frame');
    await _finishTransition(tester, from: 0, to: 1, transition: 'push');

    expect(await navigator.maybePop(), isTrue);
    await tester.pump();
    await _expectTransition(tester, 1, 'first Back frame');
    await _finishTransition(tester, from: 1, to: 0, transition: 'Back');
    expect(_top, findsNothing);
  });

  testWidgets(
    'iOS swipe keeps standard bars bright and moves titles independently',
    (tester) async {
      final navigator = await _start(
        tester,
        path: '/transition-style',
        brightness: Brightness.light,
      );
      _push(navigator);
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(const Offset(5, 700));
      final previous = find.text('Transition Styles');
      final current = find.text('Pushed screen');
      for (final distance in [120, 180]) {
        await gesture.moveTo(
          Offset(5.0 + distance, 700),
          timeStamp: Duration(milliseconds: distance * 3),
        );
        await tester.pump();
        final (pixels, width) = await _capture(tester);
        int red(int x, int y) => pixels.getUint8((y * width + x) * 4);
        expect(red(4, 4), 255);
        expect(red(4, 600), closeTo(255 - 0x74 * (1 - distance / _width), 2));
        // The previous Home is visible even over the incoming body's side.
        expect([
          for (var y = 14; y < 42; y++)
            for (var x = 355; x < 390; x++) red(x, y),
        ], contains(lessThan(210)));
        final ratio = distance / _width;
        expect(
          tester.getCenter(previous).dx,
          closeTo(100 + distance * .15, .1),
        );
        expect(tester.getCenter(current).dx, closeTo(200 + distance * .15, .1));
        expect(_opacity(tester, previous), closeTo(ratio, .001));
        expect(
          _opacity(tester, current),
          closeTo((1 - 3 * ratio).clamp(0, 1), .001),
        );
        expect(
          _opacity(tester, find.byIcon(Icons.chevron_left_rounded)),
          closeTo((1 - 3 * ratio).clamp(0, 1), .001),
        );
      }
      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 70));
      expect(tester.getCenter(previous).dx, closeTo(127 + 73 * .367129, .5));
      await tester.pumpAndSettle();
      expect(tester.getCenter(previous).dx, 200);
    },
  );

  for (final style in ['fadeIn', 'fadeFromBottomAndroid']) {
    testWidgets('Cupertino $style reports edge contact and can swipe back', (
      tester,
    ) async {
      final navigator = await _start(tester);
      navigator.pushNamed(
        '/transition-style',
        arguments: {'transitionStyle': style},
      );
      await tester.pumpAndSettle();
      final route =
          ModalRoute.of(tester.element(find.text('Prevent Swipe Back')))!
              as SpaFadeRoute;
      final events = <String>[];
      route.swipeEvent.addListener(() => events.add(route.swipeEvent.value));
      await tester.tapAt(const Offset(8, 700));
      await tester.pumpAndSettle();
      expect(events, ['Started swiping', 'Swiped: false']);
      expect(navigator.canPop(), isTrue);
      final page = find.text('Prevent Swipe Back');
      final settled = tester.getRect(page);
      final gesture = await tester.startGesture(const Offset(10, 700));
      await gesture.moveBy(
        const Offset(100, 0),
        timeStamp: const Duration(milliseconds: 350),
      );
      await tester.pump();
      expect(route.swiping, isTrue);
      expect(route.animation!.value, 1);
      expect(tester.getRect(page), settled);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(events.last, 'Swiped: false');
      expect(tester.getRect(page), settled);
      await tester.timedDragFrom(
        const Offset(10, 700),
        const Offset(200, 0),
        const Duration(milliseconds: 500),
      );
      await tester.pumpAndSettle();
      expect(events.last, 'Swiped: true');
      expect(navigator.canPop(), isFalse);
    });
  }

  testWidgets(
    'an Android slide has no Cupertino edge unless the screen opts in',
    (tester) async {
      tester.view.physicalSize = const Size(_width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const StackflowSpaApp(debugBrowserUserAgentOverride: 'Android'),
      );
      await tester.pumpAndSettle();
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      nav.pushNamed(
        '/transition-style',
        arguments: {'transitionStyle': 'slideFromRightIOS'},
      );
      await tester.pumpAndSettle();
      await tester.timedDragFrom(
        const Offset(10, 700),
        const Offset(260, 0),
        const Duration(milliseconds: 500),
      );
      await tester.pumpAndSettle();
      expect(find.text('Prevent Swipe Back'), findsOneWidget);
      expect(find.text('Started swiping'), findsNothing);
      nav.pushNamed('/app-bar-slot');
      await tester.pumpAndSettle();
      await tester.timedDragFrom(
        const Offset(10, 700),
        const Offset(260, 0),
        const Duration(milliseconds: 500),
      );
      await tester.pumpAndSettle();
      expect(find.text('Prevent Swipe Back'), findsOneWidget);
    },
  );

  testWidgets('iOS edge swipe returns to an interactive fadeIn activity', (
    tester,
  ) async {
    final navigator = await _start(
      tester,
      path: '/transition-style?transitionStyle=fadeIn',
    );
    final button = find.text('slideFromRightIOS');
    final parent = ModalRoute.of(tester.element(button))!;
    expect(parent, isA<SpaFadeRoute>());
    await tester.tap(button);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(const Offset(5, 700));
    for (var i = 1; i <= 9; i++) {
      await gesture.moveBy(
        const Offset(20, 0),
        timeStamp: Duration(milliseconds: i * 60),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(navigator.userGestureInProgress, isTrue);
    expect(parent.secondaryAnimation!.value, closeTo(0.55, 0.001));
    await gesture.up(timeStamp: const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(navigator.userGestureInProgress, isFalse);
    expect(parent.isCurrent, isTrue);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(parent.isCurrent, isFalse);
  });

  for (final (distance, milliseconds, completes) in [
    (160.0, 500, false),
    (161.0, 500, true),
    (120.0, 120, false),
    (120.0, 119, true),
  ]) {
    testWidgets(
      'iOS strict swipe thresholds at ${distance}px over ${milliseconds}ms',
      (tester) async {
        final navigator = await _start(tester);
        _push(navigator);
        await tester.pumpAndSettle();
        final gesture = await tester.startGesture(const Offset(19, 700));
        await gesture.moveBy(
          const Offset(20, 0),
          timeStamp: const Duration(milliseconds: 40),
        );
        await gesture.moveBy(
          Offset(distance - 20, 0),
          timeStamp: Duration(milliseconds: milliseconds),
        );
        await tester.pump();
        expect(tester.getTopLeft(_top).dx, closeTo(distance, 0.01));
        await gesture.up(timeStamp: const Duration(milliseconds: 800));
        await tester.pumpAndSettle();
        expect(navigator.canPop(), !completes);
        expect(navigator.userGestureInProgress, isFalse);
      },
    );
  }

  testWidgets('iOS edge drag respects root, edge width and prevention', (
    tester,
  ) async {
    final navigator = await _start(tester);
    Future<void> checkBlocked(double x) async {
      final gesture = await tester.startGesture(Offset(x, 700));
      await gesture.moveBy(const Offset(180, 0));
      await tester.pump();
      expect(navigator.userGestureInProgress, isFalse);
      await gesture.up();
      await tester.pumpAndSettle();
    }

    await checkBlocked(5);
    _push(navigator);
    await tester.pumpAndSettle();
    await checkBlocked(20);
    final route = ModalRoute.of(tester.element(_top))! as SpaCupertinoRoute;
    route.preventSwipeBack = true;
    await checkBlocked(5);
    expect(route.isCurrent, isTrue);
  });

  testWidgets('cancelled edge swipe dismisses input and settles the route', (
    tester,
  ) async {
    final navigator = await _start(tester);
    navigator.pushNamed('/swipe-back-keyboard');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'draft');
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    final gesture = await tester.startGesture(const Offset(5, 700));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isFalse);
    await gesture.moveBy(
      const Offset(120, 0),
      timeStamp: const Duration(milliseconds: 500),
    );
    await tester.pump();
    expect(navigator.userGestureInProgress, isTrue);
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(navigator.userGestureInProgress, isFalse);
    expect(find.text('draft'), findsOneWidget);
  });

  testWidgets('a push interrupting a swipe leaves both activities intact', (
    tester,
  ) async {
    final navigator = await _start(tester);
    _push(navigator);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(const Offset(5, 700));
    await gesture.moveBy(const Offset(180, 0));
    await tester.pump();
    expect(navigator.userGestureInProgress, isTrue);
    navigator.pushNamed('/transition-style');
    await tester.pumpAndSettle();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(navigator.userGestureInProgress, isFalse);
    expect(find.text('Prevent Swipe Back'), findsOneWidget);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(_top), Offset.zero);
  });

  testWidgets('removing the activity mid-drag releases the navigator', (
    tester,
  ) async {
    final navigator = await _start(tester);
    _push(navigator);
    await tester.pumpAndSettle();
    final route = ModalRoute.of(tester.element(_top))!;
    final gesture = await tester.startGesture(const Offset(5, 700));
    await gesture.moveBy(const Offset(120, 0));
    await tester.pump();
    expect(navigator.userGestureInProgress, isTrue);
    navigator.removeRoute(route);
    await tester.pumpAndSettle();
    expect(navigator.userGestureInProgress, isFalse);
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(_behind, findsOneWidget);
  });

  for (final completes in [false, true]) {
    testWidgets(
      'iOS swipe ${completes ? 'completes' : 'cancels'} without flashing',
      (tester) async {
        final navigator = await _start(tester);
        _push(navigator);
        await tester.pumpAndSettle();
        final gesture = await tester.startGesture(const Offset(5, 700));
        await gesture.moveBy(
          const Offset(24, 0),
          timeStamp: const Duration(milliseconds: 100),
        );
        await tester.pump();
        expect(tester.getTopLeft(_top).dx, closeTo(24, 0.01));
        await gesture.moveBy(
          const Offset(56, 0),
          timeStamp: const Duration(milliseconds: 300),
        );
        await tester.pump();
        await _expectTransition(tester, 0.8, 'drag at 20%');

        final displacement = completes ? 180.0 : 120.0;
        await gesture.moveBy(
          Offset(displacement - 80, 0),
          timeStamp: const Duration(milliseconds: 500),
        );
        await tester.pump();
        final released = 1 - displacement / _width;
        await _expectTransition(tester, released, 'last drag frame');
        await gesture.up(timeStamp: const Duration(milliseconds: 700));
        await tester.pump();
        await _expectTransition(tester, released, 'first release frame');

        await _finishTransition(
          tester,
          from: released,
          to: completes ? 0 : 1,
          transition: 'release',
        );
        expect(navigator.canPop(), !completes);
        if (completes) expect(_top, findsNothing);
      },
    );
  }
}
