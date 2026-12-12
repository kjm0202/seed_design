import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

/// Equal-width grid with intrinsic row heights and explicit row/column spans.
/// Flutter [SeedGridItem.column] / [SeedGridItem.row] indices are zero-based;
/// the React-compatible start/end grid lines are one-based. Omitted indices
/// use the next free cell with CSS sparse auto-placement.
class SeedGrid extends MultiChildRenderObjectWidget {
  /// Creates a sparse, equal-column grid with optional fixed rows and spans.
  const SeedGrid({
    super.key,
    super.children,
    this.columns,
    this.rows,
    this.autoFlow = Axis.horizontal,
    this.gap = 0,
    this.rowGap,
    this.columnGap,
    this.fillHeight = false,
  }) : assert(columns == null || columns > 0),
       assert(rows == null || rows > 0);

  /// [columns] fixes the column count; [rows] can fix the row count. Omitted
  /// columns default to one for row flow, or are inferred from rows in column
  /// flow. Both values, when supplied, must be positive. Mounting or updating
  /// a grid with a nonpositive count throws [ArgumentError] with asserts off.
  final int? columns, rows;

  /// Auto-placement direction; [Axis.horizontal] means CSS row flow (default).
  final Axis autoFlow;
  int get _columnCount {
    final columns = this.columns;
    final rows = this.rows;
    if (columns != null && columns <= 0) {
      throw ArgumentError.value(columns, 'columns', 'Must be positive');
    }
    if (rows != null && rows <= 0) {
      throw ArgumentError.value(rows, 'rows', 'Must be positive');
    }
    // Row flow without columns is a single implicit column, as in CSS Grid.
    return columns ??
        (rows == null || autoFlow == Axis.horizontal
            ? 1
            : (children.length / rows).ceil().clamp(1, 1000000));
  }

  /// Default spacing in logical pixels, used on both axes unless overridden.
  final double gap;

  /// Axis-specific spacing overrides for [gap], in logical pixels.
  final double? rowGap, columnGap;

  /// Distributes spare bounded height across rows when true; defaults to false.
  final bool fillHeight;
  @override
  RenderObject createRenderObject(BuildContext context) => RenderSeedGrid(
    _columnCount,
    rowGap ?? gap,
    columnGap ?? gap,
    fillHeight,
    Directionality.of(context),
    rows,
    autoFlow,
  ).._hasExplicitColumns = columns != null;
  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderSeedGrid renderObject,
  ) {
    final hasExplicitColumns = columns != null;
    if (renderObject._hasExplicitColumns != hasExplicitColumns) {
      renderObject._hasExplicitColumns = hasExplicitColumns;
      renderObject.markNeedsLayout();
    }
    renderObject.configure(
      _columnCount,
      rowGap ?? gap,
      columnGap ?? gap,
      fillHeight,
      Directionality.of(context),
      rows,
      autoFlow,
    );
  }
}

/// Assigns CSS-style grid start/end lines or Flutter-style indices and spans.
/// The child must be placed directly under [SeedGrid].
class SeedGridItem extends ParentDataWidget<SeedGridParentData> {
  /// Span value for the whole grid, as React's `colSpan="full"`.
  static const int full = -1;

  /// Grid lines `colStart`, `colEnd`, `rowStart` and `rowEnd` are one-based.
  /// Negative end lines count back from the last explicit line (`-1`).
  /// Reversed row lines are swapped and equal row lines occupy one row.
  /// An explicit `rowSpan: SeedGridItem.full` takes precedence over row lines.
  /// The Flutter `column` and `row` indices are zero-based.
  const SeedGridItem({
    super.key,
    required super.child,
    int? column,
    int? row,
    int? columnSpan,
    int? rowSpan,
    int? colSpan,
    int? colStart,
    int? colEnd,
    int? rowStart,
    int? rowEnd,
  }) : column = (colSpan ?? columnSpan) == full
           ? 0
           : colStart != null
           ? colStart - 1
           : colEnd != null
           ? (colEnd < 0 ? null : colEnd - 2)
           : column,
       row = rowSpan == full
           ? 0
           : rowStart != null
           ? (rowEnd != null && rowEnd >= 0 && rowEnd < rowStart
                     ? rowEnd
                     : rowStart) -
                 1
           : rowEnd != null
           ? (rowEnd < 0 ? null : rowEnd - 2)
           : row,
       columnSpan = (colSpan ?? columnSpan) == full
           ? full
           : colStart != null && colEnd != null && colEnd >= 0
           ? colEnd - colStart
           : colStart != null || colEnd != null
           ? 1
           : colSpan ?? columnSpan ?? 1,
       rowSpan = rowSpan == full
           ? full
           : rowStart != null &&
                 rowEnd != null &&
                 rowEnd >= 0 &&
                 rowStart != rowEnd
           ? (rowStart < rowEnd ? rowEnd - rowStart : rowStart - rowEnd)
           : rowStart != null || rowEnd != null
           ? 1
           : rowSpan ?? 1,
       _negativeColumnEnd =
           (colSpan ?? columnSpan) != full && colEnd != null && colEnd < 0
           ? colEnd
           : null,
       _negativeRowEnd = rowSpan != full && rowEnd != null && rowEnd < 0
           ? rowEnd
           : null;

