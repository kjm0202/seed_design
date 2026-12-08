import 'package:material_ui/material_ui.dart';

import '../theme/seed_theme_data.dart';

/// A bridge widget for incrementally migrating legacy Material 3 screens or subtrees
/// to the SEED Design System.
///
/// Installs SEED ThemeExtensions and wraps descendants in a [Theme] configured
/// with SEED design tokens and Material 3 overrides.
///
/// Useful when migrating an app screen-by-screen or feature-by-feature without
/// immediately changing the root `MaterialApp` theme.
/// Both Material and SEED descendants must use `package:material_ui/material_ui.dart`.
/// A supplied [theme] takes precedence over [brightness].
///
/// Example:
/// ```dart
/// // Migrate a specific route or modal:
/// Navigator.push(
///   context,
///   MaterialPageRoute(
///     builder: (context) => const SeedMaterialBridge(
///       child: MyLegacyScreen(),
///     ),
///   ),
/// );
/// ```
class SeedMaterialBridge extends StatelessWidget {
  /// Legacy Material or mixed SEED/Material subtree to style.
  final Widget child;

  /// Optional explicit [SeedThemeData]; when supplied its own brightness wins when constructing SEED tokens.
  final SeedThemeData? theme;

  /// Optional brightness used for generating default SEED tokens; null reads the parent Material Theme.
  final Brightness? brightness;

  /// Preserve explicit Material component theme overrides when true.
  ///
  /// Defaults to false; SEED ThemeExtensions are always supplied.
  final bool preserveComponentThemes;

  /// Wraps [child] with SEED styles while preserving the enclosing Material app.
  ///
  /// [theme] is optional; [brightness] defaults to the inherited Theme brightness and only selects the
  /// default SEED theme when [theme] is null. [preserveComponentThemes] defaults to false, replacing
  /// Material component defaults with SEED component themes.
  const SeedMaterialBridge({
    super.key,
    required this.child,
    this.theme,
    this.brightness,
    this.preserveComponentThemes = false,
  });

  /// Builds a local Theme with SEED ThemeExtensions and optional preservation of host Material component
  /// themes.
  @override
  Widget build(BuildContext context) {
    final effectiveBrightness = brightness ?? Theme.of(context).brightness;
    return Theme(
      data: Theme.of(context).withSeedDesign(
        seedTheme: theme,
        brightness: effectiveBrightness,
        preserveComponentThemes: preserveComponentThemes,
      ),
      child: child,
    );
  }
}

/// Reference catalog and architectural migration utilities for transitioning
/// from Flutter Material 3 to SEED Design System.
class SeedMigration {
  const SeedMigration._();

  /// Manual replacement reference; this map does not transform widget code.
  ///
  /// `SeedField` is layout around an input, not a replacement for TextFormField's
  /// validation, save and reset behavior. Use SeedTextField for those behaviors.
  /// Keep LinearProgressIndicator under a SEED theme when linear progress is
  /// needed; a skeleton placeholder does not preserve progress or semantics.
  static const Map<String, String> componentMapping = {
    'ElevatedButton': 'SeedButton(variant: SeedButtonVariant.neutralSolid)',
    'FilledButton': 'SeedButton(variant: SeedButtonVariant.brandSolid)',
    'OutlinedButton': 'SeedButton(variant: SeedButtonVariant.neutralOutline)',
    'TextButton': 'SeedButton(variant: SeedButtonVariant.ghost)',
    'FloatingActionButton':
        'SeedFloatingActionButton / SeedContextualFloatingButton',
    'AppBar': 'SeedTopNavigation',
    'TextField': 'SeedTextInput',
    'TextFormField': 'SeedTextField',
    'TextField / TextFormField': 'SeedTextInput / SeedTextField',
    'Switch': 'SeedSwitch',
    'Checkbox': 'SeedCheckbox',
    'Radio': 'SeedRadio',
    'SegmentedButton': 'SeedSegmentedControl',
    'TabBar': 'SeedTabBar (with TabController / DefaultTabController)',
    'TabBar / TabBarView': 'SeedTabBar + TabBarView / SeedTabsView',
    'DropdownButton': 'SeedSelect',
    'DropdownButtonFormField': 'SeedSelectFormField',
    'NavigationBar / BottomNavigationBar': 'SeedBottomNavigation',
    'NavigationDrawer': 'SeedSideNavigation / SeedSidePanel',
    'Dialog / AlertDialog': 'SeedDialog / SeedAlertDialog / showSeedDialog',
    'BottomSheet / showModalBottomSheet':
        'SeedBottomSheet / SeedMenuSheet / showSeedBottomSheet',
    'Chip / FilterChip / ActionChip': 'SeedChip',
    'CircularProgressIndicator': 'SeedProgressCircle',
    'LinearProgressIndicator': 'LinearProgressIndicator (withSeedDesign theme)',
    'SnackBar / ScaffoldMessenger': 'SeedSnackbar / showSeedSnackbar',
    'Divider': 'SeedDivider',
    'ListTile': 'SeedListItem',
    'Tooltip': 'SeedHelpBubbleTooltip',
    'Slider': 'SeedSlider',
    'ExpansionTile': 'SeedAccordionItem',
    'Badge': 'SeedBadge / SeedNotificationBadge',
    'Banner': 'SeedPageBanner',
    'CircleAvatar': 'SeedAvatar',
  };

  /// Typography mapping from Material 3 TextTheme to SEED Typography tokens.
  static const Map<String, String> typographyMapping = {
    'displayLarge': 'SeedTypography.t13Bold (40pt)',
    'displayMedium': 'SeedTypography.t12Bold (32pt)',
    'displaySmall': 'SeedTypography.t11Bold (28pt)',
    'headlineLarge': 'SeedTypography.t10Bold (26pt)',
    'headlineMedium': 'SeedTypography.t9Bold (24pt)',
    'headlineSmall': 'SeedTypography.t8Bold (22pt)',
    'titleLarge': 'SeedTypography.t7Bold (20pt)',
    'titleMedium': 'SeedTypography.t6Bold (18pt)',
    'titleSmall': 'SeedTypography.t5Bold (16pt)',
    'bodyLarge': 'SeedTypography.t5Regular (16pt)',
    'bodyMedium': 'SeedTypography.t4Regular (14pt)',
    'bodySmall': 'SeedTypography.t3Regular (13pt)',
    'labelLarge': 'SeedTypography.t4Bold (14pt)',
    'labelMedium': 'SeedTypography.t3Bold (13pt)',
    'labelSmall': 'SeedTypography.t2Bold (12pt)',
  };
}
