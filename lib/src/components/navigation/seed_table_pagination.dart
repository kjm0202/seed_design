import '../../localization/seed_localizations.dart';

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../foundations/dimensions/seed_dimension.dart';
import '../../theme/seed_theme.dart';
import '../input/seed_input_button.dart';
import '../input/seed_select.dart';
import 'seed_pagination_controls.dart';

/// Source of a [SeedTablePagination] value transition.
enum SeedTablePageChangeReason {
  /// User requested the preceding page.
  previous,

  /// User requested the following page.
  next,

  /// User selected a page through the range selector.
  pageRange,

  /// User changed the number of rows displayed per page.
  pageSize,

  /// Current page was clamped after inputs or total count changed.
  constraint,
}

/// Immutable pair of one-based page number and positive page size.
///
/// Matches the React Table Pagination `value: {page, pageSize}` shape.
class SeedTablePaginationValue {
  /// Creates a value with [page] and [pageSize] greater than or equal to one.
  const SeedTablePaginationValue({required this.page, required this.pageSize})
    : assert(page >= 1),
      assert(pageSize >= 1);

  /// One-based current page.
  final int page;

  /// Number of items per page.
  final int pageSize;

  @override
  /// Compares both [page] and [pageSize] for value equality.
  bool operator ==(Object other) =>
      other is SeedTablePaginationValue &&
      other.page == page &&
      other.pageSize == pageSize;

  @override
  /// Hash of the [page] and [pageSize] pair.
  int get hashCode => Object.hash(page, pageSize);
}

/// Previous and next values, with the reason for a table page change.
class SeedTablePaginationChange {
  /// Creates a change record containing [value], [previousValue], and [reason].
  const SeedTablePaginationChange({
    required this.value,
    required this.previousValue,
    required this.reason,
  });

  /// Requested page and page size after the change.
  final SeedTablePaginationValue value;

  /// Page and page size before the change.
  final SeedTablePaginationValue previousValue;

  /// Describes whether navigation, page size, or a constraint caused it.
  final SeedTablePageChangeReason reason;
}

/// Controlled snapshot of the SEED `useTablePagination` hook.
///
/// Recreate with the accepted [value] after a request. Navigation calls
/// `onValueChange(value, details)` synchronously with the proposed value and
/// the effective previous value. Disabled or unchanged requests do nothing.
/// Construction never invokes callbacks. See [constraintChange] for corrections.
final class SeedTablePaginationModel {
  /// Supply either a nonnegative [totalItems] and optional `pageOptions`, or
  /// both navigation flags and an optional nonnegative `currentPageItemCount`.
  /// Options must be distinct positive integers. An unrepresentable range
  /// throws [RangeError] when read.
  factory SeedTablePaginationModel({
    SeedTablePaginationValue value = const SeedTablePaginationValue(
      page: 1,
      pageSize: 10,
    ),
    int? totalItems,
    List<int>? pageOptions,
    List<int> pageSizeOptions = const [10, 25, 50],
    bool? hasPreviousPage,
    bool? hasNextPage,
    int? currentPageItemCount,
    bool disabled = false,
    void Function(
      SeedTablePaginationValue value,
      SeedTablePaginationChange details,
    )?
    onValueChange,
  }) {
    if (totalItems == null) {
      if (hasPreviousPage == null ||
          hasNextPage == null ||
          pageOptions != null) {
        throw ArgumentError(
          'Unknown totals require both navigation flags and no pageOptions.',
        );
      }
      if (currentPageItemCount != null && currentPageItemCount < 0) {
        throw ArgumentError.value(currentPageItemCount, 'currentPageItemCount');
      }
    } else {
      if (totalItems < 0) throw ArgumentError.value(totalItems, 'totalItems');
      if (hasPreviousPage != null ||
          hasNextPage != null ||
          currentPageItemCount != null) {
        throw ArgumentError(
          'Navigation flags and currentPageItemCount require an unknown total.',
        );
      }
    }
    _validatePageSize(value.pageSize, 'value.pageSize');
    if (!_validOptions(pageSizeOptions)) {
      throw ArgumentError.value(pageSizeOptions, 'pageSizeOptions');
    }
    if (pageOptions != null && !_validOptions(pageOptions)) {
      throw ArgumentError.value(pageOptions, 'pageOptions');
    }
    return SeedTablePaginationModel._(
      rawValue: value,
      totalItems: totalItems,
      pageOptions: pageOptions == null ? null : List.unmodifiable(pageOptions),
      pageSizeOptions: List.unmodifiable(pageSizeOptions),
      hasPreviousPage: hasPreviousPage,
      hasNextPage: hasNextPage,
      currentPageItemCount: currentPageItemCount,
      disabled: disabled,
      onValueChange: onValueChange,
    );
  }

