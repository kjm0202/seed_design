import 'package:material_ui/material_ui.dart';

import '../../foundations/colors/seed_palette.dart';
import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../foundations/feedback/seed_control.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../localization/seed_localizations.dart';
import '../../localization/seed_number_format.dart';
import '../../theme/seed_theme.dart';
import '../feedback/seed_progress_circle.dart';

/// Size options for [SeedReactionButton].
enum SeedReactionButtonSize {
  /// Compact 32 px reaction button.
  xsmall,

  /// Standard 36 px reaction button.
  small;

  /// Minimum height in logical pixels.
  double get height => this == SeedReactionButtonSize.xsmall ? 32.0 : 36.0;

  /// Leading icon size (18 logical pixels in either size).
  double get iconSize => 18.0;
}

/// Reaction button component of SEED Design System.
///
/// Used for expressing emotional feedback (like, interest) with count and active state.
class SeedReactionButton extends StatefulWidget {
  final bool? _isReacted;

  /// Initial state when [isReacted] is omitted.
  @Deprecated('Use defaultPressed instead.')
  final bool defaultIsReacted;

  /// The supplied controlled value, or the initial uncontrolled value.
  @Deprecated('Use pressed instead.')
  bool get isReacted => _isReacted ?? defaultIsReacted;

  /// Reaction count. The default display uses localized digits for values
  /// above zero, or at any count when it is the only visible content.
  /// The accessible value always uses localized digits.
  final int count;

  /// Builds the displayed count with the raw [count], including zero.
  ///
  /// The child inherits the button's count text style. The button exposes
  /// [count] as its accessible value.
  final Widget Function(int count)? countBuilder;

  /// Optional text preceding the reaction count.
  final String? label;

  /// Legacy reaction callback; prefer [onPressedChange].
  @Deprecated('Use onPressedChange instead.')
  final ValueChanged<bool>? onReactedChanged;

  /// Controlled reaction state, or null for internally managed state.
  bool? get pressed => _isReacted;

  /// Initial reaction state for internally managed mode (default false).
  bool get defaultPressed => defaultIsReacted;

  /// Called with the proposed next pressed state after activation.
  ValueChanged<bool>? get onPressedChange => onReactedChanged;

  /// Leading icon; defaults to the filled or outlined heart by state.
  final Widget? prefixIcon;

  /// Set to false to omit both the icon (including the default heart) and its gap.
  final bool showPrefixIcon;

  /// Button height preset, defaulting to [SeedReactionButtonSize.small].
  final SeedReactionButtonSize size;

  /// Shows a progress indicator in place of content.
  final bool loading;

  /// Blocks activation during loading when true (the default).
  final bool disableOnLoading;

  /// Whether the button accepts user input; defaults to true.
  final bool enabled;
  final String? _semanticsLabel;

  /// Configured accessible name, defaulting to '관심'.
  /// The rendered name also falls back to the visible label or localization.
  String get semanticsLabel => _semanticsLabel ?? '관심';

  /// Creates a reaction control equivalent to React `ReactionButton`.
  ///
  /// [pressed]/[defaultPressed]/[onPressedChange] are the preferred toggle API.
  /// [isReacted], [defaultIsReacted], and [onReactedChanged] are legacy aliases;
  /// each alias pair is mutually exclusive. Uncontrolled state starts from
  /// [defaultPressed] and changes on taps; controlled state changes only when
  /// the parent supplies a new [pressed] value.
  const SeedReactionButton({
    super.key,
    bool? pressed,
    @Deprecated('Use pressed instead.') bool? isReacted,
    bool? defaultPressed,
    @Deprecated('Use defaultPressed instead.') bool? defaultIsReacted,
    this.count = 0,
    this.countBuilder,
    this.label,
    ValueChanged<bool>? onPressedChange,
    @Deprecated('Use onPressedChange instead.')
    ValueChanged<bool>? onReactedChanged,
    this.prefixIcon,
    this.showPrefixIcon = true,
    this.size = SeedReactionButtonSize.small,
    this.loading = false,
    this.disableOnLoading = true,
    this.enabled = true,
    String? semanticsLabel,
    // Keep the public constructor parameter and non-nullable getter compatible.
    // ignore: prefer_initializing_formals
    // Preserve the public named parameter and getter.
    // ignore: prefer_initializing_formals
  }) : _semanticsLabel = semanticsLabel,
       _isReacted = pressed ?? isReacted,
       defaultIsReacted = defaultPressed ?? defaultIsReacted ?? false,
       onReactedChanged = onPressedChange ?? onReactedChanged,
       assert(pressed == null || isReacted == null),
       assert(defaultPressed == null || defaultIsReacted == null),
       assert(onPressedChange == null || onReactedChanged == null);

