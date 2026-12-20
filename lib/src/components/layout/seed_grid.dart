import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

/// One explicit or implicit grid track.
@immutable
class SeedGridTrack {
  /// A nonnegative size in logical pixels.
  const SeedGridTrack.fixed(double pixels)
    : assert(pixels >= 0 && pixels < double.infinity),
      _value = pixels,
      _flex = false;

  /// A positive share of remaining space, similar to a CSS fr unit.
  const SeedGridTrack.flex([double weight = 1])
    : assert(weight > 0 && weight < double.infinity),
      _value = weight,
      _flex = true;

  final bool _flex;
  final double _value;
  double get _pixels => _flex ? 0 : _value;
  double get _weight => _flex ? _value : 0;

  void _validate(String name) {
    if (!_value.isFinite || (_flex ? _value <= 0 : _value < 0)) {
      throw ArgumentError.value(_value, name, 'Invalid track size');
    }
  }
}

/// Alignment along one grid axis. Horizontal start follows text direction.
enum SeedGridAlignment {
  /// Place the child at the leading edge.
  start,

  /// Center the child.
  center,

  /// Place the child at the trailing edge.
  end,

  /// Force the child to fill this axis.
  stretch,
}

/// Grid with equal-width columns and intrinsic row heights by default.
/// Flutter [SeedGridItem.column] / [SeedGridItem.row] indices are zero-based;
/// the React-compatible start/end grid lines are one-based. Omitted indices
/// use the next free cell with CSS sparse auto-placement by default.
///
/// With unbounded width, children spanning flexible columns must support
/// intrinsic width measurement. Give the grid a bounded width or use fixed
/// columns for children such as [LayoutBuilder].
class SeedGrid extends MultiChildRenderObjectWidget {
  /// Creates a grid with optional explicit rows and spans.
  const SeedGrid({
    super.key,
    super.children,
    this.columns,
    this.rows,
    this.columnTracks,
    this.rowTracks,
    this.autoColumns,
    this.autoRows,
    this.align,
    this.justifyItems,
    this.autoFlow = Axis.horizontal,
    this.dense = false,
    this.alignment,
    this.gap = 0,
    this.rowGap,
    this.columnGap,
    this.fillHeight = false,
  }) : assert(columns == null || columns > 0),
       assert(rows == null || rows > 0);

  /// Explicit tracks. Placement can add implicit tracks beyond these counts.
  /// Both values, when supplied, must be positive. Mounting or updating
  /// a grid with a nonpositive count throws [ArgumentError] with asserts off.
  final int? columns, rows;

  /// Nonempty explicit track lists, instead of [columns] or [rows] on
  /// the same axis. Their lengths define the explicit grid lines.
  /// Pass a new list when changing the template. Empty lists and conflicting
  /// counts throw [ArgumentError] when mounted or updated.
  /// Fixed tracks retain their size even when space is insufficient.
  /// Flexible columns divide remaining width. Flexible rows divide remaining
  /// height in a tight or [fillHeight] grid, otherwise they use the smallest
  /// common unit that accommodates their contents, subject to constraints.
  final List<SeedGridTrack>? columnTracks, rowTracks;

  /// Size of each additional column or row, including all tracks on axes
  /// without an explicit count or list. Defaults to equal shares for columns
  /// and content sizing for rows.
  final SeedGridTrack? autoColumns, autoRows;

  /// Vertical and horizontal alignment respectively. Each overrides the
  /// corresponding axis of [alignment]. Null falls back to [alignment].
  final SeedGridAlignment? align, justifyItems;

  /// Auto-placement direction; [Axis.horizontal] means CSS row flow (default).
  final Axis autoFlow;

  /// Searches earlier gaps before adding tracks, as in CSS dense flow.
  final bool dense;

  /// Positions children within cells. Unspecified axes stretch by default.
  final AlignmentGeometry? alignment;

