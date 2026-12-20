import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../foundations/colors/seed_color_scheme.dart';
import '../../foundations/colors/seed_palette.dart';
import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/feedback/seed_control.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../theme/seed_theme.dart';
import '../feedback/seed_progress_circle.dart';

/// Variant options for [SeedButton].
enum SeedButtonVariant {
  /// Prominent brand-filled action.
  brandSolid,

  /// Strong neutral-filled action.
  neutralSolid,

  /// Subtle neutral-filled action.
  neutralWeak,

  /// Brand foreground over a transparent outlined surface.
  brandOutline,

  /// Neutral foreground over a transparent outlined surface.
  neutralOutline,

  /// Destructive or critical filled action.
  criticalSolid,

  /// Transparent text/icon action without a resting fill.
  ghost,
}

/// Size options for [SeedButton].
enum SeedButtonSize {
  /// Compact 32 px button.
  xsmall,

  /// Small 36 px button.
  small,

  /// Medium 40 px button, the default.
  medium,

  /// Large 52 px button.
  large;

  /// Minimum button height for this size preset.
  double get height {
    switch (this) {
      case SeedButtonSize.xsmall:
        return 32.0;
      case SeedButtonSize.small:
        return 36.0;
      case SeedButtonSize.medium:
        return 40.0;
      case SeedButtonSize.large:
        return 52.0;
    }
  }

  /// Icon size for icon-only buttons as defined by SEED Design.
  double get iconOnlySize {
    switch (this) {
      case SeedButtonSize.xsmall:
        return 14.0;
      case SeedButtonSize.small:
        return 16.0;
      case SeedButtonSize.medium:
        return 18.0;
      case SeedButtonSize.large:
        return 22.0;
    }
  }

  /// Icon size for buttons with text as defined by SEED Design Rootage.
  double get withTextIconSize {
    switch (this) {
      case SeedButtonSize.xsmall:
        return 14.0;
      case SeedButtonSize.small:
        return 14.0;
      case SeedButtonSize.medium:
        return 16.0;
      case SeedButtonSize.large:
        return 22.0;
    }
  }

  /// Default icon size (defaults to [iconOnlySize] for backward compatibility).
  double get iconSize => iconOnlySize;

  /// Text-button content insets for the selected preset.
  EdgeInsets get padding {
    switch (this) {
      case SeedButtonSize.xsmall:
        return const EdgeInsets.symmetric(horizontal: 14.0, vertical: 6.0);
      case SeedButtonSize.small:
        return const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0);
      case SeedButtonSize.medium:
        return const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0);
      case SeedButtonSize.large:
        return const EdgeInsets.symmetric(horizontal: 20.0, vertical: 14.0);
    }
  }

  /// Corner radius for the preset; extra-small buttons use a pill radius.
  BorderRadius get borderRadius {
    switch (this) {
      case SeedButtonSize.xsmall:
        return SeedBorderRadius.full;
      case SeedButtonSize.small:
        return SeedBorderRadius.r2;
      case SeedButtonSize.medium:
        return SeedBorderRadius.r2;
      case SeedButtonSize.large:
        return SeedBorderRadius.r3;
    }
  }
}

/// Action Button component of SEED Design System.
///
/// Supports all 7 standard variants, 4 sizes, prefix/suffix icons,
/// loading state, and native SEED physical scale feedback.
class SeedButton extends StatelessWidget {
  /// Text displayed on the button; an icon is required when null.
  final String? label;

  /// Standalone icon for icon-only presentation when [label] is null.
  final Widget? icon;

  /// Leading icon used alongside text.
  final Widget? prefixIcon;

  /// Trailing icon used alongside text.
  final Widget? suffixIcon;

  /// Activation callback; null makes the button noninteractive.
  final VoidCallback? onPressed;

  /// Visual recipe, defaulting to [SeedButtonVariant.brandSolid].
  final SeedButtonVariant variant;

  /// Size recipe, defaulting to [SeedButtonSize.medium].
  final SeedButtonSize size;

  /// Expands a text button to its parent's available width (default false).
  final bool isFullWidth;

  /// Replaces content with a spinner while retaining the button dimensions.
  final bool loading;

  /// Explicit interaction flag; false disables pressing.
  final bool enabled;

  /// Prevents presses during [loading] when true (the default).
  final bool disableOnLoading;

  /// Extends the surface past the layout by the horizontal padding, so the
  /// content aligns with its surroundings (React's `bleedX="asPadding"`).
  final bool bleed;

