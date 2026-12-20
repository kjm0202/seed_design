import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../foundations/breakpoint/seed_breakpoint.dart';
import '../../foundations/colors/seed_palette.dart';
import '../../foundations/typography/seed_typography.dart';
import '../../theme/seed_theme.dart';
import 'seed_image_frame.dart' show SeedImageFrameIndicator;

/// Selectable article content. Text locale and scaling remain native.
class SeedArticle extends StatelessWidget {
  /// Creates article content with native Flutter selection and locale handling.
  const SeedArticle({
    super.key,
    required this.child,
    this.selectable = true,
    this.locale,
  });

  /// Text and media making up the article.
  final Widget child;

  /// Wraps the content in [SelectionArea] when true (the default).
  final bool selectable;

  /// Overrides the inherited locale for [child] when provided.
  final Locale? locale;
  @override
  Widget build(BuildContext context) {
    final content = locale == null
        ? child
        : Localizations.override(
            context: context,
            locale: locale,
            child: child,
          );
    return selectable ? SelectionArea(child: content) : content;
  }
}

/// Clips [child] to a proportional box, like SEED's AspectRatio primitive.
class SeedAspectRatio extends StatelessWidget {
  /// Creates a ratio box, defaulting to 4:3.
  const SeedAspectRatio({super.key, this.ratio = 4 / 3, this.child});

  /// Width / height. Defaults to 4 / 3, as in React.
  final double ratio;

  /// Direct text is centered. An ordinary [Image] defaults to [BoxFit.cover].
  /// Other content receives the full clipped bounds.
  final Widget? child;

  Widget? _content() {
    final value = child;
    if (value is Text || value is SeedText) return Center(child: value);
    // Keep custom Image subclasses, nine-patches and explicit fits intact.
    if (value is Image &&
        value.runtimeType == Image &&
        value.fit == null &&
        value.centerSlice == null) {
      return Image(
        key: value.key,
        image: value.image,
        frameBuilder: value.frameBuilder,
        loadingBuilder: value.loadingBuilder,
        errorBuilder: value.errorBuilder,
        semanticLabel: value.semanticLabel,
        excludeFromSemantics: value.excludeFromSemantics,
        width: value.width,
        height: value.height,
        color: value.color,
        opacity: value.opacity,
        colorBlendMode: value.colorBlendMode,
        fit: BoxFit.cover,
        alignment: value.alignment,
        repeat: value.repeat,
        matchTextDirection: value.matchTextDirection,
        gaplessPlayback: value.gaplessPlayback,
        isAntiAlias: value.isAntiAlias,
        filterQuality: value.filterQuality,
      );
    }
    return value;
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: ratio,
    child: ClipRect(child: _content()),
  );
}

/// Breakpoint-aware composition; updates when its actual available width changes.
class SeedResponsive extends StatelessWidget {
  /// Chooses content based on its own available width, not a global width.
  const SeedResponsive({
    super.key,
    required this.small,
    required this.medium,
    this.large,
    this.mediumBreakpoint = 768,
    this.largeBreakpoint = 1280,
  });

  /// Required widgets for widths below and from [mediumBreakpoint].
  final Widget small, medium;

  /// Content for widths at least [largeBreakpoint]; falls back to [medium].
  final Widget? large;

  /// Width thresholds in logical pixels: 768 for medium, 1280 for large.
  final double mediumBreakpoint, largeBreakpoint;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => constraints.maxWidth < mediumBreakpoint
        ? small
        : constraints.maxWidth < largeBreakpoint
        ? medium
        : large ?? medium,
  );
}

/// How much of a wide viewport [SeedLayoutContent] uses.
/// [SeedLayoutDensity.low] caps content at 720px from 768px,
/// [SeedLayoutDensity.medium] caps it at 720px then 1040px from 1280px,
/// and [SeedLayoutDensity.high] keeps it unconstrained.
enum SeedLayoutDensity {
  /// Narrow content up to 720px.
  low,

  /// Responsive 720px/1040px limits.
  medium,

  /// No maximum width.
  high,
}

/// Centers page content within the official widths: low stays at 720 from the
/// `md` breakpoint, medium grows to 1040 at `lg`, and high is unconstrained.
///
/// The enclosing page owns viewport height and scrolling. For a standalone
/// scrollable body, place this widget inside a [SingleChildScrollView].
class SeedLayoutContent extends StatelessWidget {
  /// Creates centered, breakpoint-limited page content.
  const SeedLayoutContent({
    super.key,
    required this.child,
    this.density = SeedLayoutDensity.medium,
  });

