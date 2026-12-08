import 'dart:math' as math;
import 'dart:ui' show ColorSpace;

import 'package:material_ui/material_ui.dart';

import '../foundations/colors/seed_color_scheme.dart';
import '../foundations/colors/seed_palette.dart';
import '../foundations/typography/seed_typography.dart';
import '../foundations/elevation/seed_shadow.dart';
import '../foundations/radius/seed_radius.dart';

/// Complete configuration of SEED Design System theme.
class SeedThemeData {
  /// Brightness used by the generated Material ColorScheme and dark-mode check.
  final Brightness brightness;

  /// SEED semantic foreground, background, stroke and manner-temperature colors.
  final SeedColorScheme colorScheme;

  /// SEED text scale and semantic styles.
  final SeedTypography typography;

  /// Three-level elevation shadow theme extension.
  final SeedShadows shadows;

  /// Creates a complete theme with required [brightness], [colorScheme], [typography], and [shadows].
  const SeedThemeData({
    required this.brightness,
    required this.colorScheme,
    required this.typography,
    required this.shadows,
  });

  /// Creates light semantic colors, typography and elevation.
  ///
  /// [fontFamily] overrides the default text family when provided; null leaves the family unspecified.
  factory SeedThemeData.light({String? fontFamily}) {
    const colorScheme = SeedColorScheme.light();
    return SeedThemeData(
      brightness: Brightness.light,
      colorScheme: colorScheme,
      typography: SeedTypography.base(
        fontFamily: fontFamily,
        defaultColor: colorScheme.fg.neutral,
      ),
      shadows: const SeedShadows.light(),
    );
  }

  /// Creates dark semantic colors, typography and elevation.
  ///
  /// [fontFamily] overrides the default text family when provided; null leaves the family unspecified.
  factory SeedThemeData.dark({String? fontFamily}) {
    const colorScheme = SeedColorScheme.dark();
    return SeedThemeData(
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      typography: SeedTypography.base(
        fontFamily: fontFamily,
        defaultColor: colorScheme.fg.neutral,
      ),
      shadows: const SeedShadows.dark(),
    );
  }

  /// Whether the theme brightness is dark.
  bool get isDark => brightness == Brightness.dark;

  /// Copies the theme, replacing non-null values for brightness, colors, typography, or shadows.
  SeedThemeData copyWith({
    Brightness? brightness,
    SeedColorScheme? colorScheme,
    SeedTypography? typography,
    SeedShadows? shadows,
  }) {
    return SeedThemeData(
      brightness: brightness ?? this.brightness,
      colorScheme: colorScheme ?? this.colorScheme,
      typography: typography ?? this.typography,
      shadows: shadows ?? this.shadows,
    );
  }

  /// Generates a comprehensive Material 3 [ColorScheme] mapped to SEED Design color tokens.
  ColorScheme toColorScheme() {
    final outline = colorScheme.stroke.neutralWeak;
    return ColorScheme(
      brightness: brightness,
      primary: colorScheme.fg.brand,
      onPrimary: colorScheme.fg.onBrandSolid,
      primaryContainer: colorScheme.bg.brandWeak,
      onPrimaryContainer: colorScheme.fg.brandContrast,
      primaryFixed: SeedPalette.carrot200Light,
      primaryFixedDim: SeedPalette.carrot400Light,
      onPrimaryFixed: SeedPalette.carrot1000Light,
      onPrimaryFixedVariant: SeedPalette.carrot900Light,
      secondary: colorScheme.bg.neutralSolid,
      onSecondary: colorScheme.fg.onNeutralSolid,
      secondaryContainer: colorScheme.bg.neutralWeak,
      onSecondaryContainer: colorScheme.fg.neutral,
      secondaryFixed: SeedPalette.gray200Light,
      secondaryFixedDim: SeedPalette.gray400Light,
      onSecondaryFixed: SeedPalette.gray1000Light,
      onSecondaryFixedVariant: SeedPalette.gray800Light,
      tertiary: colorScheme.fg.informative,
      onTertiary: colorScheme.fg.onInformativeSolid,
      tertiaryContainer: colorScheme.bg.informativeWeak,
      onTertiaryContainer: colorScheme.fg.informativeContrast,
      tertiaryFixed: SeedPalette.blue200Light,
      tertiaryFixedDim: SeedPalette.blue400Light,
      onTertiaryFixed: SeedPalette.blue1000Light,
      onTertiaryFixedVariant: SeedPalette.blue900Light,
      error: colorScheme.fg.critical,
      onError: colorScheme.fg.onCriticalSolid,
      errorContainer: colorScheme.bg.criticalWeak,
      onErrorContainer: colorScheme.fg.criticalContrast,
      surface: colorScheme.bg.layerDefault,
      onSurface: colorScheme.fg.neutral,
      onSurfaceVariant: colorScheme.fg.neutralMuted,
      surfaceContainerLowest: colorScheme.bg.layerBasement,
      surfaceContainerLow: colorScheme.bg.layerBasement,
      surfaceContainer: colorScheme.bg.layerDefault,
      surfaceContainerHigh: colorScheme.bg.layerFloating,
      surfaceContainerHighest: colorScheme.bg.neutralWeak,
      outline: outline,
      outlineVariant: outline.withValues(alpha: outline.a * .5),
      shadow: Colors.black26,
      scrim: colorScheme.bg.overlay,
      inverseSurface: colorScheme.bg.neutralInverted,
      onInverseSurface: colorScheme.fg.neutralInverted,
      inversePrimary: colorScheme.fg.brandContrast,
      surfaceTint: Colors.transparent,
    );
  }

