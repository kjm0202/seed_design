import '../../localization/seed_localizations.dart';

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../foundations/feedback/seed_touch_target.dart';

import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../foundations/colors/seed_palette.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../theme/seed_theme.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import 'seed_content_placeholder.dart';

/// Loading state of the current [SeedImageFrame] image.
enum SeedImageFrameLoadingStatus {
  /// Waiting for the first frame.
  loading,

  /// The image is available.
  loaded,

  /// The provider is missing or failed.
  error,
}

/// Predefined aspect ratios for [SeedImageFrame].
enum SeedImageRatio {
  /// Square image frame (1:1).
  square(1.0),

  /// Standard image frame (4:3); the default.
  standard(4.0 / 3.0),

  /// Widescreen image frame (16:9).
  wide(16.0 / 9.0);

  /// Creates a preset with the given width-to-height ratio.
  const SeedImageRatio(this.aspectRatio);

  /// Width divided by height for the preset.
  final double aspectRatio;
}

/// A SEED Design Image Frame component.
///
/// Features:
/// - Predefined or custom aspect ratios
/// - Consistent rounded corners
/// - Built-in fallback placeholder if image is null or fails to load
/// - Overlay support (representative badge, number badge, close button)
class SeedImageFrame extends StatelessWidget {
  /// Creates a clipped image frame with placeholders and optional adornments.
  const SeedImageFrame({
    super.key,
    this.imageProvider,
    this.onLoadingStatusChange,
    this.onLoad,
    this.onError,
    this.semanticLabel,
    this.ratio = SeedImageRatio.standard,
    this.customRatio,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.badge,
    this.onRemove,
    this.overlay,
    this.fallback,
    this.loading,
    this.stroke = false,
    this.topLeading,
    this.topTrailing,
    this.bottomLeading,
    this.bottomTrailing,
    this.bleed = EdgeInsets.zero,
  });

  /// The image provider to load.
  final ImageProvider? imageProvider;

  /// Reports status changes after the frame, following [onLoad] or [onError].
  /// A new provider starts a new sequence. A synchronous cache hit reports
  /// only loaded. A missing provider reports error without calling [onError].
  final ValueChanged<SeedImageFrameLoadingStatus>? onLoadingStatusChange;

  /// Called once when the current provider produces its first image frame.
  final VoidCallback? onLoad;

  /// Called once if the current provider fails to load.
  final void Function(Object error, StackTrace? stackTrace)? onError;

  /// Image description. An empty string marks the image decorative.
  final String? semanticLabel;

  /// Aspect ratio preset (square 1:1, standard 4:3, wide 16:9).
  final SeedImageRatio ratio;

  /// Optional custom aspect ratio override.
  final double? customRatio;

  /// How the image should be inscribed into the frame.
  final BoxFit fit;

  /// Custom border radius. Defaults to [SeedBorderRadius.r2].
  final BorderRadius? borderRadius;

  /// An optional badge label displayed at the bottom of the image frame.
  final String? badge;

  /// An optional callback when the close/remove button is pressed. Its 48dp
  /// target stays inside the frame and shrinks to fit smaller frames.
  final VoidCallback? onRemove;

  /// An optional overlay widget placed on top of the image.
  final Widget? overlay;

  /// Shown before the first frame unless [loading] is supplied, and when the
  /// image is absent or fails. Absent and failed images default to [SeedContentPlaceholder].
  final Widget? fallback;

  /// [loading] displays while image bytes arrive; [topLeading], [topTrailing],
  /// [bottomLeading], and [bottomTrailing] place custom widgets six logical
  /// pixels inward from their named frame corners.
  final Widget? loading, topLeading, topTrailing, bottomLeading, bottomTrailing;

  /// Draws an additional subtle stroke around the frame when true.
  final bool stroke;

  /// Extends the painted frame past its layout bounds on the given physical
  /// edges. Pass the insets applied by the surrounding safe area for the edges
  /// you want to cover. The aspect ratio is applied to the extended surface.
  /// Ancestors that clip or restrict hit testing also affect the extended area.
  final EdgeInsets bleed;