  SeedTablePaginationModel._({
    required this._rawValue,
    required this.totalItems,
    required this._pageOptions,
    required this._pageSizeOptions,
    required bool? hasPreviousPage,
    required bool? hasNextPage,
    required int? currentPageItemCount,
    required this.disabled,
    required this._onValueChange,
  }) : _previous = hasPreviousPage,
       _next = hasNextPage,
       _itemCount = currentPageItemCount;

  final SeedTablePaginationValue _rawValue;
  final List<int>? _pageOptions;
  final List<int> _pageSizeOptions;
  final bool? _previous, _next;
  final int? _itemCount;
  final void Function(SeedTablePaginationValue, SeedTablePaginationChange)?
  _onValueChange;
  static final int _maxRangeEnd = kIsWeb
      ? 9007199254740991
      : int.parse('9223372036854775807');

  /// Total records, or null when the server supplies navigation flags.
  final int? totalItems;

  /// Whether the total record count is available.
  bool get isTotalKnown => totalItems != null;

  /// Whether to ignore navigation and page size requests.
  final bool disabled;

  /// Rows per page.
  int get pageSize => _rawValue.pageSize;

  /// Number of pages, or null for an unknown total.
  int? get totalPages {
    final total = totalItems;
    if (total == null || total == 0) return total;
    return (total - 1) ~/ pageSize + 1;
  }

  int _clampPage(int requested) {
    final count = totalPages;
    return count == null
        ? math.max(1, requested)
        : requested.clamp(1, math.max(1, count));
  }

  /// Effective one-based page, or 1 for an empty table.
  int get page => _clampPage(_rawValue.page);

  /// Effective selection after clamping.
  late final SeedTablePaginationValue value = page == _rawValue.page
      ? _rawValue
      : SeedTablePaginationValue(page: page, pageSize: pageSize);

  /// Correction from the supplied value, or null when already in range.
  SeedTablePaginationChange? get constraintChange => page == _rawValue.page
      ? null
      : SeedTablePaginationChange(
          value: value,
          previousValue: _rawValue,
          reason: SeedTablePageChangeReason.constraint,
        );

  /// Availability of a previous page, independent of [disabled].
  bool get hasPreviousPage => page > 1 && (isTotalKnown || _previous == true);

  /// Availability of a next page, independent of [disabled].
  bool get hasNextPage =>
      isTotalKnown ? page < totalPages! : _next == true && page < _maxRangeEnd;

  /// Inclusive row numbers, both zero when there are no rows.
  ({int start, int end}) get range {
    final total = totalItems;
    if (total != null) return _knownRange(page, total);
    final count = (_itemCount ?? pageSize).clamp(0, pageSize);
    if (count == 0) return (start: 0, end: 0);
    if (page - 1 > (_maxRangeEnd - count) ~/ pageSize) {
      throw RangeError('SeedTablePagination: range exceeds the integer limit.');
    }
    final offset = (page - 1) * pageSize;
    return (start: offset + 1, end: offset + count);
  }

  ({int start, int end}) _knownRange(int p, int total) {
    if (total == 0) return (start: 0, end: 0);
    // Limit length before adding to avoid overflowing the last native int.
    final offset = (p - 1) * pageSize;
    return (
      start: offset + 1,
      end: offset + math.min(pageSize, total - offset),
    );
  }

  /// Sorted page sizes, always including the current size.
  late final List<int> pageSizeOptions = List.unmodifiable(
    (<int>{..._pageSizeOptions, pageSize}.toList()..sort()),
  );