  /// Zero-based [column] and [row] placement. Null leaves the axis to
  /// automatic placement unless an end line is resolved during layout.
  final int? column, row;

  /// Number of columns and rows occupied; [full] can indicate full span.
  /// An axis with a negative end line has its span resolved during layout.
  final int columnSpan, rowSpan;
  final int? _negativeColumnEnd, _negativeRowEnd;
  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as SeedGridParentData;
    final negativeEnds = _negativeColumnEnd == null && _negativeRowEnd == null
        ? null
        : (column: _negativeColumnEnd, row: _negativeRowEnd);
    if (data.column != column ||
        data.row != row ||
        data.columnSpan != columnSpan ||
        data.rowSpan != rowSpan ||
        _negativeGridEnds[data] != negativeEnds) {
      data.column = column;
      data.row = row;
      data.columnSpan = columnSpan;
      data.rowSpan = rowSpan;
      _negativeGridEnds[data] = negativeEnds;
      renderObject.parent?.markNeedsLayout();
    }
  }

  @override
  Type get debugTypicalAncestorWidgetClass => SeedGrid;
}

/// Render-side grid placement information set by [SeedGridItem].
class SeedGridParentData extends ContainerBoxParentData<RenderBox> {
  /// Optional zero-based column and row indices, or null for auto-placement.
  int? column, row;

  /// Column and row spans; each defaults to one.
  int columnSpan = 1, rowSpan = 1;
}

// Keep negative ends associated with the parent data, including implementations
// supplied by clients that only implement its public fields.
final _negativeGridEnds = Expando<({int? column, int? row})>();

typedef _SeedGridCandidate = ({
  RenderBox child,
  int? row,
  int? column,
  int rowSpan,
  int columnSpan,
});

class _SeedPlacement {
  const _SeedPlacement(
    this.child,
    this.row,
    this.column,
    this.rowSpan,
    this.columnSpan,
  );
  final RenderBox child;
  final int row, column, rowSpan, columnSpan;
}

/// Render object implementing [SeedGrid] sparse placement and intrinsic row sizing.
class RenderSeedGrid extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, SeedGridParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, SeedGridParentData> {
  /// Creates a grid renderer configured with resolved columns, gaps, and flow.
  RenderSeedGrid(
    this._columns,
    this._rowGap,
    this._columnGap,
    this._fill,
    this._direction,
    this._rows,
    this._flow,
  );
  int _columns;
  bool _hasExplicitColumns = true;
  int? _rows;
  Axis _flow;
  double _rowGap, _columnGap;
  bool _fill;
  TextDirection _direction;

