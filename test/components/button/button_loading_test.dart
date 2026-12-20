import 'package:flutter/rendering.dart' show RenderCustomPaint, RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';

Widget _host(SeedThemeData theme, Widget button) => MaterialApp(
  theme: theme.toThemeData(),
  home: Scaffold(body: Center(child: button)),
);

void main() {
  setUpAll(loadSeedTestFonts);

  testWidgets('count-only reaction reserves room for zero and the spinner', (
    tester,
  ) async {
    final theme = SeedThemeData.light();
    for (final label in [null, '', '  ']) {
      Future<void> show(bool loading) => tester.pumpWidget(
        _host(
          theme,
          SeedReactionButton(
            label: label,
            showPrefixIcon: false,
            loading: loading,
          ),
        ),
      );
      await show(false);
      expect(find.text('0'), findsOneWidget);
      final button = find.byType(SeedReactionButton);
      final size = tester.getSize(button);
      await show(true);
      final spinner = find.byType(SeedProgressCircle);
      expect(tester.getSize(spinner), const Size.square(14));
      expect(tester.getCenter(spinner), tester.getCenter(button));
      expect(tester.getSize(button), size);
    }
    await tester.pumpWidget(_host(theme, const SeedReactionButton()));
    expect(find.text('0'), findsNothing);
  });

  for (final dark in [false, true]) {
    final theme = dark ? SeedThemeData.dark() : SeedThemeData.light();
    final colors = theme.colorScheme;
    final gray500 = dark ? SeedPalette.gray500Dark : SeedPalette.gray500Light;
    final gray700 = dark ? SeedPalette.gray700Dark : SeedPalette.gray700Light;
    final carrot200 = dark
        ? SeedPalette.carrot200Dark
        : SeedPalette.carrot200Light;

    void testProgress(
      String description,
      Widget Function(bool enabled) button,
      Color range,
      Color track,
      double size,
    ) {
      testWidgets('$description paints recipe colors dark=$dark', (
        tester,
      ) async {
        for (final enabled in [true, false]) {
          await tester.pumpWidget(_host(theme, button(enabled)));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 200));
          final progress = find.byType(SeedProgressCircle);
          expect(tester.getSize(progress), Size.square(size));
          final render = tester.renderObject<RenderCustomPaint>(
            find.descendant(of: progress, matching: find.byType(CustomPaint)),
          );
          expect(
            (Canvas canvas) => render.painter!.paint(canvas, render.size),
            anyOf(
              paints
                ..circle(color: track, strokeWidth: 2)
                ..arc(color: range, strokeWidth: 2),
              paints
                ..arc(color: track, strokeWidth: 2)
                ..arc(color: range, strokeWidth: 2),
            ),
            reason: 'enabled=$enabled',
          );
        }
      });
    }

    for (final selected in [false, true]) {
      for (final variant in SeedToggleButtonVariant.values) {
        final brand =
            variant == SeedToggleButtonVariant.brandSolid && !selected;
        testProgress(
          'Toggle ${variant.name} selected=$selected',
          (enabled) => SeedToggleButton(
            label: 'Toggle',
            pressed: selected,
            onPressedChange: (_) {},
            variant: variant,
            enabled: enabled,
            loading: true,
          ),
          brand ? colors.fg.onBrandSolid : colors.fg.neutral,
          brand ? SeedPalette.staticWhiteAlpha300 : gray500,
          14,
        );
      }

      testProgress(
        'Reaction selected=$selected',
        (enabled) => SeedReactionButton(
          label: 'Reaction',
          pressed: selected,
          onPressedChange: (_) {},
          enabled: enabled,
          loading: true,
        ),
        selected ? colors.fg.brand : colors.fg.neutral,
        selected ? carrot200 : gray500,
        14,
      );
    }

    for (final variant in SeedContextualFloatingButtonVariant.values) {
      final solid = variant == SeedContextualFloatingButtonVariant.solid;
      for (final isBrand in [false, true]) {
        testProgress(
          'Contextual ${variant.name} isBrand=$isBrand',
          (enabled) => SeedContextualFloatingButton(
            label: 'Contextual',
            onPressed: () {},
            variant: variant,
            enabled: enabled,
            loading: true,
            isBrand: isBrand,
          ),
          solid
              ? (isBrand ? colors.fg.onBrandSolid : colors.fg.onNeutralSolid)
              : (isBrand ? colors.fg.brand : colors.fg.neutral),
          solid ? gray700 : gray500,
          16,
        );
      }
    }

    testWidgets('Ghost uses the disabled label and icon color dark=$dark', (
      tester,
    ) async {
      const custom = Color(0xff00cc44);
      const iconKey = Key('ghost icon');
      void activate() {}
      for (final (enabled, callback, expected) in [
        (true, activate, custom),
        (false, activate, colors.fg.disabled),
        (true, null, colors.fg.disabled),
      ]) {
        await tester.pumpWidget(
          _host(
            theme,
            SeedButton(
              label: 'Ghost',
              prefixIcon: const Icon(Icons.add, key: iconKey),
              variant: SeedButtonVariant.ghost,
              textColor: custom,
              onPressed: callback,
              enabled: enabled,
            ),
          ),
        );
        final label = tester.renderObject<RenderParagraph>(find.text('Ghost'));
        expect(label.text.style!.color, expected);
        expect(
          IconTheme.of(tester.element(find.byKey(iconKey))).color,
          expected,
        );
      }
    });
  }

  for (final (name, button, height, diameter)
      in <
        (
          String,
          Widget Function(Key key, String label, bool loading),
          double,
          double,
        )
      >[
        (
          'Action',
          (key, label, loading) => SeedButton(
            key: key,
            label: label,
            variant: SeedButtonVariant.neutralSolid,
            onPressed: () {},
            loading: loading,
          ),
          40,
          16,
        ),
        (
          'Toggle',
          (key, label, loading) =>
              SeedToggleButton(key: key, label: label, loading: loading),
          36,
          14,
        ),
        (
          'Contextual',
          (key, label, loading) => SeedContextualFloatingButton(
            key: key,
            label: label,
            onPressed: () {},
            loading: loading,
          ),
          36,
          16,
        ),
      ]) {
    for (final label in ['1', 'Continue']) {
      testWidgets('$name keeps its size and center for "$label"', (
        tester,
      ) async {
        final theme = SeedThemeData.light(fontFamily: seedTestFontFamily);
        const key = Key('loading button');
        final target = find.byKey(key);
        final progress = find.byType(SeedProgressCircle);
        await tester.pumpWidget(_host(theme, button(key, label, false)));
        final rect = tester.getRect(target);
        expect(rect.height, height);
        expect(tester.getCenter(find.text(label)), rect.center);
        if (label == '1') {
          expect(tester.getSize(find.text(label)).width, lessThan(diameter));
        }

        await tester.pumpWidget(_host(theme, button(key, label, true)));
        expect(tester.getRect(target), rect);
        expect(tester.getSize(progress), Size.square(diameter));
        expect(tester.getCenter(progress), rect.center);

        await tester.pumpWidget(_host(theme, button(key, label, false)));
        expect(tester.getRect(target), rect);
        expect(find.byType(SeedProgressCircle), findsNothing);
      });
    }
  }
}
