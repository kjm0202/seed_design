import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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

Future<NavigatorState> _start(WidgetTester tester) async {
  tester.view.physicalSize = const Size(_width, 800);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.defaultRouteNameTestValue = '/plugin-basic-ui';
  tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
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
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_captureKey),
  );
  final (pixels, width) = (await tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      return (data!, image.width);
    } finally {
      image.dispose();
    }
  }))!;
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

void main() {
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

  for (final completes in [false, true]) {
    testWidgets(
      'iOS swipe ${completes ? 'completes' : 'cancels'} without flashing',
      (tester) async {
        final navigator = await _start(tester);
        _push(navigator);
        await tester.pumpAndSettle();
        final gesture = await tester.startGesture(const Offset(1, 700));
        // Win the horizontal gesture before testing finger-tracked deltas.
        await gesture.moveBy(
          const Offset(24, 0),
          timeStamp: const Duration(milliseconds: 100),
        );
        await tester.pump();
        final start = tester.getTopLeft(_top).dx;
        expect(start, inInclusiveRange(0, 24));
        await gesture.moveBy(
          Offset(80 - start, 0),
          timeStamp: const Duration(milliseconds: 300),
        );
        await tester.pump();
        await _expectTransition(tester, 0.8, 'drag at 20%');

        final displacement = completes ? 240.0 : 120.0;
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
