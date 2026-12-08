import 'package:material_ui/material_ui.dart';

import '../../foundations/colors/seed_color_scheme.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../foundations/typography/seed_typography.dart';
import '../../theme/seed_theme.dart';

/// Skeleton shimmer color palette.
enum SeedSkeletonTone {
  /// Neutral loading placeholder.
  neutral,

  /// Highlighted magic-color loading placeholder.
  magic,
}

/// Preset rounding of a rectangular skeleton.
enum SeedSkeletonRadius {
  /// Square corners.
  r0,

  /// Eight-pixel radius.
  r8,

  /// Sixteen-pixel radius.
  r16,

  /// Fully rounded corners.
  full;

  /// Converts the preset to the theme's [BorderRadius].
  BorderRadius get borderRadius => switch (this) {
    SeedSkeletonRadius.r0 => BorderRadius.zero,
    SeedSkeletonRadius.r8 => SeedBorderRadius.r2,
    SeedSkeletonRadius.r16 => SeedBorderRadius.r4,
    SeedSkeletonRadius.full => SeedBorderRadius.full,
  };
}

/// Scalable SEED line-height tokens for [SeedSkeleton.lineHeight].
///
/// For a static token, use [SeedSkeleton.height] with a value such as
/// [SeedLineHeight.t4Static].
enum SeedSkeletonLineHeight {
  /// The t1 line height.
  t1(SeedFontSize.t1, SeedLineHeight.t1),

  /// The t2 line height.
  t2(SeedFontSize.t2, SeedLineHeight.t2),

  /// The t3 line height.
  t3(SeedFontSize.t3, SeedLineHeight.t3),

  /// The t4 line height.
  t4(SeedFontSize.t4, SeedLineHeight.t4),

  /// The t5 line height.
  t5(SeedFontSize.t5, SeedLineHeight.t5),

  /// The t6 line height.
  t6(SeedFontSize.t6, SeedLineHeight.t6),

  /// The t7 line height.
  t7(SeedFontSize.t7, SeedLineHeight.t7),

  /// The t8 line height.
  t8(SeedFontSize.t8, SeedLineHeight.t8),

  /// The t9 line height.
  t9(SeedFontSize.t9, SeedLineHeight.t9),

  /// The t10 line height.
  t10(SeedFontSize.t10, SeedLineHeight.t10),

  /// The t11 line height.
  t11(SeedFontSize.t11, SeedLineHeight.t11),

  /// The t12 line height.
  t12(SeedFontSize.t12, SeedLineHeight.t12),

  /// The t13 line height.
  t13(SeedFontSize.t13, SeedLineHeight.t13),

  /// The t14 line height.
  t14(SeedFontSize.t14, SeedLineHeight.t14);

  const SeedSkeletonLineHeight(this._fontSize, this._lineHeight);

  final double _fontSize;
  final double _lineHeight;

  double _resolve(TextScaler scaler) =>
      scaler.scale(_fontSize) * (_lineHeight / _fontSize);
}

/// Skeleton component of SEED Design System.
///
/// Provides animated shimmer placeholders while content is loading.
class SeedSkeleton extends StatefulWidget {
  /// Optional width in logical pixels; null uses the parent's constraints.
  final double? width;

  /// Fixed height in logical pixels. Takes precedence over [lineHeight].
  final double? height;

  /// Optional line-height token that follows the ambient text scaler.
  ///
  /// When both this token and [height] are null, parent constraints determine
  /// the height.
  final SeedSkeletonLineHeight? lineHeight;

  /// Preset rounding (8 pixels by default).
  final SeedSkeletonRadius radius;

  /// Custom rounding that takes precedence over [radius].
  final BorderRadius? borderRadius;

  /// Placeholder geometry, rectangular by default.
  final BoxShape shape;

  /// Neutral or magic shimmer palette.
  final SeedSkeletonTone tone;

  /// Builds a rectangular shimmer placeholder.
  ///
  /// Animation pauses when [MediaQuery.disableAnimationsOf] reports true.
  const SeedSkeleton({
    super.key,
    this.width,
    this.height,
    this.lineHeight,
    this.radius = SeedSkeletonRadius.r8,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
    this.tone = SeedSkeletonTone.neutral,
  });

  /// Builds a circle whose width and height both equal [size].
  ///
  /// [size] is in logical pixels.
  const SeedSkeleton.circle({
    super.key,
    required double size,
    this.tone = SeedSkeletonTone.neutral,
  }) : width = size,
       height = size,
       lineHeight = null,
       radius = SeedSkeletonRadius.full,
       borderRadius = null,
       shape = BoxShape.circle;

  /// Creates the state that owns and disposes the shimmer animation.
  @override
  State<SeedSkeleton> createState() => _SeedSkeletonState();
}

class _SeedSkeletonState extends State<SeedSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (:base, :shimmer) = context.seedColor.skeletonColors(
      magic: widget.tone == SeedSkeletonTone.magic,
    );

    final resolvedRadius = widget.shape == BoxShape.rectangle
        ? (widget.borderRadius ?? widget.radius.borderRadius)
        : null;
    final height =
        widget.height ??
        widget.lineHeight?._resolve(MediaQuery.textScalerOf(context));

    return AnimatedBuilder(
      animation: _controller,
      child: Container(
        width: widget.width,
        height: height,
        decoration: BoxDecoration(
          shape: widget.shape,
          borderRadius: resolvedRadius,
          color: base,
        ),
      ),
      builder: (context, child) {
        return DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            shape: widget.shape,
            borderRadius: resolvedRadius,
            gradient: LinearGradient(
              colors: shimmer.colors,
              stops: shimmer.stops,
              transform: _ShimmerTransform(
                SeedCurves.easing.transform(_controller.value),
              ),
            ),
          ),
          child: child,
        );
      },
    );
  }
}

class _ShimmerTransform extends GradientTransform {
  final double progress;
  const _ShimmerTransform(this.progress);
  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * (progress * 2 - 1), 0, 0);
}
