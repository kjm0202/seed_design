import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _app(ThemeData theme, Widget child) => MaterialApp(
  theme: theme,
  themeAnimationDuration: Duration.zero,
  home: Scaffold(body: child),
);

List<SeedThemeData> _seedThemes() => [
  SeedThemeData.light(),
  SeedThemeData.dark(),
];

double _contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

class _CustomBackgrounds extends SeedBgColors {
  const _CustomBackgrounds() : super.light();

  @override
  Color get overlay => const Color(0xCC004488);

  @override
  Color get brandSolid => const Color(0xFF321654);
}

void main() {
  test('decorative outline has lower painted contrast', () {
    for (final seed in _seedThemes()) {
      final scheme = seed.toColorScheme();
      expect(scheme.outline, seed.colorScheme.stroke.neutralWeak);
      final outline = Color.alphaBlend(scheme.outline, scheme.surface);
      final variant = Color.alphaBlend(scheme.outlineVariant, scheme.surface);
      expect(
        _contrast(variant, scheme.surface),
        lessThan(_contrast(outline, scheme.surface)),
      );
    }
  });

  testWidgets('nested brightness selects the root Material icon color', (
    tester,
  ) async {
    const icon = Icon(Icons.star);
    const custom = Color(0xFF078765);
    TextStyle paint() => tester
        .widget<RichText>(
          find.descendant(
            of: find.byType(Icon),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!;

    for (final seed in _seedThemes()) {
      final host = ThemeData(
        brightness: seed.isDark ? Brightness.light : Brightness.dark,
      );
      await tester.pumpWidget(_app(seed.toThemeData(), icon));
      final expected = paint().color;
      await tester.pumpWidget(_app(host, SeedTheme(data: seed, child: icon)));
      expect(paint().color, expected);

      final defaultColorWithSize = host.copyWith(
        iconTheme: host.iconTheme.copyWith(size: 33),
      );
      await tester.pumpWidget(
        _app(defaultColorWithSize, SeedTheme(data: seed, child: icon)),
      );
      expect(paint().color, expected);
      expect(paint().fontSize, 33);

      final customHost = host.copyWith(
        iconTheme: const IconThemeData(color: custom, size: 35, opacity: .5),
      );
      await tester.pumpWidget(_app(customHost, icon));
      final customPaint = paint().color;
      await tester.pumpWidget(
        _app(customHost, SeedTheme(data: seed, child: icon)),
      );
      expect(paint().color, customPaint);
      expect(paint().fontSize, 35);
    }
  });

  test('all Material fixed color pairs agree across brightness', () {
    List<(Color, Color, Color, Color)> fixed(ColorScheme c) => [
      (
        c.primaryFixed,
        c.primaryFixedDim,
        c.onPrimaryFixed,
        c.onPrimaryFixedVariant,
      ),
      (
        c.secondaryFixed,
        c.secondaryFixedDim,
        c.onSecondaryFixed,
        c.onSecondaryFixedVariant,
      ),
      (
        c.tertiaryFixed,
        c.tertiaryFixedDim,
        c.onTertiaryFixed,
        c.onTertiaryFixedVariant,
      ),
    ];
    final light = fixed(SeedThemeData.light().toColorScheme());
    expect(fixed(SeedThemeData.dark().toColorScheme()), light);
    for (final (base, dim, foreground, variant) in light) {
      expect(dim.computeLuminance(), lessThan(base.computeLuminance()));
      expect(
        variant.computeLuminance(),
        greaterThan(foreground.computeLuminance()),
      );
      for (final bg in [base, dim]) {
        expect(_contrast(bg, foreground), greaterThanOrEqualTo(4.5));
        expect(_contrast(bg, variant), greaterThanOrEqualTo(4.5));
      }
    }
  });

  testWidgets('input fill can be added while preserving host padding', (
    tester,
  ) async {
    const padding = EdgeInsets.all(31);
    final host = ThemeData(
      inputDecorationTheme: const InputDecorationTheme(contentPadding: padding),
    );
    final filledHost = host.copyWith(
      inputDecorationTheme: host.inputDecorationTheme.copyWith(filled: true),
    );
    for (final (theme, filled) in [(host, false), (filledHost, true)]) {
      await tester.pumpWidget(
        _app(
          theme,
          const SeedMaterialBridge(
            preserveComponentThemes: true,
            child: TextField(),
          ),
        ),
      );
      final decoration = tester
          .widget<InputDecorator>(find.byType(InputDecorator))
          .decoration;
      expect(decoration.contentPadding, padding);
      expect(decoration.filled, filled);
      expect(
        decoration.fillColor,
        const SeedColorScheme.light().bg.layerDefault,
      );
    }
  });

  testWidgets('Material brand label contrast and color compatibility', (
    tester,
  ) async {
    final button = FilledButton(onPressed: () {}, child: const Text('Action'));
    Future<(Color, Color)> paint(ThemeData theme) async {
      await tester.pumpWidget(_app(theme, Center(child: button)));
      await tester.pumpAndSettle();
      final label = tester
          .widget<RichText>(
            find.descendant(
              of: find.text('Action'),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style!;
      final surface = tester.widget<Material>(
        find.descendant(
          of: find.byType(FilledButton),
          matching: find.byType(Material),
        ),
      );
      expect(label.fontSize, 14);
      return (label.color!, surface.color!);
    }

    for (final seed in _seedThemes()) {
      final colors = seed.colorScheme;
      final (fg, bg) = await paint(seed.toThemeData());
      expect(bg, colors.bg.brandSolid);
      expect(_contrast(fg, bg), greaterThanOrEqualTo(4.5));

      final legacy = FilledButton.styleFrom(
        foregroundColor: colors.fg.onBrandSolid,
      );
      final host = ThemeData(
        filledButtonTheme: FilledButtonThemeData(style: legacy),
      );
      expect(
        await paint(
          host.withSeedDesign(seedTheme: seed, preserveComponentThemes: true),
        ),
        (colors.fg.onBrandSolid, colors.bg.brandSolid),
      );
    }

    const customBg = _CustomBackgrounds();
    final light = SeedThemeData.light();
    final custom = light.copyWith(
      colorScheme: light.colorScheme.copyWith(bg: customBg),
    );
    expect(await paint(custom.toThemeData()), (
      Colors.white,
      customBg.brandSolid,
    ));
    final customHost = ThemeData(
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(backgroundColor: customBg.brandSolid),
      ),
    ).withSeedDesign(preserveComponentThemes: true);
    expect(await paint(customHost), (Colors.white, customBg.brandSolid));
  });

  testWidgets('Material and SEED routes paint the resolved scrim', (
    tester,
  ) async {
    final light = SeedThemeData.light();
    final custom = light.copyWith(
      colorScheme: light.colorScheme.copyWith(bg: const _CustomBackgrounds()),
    );
    const dialogOverride = Color(0x99009933);
    const sheetOverride = Color(0x88112233);
    const callOverride = Color(0x77334455);
    final host = ThemeData(
      dialogTheme: const DialogThemeData(barrierColor: dialogOverride),
      bottomSheetTheme: const BottomSheetThemeData(
        modalBarrierColor: sheetOverride,
      ),
    );

    for (final (seed, original, preserve, explicit) in [
      (light, ThemeData(), false, false),
      (SeedThemeData.dark(), ThemeData.dark(), false, false),
      (custom, ThemeData(), true, false),
      (custom, host, true, false),
      (custom, host, false, false),
      (custom, host, true, true),
    ]) {
      final overlay = seed.colorScheme.bg.overlay;
      final surface = original.withSeedDesign(
        seedTheme: seed,
        preserveComponentThemes: preserve,
      );
      expect(surface.colorScheme.scrim, overlay);
      late BuildContext context;
      await tester.pumpWidget(
        _app(
          surface,
          Builder(
            builder: (ctx) {
              context = ctx;
              return const SizedBox();
            },
          ),
        ),
      );
      const key = Key('modal body');
      const body = SizedBox(key: key, height: 40, width: 40);
      final barrier = explicit ? callOverride : null;
      final dialog = preserve ? original.dialogTheme.barrierColor : null;
      final sheet = preserve
          ? original.bottomSheetTheme.modalBarrierColor
          : null;
      final cases = <(Future<void> Function(), Color)>[
        (
          () => showDialog<void>(
            context: context,
            barrierColor: barrier,
            builder: (_) => body,
          ),
          barrier ?? dialog ?? overlay,
        ),
        (
          () => showModalBottomSheet<void>(
            context: context,
            barrierColor: barrier,
            builder: (_) => body,
          ),
          barrier ?? sheet ?? overlay,
        ),
        (
          () => showSeedDialog<void>(
            context: context,
            barrierColor: barrier,
            child: body,
          ),
          barrier ?? overlay,
        ),
        (
          () => showSeedBottomSheet<void>(
            context: context,
            barrierColor: barrier,
            child: body,
          ),
          barrier ?? overlay,
        ),
      ];
      for (final (open, expected) in cases) {
        final closed = open();
        await tester.pumpAndSettle();
        final route = ModalRoute.of(tester.element(find.byKey(key)))!;
        expect(route.barrierColor, expected);
        expect(
          tester
              .widgetList<ModalBarrier>(find.byType(ModalBarrier))
              .map((barrier) => barrier.color),
          contains(expected),
        );
        Navigator.of(context).pop();
        await tester.pumpAndSettle();
        await closed;
      }
    }
  });
}
