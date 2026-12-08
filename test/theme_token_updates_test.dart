import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

void main() {
  testWidgets('fallback reuses typography and follows the host theme', (
    tester,
  ) async {
    final snapshots = <SeedThemeData>[];
    final child = Builder(
      builder: (context) {
        expect(SeedTheme.maybeOf(context), isNull);
        final resolved = context.seedTheme;
        expect(context.seedTypography, same(resolved.typography));
        expect(SeedTheme.of(context).typography, same(resolved.typography));
        expect(context.seedColor, same(resolved.colorScheme));
        expect(context.seedShadows, same(resolved.shadows));
        expect(context.seedIsDark, resolved.isDark);
        snapshots.add(resolved);
        return const SizedBox();
      },
    );

    ThemeData host(Brightness brightness, String font, String fallback) =>
        ThemeData(
          brightness: brightness,
          fontFamily: font,
          fontFamilyFallback: [fallback],
        );

    await tester.pumpWidget(
      MaterialApp(
        theme: host(Brightness.light, 'HostSans', 'HostFallback'),
        themeAnimationDuration: Duration.zero,
        home: child,
      ),
    );
    final first = snapshots.last;
    expect(first.isDark, isFalse);
    expect(first.typography.t4Regular.fontFamily, 'HostSans');
    expect(first.typography.t4Regular.fontFamilyFallback, ['HostFallback']);
    expect(first.typography.t4Regular.color, first.colorScheme.fg.neutral);
    expect(first.typography.t4Regular.fontSize, SeedFontSize.t4);

    await tester.pumpWidget(
      MaterialApp(
        theme: host(Brightness.dark, 'OtherSans', 'OtherFallback'),
        themeAnimationDuration: Duration.zero,
        home: child,
      ),
    );
    final updated = snapshots.last;
    expect(updated.isDark, isTrue);
    expect(updated.colorScheme, const SeedColorScheme.dark());
    expect(updated.shadows, const SeedShadows.dark());
    expect(updated.typography.t4Regular.fontFamily, 'OtherSans');
    expect(updated.typography.t4Regular.fontFamilyFallback, ['OtherFallback']);
    expect(updated.typography.t4Regular.color, updated.colorScheme.fg.neutral);
  });

  testWidgets('only missing typography resolves the SEED foreground', (
    tester,
  ) async {
    final colors = _CountingColorScheme();
    final reads = <int>[];
    final fallbackStyles = <SeedTypography>[];
    await tester.pumpWidget(
      Theme(
        data: ThemeData(extensions: [colors]),
        child: Builder(
          builder: (context) {
            expect(context.seedColor, same(colors));
            reads.add(colors.foregroundReads);
            expect(context.seedShadows, const SeedShadows.light());
            expect(context.seedIsDark, isFalse);
            reads.add(colors.foregroundReads);
            fallbackStyles.add(context.seedTypography);
            reads.add(colors.foregroundReads);
            fallbackStyles.add(context.seedTypography);
            fallbackStyles.add(context.seedTheme.typography);
            reads.add(colors.foregroundReads);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(reads, [0, 0, 1, 1]);
    expect(fallbackStyles, everyElement(same(fallbackStyles.first)));
    expect(
      fallbackStyles.first.t14Bold.color,
      const SeedColorScheme.dark().fg.neutral,
    );
  });

  testWidgets('partial typography and shadows keep installed values', (
    tester,
  ) async {
    final typography = SeedTypography.base(fontFamily: 'InstalledSans');
    final shadows = const SeedShadows.dark().copyWith();
    await tester.pumpWidget(
      Theme(
        data: ThemeData(extensions: [typography, shadows]),
        child: Builder(
          builder: (context) {
            expect(SeedTheme.maybeOf(context), isNull);
            expect(context.seedTypography, same(typography));
            expect(context.seedShadows, same(shadows));
            expect(context.seedColor, const SeedColorScheme.light());
            final theme = context.seedTheme;
            expect(theme.typography, same(typography));
            expect(theme.shadows, same(shadows));
            return const SizedBox();
          },
        ),
      ),
    );
  });

  testWidgets('a partial color update refreshes fallback text', (tester) async {
    final host = ThemeData.light();
    final observed = <TextStyle>[];
    final child = Builder(
      builder: (context) {
        expect(context.seedIsDark, isFalse);
        observed.add(context.seedTypography.t4Regular);
        return const SizedBox();
      },
    );
    Future<void> install(SeedColorScheme colors) => tester.pumpWidget(
      Theme(
        data: host.copyWith(extensions: [colors]),
        child: child,
      ),
    );

    const colors = SeedColorScheme.light();
    final updated = colors.copyWith(fg: const SeedColorScheme.dark().fg);
    await install(colors);
    await install(updated);
    expect(observed.map((style) => style.color), [
      colors.fg.neutral,
      updated.fg.neutral,
    ]);
  });

  final seed = SeedThemeData.light();
  final colors = seed.colorScheme;
  final typography = seed.typography;
  final shadows = seed.shadows.copyWith(
    s3: const [
      BoxShadow(offset: Offset(0, 2), blurRadius: 10),
      BoxShadow(offset: Offset(0, 4), blurRadius: 16),
    ],
  );
  final host = seed.copyWith(shadows: shadows).toThemeData();

  void testReplacement<T extends ThemeExtension<T>>({
    required T original,
    required T Function() copy,
    required List<T> changes,
    required T Function(BuildContext) read,
  }) {
    testWidgets('equal $T copies skip builds and changed values rebuild', (
      tester,
    ) async {
      final observed = <T>[];
      final child = Builder(
        builder: (context) {
          observed.add(read(context));
          return const SizedBox();
        },
      );

      Future<void> install(ThemeExtension<T> extension) => tester.pumpWidget(
        Theme(
          data: host.copyWith(
            extensions: {...host.extensions, extension.type: extension}.values,
          ),
          child: child,
        ),
      );

      await install(original);
      await install(original);
      expect(observed, hasLength(1));
      expect(observed.single, same(original));

      final firstCopy = original.copyWith();
      final secondCopy = copy();
      await install(firstCopy);
      await install(secondCopy);
      expect(observed, hasLength(1));
      for (final equivalent in [firstCopy, secondCopy]) {
        expect(equivalent, isNot(same(original)));
        expect(equivalent, original);
        expect(equivalent.hashCode, original.hashCode);
      }

      for (final changed in changes) {
        final builds = observed.length;
        expect(changed, isNot(original));
        await install(changed);
        expect(observed, hasLength(builds + 1));
        expect(observed.last, same(changed));
        await install(original);
        expect(observed, hasLength(builds + 2));
        expect(observed.last, same(original));
      }
    });
  }

  const dark = SeedColorScheme.dark();
  testReplacement(
    original: colors,
    copy: () => colors.copyWith(
      fg: SeedFgColors.lerp(colors.fg, colors.fg, 0),
      bg: SeedBgColors.lerp(colors.bg, colors.bg, 0),
      stroke: SeedStrokeColors.lerp(colors.stroke, colors.stroke, 0),
      mannerTemp: SeedMannerTempColors.lerp(
        colors.mannerTemp,
        colors.mannerTemp,
        0,
      ),
      banner: colors.banner.copyWith(),
    ),
    changes: [
      colors.copyWith(brightness: Brightness.dark),
      colors.copyWith(fg: dark.fg),
      colors.copyWith(bg: dark.bg),
      colors.copyWith(stroke: dark.stroke),
      colors.copyWith(
        mannerTemp: SeedMannerTempColors.lerp(
          colors.mannerTemp,
          dark.mannerTemp,
          1,
        ),
      ),
      colors.copyWith(banner: colors.banner.copyWith(blue: Colors.blue)),
    ],
    read: (context) => context.seedColor,
  );
  testReplacement(
    original: typography,
    copy: () => typography.mapStyles((style) => style.copyWith()),
    changes: [typography.copyWith(t14Medium: const TextStyle(fontSize: 49))],
    read: (context) => context.seedTypography,
  );
  testReplacement(
    original: shadows,
    copy: () => shadows.copyWith(
      s1: [...shadows.s1],
      s2: [...shadows.s2],
      s3: [...shadows.s3],
    ),
    changes: [
      shadows.copyWith(s1: const []),
      shadows.copyWith(s2: const [BoxShadow(blurRadius: 12)]),
      shadows.copyWith(s3: shadows.s3.reversed.toList()),
    ],
    read: (context) => context.seedShadows,
  );
}

class _CountingColorScheme extends SeedColorScheme {
  _CountingColorScheme() : super.dark();

  int foregroundReads = 0;

  @override
  SeedFgColors get fg {
    foregroundReads++;
    return super.fg;
  }
}
