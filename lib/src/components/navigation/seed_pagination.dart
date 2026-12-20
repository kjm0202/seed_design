import '../../localization/seed_localizations.dart';

import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart' show SemanticsRole;

import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../theme/seed_theme.dart';
import 'seed_pagination_controls.dart';

/// Why [SeedPagination] requested or normalized a page change.
enum SeedPageChangeReason {
  /// The user selected an explicit numbered page.
  pageItem,

  /// The user activated the previous-page control.
  previous,

  /// The user activated the next-page control.
  next,

  /// A new page count or input required clamping the current page.
  constraint,
}

/// Describes a [SeedPagination] page transition and its origin.
class SeedPageChange {
  /// Captures the requested [page], [previousPage], and [reason].
  const SeedPageChange({
    required this.page,
    required this.previousPage,
    required this.reason,
  });

  /// [page] is the resulting 1-based page and [previousPage] is the value
  /// before the change; clamping may be reported with [reason] constraint.
  final int page, previousPage;

  /// User action or constraint adjustment responsible for the change.
  final SeedPageChangeReason reason;
}

/// Side of the omitted pages in a [SeedPaginationItem].
enum SeedPaginationEllipsis {
  /// Earlier pages.
  start,

  /// Later pages.
  end,
}

/// A page number or an ellipsis, with exactly one non-null field.
final class SeedPaginationItem {
  const SeedPaginationItem._(this.page, this.ellipsis);

  /// One-based number to pass to [SeedPaginationModel.goToPage].
  final int? page;

  /// Which gap this item represents, or null for a page.
  final SeedPaginationEllipsis? ellipsis;
}

/// Controlled snapshot of the SEED `usePagination` hook for custom controls.
///
/// Recreate this model with the accepted page after each change. Navigation
/// synchronously calls `onPageChange` with the proposed page, effective previous
/// page and reason. Disabled and unchanged requests are ignored. Construction
/// never invokes callbacks. Inspect [constraintChange] for input corrections.
final class SeedPaginationModel {
  /// [visibleItemCount] counts both arrows and must be 7 or 9.
  SeedPaginationModel({
    required this.totalPages,
    int page = 1,
    int visibleItemCount = 9,
    this.disabled = false,
    this._onPageChange,
  }) : _rawPage = page,
       _slots = visibleItemCount - 2 {
    if (totalPages < 0) throw ArgumentError.value(totalPages, 'totalPages');
    if (visibleItemCount != 7 && visibleItemCount != 9) {
      throw ArgumentError.value(visibleItemCount, 'visibleItemCount');
    }
  }

  final int _rawPage, _slots;
  final ValueChanged<SeedPageChange>? _onPageChange;

  /// Number of pages, possibly zero.
  final int totalPages;

  /// Whether to ignore navigation requests.
  final bool disabled;

  int _clamp(int n) => n.clamp(1, totalPages == 0 ? 1 : totalPages);

  /// Effective one-based page, or 1 for an empty result.
  int get page => _clamp(_rawPage);

  /// Correction from the supplied page, or null when already in range.
  SeedPageChange? get constraintChange => page == _rawPage
      ? null
      : SeedPageChange(
          page: page,
          previousPage: _rawPage,
          reason: SeedPageChangeReason.constraint,
        );

  /// Numbered and omitted pages in display order, excluding the arrows.
  late final List<SeedPaginationItem> items = List.unmodifiable(
    _buildPageNumbers(_slots),
  );

  /// Whether an earlier page exists, independent of [disabled].
  bool get hasPreviousPage => page > 1;

  /// Whether a later page exists, independent of [disabled].
  bool get hasNextPage => page < totalPages;

  /// Requests the nearest valid page to [nextPage].
  void goToPage(int nextPage) =>
      _change(nextPage, SeedPageChangeReason.pageItem);

  /// Requests the preceding page if available.
  void goToPreviousPage() {
    if (hasPreviousPage) _change(page - 1, SeedPageChangeReason.previous);
  }

