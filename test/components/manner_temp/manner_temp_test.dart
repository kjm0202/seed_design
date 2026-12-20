import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  group('level boundaries', () {
    test('manner temperature boundaries follow pinned upstream source', () {
      const boundaries = [30.0, 36.0, 36.5, 37.0, 40.0, 45.0, 55.0, 65.0, 80.0];
      for (var i = 0; i < boundaries.length; i++) {
        expect(
          SeedMannerTempLevel.fromTemperature(boundaries[i] - 0.001),
          i + 1,
        );
        expect(SeedMannerTempLevel.fromTemperature(boundaries[i]), i + 2);
      }
      expect(
        () => SeedMannerTempLevel.fromTemperature(double.nan),
        throwsArgumentError,
      );
    });
  });

  group('Celsius precision', () {
    testWidgets('a standalone Celsius reading uses the ambient text style', (
      tester,
    ) async {
      await tester.pumpWidget(
        koreanAppCentered(
          const DefaultTextStyle(
            style: TextStyle(fontSize: 23),
            child: SeedCelsius(value: 36.55),
          ),
        ),
      );
      expect(
        tester
            .renderObject<RenderParagraph>(find.text('36.55°C'))
            .text
            .style!
            .fontSize,
        23,
      );
    });

    for (final dir in TextDirection.values) {
      testWidgets(
        'a fixed-width temperature starts at the leading edge in $dir',
        (tester) async {
          await tester.pumpWidget(
            koreanAppCentered(
              Directionality(
                textDirection: dir,
                child: const SizedBox(
                  width: 200,
                  child: SeedMannerTemp(temperature: 36.5),
                ),
              ),
            ),
          );
          final text = tester.getRect(find.text('36.5°C'));
          final bounds = tester.getRect(find.byType(SeedMannerTemp));
          expect(
            dir == TextDirection.ltr ? text.left : text.right,
            dir == TextDirection.ltr ? bounds.left : bounds.right,
          );
        },
      );
    }

    testWidgets('a fixed-width temperature badge centers its reading', (
      tester,
    ) async {
      await tester.pumpWidget(
        koreanAppCentered(
          const SizedBox(
            width: 120,
            child: SeedMannerTempBadge(temperature: 36.5),
          ),
        ),
      );
      expect(
        tester.getCenter(find.text('36.5°C')),
        tester.getCenter(find.byType(SeedMannerTempBadge)),
      );
    });

    testWidgets(
      'manner temperatures preserve Celsius precision with an emote',
      (tester) async {
        await tester.pumpWidget(
          koreanAppCentered(
            const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SeedMannerTemp(temperature: 40, showEmoji: true),
                SeedMannerTemp(temperature: 36.55, showEmoji: true),
                SeedMannerTempBadge(temperature: 80),
              ],
            ),
          ),
        );
        expect(find.text('40°C'), findsOneWidget);
        expect(find.text('36.55°C'), findsOneWidget);
        expect(find.text('80°C'), findsOneWidget);
        expect(find.text(SeedMannerTempLevel.getEmoji(6)), findsOneWidget);
        expect(find.text(SeedMannerTempLevel.getEmoji(4)), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('retains precision as the app locale changes', (tester) async {
      const temperatures = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SeedMannerTemp(temperature: 36.5123456789),
          SeedMannerTempBadge(temperature: 36.5123456789),
          SeedMannerTemp(temperature: 40),
          SeedMannerTempBadge(temperature: 40),
        ],
      );
      Widget app(Locale locale) => MaterialApp(
        locale: locale,
        supportedLocales: [locale],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const Scaffold(body: Center(child: temperatures)),
      );

      await tester.pumpWidget(app(const Locale('fr', 'CA')));
      expect(find.text('36,5123456789°C'), findsNWidgets(2));
      expect(find.text('40°C'), findsNWidgets(2));

      await tester.pumpWidget(app(const Locale('bn')));
      expect(find.text('৩৬.৫১২৩৪৫৬৭৮৯°C'), findsNWidgets(2));
      expect(find.text('৪০°C'), findsNWidgets(2));
    });
  });

  for (final scale in [1.0, 2.0, 3.0]) {
    testWidgets('system emoji fits its emote at text scale $scale', (
      tester,
    ) async {
      const temperature = 36.5;
      const subtitle = '매너온도';
      await tester.pumpWidget(
        koreanAppCentered(
          MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: const SeedMannerTemp(
              temperature: temperature,
              subtitle: subtitle,
              showEmoji: true,
            ),
          ),
        ),
      );

      final emoji = SeedMannerTempLevel.getEmoji(4);
      final paragraph = tester.renderObject<RenderParagraph>(find.text(emoji));
      final glyph = paragraph
          .getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: emoji.length),
          )
          .single
          .toRect();
      final slot = find.descendant(
        of: find.byType(SeedMannerTemp),
        matching: find.byType(OverflowBox),
      );
      final emoteBounds = tester.getRect(slot).inflate(4);
      final globalGlyph = glyph.shift(paragraph.localToGlobal(Offset.zero));
      expect(emoteBounds.size, const Size.square(32));
      expect(glyph.width, lessThanOrEqualTo(emoteBounds.width));
      expect(globalGlyph.left, greaterThanOrEqualTo(emoteBounds.left));
      expect(globalGlyph.top, greaterThanOrEqualTo(emoteBounds.top));
      expect(globalGlyph.right, lessThanOrEqualTo(emoteBounds.right));
      expect(globalGlyph.bottom, lessThanOrEqualTo(emoteBounds.bottom));

      for (final label in ['36.5°C', subtitle]) {
        final text = tester.renderObject<RenderParagraph>(find.text(label));
        final fontSize = text.text.style!.fontSize!;
        expect(text.textScaler.scale(fontSize), fontSize * scale);
      }
    });
  }

  group('Level overrides', () {
    testWidgets(
      'manner temperature override affects the emote and level colors while '
      'the reading and gauge still track temperature',
      (tester) async {
        final emoteLevels = <int>[];

        Future<void> show(
          double temperature, {
          int? level,
          bool emoji = false,
        }) => tester.pumpWidget(
          koreanAppCentered(
            SeedMannerTemp(
              temperature: temperature,
              level: level,
              showProgress: true,
              showEmoji: emoji,
              emoteBuilder: emoji
                  ? null
                  : (_, emoteLevel) {
                      emoteLevels.add(emoteLevel);
                      return const SizedBox.shrink();
                    },
            ),
          ),
        );

        void expectReading(String reading, double progress, int level) {
          final label = find.text(reading);
          final colors = tester.element(label).seedColor;
          final expectedColor = colors.mannerTemp.byLevel(level).text;
          final gauge = tester.widget<LinearProgressIndicator>(
            find.byType(LinearProgressIndicator),
          );
          expect(tester.widget<Text>(label).style?.color, expectedColor);
          expect(gauge.value, closeTo(progress, 0.0001));
          expect(gauge.valueColor?.value, expectedColor);
        }

        await show(36.5);
        expect(emoteLevels.last, 4);
        expectReading('36.5°C', 36.5 / 99, 4);
        await show(36.5, level: 2);
        expect(emoteLevels.last, 2);
        expectReading('36.5°C', 36.5 / 99, 2);
        await show(90, level: 2);
        expect(emoteLevels.last, 2);
        expectReading('90°C', 90 / 99, 2);
        await show(90);
        expect(emoteLevels.last, 10);
        expectReading('90°C', 90 / 99, 10);
        await show(90, level: 1, emoji: true);
        expect(find.text(SeedMannerTempLevel.getEmoji(1)), findsOneWidget);
        expectReading('90°C', 90 / 99, 1);
      },
    );
  });
}
