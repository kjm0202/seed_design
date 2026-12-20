import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../foundations/colors/seed_color_scheme.dart';
import '../../foundations/colors/seed_palette.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../theme/seed_theme.dart';

/// Tone options for [SeedBadge].
enum SeedBadgeTone {
  /// Neutral status.
  neutral,

  /// Brand emphasis.
  brand,

  /// Informational status.
  informative,

  /// Successful status.
  positive,

  /// Cautionary status.
  warning,

  /// Error or danger status.
  critical,
}

/// Visual variant options for [SeedBadge].
enum SeedBadgeVariant {
  /// Opaque filled background.
  solid,

  /// Transparent fill with a stroke.
  outline,

  /// Muted tonal background.
  weak,
}

/// Size options for [SeedBadge].
enum SeedBadgeSize {
  /// 20 px high badge.
  medium,

  /// 24 px high badge.
  large;

  /// Minimum height for the size.
  double get height {
    switch (this) {
      case SeedBadgeSize.medium:
        return 20.0;
      case SeedBadgeSize.large:
        return 24.0;
    }
  }

  /// Prefix and action icon dimension for the size.
  double get iconSize {
    switch (this) {
      case SeedBadgeSize.medium:
        return 12.0;
      case SeedBadgeSize.large:
        return 14.0;
    }
  }

  /// Content padding for the size.
  EdgeInsets get padding {
    switch (this) {
      case SeedBadgeSize.medium:
        return const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2);
      case SeedBadgeSize.large:
        return const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4);
    }
  }

  /// Rounded corner shape for the size.
  BorderRadius get borderRadius {
    switch (this) {
      case SeedBadgeSize.medium:
        return SeedBorderRadius.r1;
      case SeedBadgeSize.large:
        return SeedBorderRadius.r1_5;
    }
  }
}

/// Badge component of SEED Design System.
///
/// Communicates entity attributes, categories, and concise states.
/// Supports prefix icons, label, and action buttons.
class SeedBadge extends StatelessWidget {
  /// Required short status or category text, truncated to one line.
  final String label;

  /// Optional leading icon, sized by [size].
  final Widget? prefix;

  /// Optional trailing action, typically a [SeedBadgeAction].
  final Widget? action;

  /// Semantic color intent; defaults to [SeedBadgeTone.neutral].
  final SeedBadgeTone tone;

  /// Fill treatment; defaults to [SeedBadgeVariant.solid].
  final SeedBadgeVariant variant;

  /// Badge dimension preset; defaults to [SeedBadgeSize.medium].
  final SeedBadgeSize size;

  /// Optional maximum width. The label ellipsizes, and under tighter bounds
  /// the action receives available content width before the prefix and gaps.
  final double? maxWidth;

