import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

import '../support/example_test_fonts.dart';

Future<void> _open(
  WidgetTester tester,
  String path, {
  Size physicalSize = const Size(951, 669),
  double devicePixelRatio = 1,
  double textScale = 1,
  Brightness brightness = Brightness.light,
  FakeViewPadding padding = const FakeViewPadding(),
  Object? arguments,
}) async {
  tester.view
    ..physicalSize = physicalSize
    ..devicePixelRatio = devicePixelRatio
    ..padding = padding
    ..viewPadding = padding;
  addTearDown(tester.view.reset);
  tester.platformDispatcher
    ..platformBrightnessTestValue = brightness
    ..textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pump();
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .pushNamed(path, arguments: arguments);
  await tester.pump();
  // The refund route plays an indefinite spinner before its three-second timer.
  await tester.pump(const Duration(milliseconds: 400));
}

Finder _button(String label) => find.byWidgetPredicate(
  (widget) => widget is SeedButton && widget.label == label,
);

void main() {
  setUpAll(loadExampleTestFonts);

  const labelsByRoute = {
    '/transition-style': [
      'slideFromRightIOS',
      'fadeFromBottomAndroid',
      'fadeIn',
    ],
    '/detail': [
      'transitionStyle: slideFromRightIOS',
      'transitionStyle: fadeFromBottomAndroid',
      'transitionStyle: fadeIn',
    ],
    '/text-and-loading': ['굵기 전환', '로딩 시작', '글자 배율 전환'],
  };
  for (final entry in labelsByRoute.entries) {
    for (final width in [390.0, 951.0]) {
      testWidgets('${entry.key} centers CTA content at ${width.toInt()}dp', (
        tester,
      ) async {
        await _open(
          tester,
          entry.key,
          physicalSize: Size(width, 669),
          arguments: entry.key == '/detail'
              ? const {
                  'title': 'Route smoke test',
                  'body': 'Opened through Navigator.pushNamed.',
                }
              : null,
        );
        expect(tester.takeException(), isNull);
        for (final label in entry.value) {
          final button = _button(label);
          expect(button.hitTestable(), findsOneWidget);
          final bounds = tester.getRect(button);
          final contentWidth = entry.key == '/text-and-loading'
              ? math.min(width, 640)
              : width;
          expect(bounds.width, closeTo(contentWidth - 32, 0.01));
          expect(bounds.center.dx, closeTo(width / 2, 0.01));
        }
      });
    }
  }

  for (final (route, label) in [
    ('/detail', 'transitionStyle: fadeFromBottomAndroid'),
    ('/pop-test', 'pop(2) — 한 번에 2개 → 깊이 -2'),
  ]) {
    testWidgets('$route preserves its action label at 320dp', (tester) async {
      await _open(tester, route, physicalSize: const Size(320, 568));
      final button = _button(label).hitTestable();
      expect(button, findsOneWidget);
      expect(tester.getRect(button).center.dx, closeTo(160, .01));
      expect(find.bySemanticsLabel(label), findsOneWidget);
      // Browser widget tests use Ahem in place of the bundled Wanted Sans.
      if (!kIsWeb) {
        final text = tester.renderObject<RenderParagraph>(find.text(label));
        expect(text.didExceedMaxLines, isFalse);
      }
    });
  }

  testWidgets('refund starts without overflow in a Fold viewport', (
    tester,
  ) async {
    await _open(
      tester,
      '/result-section-cta-progress-circle',
      physicalSize: const Size(2364, 1080),
      devicePixelRatio: 2.4375,
      textScale: 2,
      brightness: Brightness.dark,
      padding: const FakeViewPadding(left: 152, top: 127, bottom: 59),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('환불을 요청하고 있어요').hitTestable(), findsOneWidget);
    expect(find.byType(SeedProgressCircle), findsWidgets);
    final retry = _button('다시 시도');
    await tester.ensureVisible(retry);
    await tester.pump();
    expect(retry.hitTestable(), findsOneWidget);
    final button = tester.widget<SeedButton>(retry);
    expect(button.loading, isTrue);
    expect(button.enabled, isFalse);
    final rect = tester.getRect(retry);
    expect(rect.left, greaterThanOrEqualTo(152 / 2.4375 + 16));
    expect(rect.bottom, lessThanOrEqualTo((1080 - 59) / 2.4375 - 8 + 0.01));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('refund content and retry remain accessible in a short window', (
    tester,
  ) async {
    await _open(
      tester,
      '/result-section-cta-progress-circle',
      physicalSize: const Size(680, 240),
      textScale: 2,
      padding: const FakeViewPadding(left: 44, top: 43, bottom: 24),
    );
    expect(tester.takeException(), isNull);
    final retry = _button('다시 시도');
    expect(retry.hitTestable(), findsNothing);
    final scrollable = find.byType(Scrollable);
    await tester.drag(scrollable, const Offset(0, -240));
    await tester.pump();
    expect(retry.hitTestable(), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(tester.widget<SeedButton>(retry).enabled, isTrue);
    await tester.tap(retry);
    await tester.pump();
    expect(tester.widget<SeedButton>(retry).loading, isTrue);
    await tester.pump(const Duration(seconds: 3));
    expect(tester.widget<SeedButton>(retry).enabled, isTrue);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('refund footer remains at the bottom when the content fits', (
    tester,
  ) async {
    await _open(
      tester,
      '/result-section-cta-progress-circle',
      physicalSize: const Size(390, 844),
      padding: const FakeViewPadding(top: 24, bottom: 34),
    );
    final retry = _button('다시 시도');
    expect(retry.hitTestable(), findsOneWidget);
    expect(
      tester.getRect(retry).top -
          tester.getRect(find.byType(SeedResultSection)).bottom,
      16 + 12,
    );
    expect(tester.getRect(retry).bottom, closeTo(844 - 34 - 8, 0.01));
    expect(tester.takeException(), isNull);
  });
}