  /// Offsets the vertical padding like React's `bleedY="asPadding"`.
  /// Defaults to false and is independent of horizontal [bleed].
  final bool bleedY;

  /// Label and icon color. Applies only to [SeedButtonVariant.ghost], as in React.
  final Color? textColor;

  /// Label weight. Applies only to [SeedButtonVariant.ghost], as in React.
  final FontWeight? fontWeight;

  /// Accessible name override; defaults to [label] if available.
  final String? semanticsLabel;

  /// Optional externally managed keyboard focus node.
  final FocusNode? focusNode;

  /// Requests initial keyboard focus when true (default false).
  final bool autofocus;

  /// Creates a SEED action button.
  ///
  /// Supply [label] or [icon]; [prefixIcon] and [suffixIcon] surround text.
  /// [onPressed] is required but may be null for a disabled action. The
  /// Flutter-only [focusNode] and [autofocus] control keyboard focus.
  const SeedButton({
    super.key,
    this.label,
    this.icon,
    this.prefixIcon,
    this.suffixIcon,
    required this.onPressed,
    this.variant = SeedButtonVariant.brandSolid,
    this.size = SeedButtonSize.medium,
    this.isFullWidth = false,
    this.loading = false,
    this.enabled = true,
    this.disableOnLoading = true,
    this.bleed = false,
    this.bleedY = false,
    this.textColor,
    this.fontWeight,
    this.semanticsLabel,
    this.focusNode,
    this.autofocus = false,
  }) : assert(
         label != null || icon != null,
         'Either label or icon must be specified.',
       );

  /// Creates a square icon-only button with dimensions from [size].
  ///
  /// An explicit [semanticsLabel] should identify the icon's action.
  /// This constructor fixes [label], [prefixIcon], and [suffixIcon] to null.
  const SeedButton.iconOnly({
    super.key,
    required Widget this.icon,
    required this.onPressed,
    this.variant = SeedButtonVariant.brandSolid,
    this.size = SeedButtonSize.medium,
    this.loading = false,
    this.enabled = true,
    this.disableOnLoading = true,
    this.bleed = false,
    this.bleedY = false,
    this.textColor,
    this.fontWeight,
    this.semanticsLabel,
    this.focusNode,
    this.autofocus = false,
  }) : label = null,
       prefixIcon = null,
       suffixIcon = null,
       isFullWidth = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final scopeEnabled = enabled && SeedControlScope.enabledOf(context);
    final actionEnabled = scopeEnabled && onPressed != null;
    final effectiveEnabled = actionEnabled && (!disableOnLoading || !loading);

    TextStyle textStyle;
    switch (size) {
      case SeedButtonSize.xsmall:
        textStyle = typography.t3Bold;
        break;
      case SeedButtonSize.small:
        textStyle = typography.t4Bold;
        break;
      case SeedButtonSize.medium:
        textStyle = typography.t4Bold;
        break;
      case SeedButtonSize.large:
        textStyle = typography.t6Bold;
        break;
    }

    final isGhost = variant == SeedButtonVariant.ghost;
    if (isGhost && fontWeight != null) {
      textStyle = textStyle.copyWith(fontWeight: fontWeight);
    }

    final button = SeedPressable(
      enabled: effectiveEnabled,
      disabledMouseCursor: SystemMouseCursors.forbidden,
      semanticsLabel: semanticsLabel ?? label,
      semanticsValue: loading && (semanticsLabel ?? label) != null
          ? 'loading...'
          : null,
      focusNode: focusNode,
      autofocus: autofocus,
      focusBorderRadius: size.borderRadius,
      onTap: effectiveEnabled ? onPressed : null,
      builder: (context, isPressed) {
        final (bgColor, fgColor, strokeColor) = _resolveColors(
          colors: colors,
          isPressed: loading
              ? variant != SeedButtonVariant.brandOutline &&
                    variant != SeedButtonVariant.neutralOutline
              : isPressed,
          enabled: actionEnabled || (scopeEnabled && loading && !isGhost),
        );

        final effectiveFg = isGhost && actionEnabled
            ? textColor ?? fgColor
            : fgColor;
        final isIconOnly = icon != null && label == null;
        final normalContent = _buildContent(effectiveFg, textStyle);
        final content = Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Visibility(
              visible: !loading,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: normalContent,
            ),
            if (loading)
              Positioned.fill(
                child: OverflowBox(
                  minWidth: 0,
                  minHeight: 0,
                  maxWidth: double.infinity,
                  maxHeight: double.infinity,
                  child: SeedProgressCircle(
                    size: switch (size) {
                      SeedButtonSize.xsmall || SeedButtonSize.small => 14,
                      SeedButtonSize.medium => 16,
                      SeedButtonSize.large => 18,
                    },
                    strokeWidth: 2,
                    // The recipe supplies the range independently of disabled text.
                    color: switch (variant) {
                      SeedButtonVariant.brandSolid => colors.fg.onBrandSolid,
                      SeedButtonVariant.neutralSolid =>
                        colors.fg.onNeutralSolid,
                      SeedButtonVariant.criticalSolid =>
                        colors.fg.onCriticalSolid,
                      SeedButtonVariant.brandOutline => colors.bg.brandSolid,
                      _ => colors.fg.neutral,
                    },
                    trackColor: switch (variant) {
                      SeedButtonVariant.brandSolid ||
                      SeedButtonVariant.neutralSolid ||
                      SeedButtonVariant.criticalSolid =>
                        SeedPalette.staticWhiteAlpha300,
                      SeedButtonVariant.brandOutline =>
                        colors.isDark
                            ? SeedPalette.carrot200Dark
                            : SeedPalette.carrot200Light,
                      _ =>
                        colors.isDark
                            ? SeedPalette.gray500Dark
                            : SeedPalette.gray500Light,
                    },
                  ),
                ),
              ),
          ],
        );