  /// Sorted inclusive ranges, empty for unknown totals. Automatic choices
  /// include the current page and endpoints, up to [SeedTablePagination.maxAutoPageOptions].
  late final List<({int page, int start, int end})> pageRangeOptions =
      List.unmodifiable(
        isTotalKnown
            ? _resolvePageOptions(page, totalPages!).map((p) {
                final r = _knownRange(p, totalItems!);
                return (page: p, start: r.start, end: r.end);
              })
            : const [],
      );

  /// Whether the range selector should be disabled.
  bool get pageRangeSelectDisabled => disabled || pageRangeOptions.length <= 1;

  List<int> _buildAutoPageOptions(int page, int totalPages) {
    if (totalPages <= SeedTablePagination.maxAutoPageOptions) {
      return List<int>.generate(totalPages, (i) => i + 1);
    }
    const windowSize = SeedTablePagination.maxAutoPageOptions - 2;
    final centeredStart = page - ((windowSize - 1) ~/ 2);
    final windowStart = centeredStart.clamp(2, totalPages - windowSize);
    return <int>[
      1,
      ...List<int>.generate(windowSize, (i) => windowStart + i),
      totalPages,
    ];
  }

  List<int> _resolvePageOptions(int page, int totalPages) {
    // React keeps the current page as the single 0-0 option when empty.
    if (totalPages <= 0) return <int>[page];
    final candidates = _pageOptions;
    if (candidates == null) return _buildAutoPageOptions(page, totalPages);
    final pages = <int>{
      ...candidates.where((opt) => opt >= 1 && opt <= totalPages),
      page,
    };
    return pages.toList()..sort();
  }

  /// Requests the closest valid page. Server flags gate only the arrows.
  void goToPage(int nextPage) =>
      _changePage(nextPage, SeedTablePageChangeReason.pageRange);

  /// Requests the preceding page if available.
  void goToPreviousPage() {
    if (hasPreviousPage) {
      _changePage(page - 1, SeedTablePageChangeReason.previous);
    }
  }

  /// Requests the following page if available.
  void goToNextPage() {
    if (hasNextPage) _changePage(page + 1, SeedTablePageChangeReason.next);
  }

  void _changePage(int nextPage, SeedTablePageChangeReason reason) {
    final target = _clampPage(nextPage);
    if (disabled || target == page) return;
    _request(
      SeedTablePaginationValue(page: target, pageSize: pageSize),
      reason,
    );
  }

  /// Requests a positive page size and resets to page one if the size changes.
  void setPageSize(int nextPageSize) {
    if (disabled || nextPageSize == pageSize) return;
    _validatePageSize(nextPageSize, 'nextPageSize');
    _request(
      SeedTablePaginationValue(page: 1, pageSize: nextPageSize),
      SeedTablePageChangeReason.pageSize,
    );
  }

  void _request(
    SeedTablePaginationValue next,
    SeedTablePageChangeReason reason,
  ) {
    _onValueChange?.call(
      next,
      SeedTablePaginationChange(
        value: next,
        previousValue: value,
        reason: reason,
      ),
    );
  }
}

bool _validOptions(List<int> options) {
  final seen = <int>{};
  return options.every((option) => option > 0 && seen.add(option));
}

void _validatePageSize(int? size, String name) {
  if (size != null && size <= 0) {
    throw ArgumentError.value(size, name, 'Must be positive');
  }
}

/// A SEED Design Table Pagination component.
///
/// Designed for data tables:
/// - Rows per page dropdown selector (`{n}개 씩 보기`)
/// - Page range label (`1-10 / 총 320개` or unknown total mode)
/// - Previous and Next navigation buttons
/// - A single non-wrapping 40px row with horizontal overflow at narrow widths.
///   This matches the React root's `height=40px; minWidth=max-content;
///   wrap=nowrap`; its children are not allowed to move to a second line.
class SeedTablePagination extends StatefulWidget {
  /// Upper limit on automatically offered page-range options (200).
  ///
  /// Large tables show the first, last, and a window around the current page.
  static const int maxAutoPageOptions = 200;