  /// Page body to constrain and center.
  final Widget child;

  /// Width regime, defaulting to [SeedLayoutDensity.medium].
  final SeedLayoutDensity density;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final maxWidth = switch (density) {
      SeedLayoutDensity.high => double.infinity,
      _ when width < 768 => double.infinity,
      SeedLayoutDensity.low => 720.0,
      SeedLayoutDensity.medium => width < 1280 ? 720.0 : 1040.0,
    };
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Align(
          alignment: AlignmentDirectional.topStart,
          heightFactor: 1,
          child: child,
        ),
      ),
    );
  }
}

/// Row or column composition with spacing and optional wrapping.
///
/// [wrap] uses Flutter [Wrap], including the same [gap] on both axes;
/// otherwise it uses [Flex] with a main-axis gap.
class SeedFlex extends StatelessWidget {
  /// Creates horizontal flex content unless [direction] overrides the axis.
  const SeedFlex({
    super.key,
    required this.children,
    this.direction = Axis.horizontal,
    this.gap = 0,
    this.wrap = false,
    this.wrapReverse = false,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.mainAxisSize = MainAxisSize.min,
    this.textBaseline = TextBaseline.alphabetic,
  });

  /// Ordered children of the flex layout.
  final List<Widget> children;

  /// Main layout axis; horizontal by default.
  final Axis direction;

  /// Spacing between children in logical pixels, defaulting to zero.
  final double gap;

  /// Uses multi-line wrapping when true; defaults to false.
  final bool wrap;

  /// Stacks wrapped runs in reverse cross-axis order when [wrap] is true.
  final bool wrapReverse;

  /// Main-axis distribution, defaulting to start.
  final MainAxisAlignment mainAxisAlignment;

  /// Cross-axis alignment, defaulting to center.
  final CrossAxisAlignment crossAxisAlignment;

  /// Main-axis size without wrapping, defaulting to [MainAxisSize.min].
  final MainAxisSize mainAxisSize;

  /// Text baseline for horizontal, non-wrapping baseline alignment. Defaults
  /// to [TextBaseline.alphabetic].
  final TextBaseline textBaseline;
  @override
  Widget build(BuildContext context) {
    if (!wrap) {
      return Flex(
        direction: direction,
        mainAxisSize: mainAxisSize,
        spacing: gap,
        mainAxisAlignment: mainAxisAlignment,
        crossAxisAlignment: crossAxisAlignment,
        textBaseline: textBaseline,
        children: children,
      );
    }
    final horizontal = direction == Axis.horizontal;
    final reading = Directionality.maybeOf(context);
    final textDirection = !horizontal && wrapReverse
        ? (reading == TextDirection.rtl ? TextDirection.ltr : TextDirection.rtl)
        : reading;
    final verticalDirection = horizontal && wrapReverse
        ? VerticalDirection.up
        : VerticalDirection.down;
    final alignment = switch (mainAxisAlignment) {
      MainAxisAlignment.start => WrapAlignment.start,
      MainAxisAlignment.end => WrapAlignment.end,
      MainAxisAlignment.center => WrapAlignment.center,
      MainAxisAlignment.spaceBetween => WrapAlignment.spaceBetween,
      MainAxisAlignment.spaceAround => WrapAlignment.spaceAround,
      MainAxisAlignment.spaceEvenly => WrapAlignment.spaceEvenly,
    };
    final flipCrossAxis = horizontal
        ? wrapReverse
        : textDirection == TextDirection.rtl;
    // Keep the same element when alignment changes so keyed children retain
    // their state and focus across transitions to and from stretch.
    return _SeedWrap(
      stretch: crossAxisAlignment == CrossAxisAlignment.stretch,
      textDirection: textDirection,
      verticalDirection: verticalDirection,
      direction: direction,
      spacing: gap,
      runSpacing: gap,
      alignment: alignment,
      crossAxisAlignment: switch (crossAxisAlignment) {
        CrossAxisAlignment.end => WrapCrossAlignment.end,
        CrossAxisAlignment.center => WrapCrossAlignment.center,
        // Stretch from the physical origin of the run, even when flipped.
        CrossAxisAlignment.stretch when flipCrossAxis => WrapCrossAlignment.end,
        _ => WrapCrossAlignment.start,
      },
      children: children,
    );
  }
}