  @override
  Widget build(BuildContext context) {
    final provider = imageProvider;
    final effectiveRadius = borderRadius ?? SeedBorderRadius.r2;
    final effectiveRatio = customRatio ?? ratio.aspectRatio;
    assert(
      bleed.isNonNegative &&
          bleed.horizontal.isFinite &&
          bleed.vertical.isFinite,
    );
    final rtl =
        bleed.left != bleed.right &&
        Directionality.maybeOf(context) == TextDirection.rtl;
    final startInset = rtl ? bleed.right : bleed.left;
    final endInset = rtl ? bleed.left : bleed.right;

    final frame = AspectRatio(
      aspectRatio: effectiveRatio,
      child: ClipRRect(
        borderRadius: effectiveRadius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Image or Fallback
            _SeedFrameImage(
              // Reset Flutter Image and its callbacks together on a swap.
              key: ValueKey(provider),
              provider: provider,
              fit: fit,
              loading: loading,
              fallback: fallback,
              semanticLabel: semanticLabel,
              onLoadingStatusChange: onLoadingStatusChange,
              onLoad: onLoad,
              onError: onError,
            ),

            if (overlay != null)
              _ImageFrameBleedScope(insets: bleed, child: overlay!),
            if (stroke)
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: effectiveRadius,
                    border: Border.all(
                      color: context.seedColor.stroke.neutralSubtle,
                    ),
                  ),
                ),
              ),
            if (topLeading != null)
              PositionedDirectional(
                start: 6 + startInset,
                top: 6 + bleed.top,
                child: topLeading!,
              ),
            if (topTrailing != null)
              PositionedDirectional(
                end: 6 + endInset,
                top: 6 + bleed.top,
                child: topTrailing!,
              ),
            if (bottomLeading != null)
              PositionedDirectional(
                start: 6 + startInset,
                bottom: 6 + bleed.bottom,
                child: bottomLeading!,
              ),
            if (bottomTrailing != null)
              PositionedDirectional(
                end: 6 + endInset,
                bottom: 6 + bleed.bottom,
                child: bottomTrailing!,
              ),

            // Bottom badge
            if (badge != null && badge!.isNotEmpty)
              Positioned(
                right: 6 + bleed.right,
                bottom: 6 + bleed.bottom,
                child: SeedImageFrameIndicator(
                  child: Text(badge!, textAlign: TextAlign.center),
                ),
              ),

            // Top-right remove button
            if (onRemove != null)
              Positioned.fill(
                left: bleed.left,
                top: bleed.top,
                right: bleed.right,
                bottom: bleed.bottom,
                child: Align(
                  alignment: Alignment.topRight,
                  child: SeedPressable(
                    semanticsLabel: SeedLocalizations.label(
                      context,
                      SeedLabel.deleteImage,
                    ),
                    enableScale: false,
                    focusRingInside: true,
                    onTap: onRemove,
                    child: const SizedBox.square(
                      dimension: 48,
                      child: Padding(
                        padding: EdgeInsets.only(
                          top: SeedDimension.x1,
                          right: SeedDimension.x1,
                        ),
                        child: Align(
                          alignment: Alignment.topRight,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: SeedPalette.staticBlackAlpha800,
                              shape: BoxShape.circle,
                            ),
                            child: Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.close,
                                size: 16,
                                color: SeedPalette.staticWhite,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    return _ImageFrameBleed(
      insets: bleed,
      // Stop an outer frame's inset from reaching this frame's own slots.
      child: _ImageFrameBleedScope(insets: EdgeInsets.zero, child: frame),
    );
  }
}

class _ImageFrameBleedScope extends InheritedWidget {
  const _ImageFrameBleedScope({required this.insets, required super.child});

  final EdgeInsets insets;

  static EdgeInsets of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<_ImageFrameBleedScope>();
    return scope?.insets ?? EdgeInsets.zero;
  }

  @override
  bool updateShouldNotify(_ImageFrameBleedScope oldWidget) =>
      insets != oldWidget.insets;
}

class _ImageFrameBleed extends SingleChildRenderObjectWidget {
  const _ImageFrameBleed({required this.insets, required super.child});

  final EdgeInsets insets;

  @override
  _RenderImageFrameBleed createRenderObject(BuildContext context) =>
      _RenderImageFrameBleed(insets);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderImageFrameBleed renderObject,
  ) {
    renderObject.insets = insets;
  }
}

class _RenderImageFrameBleed extends RenderShiftedBox {
  _RenderImageFrameBleed(this._insets) : super(null);

  EdgeInsets _insets;

  set insets(EdgeInsets value) {
    if (value == _insets) return;
    _insets = value;
    markNeedsLayout();
  }

  BoxConstraints _surfaceConstraints(BoxConstraints constraints) =>
      _insets == EdgeInsets.zero
      ? constraints
      : constraints.copyWith(
          minWidth: constraints.minWidth + _insets.horizontal,
          maxWidth: constraints.maxWidth + _insets.horizontal,
          minHeight: constraints.minHeight + _insets.vertical,
          maxHeight: constraints.maxHeight + _insets.vertical,
        );

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    0,
    child!.getMinIntrinsicWidth(height + _insets.vertical) - _insets.horizontal,
  );

  @override
  double computeMaxIntrinsicWidth(double height) => math.max(
    0,
    child!.getMaxIntrinsicWidth(height + _insets.vertical) - _insets.horizontal,
  );

  @override
  double computeMinIntrinsicHeight(double width) => math.max(
    0,
    child!.getMinIntrinsicHeight(width + _insets.horizontal) - _insets.vertical,
  );

  @override
  double computeMaxIntrinsicHeight(double width) => math.max(
    0,
    child!.getMaxIntrinsicHeight(width + _insets.horizontal) - _insets.vertical,
  );

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    _insets.deflateSize(child!.getDryLayout(_surfaceConstraints(constraints))),
  );

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final distance = child!.getDryBaseline(
      _surfaceConstraints(constraints),
      baseline,
    );
    return distance == null ? null : distance - _insets.top;
  }

  @override
  void performLayout() {
    final surface = child!;
    surface.layout(_surfaceConstraints(constraints), parentUsesSize: true);
    size = constraints.constrain(_insets.deflateSize(surface.size));
    (surface.parentData! as BoxParentData).offset = -_insets.topLeft;
  }

  @override
  Rect get paintBounds => -_insets.topLeft & _insets.inflateSize(size);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!hitTestChildren(result, position: position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}