  /// Creates a table footer for [totalItems] or an unknown total.
  ///
  /// [value] and [defaultValue] use the React `{page, pageSize}` model;
  /// [onValueChange] receives the next value and its change details. Legacy
  /// [currentPage], [rowsPerPage], [defaultPage], [defaultRowsPerPage],
  /// [onPageChanged], [onRowsPerPageChanged], and [onValueChanged] support
  /// Flutter callers with separate page fields. [value] cannot be combined
  /// with [currentPage] or [rowsPerPage]. Page numbers start at one.
  /// [rowsPerPageOptions] defaults to 10, 25, 50; [pageOptions] optionally
  /// overrides page-range choices. For an unknown [totalItems], use
  /// [hasPreviousPage], [hasNextPage], and [currentPageItemCount] to describe
  /// available data. [showRangeSelect] controls the range menu when total is
  /// known, [disabled] gates interaction, and [semanticsLabel] names the footer.
  /// Page sizes and page-size options must be positive. With asserts off,
  /// the widget throws [ArgumentError] for a nonpositive page size.
  /// An unknown-total range that exceeds the platform's integer limit
  /// throws [RangeError]. An optional `key` preserves Flutter widget identity.
  const SeedTablePagination({
    super.key,
    this.value,
    this.defaultValue,
    this.onValueChange,
    this.currentPage,
    this.defaultPage = 1,
    this.totalItems,
    this.rowsPerPage,
    this.defaultRowsPerPage = 10,
    this.rowsPerPageOptions = const [10, 25, 50],
    this.pageOptions,
    this.onPageChanged,
    this.onRowsPerPageChanged,
    this.onValueChanged,
    this.hasPreviousPage,
    this.hasNextPage,
    this.currentPageItemCount,
    this.showRangeSelect = true,
    this.disabled = false,
    String? semanticsLabel,
    // Preserve the public named parameter and getter.
    // ignore: prefer_initializing_formals
  }) : _semanticsLabel = semanticsLabel,
       assert(value == null || (currentPage == null && rowsPerPage == null)),
       assert(currentPage == null || currentPage >= 1),
       assert(defaultPage >= 1),
       assert(totalItems == null || totalItems >= 0),
       assert(rowsPerPage == null || rowsPerPage >= 1),
       assert(defaultRowsPerPage >= 1),
       assert(currentPageItemCount == null || currentPageItemCount >= 0);

  /// Flutter-style one-based current page, used when [value] is absent.
  ///
  /// When null, page state starts from [defaultValue] or [defaultPage].
  /// [currentPage] and [value] cannot be supplied together.
  final int? currentPage;

  /// React-style page and page-size pair.
  ///
  /// [value] controls both values when non-null. [defaultValue] initializes
  /// internally managed page and size, before the scalar defaults.
  /// Both hold a one-based page and a positive page size.
  final SeedTablePaginationValue? value, defaultValue;

  /// React-style change callback receiving the next [SeedTablePaginationValue]
  /// and [SeedTablePaginationChange] with its previous value and reason.
  final void Function(
    SeedTablePaginationValue value,
    SeedTablePaginationChange details,
  )?
  onValueChange;

  /// Fallback initial one-based page when [defaultValue] is absent.
  final int defaultPage;

  /// Total count of items across all pages. If null, operates in unknown total mode.
  final int? totalItems;

  /// Flutter-style controlled page size when [value] is absent.
  ///
  /// When null, page size starts from [defaultValue] or [defaultRowsPerPage].
  /// [rowsPerPage] and [value] cannot be supplied together.
  final int? rowsPerPage;

  /// Fallback initial rows per page when [defaultValue] is absent.
  final int defaultRowsPerPage;

  /// Selectable options for rows per page.
  final List<int> rowsPerPageOptions;

  /// Optional explicit list of pages to show in the page range dropdown.
  final List<int>? pageOptions;

  /// Callback when page changes.
  final ValueChanged<int>? onPageChanged;

  /// Callback when rows per page changes.
  final ValueChanged<int>? onRowsPerPageChanged;

  /// Callback with detailed change reason and previous value.
  final ValueChanged<SeedTablePaginationChange>? onValueChanged;

  /// Explicit flag whether previous page exists in unknown total mode.
  final bool? hasPreviousPage;

  /// Explicit flag whether next page exists in unknown total mode.
  final bool? hasNextPage;

  /// Actual number of items on the current page in unknown total mode.
  final int? currentPageItemCount;

  /// Shows the page-range selector for a known total; defaults to true.
  final bool showRangeSelect;

  /// Disables selectors and navigation buttons; defaults to false.
  final bool disabled;
  final String? _semanticsLabel;