  /// Converts this [SeedThemeData] into standard Flutter [ThemeData].
  ///
  /// Completely maps Material 3 color schemes, typography, and component themes
  /// (AppBar, Buttons, Inputs, Dialogs, BottomSheet, Switch, Checkbox, etc.)
  /// so that existing Material 3 apps immediately adopt SEED Design appearance.
  /// The default Material [FilledButton] keeps its brand fill. Its enabled
  /// label has at least 4.5:1 contrast at rest when the fill is opaque.
  ThemeData toThemeData() {
    final m3ColorScheme = toColorScheme();
    final m3TextTheme = typography.toTextTheme(
      defaultColor: colorScheme.fg.neutral,
    );
    // Material lerps its component themes separately from SeedTypography.
    TextStyle materialStyle(TextStyle style) =>
        style.inherit ? style : style.copyWith(inherit: true);

    final t2Regular = materialStyle(typography.t2Regular);
    final t3Regular = materialStyle(typography.t3Regular);
    final t3Bold = materialStyle(typography.t3Bold);
    final t4Regular = materialStyle(typography.t4Regular);
    final t4Bold = materialStyle(typography.t4Bold);
    final t6Bold = materialStyle(typography.t6Bold);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: m3ColorScheme,
      textTheme: m3TextTheme,
      scaffoldBackgroundColor: colorScheme.bg.layerBasement,
      canvasColor: colorScheme.bg.layerDefault,
      cardColor: colorScheme.bg.layerDefault,
      dividerColor: colorScheme.stroke.neutralWeak,
      extensions: [colorScheme, typography, shadows],

      // 1. AppBar Theme
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.bg.layerDefault,
        foregroundColor: colorScheme.fg.neutral,
        elevation: 0.0,
        scrolledUnderElevation: 0.0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        titleTextStyle: t6Bold.copyWith(color: colorScheme.fg.neutral),
        iconTheme: IconThemeData(color: colorScheme.fg.neutral, size: 24.0),
        actionsIconTheme: IconThemeData(
          color: colorScheme.fg.neutral,
          size: 24.0,
        ),
      ),

