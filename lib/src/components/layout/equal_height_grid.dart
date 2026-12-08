import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Internal bounded-width grid with equally tall, content-sized tracks.
/// Measures real children so slots can use LayoutBuilder without an intrinsic pass.
class EqualHeightGrid extends MultiChildRenderObjectWidget {
  /// Lays out [children] in reading order with equal column widths.
  const EqualHeightGrid({
    super.key,
    required this.columns,
    this.gap = 0,
    this.useColumnLayout = false,
    required super.children,
  }) : assert(!useColumnLayout || columns == 1);

  /// Number of columns, including an incomplete last row.
  final int columns;

  /// Space between neighboring tracks on both axes.
  final double gap;

  /// Uses ordinary Column sizing in one column while keeping the same children.
  final bool useColumnLayout;

  TextDirection? _directionOf(BuildContext context) => useColumnLayout
      ? Directionality.maybeOf(context)
      : Directionality.of(context);

  @override
  RenderBox createRenderObject(BuildContext context) =>
      _GridLayout(columns, gap, _directionOf(context), useColumnLayout);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderBox renderObject,
  ) => (renderObject as _GridLayout).configure(
    columns,
    gap,
    _directionOf(context),
    useColumnLayout,
  );
}

class _GridLayout extends RenderFlex {
  _GridLayout(
    this._columns,
    double gap,
    TextDirection? direction,
    this._useColumnLayout,
  ) : super(
        direction: Axis.vertical,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        textDirection: direction,
        spacing: gap,
      );

  int _columns;
  bool _useColumnLayout;

  void configure(
    int columns,
    double gap,
    TextDirection? direction,
    bool useColumnLayout,
  ) {
    if (_columns != columns || _useColumnLayout != useColumnLayout) {
      _columns = columns;
      _useColumnLayout = useColumnLayout;
      markNeedsLayout();
    }
    spacing = gap;
    textDirection = direction;
  }

  double _cellWidth(BoxConstraints constraints) =>
      math.max(0, (constraints.maxWidth - (_columns - 1) * spacing) / _columns);

  int get _rows => (childCount + _columns - 1) ~/ _columns;
  double get _totalGap => math.max(0, _rows - 1) * spacing;

  @override
  double computeMinIntrinsicWidth(double height) =>
      _useColumnLayout ? super.computeMinIntrinsicWidth(height) : 0;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _useColumnLayout ? super.computeMaxIntrinsicWidth(height) : 0;

  @override
  double computeMinIntrinsicHeight(double width) =>
      _useColumnLayout ? super.computeMinIntrinsicHeight(width) : 0;

  @override
  double computeMaxIntrinsicHeight(double width) {
    if (_useColumnLayout) return super.computeMaxIntrinsicHeight(width);
    final cellWidth = _cellWidth(BoxConstraints(maxWidth: width));
    var tallest = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      tallest = math.max(tallest, child.getMaxIntrinsicHeight(cellWidth));
    }
    return _rows * tallest + _totalGap;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    if (_useColumnLayout) return super.computeDryLayout(constraints);
    if (constraints.hasTightHeight) return constraints.biggest;
    final cell = BoxConstraints.tightFor(width: _cellWidth(constraints));
    var tallest = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      tallest = math.max(tallest, child.getDryLayout(cell).height);
    }
    return constraints.constrain(
      Size(constraints.maxWidth, _rows * tallest + _totalGap),
    );
  }

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) =>
      _useColumnLayout ? super.computeDryBaseline(constraints, baseline) : null;

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _useColumnLayout ? super.computeDistanceToActualBaseline(baseline) : null;

  @override
  void performLayout() {
    if (_useColumnLayout) {
      super.performLayout();
      return;
    }
    final width = _cellWidth(constraints);
    final cell = BoxConstraints.tightFor(width: width);
    if (constraints.hasTightHeight) {
      size = constraints.biggest;
    } else {
      var tallest = 0.0;
      for (var child = firstChild; child != null; child = childAfter(child)) {
        child.layout(cell, parentUsesSize: true);
        tallest = math.max(tallest, child.size.height);
      }
      size = constraints.constrain(
        Size(constraints.maxWidth, _rows * tallest + _totalGap),
      );
    }
    final height = _rows == 0
        ? 0.0
        : math.max(0.0, (size.height - _totalGap) / _rows);
    var index = 0;
    for (
      var child = firstChild;
      child != null;
      child = childAfter(child), index++
    ) {
      if (constraints.hasTightHeight || child.size.height > height) {
        child.layout(BoxConstraints.tightFor(width: width, height: height));
      } else if (child.size.height < height) {
        // Short segments can grow again when their label or text scale changes.
        child.layout(cell.copyWith(minHeight: height), parentUsesSize: true);
      }
      final dx = (index % _columns) * (width + spacing);
      (child.parentData! as FlexParentData).offset = Offset(
        textDirection == TextDirection.ltr ? dx : size.width - width - dx,
        (index ~/ _columns) * (height + spacing),
      );
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_useColumnLayout) {
      super.paint(context, offset);
    } else {
      defaultPaint(context, offset);
    }
  }
}