  /// Accessible footer name; defaults to "표 페이지 탐색" on the getter.
  /// Rendered semantics localize this label when the argument is absent.
  String get semanticsLabel => _semanticsLabel ?? '표 페이지 탐색';

  @override
  /// Creates state to manage pages, page sizes, and constraint changes.
  State<SeedTablePagination> createState() => _SeedTablePaginationState();
}

class _SeedTablePaginationState extends State<SeedTablePagination> {
  late int _page = widget.defaultValue?.page ?? widget.defaultPage;
  late int _rowsPerPage =
      widget.defaultValue?.pageSize ?? widget.defaultRowsPerPage;
  (int previousPage, int pageSize, int page)? _lastConstraint;
  bool _needsConstraintCheck = true;
  bool _constraintCheckScheduled = false;

  int get _effectiveRowsPerPage =>
      widget.value?.pageSize ?? widget.rowsPerPage ?? _rowsPerPage;

  SeedTablePaginationModel get _model {
    final page = widget.value?.page ?? widget.currentPage ?? _page;
    final rows = _effectiveRowsPerPage;
    final count = widget.currentPageItemCount;
    // Legacy callers can omit the server flags for an unknown total.
    return SeedTablePaginationModel._(
      rawValue:
          widget.value ?? SeedTablePaginationValue(page: page, pageSize: rows),
      totalItems: widget.totalItems,
      pageOptions: widget.pageOptions,
      pageSizeOptions: widget.rowsPerPageOptions,
      hasPreviousPage: widget.hasPreviousPage ?? true,
      hasNextPage:
          widget.hasNextPage ?? (count == null ? page < 999999 : count >= rows),
      currentPageItemCount: count,
      disabled: widget.disabled,
      onValueChange: _onValueChange,
    );
  }

  void _validateInputs() {
    _validatePageSize(widget.rowsPerPage, 'rowsPerPage');
    _validatePageSize(widget.defaultRowsPerPage, 'defaultRowsPerPage');
    _validatePageSize(widget.value?.pageSize, 'value.pageSize');
    _validatePageSize(widget.defaultValue?.pageSize, 'defaultValue.pageSize');
    for (final size in widget.rowsPerPageOptions) {
      _validatePageSize(size, 'rowsPerPageOptions');
    }
    // Preserve the widget's debug-only checks for duplicate or invalid pages.
    assert(
      _validOptions(widget.rowsPerPageOptions),
      'rowsPerPageOptions must contain distinct positive integers.',
    );
    assert(
      widget.pageOptions == null || _validOptions(widget.pageOptions!),
      'pageOptions must contain distinct positive integers.',
    );
  }