      // 2. Button Themes
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.bg.brandSolid,
          foregroundColor: _filledButtonForeground(
            colorScheme.fg.onBrandSolid,
            colorScheme.bg.brandSolid,
          ),
          elevation: 0.0,
          shape: const RoundedRectangleBorder(
            borderRadius: SeedBorderRadius.r3,
          ),
          textStyle: t4Bold,
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.bg.neutralSolid,
          foregroundColor: colorScheme.fg.onNeutralSolid,
          elevation: 0.0,
          shadowColor: Colors.transparent,
          shape: const RoundedRectangleBorder(
            borderRadius: SeedBorderRadius.r3,
          ),
          textStyle: t4Bold,
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colorScheme.fg.neutral,
          side: BorderSide(color: colorScheme.stroke.neutralWeak, width: 1.0),
          elevation: 0.0,
          shape: const RoundedRectangleBorder(
            borderRadius: SeedBorderRadius.r3,
          ),
          textStyle: t4Bold,
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.fg.neutral,
          shape: const RoundedRectangleBorder(
            borderRadius: SeedBorderRadius.r3,
          ),
          textStyle: t4Bold,
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.bg.brandSolid,
        foregroundColor: colorScheme.fg.onBrandSolid,
        elevation: 4.0,
        shape: const CircleBorder(),
      ),

      // 3. Input Decoration Theme
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.bg.layerDefault,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16.0,
          vertical: 14.0,
        ),
        hintStyle: t4Regular.copyWith(color: colorScheme.fg.placeholder),
        labelStyle: t4Regular.copyWith(color: colorScheme.fg.neutralSubtle),
        helperStyle: t2Regular.copyWith(color: colorScheme.fg.neutralSubtle),
        errorStyle: t2Regular.copyWith(color: colorScheme.fg.critical),
        border: const OutlineInputBorder(
          borderRadius: SeedBorderRadius.r3,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: SeedBorderRadius.r3,
          borderSide: BorderSide(
            color: colorScheme.stroke.neutralWeak,
            width: 1.0,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: SeedBorderRadius.r3,
          borderSide: BorderSide(color: colorScheme.fg.neutral, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: SeedBorderRadius.r3,
          borderSide: BorderSide(color: colorScheme.fg.critical, width: 1.0),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: SeedBorderRadius.r3,
          borderSide: BorderSide(color: colorScheme.fg.critical, width: 1.5),
        ),
      ),

      // 4. Selection Themes
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colorScheme.bg.disabled;
          }
          if (states.contains(WidgetState.selected)) {
            return colorScheme.bg.brandSolid;
          }
          return colorScheme.bg.neutralWeak;
        }),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected) &&
              !states.contains(WidgetState.disabled)) {
            return colorScheme.fg.onBrandSolid;
          }
          return Colors.white;
        }),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colorScheme.bg.disabled;
          }
          if (states.contains(WidgetState.selected)) {
            return colorScheme.bg.brandSolid;
          }
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.disabled)
              ? colorScheme.fg.disabled
              : colorScheme.fg.onBrandSolid;
        }),
        side: BorderSide(color: colorScheme.stroke.neutralWeak, width: 1.5),
        shape: const RoundedRectangleBorder(borderRadius: SeedBorderRadius.r1),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colorScheme.bg.disabled;
          }
          if (states.contains(WidgetState.selected)) {
            return colorScheme.bg.brandSolid;
          }
          return colorScheme.stroke.neutralWeak;
        }),
      ),

      // 5. Overlay Themes
      dialogTheme: DialogThemeData(
        barrierColor: m3ColorScheme.scrim,
        backgroundColor: colorScheme.bg.layerFloating,
        surfaceTintColor: Colors.transparent,
        elevation: 8.0,
        shape: const RoundedRectangleBorder(borderRadius: SeedBorderRadius.r4),
        titleTextStyle: t6Bold.copyWith(color: colorScheme.fg.neutral),
        contentTextStyle: t4Regular.copyWith(
          color: colorScheme.fg.neutralMuted,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        modalBarrierColor: m3ColorScheme.scrim,
        backgroundColor: colorScheme.bg.layerFloating,
        surfaceTintColor: Colors.transparent,
        elevation: 8.0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(SeedRadius.r5),
            topRight: Radius.circular(SeedRadius.r5),
          ),
        ),
        dragHandleColor: colorScheme.stroke.neutralWeak,
        showDragHandle: true,
      ),

      // 6. Navigation Themes
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.bg.layerDefault,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colorScheme.bg.neutralWeak,
        elevation: 0.0,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: colorScheme.bg.layerDefault,
        selectedItemColor: colorScheme.fg.neutral,
        unselectedItemColor: colorScheme.fg.neutralSubtle,
        elevation: 0.0,
      ),
      tabBarTheme: TabBarThemeData(
        indicatorColor: colorScheme.fg.neutral,
        labelColor: colorScheme.fg.neutral,
        unselectedLabelColor: colorScheme.fg.neutralSubtle,
        labelStyle: t4Bold,
        unselectedLabelStyle: t4Regular,
        dividerColor: colorScheme.stroke.neutralWeak,
      ),

      // 7. Structural Themes
      cardTheme: CardThemeData(
        color: colorScheme.bg.layerDefault,
        surfaceTintColor: Colors.transparent,
        elevation: 0.0,
        shape: RoundedRectangleBorder(
          borderRadius: SeedBorderRadius.r3,
          side: BorderSide(color: colorScheme.stroke.neutralWeak, width: 0.5),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.stroke.neutralWeak,
        thickness: 1.0,
        space: 1.0,
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16.0,
          vertical: 4.0,
        ),
        titleTextStyle: t4Bold.copyWith(color: colorScheme.fg.neutral),
        subtitleTextStyle: t3Regular.copyWith(
          color: colorScheme.fg.neutralMuted,
        ),
        leadingAndTrailingTextStyle: t3Regular.copyWith(
          color: colorScheme.fg.neutralSubtle,
        ),
        iconColor: colorScheme.fg.neutral,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.bg.neutralWeak,
        selectedColor: colorScheme.bg.brandWeak,
        shape: const StadiumBorder(),
        side: BorderSide.none,
        labelStyle: t3Bold.copyWith(color: colorScheme.fg.neutral),
        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colorScheme.bg.neutralInverted,
        actionTextColor: colorScheme.fg.brand,
        behavior: SnackBarBehavior.floating,
        elevation: 4.0,
        shape: const RoundedRectangleBorder(borderRadius: SeedBorderRadius.r3),
        contentTextStyle: t3Regular.copyWith(
          color: colorScheme.fg.neutralInverted,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.fg.brand,
        circularTrackColor: colorScheme.stroke.neutralWeak,
        linearTrackColor: colorScheme.stroke.neutralWeak,
      ),
    );
  }
}