class _SeedFrameImage extends StatefulWidget {
  const _SeedFrameImage({
    super.key,
    required this.provider,
    required this.fit,
    this.loading,
    this.fallback,
    this.semanticLabel,
    this.onLoadingStatusChange,
    this.onLoad,
    this.onError,
  });
  final ImageProvider? provider;
  final ValueChanged<SeedImageFrameLoadingStatus>? onLoadingStatusChange;
  final BoxFit fit;
  final Widget? loading, fallback;
  final String? semanticLabel;
  final VoidCallback? onLoad;
  final void Function(Object, StackTrace?)? onError;

  @override
  State<_SeedFrameImage> createState() => _SeedFrameImageState();
}

class _SeedFrameImageState extends State<_SeedFrameImage> {
  bool _loaded = false, _failed = false;
  SeedImageFrameLoadingStatus? _status;

  void _report(SeedImageFrameLoadingStatus status) {
    if (_status == status) return;
    _status = status;
    if (widget.onLoadingStatusChange != null) {
      _notify(() {
        if (_status == status) widget.onLoadingStatusChange?.call(status);
      });
    }
  }

  void _notify(VoidCallback callback) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) callback();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    if (provider == null) {
      _report(SeedImageFrameLoadingStatus.error);
      return widget.fallback ?? const SeedContentPlaceholder();
    }
    return Image(
      image: provider,
      fit: widget.fit,
      semanticLabel: widget.semanticLabel,
      excludeFromSemantics: widget.semanticLabel == '',
      frameBuilder: (context, child, frame, synchronous) {
        if (frame == null) {
          _report(SeedImageFrameLoadingStatus.loading);
          return widget.loading ?? widget.fallback ?? child;
        }
        if (!_loaded) {
          _loaded = true;
          if (widget.onLoad != null) _notify(() => widget.onLoad?.call());
        }
        _report(SeedImageFrameLoadingStatus.loaded);
        return child;
      },
      errorBuilder: (context, error, stackTrace) {
        if (!_failed) {
          _failed = true;
          if (widget.onError != null) {
            _notify(() => widget.onError?.call(error, stackTrace));
          }
        }
        _report(SeedImageFrameLoadingStatus.error);
        return widget.fallback ?? const SeedContentPlaceholder();
      },
    );
  }
}

