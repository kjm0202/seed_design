import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Grid preference shared by the active and retained component previews.
class ShowcaseGrid extends InheritedNotifier<ValueNotifier<bool>> {
  const ShowcaseGrid({
    super.key,
    required ValueNotifier<bool> showGrid,
    required super.child,
  }) : super(notifier: showGrid);

  static ValueNotifier<bool> of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShowcaseGrid>()!.notifier!;
}

/// Mirrors the four CSS background layers in ComponentShowcase.css.ts.
class ShowcaseGridPainter extends CustomPainter {
  const ShowcaseGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Only the grid layers blend with one another. The page behind the
    // transparent background must not participate in the difference blend.
    canvas.saveLayer(Offset.zero & size, Paint());
    final paint = Paint()
      ..isAntiAlias = false
      ..blendMode = BlendMode.difference;
    for (final step in [16.0, 64.0]) {
      paint.color = Color.fromRGBO(130, 130, 130, step == 16 ? .25 : .5);
      final start = 16.0 % step;
      for (var x = start; x < size.width; x += step) {
        canvas.drawRect(Rect.fromLTWH(x, 0, 1, size.height), paint);
      }
      for (var y = start; y < size.height; y += step) {
        canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1), paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ShowcaseGridPainter oldDelegate) => false;
}

/// ComponentShowcase's auto rows share spare height, including the last row.
/// Keep keyed cells under one parent when expanding another variant to All.
class ShowcaseRows extends MultiChildRenderObjectWidget {
  const ShowcaseRows({
    super.key,
    required this.columns,
    required super.children,
  }) : assert(columns > 0);

  final int columns;

  @override
  RenderBox createRenderObject(BuildContext context) =>
      _RenderShowcaseRows(columns);

  @override
  void updateRenderObject(BuildContext context, RenderBox renderObject) {
    (renderObject as _RenderShowcaseRows).columns = columns;
  }
}

class _CellData extends ContainerBoxParentData<RenderBox> {}

class _RenderShowcaseRows extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _CellData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _CellData> {
  _RenderShowcaseRows(this._columns);

  static const _gap = 16.0;
  int _columns;
  set columns(int value) {
    if (value == _columns) return;
    _columns = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _CellData) child.parentData = _CellData();
  }

  @override
  void performLayout() {
    final cells = getChildrenAsList();
    final gaps = _gap * (_columns - 1);
    final available = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : constraints.minWidth;
    final widths = List.filled(_columns, 0.0);
    // Under horizontal scroll, reserve each column's intrinsic minimum
    // before dividing the remaining space (e.g. unequal avatar diameters).
    // Bounded form labels instead wrap inside equal-width columns.
    if (!constraints.hasBoundedWidth) {
      for (var i = 0; i < cells.length; i++) {
        final column = i % _columns;
        widths[column] = math.max(
          widths[column],
          cells[i].getMaxIntrinsicWidth(double.infinity),
        );
      }
    }
    var remaining = math.max(0.0, available - gaps);
    var flexible = _columns;
    for (final minimum in (widths.toList()..sort()).reversed) {
      if (minimum <= remaining / flexible) break;
      remaining -= minimum;
      flexible--;
    }
    final share = flexible == 0 ? 0.0 : remaining / flexible;
    final left = <double>[];
    var width = 0.0;
    for (var i = 0; i < _columns; i++) {
      widths[i] = math.max(widths[i], share);
      if (i > 0) width += _gap;
      left.add(width);
      width += widths[i];
    }
    final tracks = List.filled((cells.length / _columns).ceil(), 0.0);
    for (var i = 0; i < cells.length; i++) {
      cells[i].layout(
        BoxConstraints.tightFor(width: widths[i % _columns]),
        parentUsesSize: true,
      );
      final row = i ~/ _columns;
      tracks[row] = math.max(tracks[row], cells[i].size.height);
    }
    final height =
        tracks.fold<double>(0.0, (a, b) => a + b) +
        math.max(0, tracks.length - 1) * _gap;
    size = constraints.constrain(Size(width, height));
    if (tracks.isEmpty) return;
    final extra = math.max(0.0, size.height - height) / tracks.length;
    var top = 0.0;
    for (var i = 0; i < cells.length; i++) {
      final data = cells[i].parentData! as _CellData;
      data.offset = Offset(left[i % _columns], top);
      if ((i + 1) % _columns == 0) top += tracks[i ~/ _columns] + _gap + extra;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