/// Convenience extensions on [ThemeData] for seamlessly adopting SEED Design.
extension SeedMaterialThemeExtension on ThemeData {
  /// Enriches an existing [ThemeData] with SEED Design System tokens and component themes.
  ///
  /// Preserves custom app configurations while seamlessly applying SEED design tokens
  /// and Material 3 theme overrides.
  ///
  /// Set [preserveComponentThemes] to retain app-specific component overrides.
  /// SEED widget styling continues to come from SEED tokens and widget props.
  /// In preservation mode, Material input decoration keeps its non-nullable
  /// host fields. Set `filled: true` on the host input theme to use the SEED
  /// fill color with existing input padding.
  ///
  /// An explicit [fontFamily] overrides both the host font and [seedTheme]'s
  /// typography, including the Material primary text theme, preserving their
  /// fallback fonts. An explicit [seedTheme] supplies the brightness;
  /// [brightness] is used only when creating a default SEED theme.
  ThemeData withSeedDesign({
    SeedThemeData? seedTheme,
    Brightness? brightness,
    String? fontFamily,
    bool preserveComponentThemes = false,
  }) {
    final effectiveBrightness = brightness ?? this.brightness;
    final inheritedFont = textTheme.bodyMedium;
    final resolvedFont = fontFamily ?? inheritedFont?.fontFamily;
    var effectiveSeedTheme =
        seedTheme ??
        (effectiveBrightness == Brightness.dark
            ? SeedThemeData.dark(fontFamily: resolvedFont)
            : SeedThemeData.light(fontFamily: resolvedFont));
    if (seedTheme == null) {
      final fallbacks = inheritedFont?.fontFamilyFallback;
      if (fallbacks != null) {
        effectiveSeedTheme = effectiveSeedTheme.copyWith(
          typography: effectiveSeedTheme.typography.mapStyles(
            (style) => style.copyWith(fontFamilyFallback: fallbacks),
          ),
        );
      }
    } else if (fontFamily != null) {
      effectiveSeedTheme = effectiveSeedTheme.copyWith(
        typography: effectiveSeedTheme.typography.mapStyles(
          (style) => _withAppFont(style, fontFamily),
        ),
      );
    }

    final seedThemeData = effectiveSeedTheme.toThemeData();

    TextStyle? preserveFont(TextStyle? seedStyle, TextStyle? original) {
      if (seedTheme != null || fontFamily != null) return seedStyle;
      return seedStyle?.copyWith(
        fontFamily: original?.fontFamily,
        fontFamilyFallback: original?.fontFamilyFallback,
      );
    }

    final migratedText = seedThemeData.textTheme;
    final hostDefaultIconColor = this.brightness == Brightness.dark
        ? kDefaultIconLightColor
        : kDefaultIconDarkColor;
    final migrated = copyWith(
      // ThemeData.copyWith is required to retain app-specific configuration.
      // ignore: deprecated_member_use
      useMaterial3: true,
      colorScheme: seedThemeData.colorScheme,
      iconTheme:
          this.brightness != seedThemeData.brightness &&
              iconTheme.color == hostDefaultIconColor
          ? iconTheme.copyWith(color: seedThemeData.iconTheme.color)
          : iconTheme,
      textTheme: migratedText.copyWith(
        displayLarge: preserveFont(
          migratedText.displayLarge,
          textTheme.displayLarge,
        ),
        displayMedium: preserveFont(
          migratedText.displayMedium,
          textTheme.displayMedium,
        ),
        displaySmall: preserveFont(
          migratedText.displaySmall,
          textTheme.displaySmall,
        ),
        headlineLarge: preserveFont(
          migratedText.headlineLarge,
          textTheme.headlineLarge,
        ),
        headlineMedium: preserveFont(
          migratedText.headlineMedium,
          textTheme.headlineMedium,
        ),
        headlineSmall: preserveFont(
          migratedText.headlineSmall,
          textTheme.headlineSmall,
        ),
        titleLarge: preserveFont(migratedText.titleLarge, textTheme.titleLarge),
        titleMedium: preserveFont(
          migratedText.titleMedium,
          textTheme.titleMedium,
        ),
        titleSmall: preserveFont(migratedText.titleSmall, textTheme.titleSmall),
        bodyLarge: preserveFont(migratedText.bodyLarge, textTheme.bodyLarge),
        bodyMedium: preserveFont(migratedText.bodyMedium, textTheme.bodyMedium),
        bodySmall: preserveFont(migratedText.bodySmall, textTheme.bodySmall),
        labelLarge: preserveFont(migratedText.labelLarge, textTheme.labelLarge),
        labelMedium: preserveFont(
          migratedText.labelMedium,
          textTheme.labelMedium,
        ),
        labelSmall: preserveFont(migratedText.labelSmall, textTheme.labelSmall),
      ),
      primaryTextTheme: fontFamily == null
          ? null
          : _withPrimaryFont(primaryTextTheme, fontFamily),
      scaffoldBackgroundColor: seedThemeData.scaffoldBackgroundColor,
      canvasColor: seedThemeData.canvasColor,
      cardColor: seedThemeData.cardColor,
      dividerColor: seedThemeData.dividerColor,
      extensions: [
        ...extensions.values.where(
          (e) =>
              e is! SeedColorScheme &&
              e is! SeedTypography &&
              e is! SeedShadows,
        ),
        effectiveSeedTheme.colorScheme,
        effectiveSeedTheme.typography,
        effectiveSeedTheme.shadows,
      ],
      appBarTheme: seedThemeData.appBarTheme,
      filledButtonTheme: seedThemeData.filledButtonTheme,
      elevatedButtonTheme: seedThemeData.elevatedButtonTheme,
      outlinedButtonTheme: seedThemeData.outlinedButtonTheme,
      textButtonTheme: seedThemeData.textButtonTheme,
      floatingActionButtonTheme: seedThemeData.floatingActionButtonTheme,
      inputDecorationTheme: seedThemeData.inputDecorationTheme,
      switchTheme: seedThemeData.switchTheme,
      checkboxTheme: seedThemeData.checkboxTheme,
      radioTheme: seedThemeData.radioTheme,
      dialogTheme: seedThemeData.dialogTheme,
      bottomSheetTheme: seedThemeData.bottomSheetTheme,
      navigationBarTheme: seedThemeData.navigationBarTheme,
      bottomNavigationBarTheme: seedThemeData.bottomNavigationBarTheme,
      tabBarTheme: seedThemeData.tabBarTheme,
      cardTheme: seedThemeData.cardTheme,
      dividerTheme: seedThemeData.dividerTheme,
      listTileTheme: seedThemeData.listTileTheme,
      chipTheme: seedThemeData.chipTheme,
      snackBarTheme: seedThemeData.snackBarTheme,
      progressIndicatorTheme: seedThemeData.progressIndicatorTheme,
    );
    if (!preserveComponentThemes) return migrated;

    // Host values win field by field. Keep these lists in sync with toThemeData.
    ButtonStyle? mergeButton(ButtonStyle? host, ButtonStyle? seed) {
      if (host == null) return seed;
      // styleFrom wraps an omitted textStyle as WidgetStatePropertyAll(null).
      final hostText = host.textStyle;
      final omitsText =
          hostText is WidgetStatePropertyAll<TextStyle?> &&
          hostText.value == null;
      return (omitsText ? host.copyWith(textStyle: seed?.textStyle) : host)
          .merge(seed);
    }

    final seedAppBar = migrated.appBarTheme;
    final seedFab = migrated.floatingActionButtonTheme;
    final hostFilledButton = filledButtonTheme.style;
    var seedFilledButton = migrated.filledButtonTheme.style;
    if (hostFilledButton?.backgroundColor != null) {
      // Keep the former fallback for host palettes. A state-dependent host
      // background need not match the brand color used to choose the new label.
      final legacy = FilledButton.styleFrom(
        foregroundColor: effectiveSeedTheme.colorScheme.fg.onBrandSolid,
      );
      seedFilledButton = seedFilledButton?.copyWith(
        foregroundColor: legacy.foregroundColor,
        overlayColor: legacy.overlayColor,
      );
    }
    final seedSwitch = migrated.switchTheme;
    final seedCheckbox = migrated.checkboxTheme;
    final seedDialog = migrated.dialogTheme;
    final seedSheet = migrated.bottomSheetTheme;
    final seedNavBar = migrated.navigationBarTheme;
    final seedBottomNav = migrated.bottomNavigationBarTheme;
    final seedTabBar = migrated.tabBarTheme;
    final seedCard = migrated.cardTheme;
    final seedDivider = migrated.dividerTheme;
    final seedListTile = migrated.listTileTheme;
    final seedChip = migrated.chipTheme;
    final seedSnackBar = migrated.snackBarTheme;
    final seedProgress = migrated.progressIndicatorTheme;
    return migrated.copyWith(
      inputDecorationTheme: inputDecorationTheme.merge(
        migrated.inputDecorationTheme,
      ),
      appBarTheme: appBarTheme.copyWith(
        backgroundColor:
            appBarTheme.backgroundColor ?? seedAppBar.backgroundColor,
        foregroundColor:
            appBarTheme.foregroundColor ?? seedAppBar.foregroundColor,
        elevation: appBarTheme.elevation ?? seedAppBar.elevation,
        scrolledUnderElevation:
            appBarTheme.scrolledUnderElevation ??
            seedAppBar.scrolledUnderElevation,
        surfaceTintColor:
            appBarTheme.surfaceTintColor ?? seedAppBar.surfaceTintColor,
        centerTitle: appBarTheme.centerTitle ?? seedAppBar.centerTitle,
        titleTextStyle: appBarTheme.titleTextStyle ?? seedAppBar.titleTextStyle,
        iconTheme: appBarTheme.iconTheme ?? seedAppBar.iconTheme,
        actionsIconTheme:
            appBarTheme.actionsIconTheme ?? seedAppBar.actionsIconTheme,
      ),
      floatingActionButtonTheme: floatingActionButtonTheme.copyWith(
        backgroundColor:
            floatingActionButtonTheme.backgroundColor ??
            seedFab.backgroundColor,
        foregroundColor:
            floatingActionButtonTheme.foregroundColor ??
            seedFab.foregroundColor,
        elevation: floatingActionButtonTheme.elevation ?? seedFab.elevation,
        shape: floatingActionButtonTheme.shape ?? seedFab.shape,
      ),
      switchTheme: switchTheme.copyWith(
        trackColor: switchTheme.trackColor ?? seedSwitch.trackColor,
        thumbColor: switchTheme.thumbColor ?? seedSwitch.thumbColor,
        trackOutlineColor:
            switchTheme.trackOutlineColor ?? seedSwitch.trackOutlineColor,
      ),
      checkboxTheme: checkboxTheme.copyWith(
        fillColor: checkboxTheme.fillColor ?? seedCheckbox.fillColor,
        checkColor: checkboxTheme.checkColor ?? seedCheckbox.checkColor,
        side: checkboxTheme.side ?? seedCheckbox.side,
        shape: checkboxTheme.shape ?? seedCheckbox.shape,
      ),
      radioTheme: radioTheme.copyWith(
        fillColor: radioTheme.fillColor ?? migrated.radioTheme.fillColor,
      ),
      dialogTheme: dialogTheme.copyWith(
        barrierColor: dialogTheme.barrierColor ?? seedDialog.barrierColor,
        backgroundColor:
            dialogTheme.backgroundColor ?? seedDialog.backgroundColor,
        surfaceTintColor:
            dialogTheme.surfaceTintColor ?? seedDialog.surfaceTintColor,
        elevation: dialogTheme.elevation ?? seedDialog.elevation,
        shape: dialogTheme.shape ?? seedDialog.shape,
        titleTextStyle: dialogTheme.titleTextStyle ?? seedDialog.titleTextStyle,
        contentTextStyle:
            dialogTheme.contentTextStyle ?? seedDialog.contentTextStyle,
      ),
      bottomSheetTheme: bottomSheetTheme.copyWith(
        modalBarrierColor:
            bottomSheetTheme.modalBarrierColor ?? seedSheet.modalBarrierColor,
        backgroundColor:
            bottomSheetTheme.backgroundColor ?? seedSheet.backgroundColor,
        surfaceTintColor:
            bottomSheetTheme.surfaceTintColor ?? seedSheet.surfaceTintColor,
        elevation: bottomSheetTheme.elevation ?? seedSheet.elevation,
        shape: bottomSheetTheme.shape ?? seedSheet.shape,
        dragHandleColor:
            bottomSheetTheme.dragHandleColor ?? seedSheet.dragHandleColor,
        showDragHandle:
            bottomSheetTheme.showDragHandle ?? seedSheet.showDragHandle,
      ),
      navigationBarTheme: navigationBarTheme.copyWith(
        backgroundColor:
            navigationBarTheme.backgroundColor ?? seedNavBar.backgroundColor,
        surfaceTintColor:
            navigationBarTheme.surfaceTintColor ?? seedNavBar.surfaceTintColor,
        indicatorColor:
            navigationBarTheme.indicatorColor ?? seedNavBar.indicatorColor,
        elevation: navigationBarTheme.elevation ?? seedNavBar.elevation,
      ),
      bottomNavigationBarTheme: bottomNavigationBarTheme.copyWith(
        backgroundColor:
            bottomNavigationBarTheme.backgroundColor ??
            seedBottomNav.backgroundColor,
        selectedItemColor:
            bottomNavigationBarTheme.selectedItemColor ??
            seedBottomNav.selectedItemColor,
        unselectedItemColor:
            bottomNavigationBarTheme.unselectedItemColor ??
            seedBottomNav.unselectedItemColor,
        elevation:
            bottomNavigationBarTheme.elevation ?? seedBottomNav.elevation,
      ),
      tabBarTheme: tabBarTheme.copyWith(
        indicatorColor: tabBarTheme.indicatorColor ?? seedTabBar.indicatorColor,
        labelColor: tabBarTheme.labelColor ?? seedTabBar.labelColor,
        unselectedLabelColor:
            tabBarTheme.unselectedLabelColor ?? seedTabBar.unselectedLabelColor,
        labelStyle: tabBarTheme.labelStyle ?? seedTabBar.labelStyle,
        unselectedLabelStyle:
            tabBarTheme.unselectedLabelStyle ?? seedTabBar.unselectedLabelStyle,
        dividerColor: tabBarTheme.dividerColor ?? seedTabBar.dividerColor,
      ),
      cardTheme: cardTheme.copyWith(
        color: cardTheme.color ?? seedCard.color,
        surfaceTintColor:
            cardTheme.surfaceTintColor ?? seedCard.surfaceTintColor,
        elevation: cardTheme.elevation ?? seedCard.elevation,
        shape: cardTheme.shape ?? seedCard.shape,
      ),
      dividerTheme: dividerTheme.copyWith(
        color: dividerTheme.color ?? seedDivider.color,
        thickness: dividerTheme.thickness ?? seedDivider.thickness,
        space: dividerTheme.space ?? seedDivider.space,
      ),
      listTileTheme: listTileTheme.copyWith(
        contentPadding:
            listTileTheme.contentPadding ?? seedListTile.contentPadding,
        titleTextStyle:
            listTileTheme.titleTextStyle ?? seedListTile.titleTextStyle,
        subtitleTextStyle:
            listTileTheme.subtitleTextStyle ?? seedListTile.subtitleTextStyle,
        leadingAndTrailingTextStyle:
            listTileTheme.leadingAndTrailingTextStyle ??
            seedListTile.leadingAndTrailingTextStyle,
        iconColor: listTileTheme.iconColor ?? seedListTile.iconColor,
      ),
      chipTheme: chipTheme.copyWith(
        backgroundColor: chipTheme.backgroundColor ?? seedChip.backgroundColor,
        selectedColor: chipTheme.selectedColor ?? seedChip.selectedColor,
        shape: chipTheme.shape ?? seedChip.shape,
        side: chipTheme.side ?? seedChip.side,
        labelStyle: chipTheme.labelStyle ?? seedChip.labelStyle,
        padding: chipTheme.padding ?? seedChip.padding,
      ),
      snackBarTheme: snackBarTheme.copyWith(
        backgroundColor:
            snackBarTheme.backgroundColor ?? seedSnackBar.backgroundColor,
        actionTextColor:
            snackBarTheme.actionTextColor ?? seedSnackBar.actionTextColor,
        behavior: snackBarTheme.behavior ?? seedSnackBar.behavior,
        elevation: snackBarTheme.elevation ?? seedSnackBar.elevation,
        shape: snackBarTheme.shape ?? seedSnackBar.shape,
        contentTextStyle:
            snackBarTheme.contentTextStyle ?? seedSnackBar.contentTextStyle,
      ),
      progressIndicatorTheme: progressIndicatorTheme.copyWith(
        color: progressIndicatorTheme.color ?? seedProgress.color,
        circularTrackColor:
            progressIndicatorTheme.circularTrackColor ??
            seedProgress.circularTrackColor,
        linearTrackColor:
            progressIndicatorTheme.linearTrackColor ??
            seedProgress.linearTrackColor,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: mergeButton(hostFilledButton, seedFilledButton),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: mergeButton(
          elevatedButtonTheme.style,
          migrated.elevatedButtonTheme.style,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: mergeButton(
          outlinedButtonTheme.style,
          migrated.outlinedButtonTheme.style,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: mergeButton(
          textButtonTheme.style,
          migrated.textButtonTheme.style,
        ),
      ),
    );
  }
}

Color _filledButtonForeground(Color foreground, Color background) {
  // A translucent button depends on the surface behind it.
  if (background.a != 1) return foreground;

  final bg = background.withValues(colorSpace: ColorSpace.sRGB);
  final fg = foreground.withValues(colorSpace: ColorSpace.sRGB);
  final bgLuminance = bg.computeLuminance() + .05;
  final paintedForeground = fg.a == 1 ? fg : Color.alphaBlend(fg, bg);
  final fgLuminance = paintedForeground.computeLuminance() + .05;
  final contrast =
      math.max(bgLuminance, fgLuminance) / math.min(bgLuminance, fgLuminance);
  if (contrast >= 4.5) return foreground;

  final blackContrast = bgLuminance / .05;
  final whiteContrast = 1.05 / bgLuminance;
  return blackContrast >= whiteContrast ? Colors.black : Colors.white;
}

TextTheme _withPrimaryFont(TextTheme theme, String fontFamily) {
  TextStyle? replaceFont(TextStyle? style) =>
      style == null ? null : _withAppFont(style, fontFamily);

  return TextTheme(
    displayLarge: replaceFont(theme.displayLarge),
    displayMedium: replaceFont(theme.displayMedium),
    displaySmall: replaceFont(theme.displaySmall),
    headlineLarge: replaceFont(theme.headlineLarge),
    headlineMedium: replaceFont(theme.headlineMedium),
    headlineSmall: replaceFont(theme.headlineSmall),
    titleLarge: replaceFont(theme.titleLarge),
    titleMedium: replaceFont(theme.titleMedium),
    titleSmall: replaceFont(theme.titleSmall),
    bodyLarge: replaceFont(theme.bodyLarge),
    bodyMedium: replaceFont(theme.bodyMedium),
    bodySmall: replaceFont(theme.bodySmall),
    labelLarge: replaceFont(theme.labelLarge),
    labelMedium: replaceFont(theme.labelMedium),
    labelSmall: replaceFont(theme.labelSmall),
  );
}

TextStyle _withAppFont(TextStyle style, String fontFamily) {
  if (style.fontFamily?.startsWith('packages/') != true) {
    return style.copyWith(fontFamily: fontFamily);
  }

  // TextStyle.copyWith retains the package when no replacement is supplied.
  // The getter has already resolved each fallback to its resource key.
  return TextStyle(
    inherit: style.inherit,
    color: style.color,
    backgroundColor: style.backgroundColor,
    fontSize: style.fontSize,
    fontWeight: style.fontWeight,
    fontStyle: style.fontStyle,
    letterSpacing: style.letterSpacing,
    wordSpacing: style.wordSpacing,
    textBaseline: style.textBaseline,
    height: style.height,
    leadingDistribution: style.leadingDistribution,
    locale: style.locale,
    foreground: style.foreground,
    background: style.background,
    shadows: style.shadows,
    fontFeatures: style.fontFeatures,
    fontVariations: style.fontVariations,
    decoration: style.decoration,
    decorationColor: style.decorationColor,
    decorationStyle: style.decorationStyle,
    decorationThickness: style.decorationThickness,
    debugLabel: style.debugLabel,
    fontFamily: fontFamily,
    fontFamilyFallback: style.fontFamilyFallback,
    overflow: style.overflow,
  );
}