class _SeedWrap extends Wrap {
  const _SeedWrap({
    required this.stretch,
    required super.direction,
    required super.alignment,
    required super.spacing,
    required super.runSpacing,
    required super.textDirection,
    required super.verticalDirection,
    required super.crossAxisAlignment,
    required super.children,
  });

  final bool stretch;

  @override
  RenderWrap createRenderObject(BuildContext context) {
    final render = _RenderSeedWrap();
    updateRenderObject(context, render);
    return render;
  }

  @override
  void updateRenderObject(BuildContext context, _RenderSeedWrap renderObject) {
    super.updateRenderObject(context, renderObject);
    renderObject.stretch = stretch;
  }
}

class _RenderSeedWrap extends RenderWrap {
  bool _stretch = false;
  set stretch(bool value) {
    if (_stretch == value) return;
    _stretch = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    super.performLayout();
    if (!_stretch) return;

    // Adjacent runs can share an offset when one has zero cross extent.
    // Match RenderWrap's line break test before stretching each completed run.
    final horizontal = direction == Axis.horizontal;
    final limit = horizontal ? constraints.maxWidth : constraints.maxHeight;
    double crossSize(RenderBox child) =>
        horizontal ? child.size.height : child.size.width;

    var first = firstChild;
    while (first != null) {
      var used = horizontal ? first.size.width : first.size.height;
      var target = crossSize(first);
      var next = childAfter(first);
      while (next != null) {
        final main = horizontal ? next.size.width : next.size.height;
        if (used + main + spacing - limit > precisionErrorTolerance) break;
        used += main + spacing;
        target = math.max(target, crossSize(next));
        next = childAfter(next);
      }
      for (
        RenderBox? child = first;
        child != null && child != next;
        child = childAfter(child)
      ) {
        if (crossSize(child) < target) {
          final size = horizontal
              ? Size(child.size.width, target)
              : Size(target, child.size.height);
          // Keep the cross axis open above the run minimum. A tight box is a
          // relayout boundary and would hide changes to the natural size from
          // the next run measurement, even with parentUsesSize.
          child.layout(
            BoxConstraints(
              minWidth: size.width,
              maxWidth: horizontal ? size.width : double.infinity,
              minHeight: size.height,
              maxHeight: horizontal ? double.infinity : size.height,
            ),
            parentUsesSize: true,
          );
          // A constraint-dependent child can choose a larger size when given
          // a minimum. Keep it within the run measured by RenderWrap.
          if (crossSize(child) > target) {
            child.layout(BoxConstraints.tight(size), parentUsesSize: true);
          }
        }
      }
      first = next;
    }
  }
}

/// Horizontal [SeedFlex] shorthand; defaults to start and center alignment.
class SeedHStack extends SeedFlex {
  /// Creates a horizontal sequence with optional [SeedFlex.gap] and wrapping.
  const SeedHStack({
    super.key,
    required super.children,
    super.gap,
    super.wrap,
    super.wrapReverse,
    super.mainAxisAlignment,
    super.crossAxisAlignment,
    super.mainAxisSize,
    super.textBaseline,
  });
}

/// Vertical [SeedFlex] shorthand; defaults to start cross-axis alignment.
class SeedVStack extends SeedFlex {
  /// Creates a vertical sequence with optional spacing and wrapping.
  const SeedVStack({
    super.key,
    required super.children,
    super.gap,
    super.wrap,
    super.wrapReverse,
    super.mainAxisAlignment,
    super.crossAxisAlignment = CrossAxisAlignment.start,
    super.mainAxisSize,
  }) : super(direction: Axis.vertical);
}

/// Positioned floating content. Place this as a child of Stack.
class SeedFloat extends StatelessWidget {
  /// Creates a [Positioned.fill] overlay aligned inside its [offset] insets.
  const SeedFloat({
    super.key,
    required this.child,
    this.alignment = AlignmentDirectional.bottomEnd,
    this.offset = EdgeInsets.zero,
  });

  /// Floating content, positioned relative to its enclosing Stack.
  final Widget child;

  /// Position within the available area, defaulting to bottom trailing.
  final AlignmentGeometry alignment;

  /// Insets applied before alignment; defaults to [EdgeInsets.zero].
  final EdgeInsetsGeometry offset;
  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: Padding(
      padding: offset,
      child: Align(alignment: alignment, child: child),
    ),
  );
}

