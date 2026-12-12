import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

const _customMagic = Color(0xFF123456);

class _CustomMagicBackground extends SeedBgColors {
  const _CustomMagicBackground() : super.dark();

  @override
  Color get magicWeak => _customMagic;
}

class _AppColorScheme extends ThemeExtension<SeedColorScheme>
    implements SeedColorScheme {
  const _AppColorScheme();

  @override
  Brightness get brightness => Brightness.dark;
  @override
  bool get isDark => true;
  @override
  SeedFgColors get fg => const SeedFgColors.dark();
  @override
  SeedBgColors get bg => const _CustomMagicBackground();
  @override
  SeedStrokeColors get stroke => const SeedStrokeColors.dark();
  @override
  SeedMannerTempColors get mannerTemp => const SeedMannerTempColors.dark();
  @override
  SeedBannerColors get banner => const SeedBannerColors.dark();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('app font override retains package fallback resource keys', (
    tester,
  ) async {
    const packaged = TextStyle(
      fontFamily: 'VendorFont',
      fontFamilyFallback: ['Cjk', 'Symbols'],
      package: 'vendor',
      fontSize: 19,
      fontWeight: FontWeight.w600,
      height: 1.4,
      decoration: TextDecoration.underline,
    );
    const fallbacksOnly = TextStyle(
      fontFamilyFallback: ['Emoji'],
      package: 'vendor_emoji',
    );
    final light = SeedThemeData.light();
    final seed = light.copyWith(
      typography: light.typography.copyWith(
        t4Regular: packaged,
        t4Bold: packaged,
        t14Medium: fallbacksOnly,
      ),
    );
    final host = ThemeData(fontFamily: 'HostFont');
    final control = host.withSeedDesign(seedTheme: seed);
    expect(
      control.textTheme.bodyMedium!.fontFamily,
      'packages/vendor/VendorFont',
    );
    expect(control.textTheme.bodyMedium!.fontFamilyFallback, [
      'packages/vendor/Cjk',
      'packages/vendor/Symbols',
    ]);

    final overridden = host.withSeedDesign(
      seedTheme: seed,
      fontFamily: 'Local',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: overridden,
        home: Builder(
          builder: (context) =>
              Text('SEED', style: context.seedTypography.t4Regular),
        ),
      ),
    );

    final style = tester.widget<Text>(find.text('SEED')).style!;
    expect(
      style,
      const TextStyle(
        fontFamily: 'Local',
        fontFamilyFallback: ['packages/vendor/Cjk', 'packages/vendor/Symbols'],
        fontSize: 19,
        fontWeight: FontWeight.w600,
        height: 1.4,
        decoration: TextDecoration.underline,
      ),
    );
    final typography = overridden.extension<SeedTypography>()!;
    expect(typography.t14Medium.fontFamily, 'Local');
    expect(typography.t14Medium.fontFamilyFallback, [
      'packages/vendor_emoji/Emoji',
    ]);
    for (final materialStyle in [
      overridden.textTheme.bodyMedium!,
      overridden.filledButtonTheme.style!.textStyle!.resolve({})!,
    ]) {
      expect(materialStyle.fontFamily, style.fontFamily);
      expect(materialStyle.fontFamilyFallback, style.fontFamilyFallback);
    }
    expect(seed.typography.t4Regular, same(packaged));
  });

  testWidgets(
    'theme animation handles sparse tokens with different inheritance',
    (tester) async {
      final light = SeedThemeData.light();
      final dark = SeedThemeData.dark();
      const sparse = TextStyle(inherit: false, fontSize: 48);
      final lightTheme = light.toThemeData();
      final unusedTokenOnly = dark
          .copyWith(typography: dark.typography.copyWith(t14Medium: sparse))
          .toThemeData();
      expect(
        ThemeData.lerp(
          lightTheme,
          unusedTokenOnly,
          .5,
        ).extension<SeedTypography>()!.t14Medium,
        same(sparse),
      );

      final darkTheme = dark
          .copyWith(
            typography: dark.typography.copyWith(
              t14Medium: sparse,
              t4Regular: sparse,
              t4Bold: sparse,
              t5Regular: dark.typography.t5Regular.copyWith(fontSize: 24),
            ),
          )
          .toThemeData();
      final before = ThemeData.lerp(lightTheme, darkTheme, .49);
      final middle = ThemeData.lerp(lightTheme, darkTheme, .5);
      expect(
        before.extension<SeedTypography>()!.t14Medium,
        same(light.typography.t14Medium),
      );
      expect(middle.extension<SeedTypography>()!.t14Medium, same(sparse));
      expect(middle.extension<SeedTypography>()!.t4Regular, same(sparse));
      expect(middle.extension<SeedTypography>()!.t5Regular.fontSize, 20);
      expect(middle.textTheme.bodyMedium!.fontSize, 31);
      expect(
        middle.filledButtonTheme.style!.textStyle!.resolve({})!.fontSize,
        31,
      );

      final child = Builder(
        builder: (context) =>
            Text('Animated', style: context.seedTypography.t4Regular),
      );
      Widget app(ThemeData theme) => MaterialApp(
        theme: theme,
        themeAnimationCurve: Curves.linear,
        themeAnimationDuration: const Duration(seconds: 1),
        home: child,
      );
      await tester.pumpWidget(app(lightTheme));
      await tester.pumpWidget(app(darkTheme));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      expect(tester.widget<Text>(find.text('Animated')).style, same(sparse));
    },
  );

  testWidgets(
    'both skeleton tones blend their painted colors across brightness',
    (tester) async {
      const neutral = Key('neutral skeleton');
      const magic = Key('magic skeleton');
      final light = SeedThemeData.light().toThemeData();
      final darkSeed = SeedThemeData.dark();
      final dark = darkSeed
          .copyWith(
            colorScheme: darkSeed.colorScheme.copyWith(
              bg: const _CustomMagicBackground(),
            ),
          )
          .toThemeData();
      final lightGradients = [
        SeedGradients.shimmerNeutral(),
        SeedGradients.shimmerMagic(),
      ];
      final darkGradients = [
        SeedGradients.shimmerNeutral(isDark: true),
        SeedGradients.shimmerMagic(isDark: true),
      ];
      final lightMagic = light.extension<SeedColorScheme>()!.bg.magicWeak;

      Future<void> pump(ThemeData theme, {bool animate = false}) =>
          tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: MediaQuery(
                data: MediaQueryData(disableAnimations: !animate),
                child: Theme(
                  data: theme,
                  child: const Column(
                    children: [
                      SeedSkeleton(key: neutral, width: 80, height: 20),
                      SeedSkeleton.circle(
                        key: magic,
                        size: 32,
                        tone: SeedSkeletonTone.magic,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );

      DecoratedBox boxFor(Key key, DecorationPosition position) => tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byKey(key),
              matching: find.byType(DecoratedBox),
            ),
          )
          .singleWhere((box) => box.position == position);
      BoxDecoration baseFor(Key key) =>
          boxFor(key, DecorationPosition.background).decoration
              as BoxDecoration;
      LinearGradient shimmerFor(Key key) =>
          (boxFor(key, DecorationPosition.foreground).decoration
                      as BoxDecoration)
                  .gradient!
              as LinearGradient;

      // An app implementing the public interface has no internal palette.
      final appTheme = dark.copyWith(extensions: const [_AppColorScheme()]);
      final midway = ThemeData.lerp(light, appTheme, .5);
      await pump(midway);
      expect(
        baseFor(neutral).color,
        Color.lerp(SeedPalette.gray200Light, SeedPalette.gray200Dark, .5),
      );
      await pump(appTheme);
      expect(baseFor(neutral).color, SeedPalette.gray200Dark);
      expect(baseFor(magic).color, _customMagic);

      for (final t in [0.0, .49, .50, .51, 1.0]) {
        await pump(ThemeData.lerp(light, dark, t));
        expect(
          baseFor(neutral).color!.toARGB32(),
          Color.lerp(
            SeedPalette.gray200Light,
            SeedPalette.gray200Dark,
            t,
          )!.toARGB32(),
        );
        expect(
          baseFor(magic).color!.toARGB32(),
          Color.lerp(lightMagic, _customMagic, t)!.toARGB32(),
        );
        for (final (index, key) in [neutral, magic].indexed) {
          final shimmer = shimmerFor(key);
          final expected = LinearGradient.lerp(
            lightGradients[index],
            darkGradients[index],
            t,
          )!;
          expect(
            shimmer.colors.map((color) => color.toARGB32()),
            expected.colors.map((color) => color.toARGB32()),
          );
          expect(shimmer.stops, expected.stops);
        }
      }
      expect(tester.getSize(find.byKey(neutral)), const Size(80, 20));
      expect(tester.getSize(find.byKey(magic)), const Size(32, 32));
      expect(baseFor(magic).shape, BoxShape.circle);

      final intermediate = ThemeData.lerp(light, dark, .4);
      await pump(intermediate);
      final before = baseFor(neutral).color;
      final foreground = shimmerFor(neutral);
      final reversed = ThemeData.lerp(intermediate, light, 0);
      await pump(reversed, animate: true);
      expect(baseFor(neutral).color, before);
      expect(shimmerFor(neutral).colors, foreground.colors);
      final background = boxFor(neutral, DecorationPosition.background);
      final initialTransform = shimmerFor(neutral).transform;
      await tester.pump(const Duration(milliseconds: 200));
      expect(boxFor(neutral, DecorationPosition.background), same(background));
      expect(shimmerFor(neutral).transform, isNot(same(initialTransform)));
    },
  );
}