  @override
  void didUpdateWidget(SeedTablePagination oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value ||
        oldWidget.currentPage != widget.currentPage ||
        oldWidget.totalItems != widget.totalItems ||
        oldWidget.rowsPerPage != widget.rowsPerPage) {
      _needsConstraintCheck = true;
    }
  }

  void _notifyValue(SeedTablePaginationChange change) {
    widget.onValueChange?.call(change.value, change);
    widget.onValueChanged?.call(change);
  }

  void _scheduleConstraintCheck() {
    if (_constraintCheckScheduled ||
        (_lastConstraint == null && _model.constraintChange == null)) {
      return;
    }
    _constraintCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _constraintCheckScheduled = false;
      if (!mounted || _needsConstraintCheck) return;
      // Use the page size and bounds from the same final widget configuration.
      final change = _model.constraintChange;
      if (change == null) {
        _lastConstraint = null;
        return;
      }
      final raw = change.previousValue.page;
      final clamped = change.value.page;
      final rows = change.value.pageSize;
      if (widget.value == null && widget.currentPage == null) {
        _page = clamped;
        _lastConstraint = null;
      } else {
        final constraint = (raw, rows, clamped);
        if (_lastConstraint == constraint) return;
        _lastConstraint = constraint;
      }
      widget.onPageChanged?.call(clamped);
      _notifyValue(change);
    });
  }

  void _onValueChange(
    SeedTablePaginationValue next,
    SeedTablePaginationChange change,
  ) {
    final sizeChanged = change.reason == SeedTablePageChangeReason.pageSize;
    final updatePage = widget.value == null && widget.currentPage == null;
    final updateSize =
        sizeChanged && widget.value == null && widget.rowsPerPage == null;
    if (updatePage || updateSize) {
      setState(() {
        if (updatePage) _page = next.page;
        if (updateSize) _rowsPerPage = next.pageSize;
      });
    }
    if (change.previousValue.page != next.page) {
      widget.onPageChanged?.call(next.page);
    }
    if (sizeChanged) widget.onRowsPerPageChanged?.call(next.pageSize);
    _notifyValue(change);
  }

  List<Widget> _selectorChildren(
    String template,
    String slot,
    Widget selector,
    TextStyle textStyle,
  ) {
    final index = template.indexOf(slot);
    final before = index < 0 ? '' : template.substring(0, index).trimRight();
    final after = index < 0
        ? template
        : template.substring(index + slot.length).trimLeft();
    const gap = SizedBox(width: SeedDimension.x2);
    return [
      if (before.isNotEmpty) ...[Text(before, style: textStyle), gap],
      selector,
      if (index < 0 || after.isNotEmpty) ...[
        gap,
        Text(after, style: textStyle),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    _validateInputs();
    if (_needsConstraintCheck) {
      _needsConstraintCheck = false;
      _scheduleConstraintCheck();
    }
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final model = _model;
    final rows = model.pageSize;
    final total = model.totalItems;
    final page = model.page;
    final labelStyle = typography.t4Regular.copyWith(color: colors.fg.neutral);

    final isKorean = Localizations.maybeLocaleOf(context)?.languageCode == 'ko';
    final formatter = isKorean ? NumberFormat.decimalPattern('ko') : null;
    String format(int value) => formatter?.format(value) ?? '$value';
    String formatRange(int start, int end) => '${format(start)}-${format(end)}';
    final currentRange = model.range;
    final range = formatRange(currentRange.start, currentRange.end);

    const rangeSlot = '{range}';
    const rowsSlot = '{rowsPerPage}';
    final totalText = total == null
        ? null
        : SeedLocalizations.label(
            context,
            SeedLabel.paginationTotal,
          ).replaceAll('{total}', format(total));
    final rowsText = SeedLocalizations.label(
      context,
      SeedLabel.rowsPerPageSuffix,
    );
    String rowsLabel(int count) => isKorean ? '${format(count)}개' : '$count';
    // React's triggers are `min-width: 96px; width: max-content`.
    double selectWidth(Iterable<String> labels) {
      final painter = TextPainter(
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      );
      var widest = 0.0;
      for (final label in labels) {
        painter.text = TextSpan(text: label, style: typography.t4Regular);
        painter.layout();
        widest = math.max(widest, painter.width);
      }
      painter.dispose();
      // Padding, the gap and the chevron of a medium InputButton.
      return math.max(96.0, (widest + 14 * 2 + 8 + 16).ceilToDouble());
    }

    final prevEnabled = !widget.disabled && model.hasPreviousPage;
    final nextEnabled = !widget.disabled && model.hasNextPage;

    return Semantics(
      container: true,
      enabled: !widget.disabled,
      label:
          widget._semanticsLabel ??
          SeedLocalizations.label(context, SeedLabel.tablePagination),
      child: LayoutBuilder(
        builder: (context, constraints) => SizedBox(
          width: constraints.hasBoundedWidth ? constraints.maxWidth : null,
          height: 40,
          // A normal Row forced into the narrow viewport would overflow and
          // lose the next/previous controls. React's enclosing demo uses
          // overflowX:auto while TablePagination itself keeps max-content
          // width, so expose the same horizontal scroll contract to standalone
          // Flutter consumers instead of wrapping controls onto new lines.
          child: SingleChildScrollView(
            key: const ValueKey('seed-table-pagination-horizontal-scroll'),
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: constraints.hasBoundedWidth
                    ? constraints.maxWidth
                    : 0,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Left: Rows per page selector
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: _selectorChildren(
                      rowsText,
                      rowsSlot,
                      _TablePaginationFocusReveal(
                        key: const ValueKey(SeedLabel.rowsPerPage),
                        alignment: 0,
                        child: SizedBox(
                          width: selectWidth([rowsLabel(rows)]),
                          child: SeedSelect<int>(
                            semanticsLabel: SeedLocalizations.label(
                              context,
                              SeedLabel.rowsPerPage,
                            ),
                            size: SeedInputButtonSize.medium,
                            enabled: !widget.disabled,
                            value: [rows],
                            groups: [
                              SeedSelectGroup<int>(
                                items: model.pageSizeOptions.map((opt) {
                                  return SeedSelectItem<int>(
                                    value: opt,
                                    label: rowsLabel(opt),
                                  );
                                }).toList(),
                              ),
                            ],
                            onChanged: (size) => _model.setPageSize(size),
                          ),
                        ),
                      ),
                      labelStyle,
                    ),
                  ),

                  // Range display and navigation buttons.
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: SeedDimension.x4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (total != null && widget.showRangeSelect)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: _selectorChildren(
                              totalText!,
                              rangeSlot,
                              _TablePaginationFocusReveal(
                                key: const ValueKey(SeedLabel.range),
                                alignment: 1,
                                child: SizedBox(
                                  width: selectWidth([range]),
                                  child: SeedSelect<int>(
                                    semanticsLabel: SeedLocalizations.label(
                                      context,
                                      SeedLabel.range,
                                    ),
                                    size: SeedInputButtonSize.medium,
                                    maxMenuHeight: 240,
                                    enabled: !model.pageRangeSelectDisabled,
                                    value: [page],
                                    groups: [
                                      SeedSelectGroup(
                                        items: [
                                          for (final option
                                              in model.pageRangeOptions)
                                            SeedSelectItem(
                                              value: option.page,
                                              label: option.page == page
                                                  ? range
                                                  : formatRange(
                                                      option.start,
                                                      option.end,
                                                    ),
                                            ),
                                        ],
                                      ),
                                    ],
                                    onChanged: (p) => _model.goToPage(p),
                                  ),
                                ),
                              ),
                              labelStyle,
                            ),
                          )
                        else
                          Text(
                            totalText == null
                                ? range
                                : totalText.contains(rangeSlot)
                                ? totalText.replaceFirst(rangeSlot, range)
                                : '$range $totalText',
                            style: labelStyle,
                          ),
                        const SizedBox(width: SeedDimension.x4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _TablePaginationFocusReveal(
                              alignment: 1,
                              child: SeedPaginationNavButton(
                                icon: Icons.chevron_left,
                                semanticsLabel: SeedLocalizations.label(
                                  context,
                                  SeedLabel.previousPage,
                                ),
                                enabled: prevEnabled,
                                onTap: () => _model._changePage(
                                  page - 1,
                                  SeedTablePageChangeReason.previous,
                                ),
                              ),
                            ),
                            _TablePaginationFocusReveal(
                              alignment: 1,
                              child: SeedPaginationNavButton(
                                icon: Icons.chevron_right,
                                semanticsLabel: SeedLocalizations.label(
                                  context,
                                  SeedLabel.nextPage,
                                ),
                                enabled: nextEnabled,
                                onTap: () => _model._changePage(
                                  page + 1,
                                  SeedTablePageChangeReason.next,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// When keyboard traversal focuses a control beyond the horizontal clip,
/// reveal that control just as a browser scrolls focused elements into view.
/// Keeping the focus wrapper separate from the selectable/pressable child
/// preserves its real focus node, semantics and activation shortcuts.
class _TablePaginationFocusReveal extends StatefulWidget {
  const _TablePaginationFocusReveal({
    super.key,
    required this.child,
    required this.alignment,
  });

  final Widget child;
  final double alignment;

  @override
  State<_TablePaginationFocusReveal> createState() =>
      _TablePaginationFocusRevealState();
}

class _TablePaginationFocusRevealState
    extends State<_TablePaginationFocusReveal> {
  void _onFocusChange(bool hasFocus) {
    if (!hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: widget.alignment,
        alignmentPolicy: widget.alignment == 0
            ? ScrollPositionAlignmentPolicy.keepVisibleAtStart
            : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        // Keyboard focus is an accessibility state change, not a carousel
        // transition. Reveal immediately rather than animating a hidden
        // control while the next key may already be arriving.
        duration: Duration.zero,
      );
    });
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onFocusChange: _onFocusChange,
    child: widget.child,
  );
}