  /// Requests the following page if available.
  void goToNextPage() {
    if (hasNextPage) _change(page + 1, SeedPageChangeReason.next);
  }

  void _change(int requested, SeedPageChangeReason reason) {
    final next = _clamp(requested);
    if (disabled || next == page) return;
    _onPageChange?.call(
      SeedPageChange(page: next, previousPage: page, reason: reason),
    );
  }

  List<SeedPaginationItem> _buildPageNumbers(int slots) {
    const startGap = SeedPaginationItem._(null, SeedPaginationEllipsis.start);
    const endGap = SeedPaginationItem._(null, SeedPaginationEllipsis.end);
    SeedPaginationItem number(int n) => SeedPaginationItem._(n, null);
    List<SeedPaginationItem> pages(int first, int count) =>
        List.generate(count, (index) => number(first + index));

    if (totalPages <= slots) {
      return pages(1, totalPages);
    }

    // In compact layouts, keep a contiguous window around the current page.
    // Previous/next remain available without shrinking the 40px controls.
    if (slots < 5) {
      final start = (page - (slots - 1) ~/ 2).clamp(1, totalPages - slots + 1);
      return pages(start, slots);
    }

    // The official compact layout prioritizes adjacent pages over fixed
    // endpoints, so selecting an edge page never hides its previous neighbor.
    if (slots == 5) {
      if (page <= 3) return [...pages(1, 4), endGap];
      if (page >= totalPages - 2) {
        return [startGap, ...pages(totalPages - 3, 4)];
      }
      return [startGap, ...pages(page - 1, 3), endGap];
    }

    final edgeCount = slots - 2;
    if (page <= edgeCount - 1) {
      return [...pages(1, edgeCount), endGap, number(totalPages)];
    }
    if (page >= totalPages - edgeCount + 2) {
      return [
        number(1),
        startGap,
        ...pages(totalPages - edgeCount + 1, edgeCount),
      ];
    }
    final middleCount = slots - 4;
    final start = page - (middleCount - 1) ~/ 2;
    return [
      number(1),
      start == 3 ? number(2) : startGap,
      ...pages(start, middleCount),
      start + middleCount == totalPages - 1 ? number(totalPages - 1) : endGap,
      number(totalPages),
    ];
  }
}

/// Numbered pagination for sequentially browsing pages of content.
///
/// Unlike `SeedTablePagination`, this shows page links with compact ellipses.
/// Pages are one-based, and page counts of zero or one hide the component.
class SeedPagination extends StatefulWidget {
  /// Creates pagination with a required [totalPages] count.
  ///
  /// [page] is parent-controlled; [defaultPage] defaults to 1 when unmanaged.
  /// Deprecated [currentPage] is an alias for [page] and cannot be supplied
  /// simultaneously. [onPageChanged] reports just the new page, while
  /// [onPageChange] supplies [SeedPageChange] details including the reason.
  /// [visibleItemCount] is 7 or 9 including arrow controls, with responsive
  /// defaults; [maxVisibleSlots] is a Flutter extension counting just numbered
  /// slots. [semanticsLabel] names the navigation landmark, [pageLabelBuilder]
  /// customizes each accessible page name, and [numberFormatter] changes
  /// displayed digits. [disabled] prevents interaction. An optional `key`
  /// preserves Flutter widget identity.
  const SeedPagination({
    super.key,
    int? page,
    @Deprecated('Use page instead.') int? currentPage,
    this.defaultPage = 1,
    required this.totalPages,
    this.onPageChanged,
    this.onPageChange,
    this.visibleItemCount,
    this.maxVisibleSlots,
    String? semanticsLabel,
    this.pageLabelBuilder,
    this.numberFormatter,
    this.disabled = false,
    // Preserve the public named parameter and getter.
    // ignore: prefer_initializing_formals
  }) : _semanticsLabel = semanticsLabel,
       currentPage = page ?? currentPage,
       assert(page == null || currentPage == null),
       assert(
         visibleItemCount == null ||
             visibleItemCount == 7 ||
             visibleItemCount == 9,
       ),
       assert(visibleItemCount == null || maxVisibleSlots == null),
       assert(totalPages >= 0),
       assert(maxVisibleSlots == null || maxVisibleSlots > 0);
  @Deprecated('Use page instead.')
  /// Deprecated controlled page input, replaced by [page].
  final int? currentPage;