  int get _columnCount {
    final columns = this.columns;
    final rows = this.rows;
    if (columns != null && columns <= 0) {
      throw ArgumentError.value(columns, 'columns', 'Must be positive');
    }
    if (rows != null && rows <= 0) {
      throw ArgumentError.value(rows, 'rows', 'Must be positive');
    }
    void validate(List<SeedGridTrack>? tracks, int? count, String name) {
      if (tracks == null) return;
      if (tracks.isEmpty || count != null) {
        throw ArgumentError.value(
          tracks,
          name,
          'Supply a nonempty list instead of a count',
        );
      }
      for (final track in tracks) {
        track._validate(name);
      }
    }

    void validateGap(double? value, String name) {
      if (value != null && (!value.isFinite || value < 0)) {
        throw ArgumentError.value(
          value,
          name,
          'Expected finite nonnegative spacing',
        );
      }
    }

    validateGap(gap, 'gap');
    validateGap(rowGap, 'rowGap');
    validateGap(columnGap, 'columnGap');
    validate(columnTracks, columns, 'columnTracks');
    validate(rowTracks, rows, 'rowTracks');
    autoColumns?._validate('autoColumns');
    autoRows?._validate('autoRows');
    return columnTracks?.length ?? columns ?? 1;
  }

  /// Finite nonnegative spacing in logical pixels, used on both axes unless overridden.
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
    rowTracks?.length ?? rows,
    autoFlow,
  ).._configurePlacement(this);
  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderSeedGrid renderObject,
  ) {
    renderObject.configure(
      _columnCount,
      rowGap ?? gap,
      columnGap ?? gap,
      fillHeight,
      Directionality.of(context),
      rowTracks?.length ?? rows,
      autoFlow,
    );
    renderObject._configurePlacement(this);
  }
}

/// Assigns CSS-style grid start/end lines or Flutter-style indices and spans.
/// The child must be placed directly under [SeedGrid].
class SeedGridItem extends ParentDataWidget<SeedGridParentData> {
  /// Span value for the whole grid, as React's `colSpan="full"`.
  static const int full = -1;

  /// Grid lines `colStart`, `colEnd`, `rowStart` and `rowEnd` are one-based.
  /// Negative lines count back from the last explicit line (`-1`).
  /// Reversed lines are swapped and equal lines occupy one track.
  /// An explicit `rowSpan: SeedGridItem.full` takes precedence over row lines.
  /// The Flutter `column` and `row` indices are zero-based.
  const SeedGridItem({
    super.key,
    required super.child,
    this.alignment,
    this.alignSelf,
    this.justifySelf,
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
           ? (colStart >= 0 &&
                         colEnd != null &&
                         colEnd >= 0 &&
                         colEnd < colStart
                     ? colEnd
                     : colStart) -
                 1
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
           : colStart != null &&
                 colStart >= 0 &&
                 colEnd != null &&
                 colEnd >= 0 &&
                 colStart != colEnd
           ? (colStart < colEnd ? colEnd - colStart : colStart - colEnd)
           : colStart != null || colEnd != null
           ? 1
           : colSpan ?? columnSpan ?? 1,
       rowSpan = rowSpan == full
           ? full
           : rowStart != null &&
                 rowStart >= 0 &&
                 rowEnd != null &&
                 rowEnd >= 0 &&
                 rowStart != rowEnd
           ? (rowStart < rowEnd ? rowEnd - rowStart : rowStart - rowEnd)
           : rowStart != null || rowEnd != null
           ? 1
           : rowSpan ?? 1,
       _colStart = colStart,
       _colEnd = colEnd,
       _rowStart = rowStart,
       _rowEnd = rowEnd;

  /// Overrides [SeedGrid.alignment] for this cell.
  final AlignmentGeometry? alignment;

  /// Vertical and horizontal overrides. An omitted axis uses this item's
  /// [alignment], then the grid setting. Use [SeedGridAlignment.stretch]
  /// to explicitly fill an axis even when the grid centers its children.
  final SeedGridAlignment? alignSelf, justifySelf;

  /// Zero-based [column] and [row] placement. Null leaves the axis to
  /// automatic placement unless an end line is resolved during layout.
  final int? column, row;

  /// Number of columns and rows occupied; [full] can indicate full span.
  /// An axis with a negative line has its span resolved during layout.
  final int columnSpan, rowSpan;
  final int? _colStart, _colEnd, _rowStart, _rowEnd;

  (int?, int?)? _relativeLines(int span, int? start, int? end) =>
      span != full && ((start ?? 0) < 0 || (end ?? 0) < 0)
      ? (start, end)
      : null;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as SeedGridParentData;
    final columnLines = _relativeLines(columnSpan, _colStart, _colEnd);
    final rowLines = _relativeLines(rowSpan, _rowStart, _rowEnd);
    final options =
        columnLines == null &&
            rowLines == null &&
            alignment == null &&
            alignSelf == null &&
            justifySelf == null
        ? null
        : (
            column: columnLines,
            row: rowLines,
            alignment: alignment,
            align: alignSelf,
            justify: justifySelf,
          );
    if (data.column != column ||
        data.row != row ||
        data.columnSpan != columnSpan ||
        data.rowSpan != rowSpan ||
        _gridOptions[data] != options) {
      data.column = column;
      data.row = row;
      data.columnSpan = columnSpan;
      data.rowSpan = rowSpan;
      _gridOptions[data] = options;
      renderObject.parent?.markNeedsLayout();
    }
  }

  @override
  Type get debugTypicalAncestorWidgetClass => SeedGrid;
}

/// Render-side grid placement information set by [SeedGridItem].
class SeedGridParentData extends ContainerBoxParentData<RenderBox> {
  /// Starts with automatic placement and a single cell in each axis.
  SeedGridParentData();

