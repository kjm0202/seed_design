import 'package:material_ui/material_ui.dart';

import '../../foundations/colors/seed_palette.dart';
import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../theme/seed_theme.dart';
import '../feedback/seed_progress_circle.dart';

/// Style tone for [SeedContextualFloatingButton].
enum SeedContextualFloatingButtonTone {
  /// Opaque solid button surface.
  solid,

  /// Elevated floating layer surface.
  layer,
}

/// The official name of [SeedContextualFloatingButton]'s style prop.
typedef SeedContextualFloatingButtonVariant = SeedContextualFloatingButtonTone;

/// Contextual Floating Button component of SEED Design System.
///
/// A secondary floating button dynamically appearing above screen content
/// based on context (e.g. "새 글 5개 보기 ↑", "맨 위로").
class SeedContextualFloatingButton extends StatelessWidget {
  /// Leading symbol; required without [label] or [labelSpan].
  final Widget? icon;

  /// Optional action text; omit for an icon-only button.
  final String? label;

  /// Optional formatted caption. Overrides the visible [label], which remains
  /// the accessible name unless [semanticsLabel] is given. Without either
  /// string the span's plain text supplies the accessible name.
  final InlineSpan? labelSpan;

  /// Accessible name; required for an icon-only button.
  final String? semanticsLabel;

  /// Invoked on activation while [enabled], subject to [disableOnLoading].
  final VoidCallback onPressed;

  /// Visual treatment (solid by default), corresponding to React `variant`.
  final SeedContextualFloatingButtonVariant variant;

  /// Deprecated alias for [variant].
  @Deprecated('Use variant instead.')
  SeedContextualFloatingButtonTone get tone => variant;

  /// Uses brand foreground/background tokens where applicable (default false).
  final bool isBrand;

  /// Displays a spinner in place of the content.
  final bool loading;

  /// Blocks activation during loading when true (the default).
  final bool disableOnLoading;

  /// Whether user activation is allowed (true by default).
  final bool enabled;

  /// Creates a contextual action with an icon, label, or both.
  ///
  /// The deprecated [tone] constructor argument aliases [variant]; supplying
  /// both is invalid. Icon-only content requires [semanticsLabel].
  const SeedContextualFloatingButton({
    super.key,
    this.semanticsLabel,
    this.icon,
    this.label,
    this.labelSpan,
    required this.onPressed,
    SeedContextualFloatingButtonVariant? variant,
    @Deprecated('Use variant instead.') SeedContextualFloatingButtonTone? tone,
    this.isBrand = false,
    this.loading = false,
    this.disableOnLoading = true,
    this.enabled = true,
  }) : variant = variant ?? tone ?? SeedContextualFloatingButtonTone.solid,
       assert(variant == null || tone == null),
       assert(
         icon != null || label != null || labelSpan != null,
         'Must provide icon or label.',
       ),
       assert(
         label != null ||
             labelSpan != null ||
             (semanticsLabel != null && semanticsLabel != ''),
         'Icon-only buttons require a semanticsLabel.',
       );

  /// Creates a 44 px icon-only contextual button with an accessible label.
  /// The legacy [tone] parameter is an alias for [variant].
  const SeedContextualFloatingButton.iconOnly({
    super.key,
    required String this.semanticsLabel,
    required Widget this.icon,
    required this.onPressed,
    SeedContextualFloatingButtonVariant? variant,
    @Deprecated('Use variant instead.') SeedContextualFloatingButtonTone? tone,
    this.isBrand = false,
    this.loading = false,
    this.disableOnLoading = true,
    this.enabled = true,
  }) : variant = variant ?? tone ?? SeedContextualFloatingButtonTone.solid,
       assert(variant == null || tone == null),
       assert(semanticsLabel != ''),
       labelSpan = null,
       label = null;

  @override
  Widget build(BuildContext context) {
    final label = this.label ?? labelSpan?.toPlainText();
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final shadows = context.seedShadows;

    final isSolid = variant == SeedContextualFloatingButtonTone.solid;
    final progressColor = isSolid
        ? (isBrand ? colors.fg.onBrandSolid : colors.fg.onNeutralSolid)
        : (isBrand ? colors.fg.brand : colors.fg.neutral);
    final fgColor = enabled ? progressColor : colors.fg.disabled;

    Color bgColor;
    if (!enabled) {
      bgColor = colors.bg.disabled;
    } else if (isSolid) {
      bgColor = isBrand ? colors.bg.brandSolid : colors.bg.neutralSolid;
    } else {
      bgColor = colors.bg.layerFloating;
    }

    final TextStyle textStyle = typography.t4Medium.copyWith(color: fgColor);

    return SeedPressable(
      semanticsLabel: semanticsLabel ?? label,
      semanticsValue: loading ? 'loading...' : null,
      enabled: enabled && (!disableOnLoading || !loading),
      focusBorderRadius: SeedBorderRadius.full,
      onTap: onPressed,
      builder: (context, isPressed) => AnimatedContainer(
        duration: SeedDuration.colorTransition,
        curve: SeedCurves.easing,
        constraints: BoxConstraints(minHeight: label == null ? 44 : 36),

        padding: EdgeInsets.symmetric(
          horizontal: label == null ? 0 : SeedDimension.x3_5,
          vertical: label == null ? 0 : SeedDimension.x2,
        ),
        decoration: BoxDecoration(
          color: loading || (enabled && isPressed)
              ? (isSolid
                    ? (isBrand
                          ? colors.bg.brandSolidPressed
                          : colors.bg.neutralSolidPressed)
                    : colors.bg.layerFloatingPressed)
              : bgColor,
          borderRadius: SeedBorderRadius.full,
          boxShadow: shadows.s3,
        ),
        // React's LoadingIndicator hides the content in place and overlays the
        // spinner, so the button keeps its size.
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Visibility(
              visible: !loading,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: label == null
                  ? SizedBox.square(
                      dimension: 44,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: IconTheme(
                          data: IconThemeData(color: fgColor, size: 22),
                          child: icon!,
                        ),
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        if (icon != null)
                          IconTheme(
                            data: IconThemeData(color: fgColor, size: 16),
                            child: icon!,
                          ),
                        if (icon != null)
                          const SizedBox(width: SeedDimension.x1),
                        Flexible(
                          child: labelSpan == null
                              ? Text(label, style: textStyle)
                              : Text.rich(labelSpan!, style: textStyle),
                        ),
                      ],
                    ),
            ),
            if (loading)
              Positioned.fill(
                child: OverflowBox(
                  minWidth: 0,
                  minHeight: 0,
                  maxWidth: double.infinity,
                  maxHeight: double.infinity,
                  child: SeedProgressCircle(
                    size: 16.0,
                    strokeWidth: 2,
                    color: progressColor,
                    trackColor: isSolid
                        ? (colors.isDark
                              ? SeedPalette.gray700Dark
                              : SeedPalette.gray700Light)
                        : (colors.isDark
                              ? SeedPalette.gray500Dark
                              : SeedPalette.gray500Light),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