  @override
  State<SeedReactionButton> createState() => _SeedReactionButtonState();

  Widget _build(BuildContext context, bool isReacted, VoidCallback toggle) {
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final canToggle =
        enabled &&
        SeedControlScope.enabledOf(context) &&
        (pressed == null || onPressedChange != null);
    final hasBorder = canToggle || (loading && isReacted);

    final Color bgColor = loading
        ? (isReacted
              ? colors.bg.transparentPressed
              : colors.bg.neutralWeakPressed)
        : (!canToggle ? colors.bg.disabled : colors.bg.transparent);

    final progressColor = isReacted ? colors.fg.brand : colors.fg.neutral;
    final fgColor = canToggle ? progressColor : colors.fg.disabled;

    final TextStyle labelStyle = typography.t3Medium.copyWith(color: fgColor);
    final countText = localizeSeedNumber(context, count.toString());
    final hasLabel = label?.trim().isNotEmpty == true;
    final builder = countBuilder;
    final Widget? countContent;
    if (builder != null || count > 0 || (!showPrefixIcon && !hasLabel)) {
      final countStyle = typography.t3Bold.copyWith(color: fgColor);
      countContent = builder == null
          ? Text(countText, style: countStyle)
          : DefaultTextStyle.merge(style: countStyle, child: builder(count));
    } else {
      countContent = null;
    }

    return SeedPressable(
      enabled: canToggle && (!disableOnLoading || !loading),
      focusBorderRadius: SeedBorderRadius.full,
      toggled: isReacted,
      // React names the button by its visible text; the localized fallback
      // only covers a count-only button.
      semanticsLabel:
          _semanticsLabel ??
          (hasLabel
              ? label
              : SeedLocalizations.label(context, SeedLabel.interest)),
      semanticsValue: loading ? '$countText, loading...' : countText,
      onTap: toggle,
      builder: (context, isPressed) => AnimatedContainer(
        duration: SeedDuration.colorTransition,
        curve: SeedCurves.easing,
        constraints: BoxConstraints(minHeight: size.height),
        // React's stroke is an inset shadow, so the size never depends on it.
        padding:
            EdgeInsets.symmetric(
              horizontal: size == SeedReactionButtonSize.xsmall
                  ? SeedDimension.x3
                  : SeedDimension.x3_5,
              vertical: size == SeedReactionButtonSize.xsmall
                  ? SeedDimension.x1_5
                  : SeedDimension.x2,
            ) -
            (hasBorder ? const EdgeInsets.all(1) : EdgeInsets.zero),
        decoration: BoxDecoration(
          color: !loading && canToggle && isPressed
              ? colors.bg.transparentPressed
              : bgColor,
          borderRadius: SeedBorderRadius.full,
          border: hasBorder
              ? Border.all(
                  color: isReacted
                      ? colors.stroke.brandWeak
                      : colors.stroke.neutralWeak,
                )
              : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Reserve the spinner footprint even for a single narrow digit.
            if (!showPrefixIcon) const SizedBox.square(dimension: 14),
            Visibility(
              visible: !loading,
              maintainSize: true,
              maintainState: true,
              maintainAnimation: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (showPrefixIcon)
                    IconTheme(
                      data: IconThemeData(size: size.iconSize, color: fgColor),
                      child:
                          prefixIcon ??
                          Icon(
                            isReacted
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: size.iconSize,
                            color: fgColor,
                          ),
                    ),
                  if (hasLabel || countContent != null) ...[
                    if (showPrefixIcon) const SizedBox(width: SeedDimension.x1),
                    Flexible(
                      // Keep the count in view when the two text slots no
                      // longer fit side by side at the current text scale.
                      child: Wrap(
                        spacing: SeedDimension.x1,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (hasLabel)
                            Text(
                              label!,
                              style: labelStyle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ?countContent,
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (loading)
              Positioned.fill(
                child: Center(
                  child: SeedProgressCircle(
                    size: 14,
                    strokeWidth: 2,
                    color: progressColor,
                    trackColor: isReacted
                        ? (colors.isDark
                              ? SeedPalette.carrot200Dark
                              : SeedPalette.carrot200Light)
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

class _SeedReactionButtonState extends State<SeedReactionButton> {
  late bool _isReacted = widget.defaultIsReacted;

  void _toggle() {
    if (!widget.enabled || (widget.loading && widget.disableOnLoading)) return;
    final next = !(widget._isReacted ?? _isReacted);
    if (widget._isReacted == null) setState(() => _isReacted = next);
    widget.onReactedChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) =>
      widget._build(context, widget._isReacted ?? _isReacted, _toggle);
}