  /// React-compatible one-based controlled page, or null when uncontrolled.
  int? get page => currentPage;

  /// [defaultPage] initializes uncontrolled selection (default 1), and
  /// [totalPages] gives the nonnegative page count.
  final int defaultPage, totalPages;

  /// Legacy simple callback with the next one-based page.
  final ValueChanged<int>? onPageChanged;

  /// Detailed page-change callback with previous page and reason.
  final ValueChanged<SeedPageChange>? onPageChange;

  /// Total slots including previous and next: 7 or 9, as in React.
  /// Defaults to 9 from a viewport width of 480dp, otherwise 7.
  /// Narrow parents reduce the count to keep controls at 40dp.
  final int? visibleItemCount;

  /// Flutter extension counting page slots only.
  final int? maxVisibleSlots;
  final String? _semanticsLabel;

  /// Accessible navigation name; defaults to "페이지 탐색" for the getter.
  /// Rendered semantics use the localized pagination label when unspecified.
  String get semanticsLabel => _semanticsLabel ?? '페이지 탐색';

  /// Disables page selection and arrow actions when true; defaults to false.
  final bool disabled;

  /// [pageLabelBuilder] supplies each page's accessible label, while
  /// [numberFormatter] changes the digits in page links and default labels.
  /// Korean defaults include thousands separators.
  final String Function(int)? pageLabelBuilder, numberFormatter;
  @override
  /// Creates state that manages an uncontrolled page and clamps page counts.
  State<SeedPagination> createState() => _SeedPaginationState();
}

class _SeedPaginationState extends State<SeedPagination> {
  static const double _controlSize = 40;
  // Keep the controls mounted when the narrow layout adds a scroll viewport.
  final _controlsKey = GlobalKey();
  late int _page = widget.defaultPage;
  (int previousPage, int page)? _lastConstraint;
  bool _constraintCheckScheduled = false;

  int get totalPages => widget.totalPages;
  int get _rawPage => widget.page ?? _page;
  // Re-read uncontrolled state for repeated taps within a single frame.
  SeedPaginationModel get _model => SeedPaginationModel(
    totalPages: totalPages,
    page: _rawPage,
    disabled: widget.disabled,
    onPageChange: _onPageChange,
  );

  @override
  void initState() {
    super.initState();
    _scheduleConstraintCheck();
  }

