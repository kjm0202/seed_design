import 'dart:math' as math;
import 'dart:ui' show ImageByteFormat, SemanticsRole;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart'
    show RenderCustomPaint, RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  testWidgets('accessibility retains fractional progress until completion', (
    tester,
  ) async {
    final indicator = find
        .descendant(
          of: find.byType(SeedProgressCircle),
          matching: find.byType(Semantics),
        )
        .first;
    for (final (value, expected) in [
      (0.003, '0.3'),
      (0.29, '29'),
      (0.996, '99.6'),
      (0.9999999999999999, '99.99999999999999'),
      (1.0, '100'),
    ]) {
      await tester.pumpWidget(
        seedAppCentered(SeedProgressCircle(value: value)),
      );
      expect(tester.getSemantics(indicator).value, expected);
    }
  });

  testWidgets('accessibility maps fractions to the requested units', (
    tester,
  ) async {
    for (final (fraction, override, expected) in [
      (-0.1, null, '20'),
      (0.5, null, '40'),
      (0.51, null, '40.4'),
      (1.1, null, '60'),
      (0.5, '50%', '50%'),
      (null, null, 'loading...'),
    ]) {
      await tester.pumpWidget(
        seedAppCentered(
          SeedProgressCircle(
            value: fraction,
            minValue: 20,
            maxValue: 60,
            semanticsValue: override,
          ),
        ),
      );
      final data = tester
          .getSemantics(
            find
                .descendant(
                  of: find.byType(SeedProgressCircle),
                  matching: find.byType(Semantics),
                )
                .first,
          )
          .getSemanticsData();
      expect(data.value, expected);
      expect(data.minValue, fraction == null ? isNull : '20');
      expect(data.maxValue, fraction == null ? isNull : '60');
    }
  });

  for (final dark in [false, true]) {
    testWidgets('neutral track uses the theme alpha in dark mode $dark', (
      tester,
    ) async {
      const key = Key('transparent track');
      await tester.pumpWidget(
        MaterialApp(
          theme: (dark ? SeedThemeData.dark() : SeedThemeData.light())
              .toThemeData(),
          home: const Center(
            child: RepaintBoundary(
              key: key,
              child: SeedProgressCircle(value: 0, size: 40),
            ),
          ),
        ),
      );
      final capture = find.byKey(key);
      final expected = tester.element(capture).seedColor.bg.neutralWeakAlpha;
      final box = tester.renderObject<RenderRepaintBoundary>(capture);
      final alpha = await tester.runAsync(() async {
        final image = await box.toImage();
        try {
          final pixels = (await image.toByteData(
            format: ImageByteFormat.rawRgba,
          ))!;
          return pixels.getUint8((2 * image.width + 20) * 4 + 3);
        } finally {
          image.dispose();
        }
      });
      expect(alpha, closeTo(expected.a * 255, 1));
      expect(alpha, lessThan(255));
    });
  }

  group('progress circle paint bounds', () {
    for (final (size, strokeWidth, pixelRatio, value, color, trackColor) in [
      (40.0, null, 2.0, 1.0, Colors.black, Colors.transparent),
      (24.0, null, 1.0, 0.0, Colors.transparent, Colors.black),
      (14.0, 2.0, 1.0, 1.0, Colors.black, Colors.transparent),
      (14.0, 2.0, 2.0, 0.0, Colors.transparent, Colors.black),
      (14.0, 2.0, 2.0, null, Colors.black, Colors.transparent),
    ]) {
      testWidgets('$size dp at ${pixelRatio}x with value $value', (
        tester,
      ) async {
        const padding = 8.0;
        const boundaryKey = Key('progress capture');
        final indicator = SeedProgressCircle(
          size: size,
          strokeWidth: strokeWidth,
          value: value,
          color: color,
          trackColor: trackColor,
        );
        await tester.pumpWidget(
          seedAppCentered(
            RepaintBoundary(
              key: boundaryKey,
              child: Padding(
                padding: const EdgeInsets.all(padding),
                child: indicator,
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(tester.getSize(find.byWidget(indicator)), Size.square(size));
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(boundaryKey),
        );
        final paintedBounds = (await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: pixelRatio);
          try {
            final pixels = (await image.toByteData(
              format: ImageByteFormat.rawRgba,
            ))!;
            var left = image.width;
            var top = image.height;
            var right = 0;
            var bottom = 0;
            for (var y = 0; y < image.height; y++) {
              for (var x = 0; x < image.width; x++) {
                if (pixels.getUint8((y * image.width + x) * 4 + 3) > 0) {
                  left = math.min(left, x);
                  top = math.min(top, y);
                  right = math.max(right, x + 1);
                  bottom = math.max(bottom, y + 1);
                }
              }
            }
            return Rect.fromLTRB(
              left / pixelRatio - padding,
              top / pixelRatio - padding,
              right / pixelRatio - padding,
              bottom / pixelRatio - padding,
            );
          } finally {
            image.dispose();
          }
        }))!;
        final layoutBounds = Offset.zero & Size.square(size);
        if (value == null) {
          expect(paintedBounds.isEmpty, isFalse);
          expect(paintedBounds.intersect(layoutBounds), paintedBounds);
        } else {
          expect(paintedBounds, layoutBounds);
        }
      });
    }
  });

  for (final width in [390.0, 800.0]) {
    testWidgets(
      'indeterminate progress exposes loading text without a false percentage $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final semantics = tester.ensureSemantics();
        Future<void> show(SeedProgressCircle indicator) async {
          await tester.pumpWidget(MaterialApp(home: Scaffold(body: indicator)));
          await tester.pump();
        }

        try {
          await show(const SeedProgressCircle());
          var data = tester
              .getSemantics(
                find
                    .descendant(
                      of: find.byType(SeedProgressCircle),
                      matching: find.byType(Semantics),
                    )
                    .first,
              )
              .getSemanticsData();
          expect(
            data.role,
            kIsWeb ? SemanticsRole.status : SemanticsRole.loadingSpinner,
          );
          expect(data.value, 'loading...');
          expect(data.minValue, isNull);
          expect(data.maxValue, isNull);
          await show(
            const SeedProgressCircle(
              semanticsLabel: '동기화',
              semanticsValue: '불러오는 중',
            ),
          );
          data = tester
              .getSemantics(
                find
                    .descendant(
                      of: find.byType(SeedProgressCircle),
                      matching: find.byType(Semantics),
                    )
                    .first,
              )
              .getSemanticsData();
          expect(data.label, '동기화');
          expect(data.value, '불러오는 중');
          await show(const SeedProgressCircle(value: 0.75));
          data = tester
              .getSemantics(
                find
                    .descendant(
                      of: find.byType(SeedProgressCircle),
                      matching: find.byType(Semantics),
                    )
                    .first,
              )
              .getSemanticsData();
          expect(data.role, SemanticsRole.progressBar);
          expect(data.value, '75');
          expect(data.minValue, '0');
          expect(data.maxValue, '100');
          await tester.pumpWidget(const SizedBox.shrink());
        } finally {
          semantics.dispose();
        }
      },
    );
  }
  group('skeleton motion', () {
    testWidgets('reduced motion stops skeleton tickers', (tester) async {
      await tester.pumpWidget(
        koreanAppCentered(
          const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: SeedSkeleton(width: 100, height: 20),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.binding.transientCallbackCount, 0);
    });
  });

  group('Indeterminate motion', () {
    testWidgets(
      'determinate progress animates for 300 ms from the displayed value',
      (tester) async {
        final show = await _mountProgress(tester, .2);
        expect(_rangeAngles(tester).sweep, closeTo(72, .1));
        expect(tester.binding.transientCallbackCount, 0);

        await show(.8);
        expect(_rangeAngles(tester).sweep, closeTo(72, .1));
        final progressSemantics = find.descendant(
          of: find.byKey(_progressKey),
          matching: find.byType(Semantics),
        );
        expect(tester.getSemantics(progressSemantics).value, '80');
        final paint = tester.widget(_progressPaint);
        expect(await _bottomStrokeAlpha(tester), 0);
        await tester.pump(const Duration(milliseconds: 150));
        expect(_rangeAngles(tester).sweep, closeTo(256.45, .5));
        expect(await _bottomStrokeAlpha(tester), 255);
        expect(tester.widget(_progressPaint), same(paint));
        await tester.pump(const Duration(milliseconds: 149));
        expect(tester.binding.transientCallbackCount, 1);
        await tester.pump(const Duration(milliseconds: 1));
        expect(_rangeAngles(tester).sweep, closeTo(288, .1));
        // Flutter retires the interpolation ticker after the duration elapses.
        await tester.pump(const Duration(milliseconds: 1));
        expect(tester.binding.transientCallbackCount, 0);

        await show(.3);
        await tester.pump(const Duration(milliseconds: 90));
        final interrupted = _rangeAngles(tester).sweep;
        expect(interrupted, inExclusiveRange(108, 288));
        await show(.65);
        expect(_rangeAngles(tester).sweep, closeTo(interrupted, .01));
        await tester.pump(const Duration(milliseconds: 300));
        expect(_rangeAngles(tester).sweep, closeTo(234, .1));
      },
    );

    testWidgets('indeterminate head, tail and rotation repeat after 1.2 s', (
      tester,
    ) async {
      final show = await _mountProgress(tester, null);
      await tester.pump(const Duration(milliseconds: 300));
      final first = _rangeAngles(tester);
      expect(first.start, closeTo(-10.185, .5));
      expect(first.sweep, closeTo(91.531, .5));

      await tester.pump(const Duration(milliseconds: 300));
      final middle = _rangeAngles(tester);
      expect(middle.start, closeTo(124.747, .5));
      expect(middle.sweep, closeTo(233.723, .5));

      await tester.pump(const Duration(milliseconds: 300));
      final late = _rangeAngles(tester);
      expect(late.start, closeTo(374.420, .5));
      expect(late.sweep, closeTo(175.765, .5));

      await tester.pump(const Duration(milliseconds: 600));
      expect(_rangeAngles(tester), first);
      await show(.5);
      expect(_rangeAngles(tester).sweep, closeTo(180, .1));
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('reduced motion stops active progress tickers', (tester) async {
      final show = await _mountProgress(tester, .2);
      await show(.8);
      await tester.pump(const Duration(milliseconds: 90));
      expect(_rangeAngles(tester).sweep, inExclusiveRange(72, 288));

      await show(.8, reduceMotion: true);
      expect(_rangeAngles(tester).sweep, closeTo(288, .1));
      await tester.pumpAndSettle();
      expect(tester.binding.transientCallbackCount, 0);

      await show(null);
      await tester.pump(const Duration(milliseconds: 300));
      await show(null, reduceMotion: true);
      final stationary = _rangeAngles(tester);
      expect(stationary.sweep, greaterThan(0));
      await tester.pump(const Duration(milliseconds: 600));
      expect(_rangeAngles(tester), stationary);
      expect(tester.binding.transientCallbackCount, 0);

      await show(null);
      await tester.pump(const Duration(milliseconds: 600));
      expect(_rangeAngles(tester), isNot(stationary));
    });
  });
}

const _progressKey = ValueKey('progress circle');

Finder get _progressPaint => find.descendant(
  of: find.byKey(_progressKey),
  matching: find.byType(CustomPaint),
);

({double start, double sweep}) _rangeAngles(WidgetTester tester) {
  final render = tester.renderObject<RenderCustomPaint>(_progressPaint);
  final canvas = TestRecordingCanvas();
  render.painter!.paint(canvas, render.size);
  final arc = canvas.invocations
      .map((call) => call.invocation)
      .lastWhere((call) => call.memberName == #drawArc);
  return (
    start: (arc.positionalArguments[1] as double) * 180 / math.pi,
    sweep: (arc.positionalArguments[2] as double) * 180 / math.pi,
  );
}

Future<int?> _bottomStrokeAlpha(WidgetTester tester) {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.descendant(
      of: find.byKey(_progressKey),
      matching: find.byType(RepaintBoundary),
    ),
  );
  return tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!;
      final x = image.width ~/ 2;
      final y = image.height - 3;
      return bytes.getUint8((y * image.width + x) * 4 + 3);
    } finally {
      image.dispose();
    }
  });
}

Future<Future<void> Function(double?, {bool reduceMotion})> _mountProgress(
  WidgetTester tester,
  double? initialValue,
) async {
  final settings = ValueNotifier((value: initialValue, reduceMotion: false));
  addTearDown(settings.dispose);

  await tester.pumpWidget(
    seedAppCentered(
      ValueListenableBuilder(
        valueListenable: settings,
        builder: (context, state, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: state.reduceMotion),
          child: SeedProgressCircle(
            key: _progressKey,
            value: state.value,
            color: Colors.black,
            trackColor: Colors.transparent,
          ),
        ),
      ),
    ),
  );

  return (value, {reduceMotion = false}) async {
    settings.value = (value: value, reduceMotion: reduceMotion);
    await tester.pump();
  };
}