/// An overlay slot with nine placements and independent inward offsets.
/// Use inside [SeedImageFrame.overlay], or compose multiple floaters in a Stack.
class SeedImageFrameFloater extends StatelessWidget {
  /// Creates a floating slot with optional inward offsets.
  const SeedImageFrameFloater({
    super.key,
    required this.child,
    this.alignment = AlignmentDirectional.topEnd,
    this.offsetX = 6,
    this.offsetY = 6,
    this.safeArea = true,
  });

  /// Overlay content.
  final Widget child;

  /// Alignment inside the frame, defaulting to the top trailing corner.
  final AlignmentGeometry alignment;

  /// Horizontal and vertical inward offsets, both defaulting to six pixels.
  final double offsetX, offsetY;

  /// Keeps the floater inside the frame's original bounds when its enclosing
  /// overlay has [SeedImageFrame.bleed]. Defaults to true.
  final bool safeArea;

  @override
  Widget build(BuildContext context) {
    final resolved = alignment.resolve(Directionality.of(context));
    return Padding(
      padding: safeArea ? _ImageFrameBleedScope.of(context) : EdgeInsets.zero,
      child: Align(
        alignment: resolved,
        child: Transform.translate(
          offset: Offset(
            resolved.x == 0 ? offsetX : -resolved.x * offsetX,
            resolved.y == 0 ? offsetY : -resolved.y * offsetY,
          ),
          child: child,
        ),
      ),
    );
  }
}

/// The official `ImageFrameIndicator`: a small pill over the image, such as
/// a page count (`1/5`) or a remaining count (`+9`).
///
/// Place it in a corner slot of [SeedImageFrame] or in a
/// [SeedImageFrameFloater].
class SeedImageFrameIndicator extends StatelessWidget {
  /// Creates an indicator around [child], usually a [Text].
  const SeedImageFrameIndicator({super.key, required this.child});

  /// Indicator content, painted as t1 medium in static white by default.
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: SeedPalette.staticBlackAlpha800,
      borderRadius: SeedBorderRadius.full,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: SeedDimension.x1_5,
        vertical: SeedDimension.x0_5,
      ),
      child: DefaultTextStyle.merge(
        style: context.seedTypography.t1Medium.copyWith(
          color: SeedPalette.staticWhite,
        ),
        child: child,
      ),
    ),
  );
}

/// The official `ImageFrameIcon`: an icon over the image in static white,
/// which stays legible in both light and dark themes.
///
/// Place it in a corner slot of [SeedImageFrame] or in a
/// [SeedImageFrameFloater].
class SeedImageFrameIcon extends StatelessWidget {
  /// Creates an overlay icon from [icon], the official `svg`.
  const SeedImageFrameIcon({super.key, required this.icon});

  /// The icon widget; it inherits the static white color.
  final Widget icon;

  @override
  Widget build(BuildContext context) => IconTheme.merge(
    data: const IconThemeData(color: SeedPalette.staticWhite),
    child: icon,
  );
}

/// A heart toggle with controlled or local state and accessible pressed feedback.
class SeedImageFrameReactionButton extends StatefulWidget {
  /// Creates a like toggle with parent-controlled [pressed] or local state
  /// initialized from [defaultPressed].
  ///
  /// The legacy [selected], [defaultSelected], and [onChanged] arguments
  /// remain accepted as compatibility aliases and cannot be mixed with the
  /// corresponding official React names.
  const SeedImageFrameReactionButton({
    super.key,
    bool? pressed,
    @Deprecated('Use pressed instead.') bool? selected,
    bool? defaultPressed,
    @Deprecated('Use defaultPressed instead.') bool? defaultSelected,
    ValueChanged<bool>? onPressedChange,
    @Deprecated('Use onPressedChange instead.') ValueChanged<bool>? onChanged,
    this.enabled = true,
    String? semanticsLabel,
    // Preserve the public named parameter and getter.
    // ignore: prefer_initializing_formals
  }) : _semanticsLabel = semanticsLabel,
       selected = pressed ?? selected,
       defaultSelected = defaultPressed ?? defaultSelected ?? false,
       onChanged = onPressedChange ?? onChanged,
       assert(pressed == null || selected == null),
       assert(defaultPressed == null || defaultSelected == null),
       assert(onPressedChange == null || onChanged == null);

