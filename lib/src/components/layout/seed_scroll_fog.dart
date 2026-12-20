import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/seed_theme.dart';
import '../../foundations/gradient/seed_gradient.dart';

/// Placement of [SeedScrollFog].
/// [SeedScrollFogPlacement.top] and [SeedScrollFogPlacement.bottom] use a vertical
/// gradient; [SeedScrollFogPlacement.left] and
/// [SeedScrollFogPlacement.right] use a horizontal gradient.
enum SeedScrollFogPlacement {
  /// Upper edge.
  top,

  /// Lower edge.
  bottom,

  /// Physical left edge.
  left,

  /// Physical right edge.
  right,
}

/// Scroll Fog component of SEED Design System.
///
/// Overlays a subtle gradient fade at the edges of scrollable areas
/// indicating to the user that more content is available.
///
/// The fog stays visible at scroll boundaries. Give the scrollable content
/// padding at least as deep as [size] so endpoint items remain unobscured,
/// and set [color] to match the surface behind the scrollable area.
class SeedScrollFog extends StatelessWidget {
  /// Edge at which fading begins.
  final SeedScrollFogPlacement placement;

  /// Fade depth in logical pixels; null uses 20.
  final double? size;

  /// Solid surface color to fade into; null uses the themed layer background.
  final Color? color;

  /// Use the two-stop gradient of scrollable panel bodies instead of the
  /// standalone ScrollFog fade-mask token.
  final bool linear;

  /// Creates a noninteractive colored edge fade.
  const SeedScrollFog({
    super.key,
    required this.placement,
    this.size,
    this.color,
    this.linear = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final Color fogColor = color ?? colors.bg.layerDefault;

    double effectiveSize;
    Alignment begin;
    Alignment end;

    switch (placement) {
      case SeedScrollFogPlacement.top:
        effectiveSize = size ?? 20.0;
        begin = Alignment.topCenter;
        end = Alignment.bottomCenter;
        break;
      case SeedScrollFogPlacement.bottom:
        effectiveSize = size ?? 20.0;
        begin = Alignment.bottomCenter;
        end = Alignment.topCenter;
        break;
      case SeedScrollFogPlacement.left:
        effectiveSize = size ?? 20.0;
        begin = Alignment.centerLeft;
        end = Alignment.centerRight;
        break;
      case SeedScrollFogPlacement.right:
        effectiveSize = size ?? 20.0;
        begin = Alignment.centerRight;
        end = Alignment.centerLeft;
        break;
    }

    final isVertical =
        placement == SeedScrollFogPlacement.top ||
        placement == SeedScrollFogPlacement.bottom;

    return IgnorePointer(
      child: Container(
        width: isVertical ? double.infinity : effectiveSize,
        height: isVertical ? effectiveSize : double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: begin,
            end: end,
            // Covers what the official mask would hide: 1 - mask at each stop.
            colors: linear
                ? [fogColor, fogColor.withValues(alpha: 0)]
                : SeedGradients.fadeMask().colors
                      .map(
                        (color) => fogColor.withValues(
                          alpha: (1 - color.a) * fogColor.a,
                        ),
                      )
                      .toList(),
            stops: linear ? null : SeedGradients.fadeMask().stops,
          ),
        ),
      ),
    );
  }
}

/// Fades the edges of [child] itself, as React's ScrollFog mask does, so no
/// surface color is needed and any background shows through.
class SeedScrollFogMask extends StatelessWidget {
  /// Masks [child] itself, allowing any background to show through.
  const SeedScrollFogMask({
    super.key,
    required this.child,
    this.placement = const {
      SeedScrollFogPlacement.top,
      SeedScrollFogPlacement.bottom,
    },
    this.size = 20,
    this.sizes = const {},
  });

  /// Content whose outer edges become transparent.
  final Widget child;

  /// Edges to fade; defaults to top and bottom. Changing edges keeps [child]
  /// mounted.
  final Set<SeedScrollFogPlacement> placement;

  /// Default fade depth in logical pixels; defaults to 20. A shorter viewport
  /// shows the portion of the fade that fits.
  final double size;