        final container = AnimatedContainer(
          duration: SeedDuration.colorTransition,
          curve: SeedCurves.easing,
          constraints: BoxConstraints(minHeight: size.height),
          padding: isIconOnly
              ? EdgeInsets.zero
              : size.padding -
                    (strokeColor != null
                        ? const EdgeInsets.symmetric(vertical: 1)
                        : EdgeInsets.zero),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: size.borderRadius,
            border: strokeColor != null ? Border.all(color: strokeColor) : null,
          ),
          child: isIconOnly ? Center(child: content) : content,
        );

        final surface = isIconOnly
            ? SizedBox.square(dimension: size.height, child: container)
            : container;
        if (isFullWidth) {
          return SizedBox(width: double.infinity, child: surface);
        }

        return surface;
      },
    );
    if (!bleed && !bleedY) return button;
    // Icon-only insets are equal on both axes. Minimum width can leave
    // additional space that is not part of the recipe padding.
    final padding = size.padding;
    return _SeedButtonBleed(
      amount: Offset(
        bleed ? (label == null ? padding.top : padding.left) : 0,
        bleedY ? padding.top : 0,
      ),
      child: button,
    );
  }

  Widget _buildContent(Color fgColor, TextStyle textStyle) {
    final effectiveStyle = textStyle.copyWith(color: fgColor);

    if (icon != null && label == null) {
      return IconTheme(
        data: IconThemeData(color: fgColor, size: size.iconOnlySize),
        child: icon!,
      );
    }

    final iconSize = size.withTextIconSize;

    return Row(
      mainAxisSize: isFullWidth ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (prefixIcon != null) ...[
          IconTheme(
            data: IconThemeData(color: fgColor, size: iconSize),
            child: prefixIcon!,
          ),
          SizedBox(
            width: size == SeedButtonSize.large
                ? SeedDimension.x2
                : size == SeedButtonSize.medium
                ? SeedDimension.x1_5
                : SeedDimension.x1,
          ),
        ],
        if (label != null)
          Flexible(
            child: Text(
              label!,
              style: effectiveStyle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        if (suffixIcon != null) ...[
          SizedBox(
            width: size == SeedButtonSize.large
                ? SeedDimension.x2
                : size == SeedButtonSize.medium
                ? SeedDimension.x1_5
                : SeedDimension.x1,
          ),
          IconTheme(
            data: IconThemeData(color: fgColor, size: iconSize),
            child: suffixIcon!,
          ),
        ],
      ],
    );
  }

  (Color bg, Color fg, Color? stroke) _resolveColors({
    required SeedColorScheme colors,
    required bool isPressed,
    required bool enabled,
  }) {
    if (!enabled) {
      // Each recipe's later [data-loading] rule overrides only its background;
      // disabled foreground, stroke and interaction guards still apply.
      final loadingBackground = switch (variant) {
        SeedButtonVariant.brandSolid => colors.bg.brandSolidPressed,
        SeedButtonVariant.neutralSolid => colors.bg.neutralSolidPressed,
        SeedButtonVariant.neutralWeak => colors.bg.neutralWeakPressed,
        SeedButtonVariant.criticalSolid => colors.bg.criticalSolidPressed,
        SeedButtonVariant.brandOutline ||
        SeedButtonVariant.neutralOutline => colors.bg.transparent,
        SeedButtonVariant.ghost => colors.bg.transparentPressed,
      };
      return (
        loading
            ? loadingBackground
            : variant == SeedButtonVariant.brandOutline ||
                  variant == SeedButtonVariant.neutralOutline ||
                  variant == SeedButtonVariant.ghost
            ? colors.bg.transparent
            : colors.bg.disabled,
        colors.fg.disabled,
        variant == SeedButtonVariant.brandOutline ||
                variant == SeedButtonVariant.neutralOutline
            ? colors.stroke.neutralWeak
            : null,
      );
    }

    switch (variant) {
      case SeedButtonVariant.brandSolid:
        return (
          isPressed ? colors.bg.brandSolidPressed : colors.bg.brandSolid,
          colors.fg.onBrandSolid,
          null,
        );
      case SeedButtonVariant.neutralSolid:
        return (
          isPressed ? colors.bg.neutralSolidPressed : colors.bg.neutralSolid,
          colors.fg.onNeutralSolid,
          null,
        );
      case SeedButtonVariant.neutralWeak:
        return (
          isPressed ? colors.bg.neutralWeakPressed : colors.bg.neutralWeak,
          colors.fg.neutral,
          null,
        );
      case SeedButtonVariant.brandOutline:
        return (
          isPressed ? colors.bg.transparentPressed : colors.bg.transparent,
          colors.fg.brand,
          colors.stroke.neutralWeak,
        );
      case SeedButtonVariant.neutralOutline:
        return (
          isPressed ? colors.bg.transparentPressed : colors.bg.transparent,
          colors.fg.neutral,
          colors.stroke.neutralWeak,
        );
      case SeedButtonVariant.criticalSolid:
        return (
          isPressed ? colors.bg.criticalSolidPressed : colors.bg.criticalSolid,
          colors.fg.onCriticalSolid,
          null,
        );
      case SeedButtonVariant.ghost:
        return (
          isPressed ? colors.bg.transparentPressed : colors.bg.transparent,
          colors.fg.neutral,
          null,
        );
    }
  }
}

