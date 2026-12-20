import '../../localization/seed_localizations.dart';

import 'package:material_ui/material_ui.dart';

import '../../foundations/colors/seed_color_scheme.dart';
import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../theme/seed_theme.dart';
import '../banner/seed_banner_feedback.dart';

/// Tone options for [SeedCallout].
enum SeedCalloutTone {
  /// Neutral guidance.
  neutral,

  /// Informational tip.
  informative,

  /// Caution or warning.
  warning,

  /// Error or critical alert.
  critical,

  /// Positive or successful outcome.
  positive,

  /// Gradient AI or special guidance.
  magic,
}

/// Callout component of SEED Design System.
///
/// Delivers important announcements, tips, guidance, warnings, or magic AI alerts.
class SeedCallout extends StatefulWidget {
  /// Optional bold lead-in text.
  final String? title;

  /// Required callout body text.
  final String description;

  /// Optional inline text action, shown only when [onTap] is null.
  final String? linkText;

  /// Optional destination exposed to accessibility services for [linkText].
  ///
  /// When omitted, the inline action has button semantics. Provide [onLinkTap]
  /// to handle activation and open the destination.
  final Uri? linkUrl;

  /// Action for [linkText] when the callout surface is not actionable.
  final VoidCallback? onLinkTap;

  /// Taps on the whole callout; makes its surface interactive when supplied.
  final VoidCallback? onTap;

  /// Runs when the user activates the close button.
  final VoidCallback? onDismiss;

  /// Controls the close button independently. Null shows it when [onDismiss]
  /// is supplied, preserving the convenience behavior.
  final bool? showCloseButton;

  /// Decorative 16dp icon overriding the default tone-based icon.
  final Widget? prefixIcon;

  /// Semantic color treatment, default [SeedCalloutTone.neutral].
  final SeedCalloutTone tone;

  /// Whether an inline link is underlined (true by default).
  final bool underlineLink;

  /// Displays a tone-based icon when true; also shown if [prefixIcon] is set.
  final bool showIcon;

  /// Controls visibility externally when non-null.
  final bool? open;

  /// Initial visibility when [open] is not supplied.
  final bool defaultOpen;

  /// Creates a compact notification or guidance callout.
  ///
  /// [description] is required. When [open] is non-null, the parent controls
  /// visibility and must update it after [onDismiss]; otherwise the widget
  /// starts at [defaultOpen] and dismisses itself. Use [showCloseButton] to
  /// include a close button on an uncontrolled callout without a callback.
  const SeedCallout({
    super.key,
    this.title,
    required this.description,
    this.linkText,
    this.linkUrl,
    this.onLinkTap,
    this.onTap,
    this.onDismiss,
    this.showCloseButton,
    this.prefixIcon,
    this.tone = SeedCalloutTone.neutral,
    this.underlineLink = true,
    this.showIcon = false,
    this.open,
    this.defaultOpen = true,
  });

  @override
  State<SeedCallout> createState() => _SeedCalloutState();
}

class _SeedCalloutState extends State<SeedCallout> {
  late bool _open = widget.defaultOpen;

  void _dismiss() {
    if (widget.open == null) setState(() => _open = false);
    widget.onDismiss?.call();
  }

  bool get _isActionable => widget.onTap != null;