  /// Creates a passive status badge with optional leading and action widgets.
  /// Use [SeedBadgeAction] to supply keyboard and screen-reader activation.
  const SeedBadge({
    super.key,
    required this.label,
    this.prefix,
    this.action,
    this.tone = SeedBadgeTone.neutral,
    this.variant = SeedBadgeVariant.solid,
    this.size = SeedBadgeSize.medium,
    this.maxWidth,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final typography = context.seedTypography;

    final TextStyle textStyle = size == SeedBadgeSize.medium
        ? (variant == SeedBadgeVariant.weak
              ? typography.t1Medium
              : typography.t1Bold)
        : (variant == SeedBadgeVariant.weak
              ? typography.t2Medium
              : typography.t2Bold);

    final (bgColor, fgColor, strokeColor) = _resolveColors(colors);
    final text = Text(
      label,
      style: textStyle.copyWith(color: fgColor),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    Widget content;
    if (prefix != null || action != null) {
      final iconSize = size.iconSize;
      Widget slot(Widget child) => IconTheme(
        data: IconThemeData(color: fgColor, size: iconSize),
        child: SizedBox.square(
          dimension: iconSize,
          // Keep custom widgets at the token width when the visible slot shrinks.
          child: OverflowBox(
            minWidth: iconSize,
            maxWidth: iconSize,
            child: child,
          ),
        ),
      );

      content = _SeedBadgeRow(
        iconSize: iconSize,
        hasPrefix: prefix != null,
        children: [
          if (prefix != null) slot(prefix!),
          Flexible(child: text),
          if (action != null)
            slot(_BadgeActionSize(size: size, child: action!)),
        ],
      );
    } else {
      content = Center(widthFactor: 1.0, heightFactor: 1.0, child: text);
    }

    return Container(
      constraints: BoxConstraints(
        minHeight: size.height,
        maxWidth: maxWidth ?? double.infinity,
      ),
      padding:
          size.padding -
          (strokeColor != null ? const EdgeInsets.all(1) : EdgeInsets.zero),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: size.borderRadius,
        border: strokeColor != null
            ? Border.all(color: strokeColor, width: 1.0)
            : null,
      ),
      child: content,
    );
  }

  (Color bg, Color fg, Color? stroke) _resolveColors(SeedColorScheme colors) {
    switch (variant) {
      case SeedBadgeVariant.solid:
        switch (tone) {
          case SeedBadgeTone.neutral:
            return (
              colors.isDark
                  ? SeedPalette.gray800Dark
                  : SeedPalette.gray800Light,
              colors.fg.onNeutralSolid,
              null,
            );
          case SeedBadgeTone.brand:
            return (colors.bg.brandSolid, colors.fg.onBrandSolid, null);
          case SeedBadgeTone.informative:
            return (
              colors.bg.informativeSolid,
              colors.fg.onInformativeSolid,
              null,
            );
          case SeedBadgeTone.positive:
            return (colors.bg.positiveSolid, colors.fg.onPositiveSolid, null);
          case SeedBadgeTone.warning:
            return (colors.bg.warningSolid, colors.fg.onWarningSolid, null);
          case SeedBadgeTone.critical:
            return (colors.bg.criticalSolid, colors.fg.onCriticalSolid, null);
        }

      case SeedBadgeVariant.outline:
        switch (tone) {
          case SeedBadgeTone.neutral:
            return (
              colors.bg.transparent,
              colors.fg.neutralMuted,
              colors.stroke.neutralWeak,
            );
          case SeedBadgeTone.brand:
            return (
              colors.bg.transparent,
              colors.fg.brand,
              colors.stroke.brandWeak,
            );
          case SeedBadgeTone.informative:
            return (
              colors.bg.transparent,
              colors.fg.informative,
              colors.stroke.informativeWeak,
            );
          case SeedBadgeTone.positive:
            return (
              colors.bg.transparent,
              colors.fg.positive,
              colors.stroke.positiveWeak,
            );
          case SeedBadgeTone.warning:
            return (
              colors.bg.transparent,
              colors.fg.warning,
              colors.stroke.warningWeak,
            );
          case SeedBadgeTone.critical:
            return (
              colors.bg.transparent,
              colors.fg.critical,
              colors.stroke.criticalWeak,
            );
        }

      case SeedBadgeVariant.weak:
        switch (tone) {
          case SeedBadgeTone.neutral:
            return (colors.bg.neutralWeak, colors.fg.neutralMuted, null);
          case SeedBadgeTone.brand:
            return (colors.bg.brandWeak, colors.fg.brandContrast, null);
          case SeedBadgeTone.informative:
            return (
              colors.bg.informativeWeak,
              colors.fg.informativeContrast,
              null,
            );
          case SeedBadgeTone.positive:
            return (colors.bg.positiveWeak, colors.fg.positiveContrast, null);
          case SeedBadgeTone.warning:
            return (colors.bg.warningWeak, colors.fg.warningContrast, null);
          case SeedBadgeTone.critical:
            return (colors.bg.criticalWeak, colors.fg.criticalContrast, null);
        }
    }
  }
}

class _SeedBadgeRow extends Flex {
  const _SeedBadgeRow({
    required this.iconSize,
    required this.hasPrefix,
    required super.children,
  }) : super(
         direction: Axis.horizontal,
         mainAxisSize: MainAxisSize.min,
         spacing: 2,
       );

  final double iconSize;
  final bool hasPrefix;