  /// Per-placement fade depths. A missing or zero depth uses [size].
  final Map<SeedScrollFogPlacement, double> sizes;

  @override
  Widget build(BuildContext context) {
    final depths = <SeedScrollFogPlacement, double>{};
    for (final side in SeedScrollFogPlacement.values) {
      if (placement.contains(side)) {
        final override = sizes[side];
        final depth = override == null || override == 0 ? size : override;
        if (depth > 0 || depth.isNaN) depths[side] = depth;
      }
    }
    return _ScrollFogMask(depths: depths, child: child);
  }
}

class _ScrollFogMask extends SingleChildRenderObjectWidget {
  const _ScrollFogMask({required this.depths, required super.child});

  final Map<SeedScrollFogPlacement, double> depths;

  @override
  _RenderScrollFogMask createRenderObject(BuildContext context) =>
      _RenderScrollFogMask(depths);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderScrollFogMask renderObject,
  ) {
    renderObject.depths = depths;
  }
}

class _RenderScrollFogMask extends RenderProxyBox {
  _RenderScrollFogMask(this._depths);

  Map<SeedScrollFogPlacement, double> _depths;
  final _layers = <SeedScrollFogPlacement, _ScrollFogEdgeLayer>{};

  @override
  bool get alwaysNeedsCompositing => _depths.isNotEmpty;

  set depths(Map<SeedScrollFogPlacement, double> value) {
    if (mapEquals(_depths, value)) return;
    final wasCompositing = alwaysNeedsCompositing;
    _depths = value;
    _layers.removeWhere((side, edge) {
      if (value.containsKey(side)) return false;
      edge.handle.layer = null;
      return true;
    });
    if (wasCompositing != alwaysNeedsCompositing) {
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_depths.isEmpty || size.isEmpty) {
      super.paint(context, offset);
      return;
    }

    // Intersect active masks in the layer tree while keeping a single render
    // parent for the child. This also masks any composited layers it paints.
    assert(needsCompositing);
    final bounds = offset & size;
    final edges = _depths.entries.iterator;
    void paintNext(PaintingContext context, Offset offset) {
      if (!edges.moveNext()) {
        super.paint(context, offset);
        return;
      }
      final MapEntry(key: side, value: depth) = edges.current;
      final edge = _layers.putIfAbsent(side, _ScrollFogEdgeLayer.new);
      final layer = edge.update(side, depth, bounds);
      context.pushLayer(layer, paintNext, offset);
    }

    paintNext(context, offset);
  }

  @override
  void dispose() {
    for (final edge in _layers.values) {
      edge.handle.layer = null;
    }
    super.dispose();
  }
}

class _ScrollFogEdgeLayer {
  static final _fade = SeedGradients.fadeMask();

  final handle = LayerHandle<ShaderMaskLayer>();
  (Offset, Offset)? _gradientLine;

  ShaderMaskLayer update(
    SeedScrollFogPlacement side,
    double depth,
    Rect bounds,
  ) {
    final (start, direction, length) = switch (side) {
      SeedScrollFogPlacement.top => (
        Offset.zero,
        const Offset(0, 1),
        bounds.height,
      ),
      SeedScrollFogPlacement.bottom => (
        Offset(0, bounds.height),
        const Offset(0, -1),
        bounds.height,
      ),
      SeedScrollFogPlacement.left => (
        Offset.zero,
        const Offset(1, 0),
        bounds.width,
      ),
      SeedScrollFogPlacement.right => (
        Offset(bounds.width, 0),
        const Offset(-1, 0),
        bounds.width,
      ),
    };
    // Keep the old full-axis fallback for non-finite depths. Finite depths use
    // the recipe's absolute stop positions even when the end lies outside.
    final end = start + direction * (depth.isFinite ? depth : length);
    final layer = handle.layer ??= ShaderMaskLayer(blendMode: BlendMode.dstIn);
    if (_gradientLine != (start, end)) {
      _gradientLine = (start, end);
      layer.shader = ui.Gradient.linear(start, end, _fade.colors, _fade.stops);
    }
    return layer..maskRect = bounds;
  }
}