/// Equal-width actions that fill the row, as React's ResponsivePair does with
/// `min-width: 50%` and `flex-grow`. If an action requests more than its share,
/// each takes the full width and the order reverses by default.
/// Actions extending past the available height are clipped at the pair's edge.
class SeedResponsivePair extends MultiChildRenderObjectWidget {
  /// Creates equal-share action slots, stacking in reverse order by default.
  const SeedResponsivePair({
    super.key,
    required super.children,
    this.gap = 0,
    this.wrapReverse = true,
  });

  /// Spacing between actions both horizontally and vertically (default 0).
  final double gap;

  /// False keeps source order when stacked. Defaults to CSS wrap-reverse.
  final bool wrapReverse;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSeedResponsivePair(gap, Directionality.of(context), wrapReverse);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderBox renderObject,
  ) => (renderObject as _RenderSeedResponsivePair).configure(
    gap,
    Directionality.of(context),
    wrapReverse,
  );
}

class _SeedResponsivePairParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderSeedResponsivePair extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SeedResponsivePairParentData>,
        RenderBoxContainerDefaultsMixin<
          RenderBox,
          _SeedResponsivePairParentData
        > {
  _RenderSeedResponsivePair(this._gap, this._direction, this._reverse);
  bool _reverse;
  double _gap;
  TextDirection _direction;
  bool _hasVisualOverflow = false;
  final LayerHandle<ClipRectLayer> _clipRectLayer =
      LayerHandle<ClipRectLayer>();

  void configure(double gap, TextDirection direction, bool reverse) {
    if (_gap == gap && _direction == direction && _reverse == reverse) return;
    _reverse = reverse;
    _gap = gap;
    _direction = direction;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SeedResponsivePairParentData) {
      child.parentData = _SeedResponsivePairParentData();
    }
  }

  double get _totalGap => _gap * math.max(0, childCount - 1);

  Size _layout(BoxConstraints constraints, {required bool dry}) {
    if (childCount == 0) return constraints.smallest;

    Size measure(RenderBox child, BoxConstraints childConstraints) {
      if (dry) return child.getDryLayout(childConstraints);
      child.layout(childConstraints, parentUsesSize: true);
      return child.size;
    }

    void position(RenderBox child, Offset offset) {
      if (!dry) {
        (child.parentData! as _SeedResponsivePairParentData).offset = offset;
      }
    }

    // Use real layout to determine how much width each child asks for. A
    // LayoutBuilder can build its subtree only during layout.
    var width = constraints.maxWidth;
    if (!constraints.hasBoundedWidth) {
      var widest = 0.0;
      for (var child = firstChild; child != null; child = childAfter(child)) {
        widest = math.max(widest, measure(child, const BoxConstraints()).width);
      }
      width = constraints.constrainWidth(widest * childCount + _totalGap);
    }
    final share = math.max(0.0, (width - _totalGap) / childCount);
    var wrapped = _totalGap > width;
    if (constraints.hasBoundedWidth && childCount > 1 && !wrapped) {
      final available = BoxConstraints(maxWidth: width);
      for (var child = firstChild; child != null; child = childAfter(child)) {
        if (measure(child, available).width > share) {
          wrapped = true;
          break;
        }
      }
    }

    if (wrapped) {
      final slot = BoxConstraints.tightFor(width: width);
      var height = _totalGap;
      for (var child = firstChild; child != null; child = childAfter(child)) {
        height += measure(child, slot).height;
      }
      final extra = math.max(0.0, constraints.minHeight - height) / childCount;
      if (!dry) {
        var y = 0.0;
        for (
          var child = _reverse ? lastChild : firstChild;
          child != null;
          child = _reverse ? childBefore(child) : childAfter(child)
        ) {
          if (extra > 0) {
            measure(child, slot.tighten(height: child.size.height + extra));
          }
          position(child, Offset(0, y));
          y += child.size.height + _gap;
        }
      }
      return Size(width, math.max(height, constraints.minHeight));
    }

    final slot = BoxConstraints.tightFor(width: share);
    var height = constraints.minHeight;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      height = math.max(height, measure(child, slot).height);
    }
    if (!dry) {
      final stretched = slot.tighten(height: height);
      var index = 0;
      for (var child = firstChild; child != null; child = childAfter(child)) {
        if (child.size.height < height) measure(child, stretched);
        final x = index++ * (share + _gap);
        position(
          child,
          Offset(_direction == TextDirection.rtl ? width - x - share : x, 0),
        );
      }
    }
    return Size(width, height);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    if (childCount > 0 &&
        constraints.hasBoundedWidth &&
        constraints.hasTightHeight) {
      return constraints.biggest;
    }
    return constraints.constrain(_layout(constraints, dry: true));
  }

  @override
  void performLayout() {
    final contentSize = _layout(constraints, dry: false);
    size = constraints.constrain(contentSize);
    _hasVisualOverflow = contentSize.height > size.height;
  }

  @override
  double computeMinIntrinsicWidth(double height) => getChildrenAsList().fold(
    0.0,
    (width, child) => math.max(width, child.getMinIntrinsicWidth(height)),
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      getChildrenAsList().fold(
            0.0,
            (width, child) =>
                math.max(width, child.getMaxIntrinsicWidth(height)),
          ) *
          childCount +
      _totalGap;

  double _intrinsicHeight(double width) {
    if (childCount == 0) return 0;
    final share = math.max(0.0, (width - _totalGap) / childCount);
    final children = getChildrenAsList();
    final wrapped = children.any(
      (child) => child.getMaxIntrinsicWidth(double.infinity) > share,
    );
    return wrapped
        ? children.fold(
                0.0,
                (sum, child) => sum + child.getMaxIntrinsicHeight(width),
              ) +
              _totalGap
        : children.fold(
            0.0,
            (tallest, child) =>
                math.max(tallest, child.getMaxIntrinsicHeight(share)),
          );
  }

  @override
  double computeMinIntrinsicHeight(double width) => _intrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) => _intrinsicHeight(width);

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _hasVisualOverflow ? Offset.zero & size : null;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_hasVisualOverflow) {
      _clipRectLayer.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        defaultPaint,
        oldLayer: _clipRectLayer.layer,
      );
    } else {
      _clipRectLayer.layer = null;
      defaultPaint(context, offset);
    }
  }

  @override
  void dispose() {
    _clipRectLayer.layer = null;
    super.dispose();
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// Convenient themed page box with padding, decoration, and optional safe area.
class SeedBox extends StatelessWidget {
  /// Creates a decorated Flutter [Container] with optional [SafeArea] wrapping.
  const SeedBox({
    super.key,
    this.child,
    this.padding,
    this.margin,
    this.bleed,
    this.hideFrom,
    this.width,
    this.height,
    this.constraints,
    this.color,
    this.gradient,
    this.boxShadow,
    this.border,
    this.borderRadius,
    this.alignment,
    this.safeArea = false,
    this.clipBehavior = Clip.none,
  }) : assert(margin == null || bleed == null),
       assert(hideFrom != SeedBreakpoint.base);

  /// Inner contents of the box.
  final Widget? child;

  /// Internal [padding] and external [margin] around the box.
  final EdgeInsetsGeometry? padding, margin;

  /// Nonnegative insets to subtract from the decorated box's layout size.
  ///
  /// To cancel padding, pass the same insets to [padding] and [bleed].
  /// For example, use `EdgeInsets.symmetric(horizontal: 16)` for both
  /// inside a parent padded by 16 on each side. The surface extends into
  /// the parent's padding while the content stays aligned. Ancestor clips
  /// and hit-test bounds still apply. Cannot be combined with [margin].
  final EdgeInsetsGeometry? bleed;

  /// Hides the entire box from this viewport breakpoint upwards.
  ///
  /// Accepts [SeedBreakpoint.thresholds]. Unlike [SeedResponsive], this
  /// reads the viewport even when the parent is a narrow column. The hidden
  /// child keeps its state and the box takes the minimum size allowed by
  /// its parent.
  final SeedBreakpoint? hideFrom;

  /// Optional fixed [width] and [height] in logical pixels.
  final double? width, height;

  /// Additional layout limits, merged with explicit dimensions.
  final BoxConstraints? constraints;

  /// Solid decoration color; do not set together with [gradient].
  final Color? color;

  /// Optional gradient background.
  final Gradient? gradient;

  /// Shadow layers, such as `SeedShadows.s2`.
  final List<BoxShadow>? boxShadow;

  /// Optional decoration border.
  final BoxBorder? border;

  /// Optional decoration corner radii.
  final BorderRadiusGeometry? borderRadius;

  /// Placement of [child] inside the box.
  final AlignmentGeometry? alignment;

  /// Wraps the entire box in [SafeArea] when true (default false).
  final bool safeArea;

  /// Decoration clip behavior; defaults to [Clip.none].
  final Clip clipBehavior;
  @override
  Widget build(BuildContext context) {
    final threshold = hideFrom;
    final visible = threshold == null || SeedBreakpoint.of(context) < threshold;
    Widget box = Container(
      width: width,
      height: height,
      constraints: constraints,
      padding: padding,
      margin: margin,
      alignment: alignment,
      decoration: BoxDecoration(
        color: color,
        gradient: gradient,
        boxShadow: boxShadow,
        border: border,
        borderRadius: borderRadius,
      ),
      clipBehavior: clipBehavior,
      child: child,
    );
    if (threshold != null) {
      box = Visibility(visible: visible, maintainState: true, child: box);
    }
    if (bleed != null) {
      final insets = bleed!.resolve(Directionality.maybeOf(context));
      assert(
        insets.isNonNegative &&
            insets.horizontal.isFinite &&
            insets.vertical.isFinite,
      );
      box = _BoxBleed(insets: insets, child: box);
    }
    if (!safeArea) return box;
    return SafeArea(
      left: visible,
      top: visible,
      right: visible,
      bottom: visible,
      child: box,
    );
  }
}

class _BoxBleed extends SingleChildRenderObjectWidget {
  const _BoxBleed({required this.insets, required super.child});

  final EdgeInsets insets;

  @override
  _RenderBoxBleed createRenderObject(BuildContext context) =>
      _RenderBoxBleed(insets);

  @override
  void updateRenderObject(BuildContext context, _RenderBoxBleed renderObject) {
    renderObject.insets = insets;
  }
}

class _RenderBoxBleed extends RenderShiftedBox {
  _RenderBoxBleed(this._insets) : super(null);

  EdgeInsets _insets;

  set insets(EdgeInsets value) {
    if (value == _insets) return;
    _insets = value;
    markNeedsLayout();
  }

  BoxConstraints _expanded(BoxConstraints bounds) => BoxConstraints(
    minWidth: bounds.minWidth + _insets.horizontal,
    maxWidth: bounds.maxWidth + _insets.horizontal,
    minHeight: bounds.minHeight + _insets.vertical,
    maxHeight: bounds.maxHeight + _insets.vertical,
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
    _insets.deflateSize(child!.getDryLayout(_expanded(constraints))),
  );

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final distance = child!.getDryBaseline(_expanded(constraints), baseline);
    return distance == null ? null : distance - _insets.top;
  }

  @override
  void performLayout() {
    final surface = child!;
    surface.layout(_expanded(constraints), parentUsesSize: true);
    size = constraints.constrain(_insets.deflateSize(surface.size));
    (surface.parentData! as BoxParentData).offset = -_insets.topLeft;
  }

  @override
  Rect get paintBounds => -_insets.topLeft & _insets.inflateSize(size);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // A padding ancestor can forward hits beyond our reported layout size.
    if (!hitTestChildren(result, position: position)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}

/// Keeps [child] available to assistive technology without painting it.
///
/// Takes the minimum space allowed by the parent. Give [child] room to lay
/// out normally so its semantics have nonempty bounds. Avoid tightly clipped
/// or zero-sized parents. Pointer hits and keyboard focus are disabled, but
/// semantic actions remain available. Use for supplemental content such as
/// an accessible heading, never as the only way to perform a required action.
class SeedVisuallyHidden extends StatelessWidget {
  /// Hides [child] visually while keeping its semantics.
  const SeedVisuallyHidden({super.key, required this.child});

  /// The heading, control or other accessible content.
  final Widget child;

  @override
  Widget build(BuildContext context) => _HiddenLayout(
    child: ExcludeFocus(child: Semantics(container: true, child: child)),
  );
}

class _HiddenLayout extends SingleChildRenderObjectWidget {
  const _HiddenLayout({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHiddenLayout();
}

// Keep the semantics boundary on the naturally sized child. Offstage drops
// the subtree and IgnorePointer removes its semantic tap actions.
class _RenderHiddenLayout extends RenderPositionedBox {
  _RenderHiddenLayout()
    : super(alignment: Alignment.topLeft, widthFactor: 0, heightFactor: 0);

  // A hidden heading must not increase the height of a baseline-aligned row.
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => null;

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) => null;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;

  @override
  bool paintsChild(RenderBox child) => false;

  @override
  void paint(PaintingContext context, Offset offset) {}
}

/// Themed text with optional style overrides and native text selection.
class SeedText extends StatelessWidget {
  /// Creates styled text, defaulting to the current t5 regular typography.
  const SeedText(
    this.data, {
    super.key,
    this.style,
    this.color,
    this.fontSize,
    this.fontWeight,
    this.lineHeight,
    this.decoration,
    this.maxLines,
    this.overflow,
    this.textAlign,
    this.softWrap = true,
    this.selectable = false,
    this.locale,
  });

  /// Text to display.
  final String data;

  /// Base style; null uses the current SEED t5 regular typography.
  final TextStyle? style;

  /// Overrides the style color. Defaults to neutral, or static white inside
  /// a [SeedImageFrameIndicator]. A custom [TextStyle.foreground] paint wins.
  final Color? color;

  /// Logical pixel size and line height multiplier. With no explicit height
  /// in [lineHeight] or [style], a supplied size matching a [SeedFontSize]
  /// uses its paired [SeedLineHeight]. Other sizes use a multiplier of 1.
  /// Use `lineHeight: 1` for a raw size that coincides with a token.
  final double? fontSize, lineHeight;

  /// Font weight override applied after [style].
  final FontWeight? fontWeight;

  /// Text decoration override applied after [style].
  final TextDecoration? decoration;

  /// Maximum number of displayed lines, if constrained. A single line
  /// collapses spaces, tabs and line breaks as in CSS nowrap.
  final int? maxLines;

  /// Overflow override; defaults to ellipsis when [maxLines] is specified.
  final TextOverflow? overflow;

  /// Alignment of text lines within the paragraph.
  final TextAlign? textAlign;

  /// [softWrap] defaults to true; [selectable] defaults to false and wraps
  /// the paragraph in a native [SelectionArea] when enabled.
  final bool softWrap, selectable;

  /// Optional text shaping locale, independent of selection.
  final Locale? locale;

  static final _singleLineWhitespace = RegExp(r'[ \t\r\n]+');
  static final _lineHeights = <double, double>{
    SeedFontSize.t1: SeedLineHeight.t1,
    SeedFontSize.t2: SeedLineHeight.t2,
    SeedFontSize.t3: SeedLineHeight.t3,
    SeedFontSize.t4: SeedLineHeight.t4,
    SeedFontSize.t5: SeedLineHeight.t5,
    SeedFontSize.t6: SeedLineHeight.t6,
    SeedFontSize.t7: SeedLineHeight.t7,
    SeedFontSize.t8: SeedLineHeight.t8,
    SeedFontSize.t9: SeedLineHeight.t9,
    SeedFontSize.t10: SeedLineHeight.t10,
    SeedFontSize.t11: SeedLineHeight.t11,
    SeedFontSize.t12: SeedLineHeight.t12,
    SeedFontSize.t13: SeedLineHeight.t13,
    SeedFontSize.t14: SeedLineHeight.t14,
  };

  double? get _height {
    final size = fontSize;
    if (size == null || style?.height != null) return lineHeight;
    final pixels = _lineHeights[size];
    return lineHeight ?? (pixels == null ? 1.0 : pixels / size);
  }

  Color _defaultColor(BuildContext context) {
    final inherited = DefaultTextStyle.of(context).style.color;
    if (inherited == SeedPalette.staticWhite &&
        context.findAncestorWidgetOfExactType<SeedImageFrameIndicator>() !=
            null) {
      return SeedPalette.staticWhite;
    }
    return context.seedColor.fg.neutral;
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = (style ?? context.seedTypography.t5Regular).copyWith(
      color: color ?? style?.color ?? _defaultColor(context),
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: _height,
      decoration: decoration,
    );
    final display = maxLines == 1
        ? data.replaceAll(_singleLineWhitespace, ' ')
        : data;
    final text = Text(
      display,
      semanticsLabel: display == data ? null : data,
      style: effectiveStyle,
      maxLines: maxLines,
      overflow: overflow ?? (maxLines != null ? TextOverflow.ellipsis : null),
      textAlign: textAlign,
      softWrap: softWrap,
      locale: locale,
    );
    return selectable ? SelectionArea(child: text) : text;
  }
}
