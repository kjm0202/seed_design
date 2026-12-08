import 'package:material_ui/material_ui.dart';

import '../foundations/colors/seed_color_scheme.dart';
import '../foundations/elevation/seed_shadow.dart';
import '../foundations/typography/seed_typography.dart';
import 'seed_theme_data.dart';

/// Applies SEED tokens and matching Material styles to a subtree.
///
/// App-wide themes should be installed through MaterialApp.theme/darkTheme.
/// This wrapper is useful for local overrides, which Flutter's inherited Theme
/// capture also preserves in dialogs and modal bottom sheets.
class SeedTheme extends StatelessWidget {
  /// SEED theme token bundle to install under this subtree.
  final SeedThemeData data;

  /// Descendant subtree receiving the SEED theme.
  final Widget child;

  /// Installs [data] as SEED ThemeExtensions and matching Material widget themes around [child].
  const SeedTheme({super.key, required this.data, required this.child});

  /// Resolves each SEED ThemeExtension in [context], filling missing extensions
  /// from light or dark defaults while preserving the app font family and fallbacks.
  static SeedThemeData of(BuildContext context) {
    final theme = Theme.of(context);
    return SeedThemeData(
      brightness: theme.brightness,
      colorScheme: _resolveColors(theme),
      typography: _resolveTypography(theme),
      shadows: _resolveShadows(theme),
    );
  }

  /// Returns a SEED theme if all three ThemeExtensions are installed, or null otherwise.
  static SeedThemeData? maybeOf(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<SeedColorScheme>();
    final typography = theme.extension<SeedTypography>();
    final shadows = theme.extension<SeedShadows>();
    if (colors == null || typography == null || shadows == null) return null;
    return SeedThemeData(
      brightness: theme.brightness,
      colorScheme: colors,
      typography: typography,
      shadows: shadows,
    );
  }

  /// Installs [data] into the nearest Material Theme while retaining other host configuration.
  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).withSeedDesign(seedTheme: data),
    child: child,
  );
}

/// Convenience access to the nearest SEED ThemeExtensions.
extension SeedThemeContextExtension on BuildContext {
  /// Resolves the complete SEED theme from this BuildContext, creating defaults if none are installed.
  SeedThemeData get seedTheme => SeedTheme.of(this);

  /// Foreground, background and stroke color roles for the current BuildContext.
  SeedColorScheme get seedColor => _resolveColors(Theme.of(this));

  /// SEED typography styles for the current BuildContext.
  SeedTypography get seedTypography => _resolveTypography(Theme.of(this));

  /// Elevation shadow tokens for the current BuildContext.
  SeedShadows get seedShadows => _resolveShadows(Theme.of(this));

  /// Whether the resolved SEED theme is dark.
  bool get seedIsDark => Theme.of(this).brightness == Brightness.dark;
}

SeedColorScheme _resolveColors(ThemeData theme) =>
    theme.extension<SeedColorScheme>() ??
    (theme.brightness == Brightness.dark
        ? const SeedColorScheme.dark()
        : const SeedColorScheme.light());

SeedShadows _resolveShadows(ThemeData theme) =>
    theme.extension<SeedShadows>() ??
    (theme.brightness == Brightness.dark
        ? const SeedShadows.dark()
        : const SeedShadows.light());

// Cache by localized ThemeData identity without retaining unused host themes.
final _fallbackTypography = Expando<SeedTypography>();

SeedTypography _resolveTypography(ThemeData theme) =>
    theme.extension<SeedTypography>() ??
    (_fallbackTypography[theme] ??= _createFallbackTypography(theme));

SeedTypography _createFallbackTypography(ThemeData theme) {
  final hostFont = theme.textTheme.bodyMedium;
  final typography = SeedTypography.base(
    fontFamily: hostFont?.fontFamily,
    defaultColor: _resolveColors(theme).fg.neutral,
  );
  final fontFallback = hostFont?.fontFamilyFallback;
  if (fontFallback == null) return typography;
  return typography.mapStyles(
    (style) => style.copyWith(fontFamilyFallback: fontFallback),
  );
}