  /// Deprecated Flutter alias of [pressed]. Null delegates state to this widget.
  @Deprecated('Use pressed instead.')
  final bool? selected;

  /// Current parent-provided pressed state, or null for internal state.
  bool? get pressed => selected;

  /// Deprecated Flutter alias for [defaultPressed].
  @Deprecated('Use defaultPressed instead.')
  final bool defaultSelected;

  /// Initial local pressed state; defaults to false.
  bool get defaultPressed => defaultSelected;

  /// Deprecated Flutter alias for [onPressedChange].
  @Deprecated('Use onPressedChange instead.')
  final ValueChanged<bool>? onChanged;

  /// Notifies the parent of the proposed next pressed value.
  ValueChanged<bool>? get onPressedChange => onChanged;

  /// Enables pointer and semantic activation when true; defaults to true.
  final bool enabled;
  final String? _semanticsLabel;

  /// Accessible label. Defaults to a Korean 'like' label when unspecified;
  /// painting resolves the actual localization from [BuildContext].
  String get semanticsLabel => _semanticsLabel ?? '좋아요';

  @override
  State<SeedImageFrameReactionButton> createState() =>
      _SeedImageFrameReactionButtonState();
}

class _SeedImageFrameReactionButtonState
    extends State<SeedImageFrameReactionButton> {
  late bool _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.defaultPressed;
  }

  @override
  Widget build(BuildContext context) {
    const visualSize = Size.square(24);
    final selected = widget.pressed ?? _selected;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return SeedTouchTarget(
      visualSize: visualSize,
      targetSize: const Size(40, 40),
      child: SeedPressable(
        enabled: widget.enabled,
        toggled: selected,
        focusRingInside: true,
        enableScale: false,
        semanticsLabel:
            widget._semanticsLabel ??
            SeedLocalizations.label(context, SeedLabel.like),
        focusBorderRadius: SeedBorderRadius.r1,
        onTap: () {
          final pressed = widget.pressed;
          final nextPressed = !(pressed ?? _selected);
          if (pressed == null) setState(() => _selected = nextPressed);
          widget.onPressedChange?.call(nextPressed);
        },
        builder: (context, _) => Center(
          child: AnimatedScale(
            scale: SeedInteractionState.maybeOf(context)!.pressed
                ? SeedScaleCalculator.calculateScale(
                    width: visualSize.width,
                    height: visualSize.height,
                    disableAnimations: reduceMotion,
                  )
                : 1,
            duration: reduceMotion ? Duration.zero : SeedDuration.pressedScale,
            curve: SeedCurves.pressedScale,
            child: CustomPaint(
              size: visualSize,
              painter: _SeedHeartPainter(selected),
            ),
          ),
        ),
      ),
    );
  }
}

