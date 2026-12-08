import 'dart:math' as math;
import 'dart:ui' show SemanticsRole, clampDouble;

import 'package:material_ui/material_ui.dart';

import '../../foundations/colors/seed_palette.dart';
import '../../theme/seed_theme.dart';

/// Color treatment for a circular progress indicator.
enum SeedProgressCircleTone {
  /// Neutral theme color.
  neutral,

  /// Brand accent color.
  brand,

  /// Static white indicator for dark backgrounds.
  staticWhite,
}

/// Progress Circle component of SEED Design System.
///
/// Indicates ongoing background tasks or pending actions.
class SeedProgressCircle extends StatelessWidget {
  /// Outer diameter including the stroke, in logical pixels (40 by default).
  final double size;

  /// Progress from 0 to 1, following Flutter's progress indicator convention.
  /// Omit to show indeterminate progress.
  /// Changes between determinate values animate over 300 ms.
  final double? value;

  /// Foreground stroke override; null resolves from [tone].
  final Color? color;

  /// Track stroke override; null resolves from [tone].
  final Color? trackColor;

  /// Stroke thickness, defaulting to one eighth of [size].
  final double strokeWidth;

  /// Theme color treatment when explicit colors are omitted.
  final SeedProgressCircleTone tone;

  /// Spoken progress label for assistive technology.
  final String? semanticsLabel;

  /// A numeric or percentage value for the native progress-bar semantics.
  /// When omitted, announces the percentage derived from [value], or
  /// `loading...` for indeterminate progress, as in SEED React.
  final String? semanticsValue;

  /// Builds a determinate or indeterminate progress circle.
  ///
  /// [value] is a Flutter-style fraction between 0 and 1; null shows an
  /// indeterminate animation. [strokeWidth] defaults to `size / 8`.
  const SeedProgressCircle({
    super.key,
    this.size = 40.0,
    this.value,
    this.color,
    this.trackColor,
    this.tone = SeedProgressCircleTone.neutral,
    this.semanticsLabel,
    this.semanticsValue,
    double? strokeWidth,
  }) : strokeWidth = strokeWidth ?? size / 8;

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final rawValue = value;
    final progress = rawValue == null ? null : clampDouble(rawValue, 0, 1);
    final effectiveColor =
        color ??
        (tone == SeedProgressCircleTone.brand
            ? colors.bg.brandSolid
            : tone == SeedProgressCircleTone.staticWhite
            ? Colors.white
            : (colors.isDark
                  ? SeedPalette.gray500Dark
                  : SeedPalette.gray500Light));
    final effectiveTrackColor =
        trackColor ??
        (tone == SeedProgressCircleTone.brand
            ? (colors.isDark
                  ? SeedPalette.carrot200Dark
                  : SeedPalette.carrot200Light)
            : tone == SeedProgressCircleTone.staticWhite
            ? SeedPalette.staticWhiteAlpha300
            : (colors.isDark
                  ? SeedPalette.gray200Dark
                  : SeedPalette.gray200Light));

    return SizedBox(
      width: size,
      height: size,
      child: Semantics(
        label: semanticsLabel,
        role: progress == null
            ? SemanticsRole.loadingSpinner
            : SemanticsRole.progressBar,
        minValue: progress == null ? null : '0',
        maxValue: progress == null ? null : '100',
        // The Web engine has no ARIA role for loadingSpinner yet. Keep a
        // textual loading state instead of leaving an unnamed, empty node.
        value:
            semanticsValue ??
            (progress == null ? 'loading...' : '${(progress * 100).round()}'),
        child: _ProgressCirclePaint(
          progress: progress,
          color: effectiveColor,
          trackColor: effectiveTrackColor,
          strokeWidth: strokeWidth,
          reduceMotion: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
        ),
      ),
    );
  }
}

class _ProgressCirclePaint extends StatefulWidget {
  const _ProgressCirclePaint({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
    required this.reduceMotion,
  });

  final double? progress;
  final Color color;
  final Color trackColor;
  final double strokeWidth;
  final bool reduceMotion;

  @override
  State<_ProgressCirclePaint> createState() => _ProgressCirclePaintState();
}