/// Lays out with [amount] removed on each side while
/// painting and hit-testing it at full size, like a CSS negative margin.
class _SeedButtonBleed extends SingleChildRenderObjectWidget {
  const _SeedButtonBleed({required this.amount, required super.child});
  final Offset amount;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSeedButtonBleed(amount);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderSeedButtonBleed).amount = amount;
  }
}

class _RenderSeedButtonBleed extends RenderShiftedBox {
  _RenderSeedButtonBleed(this._amount) : super(null);
  Offset _amount;

  set amount(Offset value) {
    if (_amount == value) return;
    _amount = value;
    markNeedsLayout();
  }

  BoxConstraints _childConstraints(BoxConstraints constraints) =>
      constraints.copyWith(
        minWidth: constraints.minWidth + _amount.dx * 2,
        maxWidth: constraints.maxWidth + _amount.dx * 2,
        minHeight: constraints.minHeight + _amount.dy * 2,
        maxHeight: constraints.maxHeight + _amount.dy * 2,
      );

  @override
  double computeMinIntrinsicWidth(double height) =>
      (child?.getMinIntrinsicWidth(height + _amount.dy * 2) ?? 0) -
      _amount.dx * 2;
  @override
  double computeMaxIntrinsicWidth(double height) =>
      (child?.getMaxIntrinsicWidth(height + _amount.dy * 2) ?? 0) -
      _amount.dx * 2;
  @override
  double computeMinIntrinsicHeight(double width) =>
      (child?.getMinIntrinsicHeight(width + _amount.dx * 2) ?? 0) -
      _amount.dy * 2;
  @override
  double computeMaxIntrinsicHeight(double width) =>
      (child?.getMaxIntrinsicHeight(width + _amount.dx * 2) ?? 0) -
      _amount.dy * 2;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final childSize =
        child?.getDryLayout(_childConstraints(constraints)) ?? Size.zero;
    return constraints.constrain(
      Size(childSize.width - _amount.dx * 2, childSize.height - _amount.dy * 2),
    );
  }

  @override
  void performLayout() {
    child!.layout(_childConstraints(constraints), parentUsesSize: true);
    size = constraints.constrain(
      Size(
        child!.size.width - _amount.dx * 2,
        child!.size.height - _amount.dy * 2,
      ),
    );
    (child!.parentData! as BoxParentData).offset = -_amount;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      hitTestChildren(result, position: position);
}