  @override
  _RenderSeedBadgeRow createRenderObject(BuildContext context) =>
      _RenderSeedBadgeRow(iconSize, hasPrefix, Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSeedBadgeRow renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    renderObject.updateSlots(iconSize, hasPrefix);
  }
}

class _RenderSeedBadgeRow extends RenderFlex {
  _RenderSeedBadgeRow(this._iconSize, this._hasPrefix, TextDirection direction)
    : super(
        mainAxisSize: MainAxisSize.min,
        textDirection: direction,
        spacing: 2,
      );

  double _iconSize;
  bool _hasPrefix;

  void updateSlots(double iconSize, bool hasPrefix) {
    if (_iconSize == iconSize && _hasPrefix == hasPrefix) return;
    _iconSize = iconSize;
    _hasPrefix = hasPrefix;
    markNeedsLayout();
  }

  bool get _compressed =>
      constraints.maxWidth < (_iconSize + spacing) * (childCount - 1);

  @override
  void performLayout() {
    if (!_compressed) {
      super.performLayout();
      return;
    }

    // The fixed slots and gaps alone exceed the available width. Keep the
    // label at zero width and use the allocated slot bounds for paint and hits.
    final prefix = _hasPrefix ? firstChild : null;
    final label = prefix == null ? firstChild! : childAfter(prefix)!;
    final action = childAfter(label);
    final width = constraints.maxWidth;
    final actionWidth = action == null ? 0.0 : math.min(_iconSize, width);
    final prefixWidth = prefix == null
        ? 0.0
        : math.min(_iconSize, width - actionWidth);
    final gap = (width - actionWidth - prefixWidth) / (childCount - 1);

    var height = 0.0;
    void layout(RenderBox child, double width) {
      child.layout(
        BoxConstraints(
          minWidth: width,
          maxWidth: width,
          maxHeight: constraints.maxHeight,
        ),
        parentUsesSize: true,
      );
      height = math.max(height, child.size.height);
    }

    if (prefix != null) layout(prefix, prefixWidth);
    layout(label, 0);
    if (action != null) layout(action, actionWidth);
    size = constraints.constrain(Size(width, height));

    var x = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as FlexParentData;
      data.offset = Offset(
        textDirection == TextDirection.rtl
            ? size.width - x - child.size.width
            : x,
        (size.height - child.size.height) / 2,
      );
      x += child.size.width + gap;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_compressed) {
      super.paint(context, offset);
      return;
    }
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (child.size.isEmpty) continue;
      final bounds = _slotBounds(child);
      final clippedChild = child;
      context.pushClipRect(needsCompositing, offset, bounds, (context, offset) {
        context.paintChild(clippedChild, offset + bounds.topLeft);
      });
    }
  }

  Rect _slotBounds(RenderBox child) =>
      (child.parentData! as FlexParentData).offset & child.size;

  @override
  Rect? describeApproximatePaintClip(covariant RenderBox child) => _compressed
      ? _slotBounds(child)
      : super.describeApproximatePaintClip(child);
}

class _BadgeActionSize extends InheritedWidget {
  const _BadgeActionSize({required this.size, required super.child});

  final SeedBadgeSize size;

  @override
  bool updateShouldNotify(_BadgeActionSize oldWidget) => oldWidget.size != size;
}

/// Keyboard-accessible action for [SeedBadge.action].
///
/// Supply a label describing the action, such as 'Remove category'. The badge
/// supplies the icon dimensions and colors.
class SeedBadgeAction extends StatelessWidget {
  /// Creates a focusable action for placement in [SeedBadge.action].
  /// A null [onPressed] disables the action without removing its content.
  const SeedBadgeAction({
    super.key,
    required this.child,
    required this.onPressed,
    required this.semanticsLabel,
    this.focusNode,
  });

  /// Icon or other action content sized by the parent badge.
  final Widget child;

  /// Callback for activation; null disables interaction.
  final VoidCallback? onPressed;

  /// Required spoken label describing this action.
  final String semanticsLabel;

  /// Optional externally owned focus node for keyboard navigation.
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => SeedPressable(
    onTap: onPressed,
    enabled: onPressed != null,
    semanticsLabel: semanticsLabel,
    focusNode: focusNode,
    focusBorderRadius:
        context
            .dependOnInheritedWidgetOfExactType<_BadgeActionSize>()
            ?.size
            .borderRadius ??
        SeedBorderRadius.r1,
    focusRingInside: true,
    child: child,
  );
}