class _ProgressCirclePaintState extends State<_ProgressCirclePaint>
    with SingleTickerProviderStateMixin {
  static const _determinateCurve = Cubic(0, 0, 0.15, 1);
  static const _determinateDuration = Duration(milliseconds: 300);
  static const _indeterminateDuration = Duration(milliseconds: 1200);

  AnimationController? _controller;
  Animation<double>? _transition;

  AnimationController get _motion => _controller ??= AnimationController(
    vsync: this,
    duration: _determinateDuration,
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  void initState() {
    super.initState();
    _updateMotion();
  }

  @override
  void didUpdateWidget(_ProgressCirclePaint oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateMotion(oldWidget);
  }

  void _updateMotion([_ProgressCirclePaint? previous]) {
    final progress = widget.progress;
    final previousProgress = previous?.progress;
    if (widget.reduceMotion) {
      _stopMotion();
    } else if (progress == null) {
      if (previous == null ||
          previous.reduceMotion ||
          previousProgress != null) {
        _transition = null;
        _motion.value = 0;
        _motion.repeat(period: _indeterminateDuration);
      }
    } else if (previousProgress == null) {
      _stopMotion();
    } else if (progress != previousProgress) {
      final from = _transition?.value ?? previousProgress;
      if (from == progress) {
        _stopMotion();
      } else {
        _transition = _motion
            .drive(CurveTween(curve: _determinateCurve))
            .drive(Tween<double>(begin: from, end: progress));
        _motion.forward(from: 0);
      }
    }
  }

  void _stopMotion() {
    _transition = null;
    _controller?.stop();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.progress;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _ProgressCirclePainter(
          progress: progress,
          color: widget.color,
          trackColor: widget.trackColor,
          strokeWidth: widget.strokeWidth,
          motion: progress == null && !widget.reduceMotion
              ? _controller
              : _transition,
        ),
      ),
    );
  }
}

class _ProgressCirclePainter extends CustomPainter {
  _ProgressCirclePainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
    required this.motion,
  }) : super(repaint: motion);

  static const _turn = 2 * math.pi;
  // Keep the existing circular indicator's rounded seam in determinate mode.
  static const _determinateSweep = _turn - 0.001;
  static const _top = -math.pi / 2;
  static const _headEnd = 0.75;
  static const _tailStart = 0.3333;
  static const _headCurve = Cubic(0.35, 0, 0.65, 1);
  static const _tailCurve = Cubic(0.35, 0, 0.65, 0.6);
  static const _rotationCurve = Cubic(0.35, 0.25, 0.65, 0.75);

  final double? progress;
  final Color color;
  final Color trackColor;
  final double strokeWidth;
  final Animation<double>? motion;

  late final Paint _trackPaint = Paint()
    ..color = trackColor
    ..style = PaintingStyle.stroke
    ..strokeWidth = strokeWidth
    ..strokeCap = StrokeCap.round;
  late final Paint _rangePaint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = strokeWidth
    ..strokeCap = StrokeCap.round;
  late final Paint _dotPaint = Paint()..color = color;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = (size.shortestSide - strokeWidth) / 2;
    if (radius <= 0) return;
    final center = size.center(Offset.zero);
    final bounds = Rect.fromCircle(center: center, radius: radius);

    final value = progress;
    if (value != null) {
      canvas.drawArc(bounds, 0, _determinateSweep, false, _trackPaint);
      final displayed = motion?.value ?? value;
      if (displayed > 0) {
        canvas.drawArc(
          bounds,
          _top,
          displayed * _determinateSweep,
          false,
          _rangePaint,
        );
      }
      return;
    }

    canvas.drawCircle(center, radius, _trackPaint);
    // CSS applies the easing separately between each pair of keyframes.
    // Reduced motion displays a static arc from the growing part of the cycle.
    final phase = motion?.value ?? 0.25;
    final head = _headCurve.transform(clampDouble(phase / _headEnd, 0, 1));
    final tail = _tailCurve.transform(
      clampDouble((phase - _tailStart) / (1 - _tailStart), 0, 1),
    );
    final start = _top + (_rotationCurve.transform(phase) + tail) * _turn;
    final sweep = (head - tail) * _turn;
    if (sweep <= 0) {
      final point = center + Offset(math.cos(start), math.sin(start)) * radius;
      canvas.drawCircle(point, strokeWidth / 2, _dotPaint);
      return;
    }
    canvas.drawArc(bounds, start, sweep, false, _rangePaint);
  }

  @override
  bool shouldRepaint(_ProgressCirclePainter oldDelegate) =>
      progress != oldDelegate.progress ||
      color != oldDelegate.color ||
      trackColor != oldDelegate.trackColor ||
      strokeWidth != oldDelegate.strokeWidth ||
      motion != oldDelegate.motion;
}