  /// Optional zero-based column and row indices, or null for auto-placement.
  int? column, row;

  /// Column and row spans; each defaults to one.
  int columnSpan = 1, rowSpan = 1;
}

// Keep additional options associated with the parent data, including implementations
// supplied by clients that only implement its public fields.
final _gridOptions =
    Expando<
      ({
        (int?, int?)? column,
        (int?, int?)? row,
        AlignmentGeometry? alignment,
        SeedGridAlignment? align,
        SeedGridAlignment? justify,
      })
    >();

typedef _SeedGridCandidate = ({
  RenderBox child,
  int? major,
  int? minor,
  int majorSpan,
  int minorSpan,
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

  bool _dense = false;
  AlignmentGeometry? _alignment;

  SeedGridAlignment? _align, _justify;
  List<SeedGridTrack>? _columnTracks, _rowTracks;
  SeedGridTrack? _autoColumns, _autoRows;

  void _configurePlacement(SeedGrid grid) {
    final explicit = grid.columns != null || grid.columnTracks != null;
    if (_hasExplicitColumns == explicit &&
        _dense == grid.dense &&
        _alignment == grid.alignment &&
        _align == grid.align &&
        _justify == grid.justifyItems &&
        _columnTracks == grid.columnTracks &&
        _rowTracks == grid.rowTracks &&
        _autoColumns == grid.autoColumns &&
        _autoRows == grid.autoRows) {
      return;
    }
    _hasExplicitColumns = explicit;
    _dense = grid.dense;
    _alignment = grid.alignment;
    _align = grid.align;
    _justify = grid.justifyItems;
    _columnTracks = grid.columnTracks;
    _rowTracks = grid.rowTracks;
    _autoColumns = grid.autoColumns;
    _autoRows = grid.autoRows;
    markNeedsLayout();
  }

  // Null means a tight constraint on that axis.
  (double?, double?) _alignmentOf(_SeedPlacement item) {
    final options = _gridOptions[item.child.parentData!];
    final local = options?.alignment?.resolve(_direction);
    final fallback = _alignment?.resolve(_direction);
    double? resolve(SeedGridAlignment? value, double? inherited, double end) =>
        switch (value) {
          null => inherited,
          SeedGridAlignment.stretch => null,
          SeedGridAlignment.center => 0,
          SeedGridAlignment.start => -end,
          SeedGridAlignment.end => end,
        };
    final end = _direction == TextDirection.rtl ? -1.0 : 1.0;
    final x = local?.x ?? resolve(_justify, fallback?.x, end);
    final y = local?.y ?? resolve(_align, fallback?.y, 1);
    return (resolve(options?.justify, x, end), resolve(options?.align, y, 1));
  }

  (int, int) _resolveLines((int?, int?) lines, int trackCount) {
    int index(int line) =>
        math.max(0, line < 0 ? trackCount + 1 + line : line - 1);
    final (start, end) = lines;
    if (start == null) return (math.max(0, index(end!) - 1), 1);
    final first = index(start);
    if (end == null) return (first, 1);
    final last = index(end);
    return (math.min(first, last), math.max(1, (last - first).abs()));
  }

  // Transpose the search axes in column flow. The minor axis must accommodate
  // all fixed lines and spans before automatic items start wrapping.
  List<_SeedPlacement> _placements() {
    final vertical = _flow == Axis.vertical;
    var limit = vertical ? _rows ?? 1 : _columns;
    final occupied = <(int, int)>{};
    final placed = <_SeedPlacement>[];
    bool free(_SeedGridCandidate item, int major, int minor) {
      for (var i = major; i < major + item.majorSpan; i++) {
        for (var j = minor; j < minor + item.minorSpan; j++) {
          if (occupied.contains((i, j))) return false;
        }
      }
      return true;
    }

    void place(_SeedGridCandidate item, int major, int minor) {
      for (var i = major; i < major + item.majorSpan; i++) {
        for (var j = minor; j < minor + item.minorSpan; j++) {
          occupied.add((i, j));
        }
      }
      placed.add(
        vertical
            ? _SeedPlacement(
                item.child,
                minor,
                major,
                item.minorSpan,
                item.majorSpan,
              )
            : _SeedPlacement(
                item.child,
                major,
                minor,
                item.majorSpan,
                item.minorSpan,
              ),
      );
    }

    final locked = <_SeedGridCandidate>[], automatic = <_SeedGridCandidate>[];
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as SeedGridParentData;
      final options = _gridOptions[data];
      var column = data.column, row = data.row;
      var columnSpan = data.columnSpan == SeedGridItem.full
          ? _columns
          : math.max(1, data.columnSpan);
      var rowSpan = data.rowSpan == SeedGridItem.full
          ? (_rows ?? 1)
          : math.max(1, data.rowSpan);
      if (options?.column case final lines?) {
        (column, columnSpan) = _resolveLines(
          lines,
          _hasExplicitColumns ? _columns : 0,
        );
      }
      if (options?.row case final lines?) {
        (row, rowSpan) = _resolveLines(lines, _rows ?? 0);
      }
      if (column != null) column = math.max(0, column);
      if (row != null) row = math.max(0, row);
      final item = (
        child: child,
        major: vertical ? column : row,
        minor: vertical ? row : column,
        majorSpan: vertical ? columnSpan : rowSpan,
        minorSpan: vertical ? rowSpan : columnSpan,
      );
      limit = math.max(limit, (item.minor ?? 0) + item.minorSpan);
      if (item.major != null && item.minor != null) {
        place(item, item.major!, item.minor!);
      } else if (item.major != null) {
        locked.add(item);
      } else {
        automatic.add(item);
      }
    }

    final lineCursors = <int, int>{};
    for (final item in locked) {
      final major = item.major!;
      var minor = _dense ? 0 : lineCursors[major] ?? 0;
      while (!free(item, major, minor)) {
        minor++;
      }
      place(item, major, minor);
      lineCursors[major] = minor + item.minorSpan;
      limit = math.max(limit, minor + item.minorSpan);
    }

    var major = 0, minor = 0;
    for (final item in automatic) {
      if (_dense) {
        major = 0;
        minor = 0;
      }
      if (item.minor case final int fixed) {
        if (fixed < minor) major++;
        minor = fixed;
        while (!free(item, major, minor)) {
          major++;
        }
      } else {
        while (minor + item.minorSpan > limit || !free(item, major, minor)) {
          if (minor + item.minorSpan >= limit) {
            major++;
            minor = 0;
          } else {
            minor++;
          }
        }
      }
      place(item, major, minor);
      minor += item.minorSpan;
    }
    return placed;
  }

  // Normalize small divisors and potentially overflowing sums, preserving
  // exact integer weights for ordinary templates.
  double _weightScale(
    List<SeedGridTrack>? tracks,
    int explicit,
    int count,
    SeedGridTrack? implicit, {
    double countWeight = 0,
  }) {
    var largest = count > explicit ? implicit?._weight ?? 0.0 : 0.0;
    if (tracks == null && explicit > 0) {
      largest = math.max(largest, countWeight);
    } else if (tracks != null) {
      for (final track in tracks) {
        largest = math.max(largest, track._weight);
      }
    }
    if (largest == 0 ||
        (largest >= 1 && largest <= double.maxFinite / (count + 1))) {
      return 1;
    }
    return largest;
  }

  double _extent(double value) {
    if (!value.isFinite || value < 0) {
      throw StateError(
        'SeedGrid track sizes and spacing must fit in a finite extent.',
      );
    }
    return value;
  }

  Size _measure(
    BoxConstraints constraints, {
    required bool dry,
    bool? intrinsicWidth,
  }) {
    final placed = _placements();
    final columns = placed.fold(
      _columns,
      (count, item) => math.max(count, item.column + item.columnSpan),
    );
    final columnsGap = (columns - 1) * _columnGap;
    // Prefix sums for nonuniform templates. Count-only and implicit columns
    // need constant space even for a distant explicit item.
    final template = _columnTracks;
    final explicit = _hasExplicitColumns ? _columns : 0;
    final implicit = _autoColumns ?? const SeedGridTrack.flex();
    final scale = _weightScale(
      template,
      explicit,
      columns,
      implicit,
      countWeight: 1,
    );
    final sums = [(0.0, 0.0)];
    if (template != null) {
      for (final track in template) {
        final (pixels, weight) = sums.last;
        sums.add((pixels + track._pixels, weight + track._weight / scale));
      }
    }
    (double, double) prefix(int end) {
      final count = math.min(end, explicit);
      final (pixels, weight) = template == null
          ? (0.0, count / scale)
          : sums[count];
      if (end == count) return (pixels, weight);
      return (
        pixels + (end - count) * implicit._pixels,
        weight + (end - count) * (implicit._weight / scale),
      );
    }

    final (fixedWidth, columnWeight) = prefix(columns);
    _extent(fixedWidth + columnsGap);
    var width = constraints.maxWidth;
    if (!width.isFinite) {
      var unit = 0.0;
      for (final item in placed) {
        final (p, f) = prefix(item.column);
        final (endP, endF) = prefix(item.column + item.columnSpan);
        if (endF <= f) continue;
        final desired = intrinsicWidth == false
            ? item.child.getMinIntrinsicWidth(double.infinity)
            : item.child.getMaxIntrinsicWidth(double.infinity);
        final available =
            desired - _columnGap * (item.columnSpan - 1) - (endP - p);
        unit = math.max(unit, available / (endF - f));
      }
      width = fixedWidth + columnWeight * unit + columnsGap;
    }
    width = _extent(constraints.constrainWidth(width));
    if (intrinsicWidth != null) return Size(width, 0);
    final columnUnit = columnWeight == 0
        ? 0.0
        : math.max(0.0, (width - columnsGap - fixedWidth) / columnWeight);
    double columnOffset(int column) {
      final (pixels, weight) = prefix(column);
      return _extent(pixels + weight * columnUnit + column * _columnGap);
    }

    double itemWidth(_SeedPlacement item) {
      final (p, f) = prefix(item.column);
      final (endP, endF) = prefix(item.column + item.columnSpan);
      return _extent(
        (endP - p) +
            (endF - f) * columnUnit +
            _columnGap * (item.columnSpan - 1),
      );
    }

    final rows = placed.fold(
      _rows ?? 0,
      (previous, item) => math.max(previous, item.row + item.rowSpan),
    );
    SeedGridTrack? rowTrack(int row) =>
        row < (_rows ?? 0) ? (_rowTracks?[row]) : _autoRows;
    final rowScale = _weightScale(_rowTracks, _rows ?? 0, rows, _autoRows);
    var rowWeight = 0.0;
    var intrinsicRows = 0;
    final heights = List<double>.generate(rows, (i) {
      final track = rowTrack(i);
      if (track == null) {
        intrinsicRows++;
        return 0.0;
      }
      rowWeight += track._weight / rowScale;
      return track._pixels;
    }, growable: false);
    final definite =
        constraints.hasTightHeight || (_fill && constraints.hasBoundedHeight);
    var rowUnit = 0.0;
    double itemHeight(_SeedPlacement item) {
      var height = 0.0;
      for (var row = item.row; row < item.row + item.rowSpan; row++) {
        height += heights[row];
      }
      return _extent(height + _rowGap * (item.rowSpan - 1));
    }

    // Size single tracks first, then share deficits across spans of equal
    // length simultaneously so overlapping items cannot depend on source order.
    placed.sort((a, b) => a.rowSpan.compareTo(b.rowSpan));
    final growth = <int, double>{};
    final mixedSpans = <(_SeedPlacement, double, double)>[];
    for (var i = 0; i < placed.length; i++) {
      final item = placed[i];
      var contentRows = 0;
      var weight = 0.0;
      for (var row = item.row; row < item.row + item.rowSpan; row++) {
        final track = rowTrack(row);
        if (track == null) {
          contentRows++;
        } else {
          weight += track._weight / rowScale;
        }
      }
      if (weight > 0 ? !definite : contentRows > 0) {
        final w = itemWidth(item);
        final (ax, ay) = _alignmentOf(item);
        final childConstraints = ax == null
            ? BoxConstraints.tightFor(width: w)
            : BoxConstraints(maxWidth: w);
        final Size childSize;
        if (dry) {
          childSize = item.child.getDryLayout(childConstraints);
        } else {
          item.child.layout(childConstraints, parentUsesSize: true);
          childSize = item.child.size;
          // Stretch can make the final layout a relayout boundary. Reading
          // the actual baseline registers a RenderBox layout dependency even
          // when no baseline exists, without speculative LayoutBuilder calls.
          if (ay == null && item.child.attached) {
            item.child.getDistanceToBaseline(
              TextBaseline.alphabetic,
              onlyReal: true,
            );
          }
        }
        final missing = childSize.height - itemHeight(item);
        if (weight > 0 && contentRows > 0) {
          // Other spans may still increase the content-sized rows.
          mixedSpans.add((item, childSize.height, weight));
        } else if (weight > 0) {
          rowUnit = math.max(rowUnit, missing / weight);
        } else if (item.rowSpan == 1) {
          heights[item.row] = math.max(heights[item.row], childSize.height);
        } else if (missing > 0) {
          for (var row = item.row; row < item.row + item.rowSpan; row++) {
            if (rowTrack(row) == null) {
              growth[row] = math.max(growth[row] ?? 0.0, missing / contentRows);
            }
          }
        }
      }
      if (growth.isNotEmpty &&
          (i + 1 == placed.length || placed[i + 1].rowSpan != item.rowSpan)) {
        growth.forEach((row, extra) => heights[row] += extra);
        growth.clear();
      }
    }
    for (final (item, desired, weight) in mixedSpans) {
      rowUnit = math.max(rowUnit, (desired - itemHeight(item)) / weight);
    }
    final contentHeight =
        heights.fold(0.0, (a, b) => a + b) + math.max(0, rows - 1) * _rowGap;
    _extent(contentHeight);
    final height = _extent(
      constraints.constrainHeight(
        definite ? constraints.maxHeight : contentHeight + rowWeight * rowUnit,
      ),
    );
    final spare = math.max(0.0, height - contentHeight);
    if (spare > 0) {
      for (var row = 0; row < rows; row++) {
        final track = rowTrack(row);
        if (rowWeight > 0) {
          heights[row] +=
              ((track?._weight ?? 0.0) / rowScale) * (spare / rowWeight);
        } else if (track == null) {
          heights[row] += spare / intrinsicRows;
        }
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
        final (ax, ay) = _alignmentOf(item);
        final loose = ax != null || ay != null;
        item.child.layout(
          BoxConstraints(
            minWidth: ax == null ? w : 0,
            maxWidth: w,
            minHeight: ay == null ? h : 0,
            maxHeight: h,
          ),
          parentUsesSize: loose,
        );
        final data = item.child.parentData! as SeedGridParentData;
        final x = columnOffset(item.column);
        final y = rowOffsets[item.row] + item.row * _rowGap;
        data.offset = Offset(
          _direction == TextDirection.rtl ? width - x - w : x,
          y,
        );
        if (loose) {
          data.offset += Alignment(ax ?? 0, ay ?? 0).alongOffset(
            Offset(w - item.child.size.width, h - item.child.size.height),
          );
        }
      }
    }
    return Size(width, height);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _measure(const BoxConstraints(), dry: true, intrinsicWidth: false).width;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _measure(const BoxConstraints(), dry: true, intrinsicWidth: true).width;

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