// Heart geometry adapted from daangn/seed-design ImageFrame.tsx, revision
// 14aa12a20fc1ce39044212f531b2127c6787eab0.
// Copyright 2025 주식회사 당근마켓. Apache-2.0; see
// third_party/seed-design/LICENSE and NOTICE. Converted SVG paths to Canvas.
class _SeedHeartPainter extends CustomPainter {
  const _SeedHeartPainter(this.selected);
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    canvas.translate(-8, -9);
    final fill = _fillPath();
    if (selected) {
      canvas.drawPath(
        fill,
        Paint()
          ..shader = ui.Gradient.linear(
            const Offset(7, 8.5),
            const Offset(26.0974, 10.5391),
            const [Color(0xFFFF9A56), Color(0xFFFF6600)],
          ),
      );
    } else {
      canvas.drawShadow(fill, const Color(0x26000000), 2, false);
      canvas.drawPath(fill, Paint()..color = const Color(0x4C000000));
      canvas.drawPath(_outlinePath(), Paint()..color = SeedPalette.staticWhite);
    }
  }

  @override
  bool shouldRepaint(_SeedHeartPainter oldDelegate) =>
      selected != oldDelegate.selected;

  Path _fillPath() => Path()
    ..moveTo(15.5452, 10)
    ..cubicTo(11.7873, 10, 9.25, 12.9484, 9.25, 16.6267)
    ..cubicTo(9.25, 19.8754, 11.1219, 22.0952, 13.1877, 23.969)
    ..cubicTo(13.7807, 24.5069, 14.4438, 25.0617, 15.095, 25.6066)
    ..cubicTo(15.5434, 25.9817, 15.9862, 26.3522, 16.3967, 26.7093)
    ..cubicTo(17.4501, 27.6257, 18.4191, 28.557, 19.1995, 29.5994)
    ..cubicTo(19.3886, 29.8518, 19.6856, 30.0003, 20.001, 30)
    ..cubicTo(20.3163, 29.9997, 20.6131, 29.8507, 20.8016, 29.5979)
    ..cubicTo(21.5785, 28.5562, 22.5453, 27.6253, 23.598, 26.7091)
    ..cubicTo(24.0105, 26.35, 24.4568, 25.9766, 24.9089, 25.5984)
    ..cubicTo(25.5573, 25.0559, 26.2176, 24.5035, 26.807, 23.9693)
    ..cubicTo(28.8739, 22.096, 30.75, 19.8761, 30.75, 16.6267)
    ..cubicTo(30.75, 12.9484, 28.2127, 10, 24.4548, 10)
    ..cubicTo(22.6365, 10, 21.1002, 11.0545, 20, 12.4906)
    ..cubicTo(18.8998, 11.0545, 17.3635, 10, 15.5452, 10)
    ..close();

  Path _outlinePath() => Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(15.5452, 12)
    ..cubicTo(13.0342, 12, 11.25, 13.905, 11.25, 16.6267)
    ..cubicTo(11.25, 18.9912, 12.5659, 20.7048, 14.5314, 22.4876)
    ..cubicTo(15.1157, 23.0176, 15.7038, 23.5087, 16.3148, 24.019)
    ..cubicTo(16.7646, 24.3946, 17.2269, 24.7807, 17.7093, 25.2003)
    ..cubicTo(18.4947, 25.8835, 19.2814, 26.6141, 19.9988, 27.4215)
    ..cubicTo(20.7144, 26.614, 21.5001, 25.8836, 22.2849, 25.2005)
    ..cubicTo(22.7714, 24.7771, 23.2368, 24.3885, 23.6895, 24.0105)
    ..cubicTo(24.2967, 23.5035, 24.8813, 23.0154, 25.4639, 22.4874)
    ..cubicTo(27.4317, 20.704, 28.75, 18.9906, 28.75, 16.6267)
    ..cubicTo(28.75, 13.905, 26.9658, 12, 24.4548, 12)
    ..cubicTo(23.069, 12, 21.747, 12.8325, 20.8919, 14.5189)
    ..cubicTo(20.7215, 14.8549, 20.3768, 15.0667, 20, 15.0667)
    ..cubicTo(19.6233, 15.0667, 19.2785, 14.8549, 19.1081, 14.5189)
    ..cubicTo(18.2531, 12.8325, 16.931, 12, 15.5452, 12)
    ..close()
    ..moveTo(9.25, 16.6267)
    ..cubicTo(9.25, 12.9484, 11.7873, 10, 15.5452, 10)
    ..cubicTo(17.3146, 10, 18.8683, 10.8364, 20, 12.2306)
    ..cubicTo(21.1317, 10.8364, 22.6854, 10, 24.4548, 10)
    ..cubicTo(28.2127, 10, 30.75, 12.9484, 30.75, 16.6267)
    ..cubicTo(30.75, 19.8761, 28.8739, 22.096, 26.807, 23.9693)
    ..cubicTo(26.2176, 24.5035, 25.5573, 25.0559, 24.9089, 25.5984)
    ..cubicTo(24.4568, 25.9766, 24.0105, 26.35, 23.598, 26.7091)
    ..cubicTo(22.5453, 27.6253, 21.5785, 28.5562, 20.8016, 29.5979)
    ..cubicTo(20.6131, 29.8507, 20.3163, 29.9997, 20.001, 30)
    ..cubicTo(19.6856, 30.0003, 19.3886, 29.8518, 19.1995, 29.5994)
    ..cubicTo(18.4191, 28.557, 17.4501, 27.6257, 16.3967, 26.7093)
    ..cubicTo(15.9862, 26.3522, 15.5434, 25.9817, 15.095, 25.6066)
    ..cubicTo(14.4438, 25.0617, 13.7807, 24.5069, 13.1877, 23.969)
    ..cubicTo(11.1219, 22.0952, 9.25, 19.8754, 9.25, 16.6267)
    ..close();
}