  /// Updates layout configuration and marks the grid dirty when it changes.
  void configure(
    int columns,
    double rowGap,
    double columnGap,
    bool fill,
    TextDirection direction,
    int? rows,
    Axis flow,
  ) {
    if (_columns == columns &&
        _rowGap == rowGap &&
        _columnGap == columnGap &&
        _fill == fill &&
        _direction == direction &&
        _rows == rows &&
        _flow == flow) {
      return;
    }
    _rows = rows;
    _flow = flow;
    _columns = columns;
    _rowGap = rowGap;
    _columnGap = columnGap;
    _fill = fill;
    _direction = direction;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! SeedGridParentData) {
      child.parentData = SeedGridParentData();
    }
  }

  (int, int) _resolveNegativeEnd(int? start, int end, int trackCount) {
    final endIndex = math.max(0, trackCount + 1 + end);
    if (start == null) return (math.max(0, endIndex - 1), 1);
    return (math.min(start, endIndex), math.max(1, (endIndex - start).abs()));
  }

  // CSS Grid auto-placement: definite items first, then the rest in order with a
  // sparse cursor that never goes back to fill earlier holes.
  List<_SeedPlacement> _placements() {
    final occupied = <(int, int)>{};
    final placed = <_SeedPlacement>[];
    bool free(int row, int column, int rowSpan, int span) {
      for (var y = row; y < row + rowSpan; y++) {
        for (var x = column; x < column + span; x++) {
          if (occupied.contains((y, x))) return false;
        }
      }
      return true;
    }

    void place(_SeedGridCandidate item, int row, int column) {
      for (var y = row; y < row + item.rowSpan; y++) {
        for (var x = column; x < column + item.columnSpan; x++) {
          occupied.add((y, x));
        }
      }
      placed.add(
        _SeedPlacement(item.child, row, column, item.rowSpan, item.columnSpan),
      );
    }

    final locked = <_SeedGridCandidate>[], automatic = <_SeedGridCandidate>[];
    final columnFlow = _flow == Axis.vertical && _rows != null;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as SeedGridParentData;
      var column = data.column, row = data.row;
      var columnSpan = data.columnSpan == SeedGridItem.full
          ? _columns
          : data.columnSpan;
      var rowSpan = data.rowSpan == SeedGridItem.full
          ? (_rows ?? 1)
          : data.rowSpan;
      final negativeEnds = _negativeGridEnds[data];
      if (negativeEnds?.column case final int end) {
        (column, columnSpan) = _resolveNegativeEnd(
          column,
          end,
          _hasExplicitColumns ? _columns : 0,
        );
      }
      if (negativeEnds?.row case final int end) {
        (row, rowSpan) = _resolveNegativeEnd(row, end, _rows ?? 0);
      }
      columnSpan = columnSpan.clamp(1, _columns);
      column = column?.clamp(0, _columns - columnSpan);
      row = row == null ? null : math.max(0, row);
      final item = (
        child: child,
        row: row,
        column: column,
        rowSpan: rowSpan,
        columnSpan: columnSpan,
      );
      if (row != null && column != null) {
        place(item, row, column);
      } else if (columnFlow ? column != null : row != null) {
        locked.add(item);
      } else {
        automatic.add(item);
      }
    }

    // Items locked to the flow's major line keep a separate cursor per line.
    final lineCursors = <int, int>{};
    for (final item in locked) {
      final span = item.columnSpan;
      if (columnFlow) {
        final column = item.column!;
        var row = lineCursors[column] ?? 0;
        while (!free(row, column, item.rowSpan, span)) {
          row++;
        }
        place(item, row, column);
        lineCursors[column] = row + item.rowSpan;
      } else {
        var row = item.row!;
        var column = lineCursors[row] ?? 0;
        while (column + span > _columns ||
            !free(row, column, item.rowSpan, span)) {
          if (column + span >= _columns) {
            row++;
            column = lineCursors[row] ?? 0;
          } else {
            column++;
          }
        }
        place(item, row, column);
        lineCursors[row] = column + span;
      }
    }

    var cursorRow = 0, cursorColumn = 0;
    // Column flow continues in implicit rows once the fixed columns are full.
    var implicitRows = false;
    for (final item in automatic) {
      final span = item.columnSpan;
      if (columnFlow && !implicitRows && item.row != null) {
        // CSS column flow with a definite row: the cursor moves to that row,
        // advancing a column if the row is above the cursor.
        final row = item.row!;
        if (row < cursorRow) cursorColumn++;
        while (cursorColumn + span <= _columns &&
            !free(row, cursorColumn, item.rowSpan, span)) {
          cursorColumn++;
        }
        if (cursorColumn + span <= _columns) {
          place(item, row, cursorColumn);
          cursorRow = row + item.rowSpan;
          continue;
        }
        implicitRows = true;
        cursorRow = _rows!;
        cursorColumn = 0;
      }
      if (columnFlow && !implicitRows) {
        while (!implicitRows) {
          if (cursorRow + item.rowSpan > _rows!) {
            cursorRow = 0;
            cursorColumn++;
          }
          if (cursorColumn + span > _columns) {
            implicitRows = true;
            cursorRow = _rows!;
            cursorColumn = 0;
          } else if (free(cursorRow, cursorColumn, item.rowSpan, span)) {
            break;
          } else {
            cursorRow++;
          }
        }
        if (!implicitRows) {
          place(item, cursorRow, cursorColumn);
          cursorRow += item.rowSpan;
          continue;
        }
      }
      if (item.column != null) {
        // Row flow with a definite column: the cursor moves to that column,
        // advancing a row if the column is behind the cursor.
        final column = item.column!;
        if (column < cursorColumn) cursorRow++;
        cursorColumn = column;
        while (!free(cursorRow, cursorColumn, item.rowSpan, span)) {
          cursorRow++;
        }
      } else {
        while (cursorColumn + span > _columns ||
            !free(cursorRow, cursorColumn, item.rowSpan, span)) {
          if (cursorColumn + span >= _columns) {
            cursorRow++;
            cursorColumn = 0;
          } else {
            cursorColumn++;
          }
        }
      }
      place(item, cursorRow, cursorColumn);
      cursorColumn += span;
    }
    return placed;
  }

  Size _measure(BoxConstraints constraints, {required bool dry}) {
    final placed = _placements();
    final columnsGap = (_columns - 1) * _columnGap;
    var width = constraints.maxWidth;
    if (!width.isFinite) {
      final intrinsic = placed.fold(
        0.0,
        (previous, item) => math.max(
          previous,
          item.child.getMaxIntrinsicWidth(double.infinity) / item.columnSpan,
        ),
      );
      width = intrinsic * _columns + columnsGap;
    }
    width = constraints.constrainWidth(width);
    final cellWidth = math.max(0.0, (width - columnsGap) / _columns);
    final rows = placed.fold(
      _rows ?? 0,
      (previous, item) => math.max(previous, item.row + item.rowSpan),
    );
    final heights = List<double>.filled(rows, 0);
    double itemWidth(_SeedPlacement item) =>
        cellWidth * item.columnSpan + _columnGap * (item.columnSpan - 1);
    double itemHeight(_SeedPlacement item) {
      var height = 0.0;
      for (var row = item.row; row < item.row + item.rowSpan; row++) {
        height += heights[row];
      }
      return height + _rowGap * (item.rowSpan - 1);
    }

    for (final item in placed) {
      final childConstraints = BoxConstraints.tightFor(width: itemWidth(item));
      final Size childSize;
      if (dry) {
        childSize = item.child.getDryLayout(childConstraints);
      } else {
        item.child.layout(childConstraints, parentUsesSize: true);
        childSize = item.child.size;
      }
      final current = itemHeight(item);
      final deficit = math.max(0.0, childSize.height - current) / item.rowSpan;
      for (var row = item.row; row < item.row + item.rowSpan; row++) {
        heights[row] += deficit;
      }
    }
    final contentHeight =
        heights.fold(0.0, (a, b) => a + b) + math.max(0, rows - 1) * _rowGap;
    final height = constraints.constrainHeight(
      _fill && constraints.hasBoundedHeight
          ? constraints.maxHeight
          : contentHeight,
    );
    if (rows > 0 && height > contentHeight) {
      final extra = (height - contentHeight) / rows;
      for (var row = 0; row < rows; row++) {
        heights[row] += extra;
      }
    }
    if (!dry && placed.isNotEmpty) {
      // Share the sum of preceding track heights across all items in a row.
      final rowOffsets = List<double>.filled(rows, 0);
      for (var row = 1; row < rows; row++) {
        rowOffsets[row] = rowOffsets[row - 1] + heights[row - 1];
      }
      for (final item in placed) {
        final w = itemWidth(item);
        final h = itemHeight(item);
        item.child.layout(BoxConstraints.tight(Size(w, h)));
        final data = item.child.parentData! as SeedGridParentData;
        final x = item.column * (cellWidth + _columnGap);
        final y = rowOffsets[item.row] + item.row * _rowGap;
        data.offset = Offset(
          _direction == TextDirection.rtl ? width - x - w : x,
          y,
        );
      }
    }
    return Size(width, height);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _measure(constraints, dry: true);
  @override
  void performLayout() {
    size = _measure(constraints, dry: false);
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