  @override
  void didUpdateWidget(SeedPagination oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page || oldWidget.totalPages != totalPages) {
      _scheduleConstraintCheck();
    }
  }

  void _scheduleConstraintCheck() {
    if (_constraintCheckScheduled ||
        (_lastConstraint == null && _model.constraintChange == null)) {
      return;
    }
    _constraintCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _constraintCheckScheduled = false;
      if (!mounted) return;
      // The parent may rebuild with different bounds before this frame ends.
      final change = _model.constraintChange;
      if (change == null) {
        _lastConstraint = null;
        return;
      }
      final next = change.page;
      if (widget.page == null) {
        _page = next;
        _lastConstraint = null;
      } else {
        final constraint = (change.previousPage, next);
        if (_lastConstraint == constraint) return;
        _lastConstraint = constraint;
      }
      widget.onPageChanged?.call(next);
      widget.onPageChange?.call(change);
    });
  }

  void _onPageChange(SeedPageChange change) {
    if (widget.page == null) setState(() => _page = change.page);
    widget.onPageChanged?.call(change.page);
    widget.onPageChange?.call(change);
  }

  @override
  Widget build(BuildContext context) {
    if (totalPages <= 1) return const SizedBox.shrink();
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final korean = Localizations.maybeLocaleOf(context)?.languageCode == 'ko';
    final formatter =
        widget.numberFormatter ??
        (korean ? NumberFormat.decimalPattern('ko').format : null);
    return Semantics(
      enabled: !widget.disabled,
      role: SemanticsRole.navigation,
      label:
          widget._semanticsLabel ??
          SeedLocalizations.label(context, SeedLabel.pagination),
      container: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          const navigationWidth = 2 * _controlSize;
          const slotWidth = _controlSize;
          final viewport =
              MediaQuery.maybeSizeOf(context)?.width ?? constraints.maxWidth;
          final wide =
              viewport >= 480 && constraints.maxWidth >= 9 * _controlSize;
          final maxVisibleSlots =
              widget.maxVisibleSlots ??
              (widget.visibleItemCount ?? (wide ? 9 : 7)) - 2;
          final slots = constraints.hasBoundedWidth
              ? ((constraints.maxWidth - navigationWidth) / slotWidth)
                    .floor()
                    .clamp(1, maxVisibleSlots)
              : maxVisibleSlots;
          final model = _model;
          final pageItems = model._buildPageNumbers(slots);
          final content = Row(
            key: _controlsKey,
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Prev button
              _buildNavButton(
                context,
                icon: Icons.chevron_left,
                label: SeedLocalizations.label(context, SeedLabel.previousPage),
                enabled: model.hasPreviousPage,
                onTap: () => _model.goToPreviousPage(),
              ),
              // Page buttons and ellipses
              ...pageItems.map((entry) {
                final item = entry.page;
                if (item != null) {
                  final isCurrent = item == model.page;
                  final formatted = formatter?.call(item) ?? '$item';
                  return SeedPaginationPressable(
                    key: ValueKey(item),
                    enabled: !widget.disabled,
                    selected: isCurrent,
                    semanticsLabel:
                        widget.pageLabelBuilder?.call(item) ??
                        SeedLocalizations.label(
                          context,
                          SeedLabel.pageNumber,
                        ).replaceAll('{page}', formatted),
                    onTap: () => _model.goToPage(item),
                    builder: (context, isEngaged) => Container(
                      width: _controlSize,
                      height: _controlSize,
                      decoration: BoxDecoration(
                        color: isCurrent
                            ? (widget.disabled
                                  ? colors.bg.disabled
                                  : isEngaged
                                  ? colors.bg.neutralSolidPressed
                                  : colors.bg.neutralSolid)
                            : isEngaged
                            ? colors.bg.transparentPressed
                            : colors.bg.transparent,
                        borderRadius: SeedBorderRadius.r2,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        formatted,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: typography.t4Bold.copyWith(
                          color: widget.disabled
                              ? colors.fg.disabled
                              : isCurrent
                              ? colors.fg.onNeutralSolid
                              : colors.fg.neutral,
                        ),
                      ),
                    ),
                  );
                } else {
                  return ExcludeSemantics(
                    child: SizedBox(
                      width: _controlSize,
                      height: _controlSize,
                      child: Center(
                        child: Icon(
                          Icons.more_horiz,
                          size: SeedDimension.x4,
                          color: colors.fg.neutral,
                        ),
                      ),
                    ),
                  );
                }
              }),

              // Next button
              _buildNavButton(
                context,
                icon: Icons.chevron_right,
                label: SeedLocalizations.label(context, SeedLabel.nextPage),
                enabled: model.hasNextPage,
                onTap: () => _model.goToNextPage(),
              ),
            ],
          );
          if (constraints.hasBoundedWidth &&
              constraints.maxWidth < navigationWidth + slotWidth) {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              primary: false,
              child: content,
            );
          }
          return content;
        },
      ),
    );
  }

  Widget _buildNavButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return Visibility(
      visible: enabled,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: SeedPaginationNavButton(
        icon: icon,
        semanticsLabel: label,
        enabled: enabled && !widget.disabled,
        onTap: onTap,
      ),
    );
  }
}