  @override
  Widget build(BuildContext context) {
    if (!(widget.open ?? _open)) return const SizedBox.shrink();
    final SeedCallout(
      :title,
      :description,
      :linkText,
      :linkUrl,
      :onLinkTap,
      :onTap,
      :prefixIcon,
      :tone,
      :underlineLink,
      :showIcon,
    ) = widget;
    final showClose = widget.showCloseButton ?? (widget.onDismiss != null);
    final colors = context.seedColor;
    final typography = context.seedTypography;

    final (bgColor, fgColor, iconColor) = _resolveColors(colors, tone);

    Widget content(bool isPressed) => Container(
      constraints: const BoxConstraints(minHeight: 50),
      decoration: BoxDecoration(
        color: isPressed
            ? switch (tone) {
                SeedCalloutTone.neutral => colors.bg.neutralWeakPressed,
                SeedCalloutTone.informative => colors.bg.informativeWeakPressed,
                SeedCalloutTone.positive => colors.bg.positiveWeakPressed,
                SeedCalloutTone.warning => colors.bg.warningWeakPressed,
                SeedCalloutTone.critical => colors.bg.criticalWeakPressed,
                SeedCalloutTone.magic => bgColor,
              }
            : bgColor,
        gradient: tone == SeedCalloutTone.magic
            ? seedMagicBackground(pressed: isPressed, isDark: colors.isDark)
            : null,
        borderRadius: SeedBorderRadius.r2_5,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.all(SeedDimension.x3_5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (showIcon || prefixIcon != null) ...[
                  IconTheme(
                    data: IconThemeData(color: iconColor, size: 16.0),
                    child: ExcludeSemantics(
                      child: SizedBox.square(
                        dimension: SeedDimension.x4,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: prefixIcon ?? _defaultIcon(tone, iconColor),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: SeedDimension.x3),
                ],
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        if (title != null)
                          TextSpan(
                            text: '$title  ',
                            style: typography.t4Bold.copyWith(color: fgColor),
                          ),
                        TextSpan(text: description),
                        if (linkText != null && !_isActionable) ...[
                          const TextSpan(text: '  '),
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: SeedPressable(
                              enableScale: false,
                              paintFocusRing: false,
                              semanticsLabel: linkText,
                              semanticsLinkUrl: linkUrl,
                              semanticButton: linkUrl == null,
                              onTap: onLinkTap,
                              builder: (context, _) => seedBannerFocusRing(
                                context,
                                radius: SeedBorderRadius.r1,
                                inside: false,
                                child: Text(
                                  linkText,
                                  // The paragraph's WidgetSpan scales this child.
                                  textScaler: TextScaler.noScaling,
                                  style: typography.t4Regular.copyWith(
                                    color: fgColor,
                                    decoration: underlineLink
                                        ? TextDecoration.underline
                                        : TextDecoration.none,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    style: typography.t4Regular.copyWith(color: fgColor),
                  ),
                ),
                if (showClose)
                  // The 40px target occupies 16px plus the 12px root gap.
                  const SizedBox(width: 28)
                else if (_isActionable) ...[
                  const SizedBox(width: SeedDimension.x3),
                  Icon(Icons.chevron_right_rounded, size: 16.0, color: fgColor),
                ],
              ],
            ),
          ),
          if (showClose)
            PositionedDirectional(
              end: 2,
              top: 0,
              bottom: 0,
              child: Center(
                child: SeedPressable(
                  semanticsLabel: SeedLocalizations.label(
                    context,
                    SeedLabel.close,
                  ),
                  behavior: HitTestBehavior.opaque,
                  paintFocusRing: false,
                  onTap: widget.open == null || widget.onDismiss != null
                      ? _dismiss
                      : null,
                  builder: (context, isClosePressed) => seedBannerFocusRing(
                    context,
                    radius: SeedBorderRadius.r2,
                    inside: false,
                    child: AnimatedContainer(
                      duration: SeedDuration.colorTransition,
                      curve: SeedCurves.easing,
                      width: SeedDimension.x10,
                      height: SeedDimension.x10,
                      decoration: BoxDecoration(
                        color: isClosePressed
                            ? colors.bg.transparentPressed
                            : colors.bg.transparent,
                        borderRadius: SeedBorderRadius.r2,
                      ),
                      child: Center(
                        child: Icon(
                          Icons.close_rounded,
                          size: SeedDimension.x4,
                          color: fgColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    if (_isActionable) {
      return SeedPressable(
        onTap: onTap,
        paintFocusRing: false,
        builder: (context, isPressed) => seedBannerFocusRing(
          context,
          radius: SeedBorderRadius.r2_5,
          inside: false,
          child: content(isPressed),
        ),
      );
    }

    return content(false);
  }

  Widget _defaultIcon(SeedCalloutTone tone, Color color) {
    IconData iconData;
    switch (tone) {
      case SeedCalloutTone.neutral:
        iconData = Icons.info_rounded;
        break;
      case SeedCalloutTone.informative:
        iconData = Icons.info_rounded;
        break;
      case SeedCalloutTone.warning:
        iconData = Icons.warning_rounded;
        break;
      case SeedCalloutTone.critical:
        iconData = Icons.error_rounded;
        break;
      case SeedCalloutTone.positive:
        iconData = Icons.check_circle_rounded;
        break;
      case SeedCalloutTone.magic:
        iconData = Icons.auto_awesome_rounded;
        break;
    }
    return Icon(iconData, color: color, size: 16.0);
  }

  (Color bg, Color fg, Color icon) _resolveColors(
    SeedColorScheme colors,
    SeedCalloutTone tone,
  ) {
    switch (tone) {
      case SeedCalloutTone.neutral:
        return (colors.bg.neutralWeak, colors.fg.neutral, colors.fg.neutral);
      case SeedCalloutTone.informative:
        return (
          colors.bg.informativeWeak,
          colors.fg.informativeContrast,
          colors.fg.informativeContrast,
        );
      case SeedCalloutTone.warning:
        return (
          colors.bg.warningWeak,
          colors.fg.warningContrast,
          colors.fg.warningContrast,
        );
      case SeedCalloutTone.critical:
        return (
          colors.bg.criticalWeak,
          colors.fg.criticalContrast,
          colors.fg.criticalContrast,
        );
      case SeedCalloutTone.positive:
        return (
          colors.bg.positiveWeak,
          colors.fg.positiveContrast,
          colors.fg.positiveContrast,
        );
      case SeedCalloutTone.magic:
        return (colors.bg.magicWeak, colors.fg.neutral, colors.fg.neutral);
    }
  }
}
