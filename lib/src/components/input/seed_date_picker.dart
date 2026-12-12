import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat, Intl, NumberFormat;
import 'package:intl/date_symbol_data_local.dart';

import '../../localization/seed_localizations.dart';
import '../../localization/seed_picker_locale.dart';

import '../../foundations/colors/seed_palette.dart';
import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../theme/seed_theme.dart';
import '../button/seed_text_button.dart';
import '../popover/seed_popover.dart';
import 'seed_wheel_picker.dart';
import 'seed_date_constraints.dart';
export 'seed_date_constraints.dart';

/// Selection policy for [SeedDatePicker].
enum SeedDatePickerMode {
  /// Select one calendar day at a time.
  single,

  /// Select a start and optional end date.
  range,

  /// Select multiple independent calendar days.
  multiple,
}

/// Visible calendar layout.
enum SeedDatePickerLayout {
  /// Show one calendar month.
  month,

  /// Show two adjacent months.
  twoMonths,

  /// Show one calendar week.
  week,

  /// Show two consecutive calendar weeks as two rows.
  ///
  /// Corresponds to the official `visibleRange="twoWeeks"`. The view date is
  /// normalized to the start of the first week, and the previous/next buttons
  /// and PageUp/PageDown move by two weeks. The title shows the month owning
  /// the middle (fourth) day of the first row, i.e. the month with more days
  /// in that row; when that month lies outside the navigable month bounds,
  /// the bound-side month of the row is used instead. The year/month wheel
  /// opens in a popover as in [week].
  ///
  /// Adding this value can break consumer `switch` statements that cover
  /// every [SeedDatePickerLayout] value without a default branch.
  twoWeeks,

  /// Scroll through a continuous calendar; requires a bounded height.
  continuous,
}

/// Calendar dates without time-zone conversion. View changes never select a day.
///
/// A non-null value controls the corresponding selection mode. Set [controlled]
/// to true to control an empty (null) selection as well. Change callbacks propose
/// values; the displayed selection changes only when the parent accepts them.
/// The default* inputs initialize local state once; initial* inputs are aliases.
class SeedDatePicker extends StatefulWidget {
  /// Creates a single-, range-, or multiple-date calendar.
  ///
  /// [selectionMode] defaults to [SeedDatePickerMode.single] and
  /// [visibleRange] to [SeedDatePickerLayout.month]. [value], [rangeValue],
  /// or [values] controls the chosen mode; [controlled] additionally treats
  /// null as an explicitly empty controlled selection.
  ///
  /// [defaultValue], [defaultRangeValue], and [defaultValues] are one-time
  /// uncontrolled seeds. The deprecated [mode], [layout], [initialDate],
  /// and [initialDates] names are compatibility alternatives and may not
  /// accompany their replacements.
  ///
  /// [viewDate] controls the visible month or week independently of selection;
  /// [defaultViewDate] sets its initial position. [onViewDateChange] observes
  /// navigation, while the selection callbacks observe selection attempts.
  /// The year/month wheel applies its draft when closed by default. Set
  /// [commitWheelOnClose] to false for the 2.2.0 immediate navigation behavior.
  /// [weekStartsOn] accepts ISO weekdays 1 (Monday) through 7 (Sunday).
  /// For [SeedDatePickerLayout.continuous], provide [height], [minHeight],
  /// or [maxHeight] to bound scrolling.
  const SeedDatePicker({
    super.key,
    SeedDatePickerMode? selectionMode,
    @Deprecated('Use selectionMode instead.') SeedDatePickerMode? mode,
    SeedDatePickerLayout? visibleRange,
    @Deprecated('Use visibleRange instead.') SeedDatePickerLayout? layout,
    DateTime? defaultValue,
    @Deprecated('Use defaultValue instead.') DateTime? initialDate,
    this.today,
    SeedDateRange? defaultRangeValue,
    this.initialStartDate,
    this.initialEndDate,
    this.value,
    this.rangeValue,
    this.values,
    List<DateTime>? defaultValues,
    @Deprecated('Use defaultValues instead.') List<DateTime>? initialDates,
    this.firstDate,
    this.lastDate,
    this.onDateSelected,
    ValueChanged<DateTime?>? onValueChange,
    @Deprecated('Use onValueChange instead.')
    ValueChanged<DateTime?>? onValueChanged,
    this.onRangeValueChange,
    this.onRangeSelected,
    ValueChanged<List<DateTime>>? onDatesChange,
    @Deprecated('Use onDatesChange instead.')
    ValueChanged<List<DateTime>>? onDatesSelected,
    this.selectableDayPredicate,
    this.constraints = const [],
    this.enabled = true,
    this.disabled = false,
    this.readOnly = false,
    this.controlled = false,
    this.rangeStartReadOnly = false,
    this.locale,
    this.weekStartsOn,
    this.viewDate,
    this.defaultViewDate,
    ValueChanged<DateTime>? onViewDateChange,
    @Deprecated('Use onViewDateChange instead.')
    ValueChanged<DateTime>? onViewDateChanged,
    this.controller,
    this.yearRange,
    this.monthRange,
    this.height,
    this.minHeight,
    this.maxHeight,
    this.cellHeight = 48,
    this.commitWheelOnClose = true,
    this.dateCellSupplement,
    this.dateCellContent,
    this.wheelBuilder,
    this.semanticsLabel,
    this.showReset = false,
    this.resetLabel,
    this.onReset,
  }) : mode = selectionMode ?? mode ?? SeedDatePickerMode.single,
       layout = visibleRange ?? layout ?? SeedDatePickerLayout.month,
       assert(selectionMode == null || mode == null),
       assert(visibleRange == null || layout == null),
       onDatesSelected = onDatesChange ?? onDatesSelected,
       assert(onDatesChange == null || onDatesSelected == null),
       onViewDateChanged = onViewDateChange ?? onViewDateChanged,
       assert(onViewDateChange == null || onViewDateChanged == null),
       onValueChanged = onValueChange ?? onValueChanged,
       assert(onValueChange == null || onValueChanged == null),
       initialDate = defaultValue ?? initialDate,
       _defaultRangeValue = defaultRangeValue,
       initialDates = defaultValues ?? initialDates ?? const [],
       assert(defaultValue == null || initialDate == null),
       assert(
         defaultRangeValue == null ||
             (initialStartDate == null && initialEndDate == null),
       ),
       assert(defaultValues == null || initialDates == null),
       assert(weekStartsOn == null || (weekStartsOn >= 1 && weekStartsOn <= 7)),
       assert(dateCellSupplement == null || dateCellContent == null),
       assert(cellHeight > 0),
       assert(
         (visibleRange ?? layout) != SeedDatePickerLayout.continuous ||
             (height != null || minHeight != null || maxHeight != null),
         'Continuous calendars require a bounded height',
       );

  /// Creates a range picker with React-compatible typed selection values.
  ///
  /// [value] supplies a controlled [SeedDateRange], while [defaultValue]
  /// seeds an uncontrolled range once. [onValueChange] receives the proposed
  /// range, including a null value for reset. [rangeStartReadOnly] locks an
  /// already selected start date when the user chooses a new end date.
  /// [visibleRange] defaults to one month. Other layout, locale, availability,
  /// accessibility, controller, and reset arguments follow [SeedDatePicker].
  const SeedDatePicker.range({
    SeedDateRange? value,
    SeedDateRange? defaultValue,
    ValueChanged<SeedDateRange?>? onValueChange,
    Key? key,
    SeedDatePickerLayout visibleRange = SeedDatePickerLayout.month,
    DateTime? today,
    DateTime? firstDate,
    DateTime? lastDate,
    bool Function(DateTime)? selectableDayPredicate,
    List<SeedDateConstraint> constraints = const [],
    bool enabled = true,
    bool disabled = false,
    bool readOnly = false,
    bool controlled = false,
    Locale? locale,
    int? weekStartsOn,
    DateTime? viewDate,
    DateTime? defaultViewDate,
    ValueChanged<DateTime>? onViewDateChange,
    SeedDatePickerController? controller,
    ({int start, int end})? yearRange,
    DateTimeRange? monthRange,
    double? height,
    double? minHeight,
    double? maxHeight,
    double cellHeight = 48,
    Widget Function(BuildContext, SeedDateCellInfo)? dateCellSupplement,
    Widget Function(BuildContext, SeedDateCellInfo)? dateCellContent,
    Widget Function(BuildContext, SeedDatePickerWheelRenderProps)? wheelBuilder,
    bool commitWheelOnClose = true,
    String? semanticsLabel,
    bool showReset = false,
    String? resetLabel,
    VoidCallback? onReset,
    bool rangeStartReadOnly = false,
  }) : this(
         selectionMode: SeedDatePickerMode.range,
         rangeValue: value,
         defaultRangeValue: defaultValue,
         onRangeValueChange: onValueChange,
         key: key,
         visibleRange: visibleRange,
         today: today,
         firstDate: firstDate,
         lastDate: lastDate,
         selectableDayPredicate: selectableDayPredicate,
         constraints: constraints,
         enabled: enabled,
         disabled: disabled,
         readOnly: readOnly,
         controlled: controlled,
         locale: locale,
         weekStartsOn: weekStartsOn,
         viewDate: viewDate,
         defaultViewDate: defaultViewDate,
         onViewDateChange: onViewDateChange,
         controller: controller,
         yearRange: yearRange,
         monthRange: monthRange,
         height: height,
         minHeight: minHeight,
         maxHeight: maxHeight,
         cellHeight: cellHeight,
         dateCellSupplement: dateCellSupplement,
         dateCellContent: dateCellContent,
         wheelBuilder: wheelBuilder,
         commitWheelOnClose: commitWheelOnClose,
         semanticsLabel: semanticsLabel,
         showReset: showReset,
         resetLabel: resetLabel,
         onReset: onReset,
         rangeStartReadOnly: rangeStartReadOnly,
       );

  /// Creates a multiple-date picker with React-compatible list values.
  ///
  /// [value] controls selected dates, including an empty list, while
  /// [defaultValue] provides the initial uncontrolled set. [onValueChange]
  /// receives the entire proposed list after a date is added or removed.
  /// [visibleRange] defaults to one month. Availability constraints, cell
  /// builders, locale, navigation, height, accessibility, and reset arguments
  /// otherwise follow [SeedDatePicker].
  const SeedDatePicker.multiple({
    List<DateTime>? value,
    List<DateTime>? defaultValue,
    ValueChanged<List<DateTime>>? onValueChange,
    Key? key,
    SeedDatePickerLayout visibleRange = SeedDatePickerLayout.month,
    DateTime? today,
    DateTime? firstDate,
    DateTime? lastDate,
    bool Function(DateTime)? selectableDayPredicate,
    List<SeedDateConstraint> constraints = const [],
    bool enabled = true,
    bool disabled = false,
    bool readOnly = false,
    bool controlled = false,
    Locale? locale,
    int? weekStartsOn,
    DateTime? viewDate,
    DateTime? defaultViewDate,
    ValueChanged<DateTime>? onViewDateChange,
    SeedDatePickerController? controller,
    ({int start, int end})? yearRange,
    DateTimeRange? monthRange,
    double? height,
    double? minHeight,
    double? maxHeight,
    double cellHeight = 48,
    Widget Function(BuildContext, SeedDateCellInfo)? dateCellSupplement,
    Widget Function(BuildContext, SeedDateCellInfo)? dateCellContent,
    Widget Function(BuildContext, SeedDatePickerWheelRenderProps)? wheelBuilder,
    bool commitWheelOnClose = true,
    String? semanticsLabel,
    bool showReset = false,
    String? resetLabel,
    VoidCallback? onReset,
  }) : this(
         selectionMode: SeedDatePickerMode.multiple,
         values: value,
         defaultValues: defaultValue,
         onDatesChange: onValueChange,
         key: key,
         visibleRange: visibleRange,
         today: today,
         firstDate: firstDate,
         lastDate: lastDate,
         selectableDayPredicate: selectableDayPredicate,
         constraints: constraints,
         enabled: enabled,
         disabled: disabled,
         readOnly: readOnly,
         controlled: controlled,
         locale: locale,
         weekStartsOn: weekStartsOn,
         viewDate: viewDate,
         defaultViewDate: defaultViewDate,
         onViewDateChange: onViewDateChange,
         controller: controller,
         yearRange: yearRange,
         monthRange: monthRange,
         height: height,
         minHeight: minHeight,
         maxHeight: maxHeight,
         cellHeight: cellHeight,
         dateCellSupplement: dateCellSupplement,
         dateCellContent: dateCellContent,
         wheelBuilder: wheelBuilder,
         commitWheelOnClose: commitWheelOnClose,
         semanticsLabel: semanticsLabel,
         showReset: showReset,
         resetLabel: resetLabel,
         onReset: onReset,
       );

  /// Legacy selection-mode alias, superseded by [selectionMode].
  @Deprecated('Use selectionMode instead.')
  final SeedDatePickerMode mode;

  /// Legacy calendar-layout alias, superseded by [visibleRange].
  @Deprecated('Use visibleRange instead.')
  final SeedDatePickerLayout layout;

  /// Selection policy, defaulting to [SeedDatePickerMode.single].
  SeedDatePickerMode get selectionMode => mode;

  /// Layout of visible calendar pages, defaulting to month.
  SeedDatePickerLayout get visibleRange => layout;

  /// Deprecated single-date uncontrolled seed; use [defaultValue].
  @Deprecated('Use defaultValue instead.')
  final DateTime? initialDate;

  /// Deprecated separate range seeds; use [defaultRangeValue] instead.
  final DateTime? initialStartDate, initialEndDate;

  /// Controlled single-date selection, or null to use local selection.
  final DateTime? value;

  /// Controlled [SeedDatePickerMode.range] selection.
  final SeedDateRange? rangeValue;

  /// Controlled [SeedDatePickerMode.multiple] date selection.
  final List<DateTime>? values;

  /// Deprecated multiple-date uncontrolled seed; use [defaultValues].
  @Deprecated('Use defaultValues instead.')
  final List<DateTime> initialDates;

  /// One-time uncontrolled seed. [initialDate] is a compatibility alias.
  DateTime? get defaultValue => initialDate;
  final SeedDateRange? _defaultRangeValue;

  /// One-time uncontrolled range seed. The initial*Date names are aliases.
  SeedDateRange? get defaultRangeValue =>
      _defaultRangeValue ??
      (initialStartDate == null
          ? null
          : SeedDateRange(start: initialStartDate!, end: initialEndDate));

  /// One-time uncontrolled seed. [initialDates] is a compatibility alias.
  List<DateTime> get defaultValues => initialDates;

  /// Earliest and latest selectable date, inclusive, when specified.
  final DateTime? firstDate, lastDate;

  /// Flutter compatibility observer called when a date cell is tapped,
  /// including reselecting an unchanged day.
  final ValueChanged<DateTime>? onDateSelected;

  /// Deprecated single-date change callback; use [onValueChange].
  @Deprecated('Use onValueChange instead.')
  final ValueChanged<DateTime?>? onValueChanged;

  /// Called for a proposed single-date change; unchanged dates are omitted.
  ValueChanged<DateTime?>? get onValueChange => onValueChanged;

  /// Legacy range callback providing separate start and end dates.
  final void Function(DateTime? start, DateTime? end)? onRangeSelected;

  /// Called for a proposed typed range selection, including a null reset.
  final ValueChanged<SeedDateRange?>? onRangeValueChange;

  /// Deprecated multiple-date callback; use [onDatesChange].
  @Deprecated('Use onDatesChange instead.')
  final ValueChanged<List<DateTime>>? onDatesSelected;

  /// Reports proposed selections in multiple-date mode.
  ValueChanged<List<DateTime>>? get onDatesChange => onDatesSelected;

  /// Additional per-day predicate; returning false makes a day unselectable.
  final bool Function(DateTime date)? selectableDayPredicate;

  /// Additional constraints evaluated against proposed selections.
  final List<SeedDateConstraint> constraints;

  /// Respectively: enabled state (default true), disabled state, read-only
  /// state, start-of-range read-only state, and null-is-controlled policy.
  /// The latter four flags default to false.
  final bool enabled, disabled, readOnly, rangeStartReadOnly, controlled;

  /// Locale for calendar formatting. Null follows the app locale, with
  /// English (`en_US`) as the fallback when locale data is unavailable.
  final Locale? locale;

  /// Uses DateTime weekday numbering: Monday=1 through Sunday=7.
  final int? weekStartsOn;

  /// Controlled visible date and initial uncontrolled visible date.
  final DateTime? viewDate, defaultViewDate;

  /// Deprecated view-navigation callback; use [onViewDateChange].
  @Deprecated('Use onViewDateChange instead.')
  final ValueChanged<DateTime>? onViewDateChanged;

  /// Called when the visible calendar date changes independently of selection.
  ValueChanged<DateTime>? get onViewDateChange => onViewDateChanged;

  /// Whether to apply the year/month wheel's final draft when it closes.
  ///
  /// Defaults to true. False applies each settled wheel change immediately.
  final bool commitWheelOnClose;

  /// Controller for programmatic navigation and keyboard focus.
  final SeedDatePickerController? controller;

  /// Inclusive first/last year shown in the year picker when set.
  final ({int start, int end})? yearRange;

  /// Inclusive month bounds for calendar navigation when set.
  final DateTimeRange? monthRange;

  /// Calendar height and minimum/maximum height constraints.
  /// A continuous layout requires at least one to be set.
  final double? height, minHeight, maxHeight;

  /// Calendar day used to highlight today; null uses the current date.
  final DateTime? today;

  /// Height of individual day cells in logical pixels (default 48).
  final double cellHeight;

  /// Builds content below the date label, with a 3px gap after its 42px visual.
  /// The row can grow to fit the supplement. Provide only one cell builder.
  final Widget Function(BuildContext, SeedDateCellInfo)? dateCellSupplement;

  /// Replaces the default date label. Provide only one cell builder.
  final Widget Function(BuildContext, SeedDateCellInfo)? dateCellContent;

  /// Replaces the year/month wheel, as the render function of the official
  /// `DatePickerWheel` does. Null draws the default [SeedWheelPicker].
  ///
  /// The wheel exists in the month layout (inline) and in the week and
  /// two-week layouts (in a popover); the two-month and continuous layouts
  /// have none.
  final Widget Function(BuildContext, SeedDatePickerWheelRenderProps)?
  wheelBuilder;

  /// Optional accessibility name of the calendar.
  final String? semanticsLabel;

  /// Whether to display a reset action (default false).
  final bool showReset;

  /// Visible and spoken copy for the reset action, when [showReset] is true.
  ///
  /// This takes precedence over [SeedLocalizations.datePickerResetLabelOf].
  /// The scoped label applies when [locale] is omitted or equals the app
  /// locale. Otherwise the picker uses its Korean or English default copy.
  final String? resetLabel;

  /// Optional callback invoked when the reset action is activated.
  final VoidCallback? onReset;
  @override
  State<SeedDatePicker> createState() => _SeedDatePickerState();
}

class _SeedDatePickerState extends State<SeedDatePicker>
    with SingleTickerProviderStateMixin {
  late DateTime _view;
  // Official `[data-view-enter-from]` row animation: $duration.d6 with
  // $timingFunction.enter, opacity 0 -> 1 and a 20px horizontal offset.
  late final AnimationController _viewEnter = AnimationController(
    vsync: this,
    duration: SeedDuration.d6,
    value: 1,
  );
  late final Animation<double> _viewEnterProgress = CurvedAnimation(
    parent: _viewEnter,
    curve: SeedCurves.enter,
  );
  // Physical direction of the starting offset: 1 enters from the right.
  double _viewEnterSign = 1;
  ({DateTime start, SeedDatePickerLayout layout, int weekStartsOn})?
  _viewBaseline;
  DateTime? _selectedDate, _startDate, _endDate, _focusedDate;
  late Set<DateTime> _dates;
  _MonthPickerSession? _monthPicker;
  bool get _showMonthPicker => _monthPicker?.popover == false;
  bool get _weekOverlayOpen => _monthPicker?.popover == true;
  final FocusNode _monthYearFocusNode = FocusNode();
  final Map<DateTime, FocusNode> _dayNodes = {};
  final Map<DateTime, BuildContext> _monthContexts = {};
  final GlobalKey _continuousScrollKey = GlobalKey();
  final ScrollController _scroll = ScrollController();
  final GlobalKey _continuousCenter = GlobalKey();
  late DateTime _continuousAnchor;
  DateTime? _continuousTabMonth;
  DateTime? _continuousTabDate;
  bool _continuousSyncScheduled = false;
  int _viewRequest = 0;
  final GlobalKey _headerKey = GlobalKey();
  bool get _isDisabled => !widget.enabled || widget.disabled;
  bool get _singleControlled => widget.controlled || widget.value != null;
  bool get _rangeControlled => widget.controlled || widget.rangeValue != null;
  bool get _multipleControlled => widget.controlled || widget.values != null;
  String _locale = '';
  late DateFormat _fullDateFormat;
  late NumberFormat _dayNumberFormat;
  late List<({String short, String long})> _weekdayNames;
  bool get _korean => Intl.shortLocale(_locale) == 'ko';
  int get _weekStartsOn =>
      widget.weekStartsOn ?? _fullDateFormat.dateSymbols.FIRSTDAYOFWEEK + 1;
  DateTime _month(DateTime day) => DateTime(day.year, day.month);
  int? get _weekCount => switch (widget.layout) {
    SeedDatePickerLayout.week => 1,
    SeedDatePickerLayout.twoWeeks => 2,
    _ => null,
  };
  bool get _weekLayout => _weekCount != null;
  DateTime _civilWeek(DateTime day) => DateTime.utc(
    day.year,
    day.month,
    day.day - (day.weekday - _weekStartsOn) % 7,
  );

  DateTime _week(DateTime day) => seedDateOnly(_civilWeek(day));

  DateTime? _localDateIfPresent(DateTime civilDate) {
    final localDate = seedDateOnly(civilDate);
    // A date-line transition can normalize an entire day to its neighbor.
    return localDate.year == civilDate.year &&
            localDate.month == civilDate.month &&
            localDate.day == civilDate.day
        ? localDate
        : null;
  }

  DateTime _shiftDay(DateTime day, int offset, int direction) {
    var civilDate = DateTime.utc(day.year, day.month, day.day + offset);
    while (true) {
      final localDate = _localDateIfPresent(civilDate);
      if (localDate != null) return localDate;
      civilDate = civilDate.add(Duration(days: direction));
    }
  }

  DateTime? get _lowerMonthBound {
    final bounds = [
      if (widget.yearRange != null) DateTime(widget.yearRange!.start),
      if (widget.monthRange != null) _month(widget.monthRange!.start),
      if (widget.firstDate != null) _month(widget.firstDate!),
    ];
    return bounds.isEmpty
        ? null
        : bounds.reduce((a, b) => a.isAfter(b) ? a : b);
  }

  DateTime? get _upperMonthBound {
    final bounds = [
      if (widget.yearRange != null) DateTime(widget.yearRange!.end, 12),
      if (widget.monthRange != null) _month(widget.monthRange!.end),
      if (widget.lastDate != null) _month(widget.lastDate!),
    ];
    return bounds.isEmpty
        ? null
        : bounds.reduce((a, b) => a.isBefore(b) ? a : b);
  }

  DateTime get _firstMonth => _lowerMonthBound ?? DateTime(_firstYear);
  DateTime get _lastMonth {
    final upper = _upperMonthBound ?? DateTime(_lastYear, 12);
    final lower = _lowerMonthBound;
    return lower != null && upper.isBefore(lower) ? lower : upper;
  }

  int get _firstYear {
    final lower = _lowerMonthBound?.year;
    if (lower != null) return lower;
    final fallback = math.min(
      (widget.today ?? DateTime.now()).year - 100,
      _view.year,
    );
    final upper = _upperMonthBound?.year;
    return upper == null ? fallback : math.min(fallback, upper);
  }

  int get _lastYear {
    final upper = _upperMonthBound?.year;
    final lower = _lowerMonthBound?.year;
    if (upper != null) return lower == null ? upper : math.max(lower, upper);
    final fallback = math.max(
      (widget.today ?? DateTime.now()).year + 100,
      _view.year,
    );
    return lower == null ? fallback : math.max(fallback, lower);
  }

  DateTime get _headerMonth {
    if (widget.layout == SeedDatePickerLayout.twoWeeks) {
      // Official rule: the month of the first row's middle day, falling back
      // to the row end/start when that month is before/after the bounds.
      final start = _civilWeek(_view);
      final middle = start.add(const Duration(days: 3));
      final lower = _lowerMonthBound, upper = _upperMonthBound;
      if (lower != null && _month(middle).isBefore(lower)) {
        return _month(start.add(const Duration(days: 6)));
      }
      if (upper != null && _month(middle).isAfter(upper)) return _month(start);
      return _month(middle);
    }
    if (widget.layout != SeedDatePickerLayout.week) return _month(_view);
    final start = _civilWeek(_view);
    final end = start.add(const Duration(days: 6));
    return _canShow(end) ? _month(end) : _month(start);
  }

  @override
  void initState() {
    super.initState();
    initializeDateFormatting();
    final single = _singleControlled ? widget.value : widget.defaultValue;
    final start = _rangeControlled
        ? widget.rangeValue?.start
        : widget.defaultRangeValue?.start;
    final end = _rangeControlled
        ? widget.rangeValue?.end
        : widget.defaultRangeValue?.end;
    _selectedDate = single == null ? null : seedDateOnly(single);
    _startDate = start == null ? null : seedDateOnly(start);
    _endDate = end == null ? null : seedDateOnly(end);
    _dates = (_multipleControlled ? widget.values ?? [] : widget.defaultValues)
        .map(seedDateOnly)
        .toSet();
    final initial =
        widget.viewDate ??
        widget.defaultViewDate ??
        _selectedDate ??
        _startDate ??
        (_dates.isEmpty
            ? (widget.today ?? DateTime.now())
            : (_dates.toList()..sort()).first);
    _view = seedDateOnly(initial);
    _view = _clampView(_view);
    _continuousAnchor = _month(_view);
    _attachController();
    if (widget.layout == SeedDatePickerLayout.continuous) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo(_view));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateLocale();
    _noteViewChange();
    _refreshMonthPopover();
  }

  void _updateLocale() {
    final locale = resolveSeedPickerLocale(context, widget.locale);
    if (_locale == locale) return;
    _locale = locale;
    _fullDateFormat = DateFormat.yMMMMEEEEd(locale);
    _dayNumberFormat = NumberFormat.decimalPattern(locale);
    final shortWeekday = DateFormat.E(locale);
    final longWeekday = DateFormat.EEEE(locale);
    _weekdayNames = List.generate(7, (index) {
      final day = DateTime.utc(2024, 1, 1 + index);
      return (short: shortWeekday.format(day), long: longWeekday.format(day));
    });
  }

  DateTime get _visibleStart => _weekLayout ? _week(_view) : _month(_view);

  // The end is exclusive so the same bounds can drive focus and traversal.
  DateTime _visibleEnd(DateTime start) {
    if (_weekLayout) {
      final first = _civilWeek(start);
      return DateTime(first.year, first.month, first.day + 7 * _weekCount!);
    }
    return DateTime(
      start.year,
      start.month + (widget.layout == SeedDatePickerLayout.twoMonths ? 2 : 1),
    );
  }

  /// Restarts the row entrance when the visible range moves. The first
  /// build, selection-only updates, and layout/week-start changes do not
  /// animate; continuous calendars never do.
  void _noteViewChange() {
    final current = (
      start: _visibleStart,
      layout: widget.layout,
      weekStartsOn: _weekStartsOn,
    );
    final previous = _viewBaseline;
    _viewBaseline = current;
    if (previous != null &&
        (previous.layout != current.layout ||
            previous.weekStartsOn != current.weekStartsOn)) {
      _viewEnter.value = 1;
      return;
    }
    if (previous == null ||
        current.layout == SeedDatePickerLayout.continuous ||
        previous.start == current.start) {
      return;
    }
    final isNext = current.start.isAfter(previous.start);
    final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
    _viewEnterSign = isNext != rtl ? 1 : -1;
    _viewEnter.forward(from: 0);
  }

  Widget _viewEnterTransition(Widget rows) => FadeTransition(
    opacity: _viewEnterProgress,
    alwaysIncludeSemantics: true,
    child: AnimatedBuilder(
      animation: _viewEnterProgress,
      child: rows,
      builder: (context, child) {
        final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
        final dx = reduced
            ? 0.0
            : _viewEnterSign * 20 * (1 - _viewEnterProgress.value);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
    ),
  );

  @override
  void didUpdateWidget(SeedDatePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.layout != widget.layout ||
        oldWidget.commitWheelOnClose != widget.commitWheelOnClose) {
      _discardMonthPicker();
    } else {
      _refreshMonthPopover();
    }
    if (oldWidget.locale != widget.locale) {
      _updateLocale();
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_controllerChanged);
      _attachController();
    }
    if (_singleControlled) {
      final d = widget.value;
      _selectedDate = d == null ? null : seedDateOnly(d);
    }
    if (_rangeControlled) {
      final s = widget.rangeValue?.start;
      final e = widget.rangeValue?.end;
      _startDate = s == null ? null : seedDateOnly(s);
      _endDate = e == null ? null : seedDateOnly(e);
    }
    if (_multipleControlled) {
      _dates = (widget.values ?? []).map(seedDateOnly).toSet();
    }
    if (widget.viewDate != null && oldWidget.viewDate != widget.viewDate) {
      _view = _clampView(widget.viewDate!);
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo(_view));
    } else {
      _view = _clampView(_view);
    }
    if (widget.layout == SeedDatePickerLayout.continuous &&
        (oldWidget.layout != widget.layout ||
            oldWidget.monthRange != widget.monthRange ||
            oldWidget.yearRange != widget.yearRange ||
            oldWidget.firstDate != widget.firstDate ||
            oldWidget.lastDate != widget.lastDate)) {
      _continuousAnchor = _month(_view);
      _continuousTabMonth = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollTo(_view);
      });
    }
    _noteViewChange();
  }

  @override
  void dispose() {
    _discardMonthPicker();
    widget.controller?.removeListener(_controllerChanged);
    _viewEnter.dispose();
    _monthYearFocusNode.dispose();
    _scroll.dispose();
    super.dispose();
  }

  DateTime _clampView(DateTime day) {
    final first = _lowerMonthBound;
    final last = _upperMonthBound;
    if (first != null && last != null && first.isAfter(last)) return first;
    if (first != null && _month(day).isBefore(_month(first))) {
      return _month(first);
    }
    if (last != null && _month(day).isAfter(_month(last))) return _month(last);
    return seedDateOnly(day);
  }

  DateTime _clampNavigationToMonths(DateTime day) {
    final lower = _lowerMonthBound;
    final upper = _upperMonthBound;
    if (lower != null && _month(day).isBefore(lower)) return lower;
    if (upper != null && _month(day).isAfter(upper)) {
      return DateTime(upper.year, upper.month + 1, 0);
    }
    return day;
  }

  DateTime _clampMonthPageNavigation(DateTime day) {
    final clamped = _clampNavigationToMonths(day);
    final first = widget.firstDate == null
        ? null
        : seedDateOnly(widget.firstDate!);
    final last = widget.lastDate == null
        ? null
        : seedDateOnly(widget.lastDate!);
    if (first != null && clamped.isBefore(first)) return first;
    if (last != null && clamped.isAfter(last)) return last;
    return clamped;
  }

  bool _canShow(DateTime day) {
    final first = _lowerMonthBound;
    final last = _upperMonthBound;
    return (first == null || !_month(day).isBefore(_month(first))) &&
        (last == null || !_month(day).isAfter(_month(last)));
  }

  void _setView(DateTime day, {bool focus = false}) {
    final next = _clampView(day);
    final request = ++_viewRequest;
    if (widget.viewDate == null) {
      setState(() {
        _view = next;
        if (widget.layout == SeedDatePickerLayout.continuous) {
          _continuousAnchor = _month(next);
          _continuousTabMonth = null;
        }
        _noteViewChange();
      });
    }
    widget.onViewDateChanged?.call(_weekLayout ? _week(next) : _month(next));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || request != _viewRequest) return;
      _scrollTo(widget.viewDate == null ? next : _view);
      if (!focus) return;
      if (widget.viewDate != null) {
        final start = _visibleStart;
        if (next.isBefore(start) || !next.isBefore(_visibleEnd(start))) return;
      }
      if (widget.layout == SeedDatePickerLayout.continuous) {
        // Resetting the scroll position can mount a different set of months.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && request == _viewRequest) _focusCell(next);
        });
        WidgetsBinding.instance.ensureVisualUpdate();
      } else {
        _focusCell(next);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _focusCell(DateTime day, {bool reveal = true}) {
    final node = _dayNodes[day];
    final cellContext = node?.context;
    if (node == null || cellContext == null || !node.canRequestFocus) return;
    node.requestFocus();
    if (reveal) Scrollable.ensureVisible(cellContext);
  }

  void _recordFocusedDate(DateTime day) {
    if (_focusedDate != day) setState(() => _focusedDate = day);
  }

  void _attachController() {
    final controller = widget.controller;
    final request = ++_viewRequest;
    controller?.addListener(_controllerChanged);
    if (controller?.target == null) return;
    // View callbacks can update the parent, including a controlled viewDate.
    // Replay after build and let newer navigation supersede this request.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && request == _viewRequest) _controllerChanged();
    });
  }

  void _controllerChanged() {
    final controller = widget.controller;
    if (controller?.target != null) {
      _setView(controller!.target!, focus: controller.requestsFocus);
    }
  }

  int _monthIndex(DateTime month) =>
      (month.year - _firstMonth.year) * 12 + month.month - _firstMonth.month;
  double _monthHeight(DateTime month) {
    final offset = (month.weekday - _weekStartsOn) % 7;
    final count = DateTime(month.year, month.month + 1, 0).day;
    return 48 + ((offset + count) / 7).ceil() * widget.cellHeight + 16;
  }

  void _scrollTo(DateTime day) {
    if (!mounted || widget.layout != SeedDatePickerLayout.continuous) return;
    // An ordinary SliverList must lay out every intervening month when jumping
    // from the first year to the current date. Anchor the viewport at the target
    // month instead: months before it grow upward, and later months grow down.
    // Only visible/cache months are built, even with variable-height cells.
    final anchor = _month(_clampView(day));
    if (_continuousAnchor != anchor) {
      setState(() {
        _continuousAnchor = anchor;
        _continuousTabMonth = null;
      });
    }
    if (_scroll.hasClients && _scroll.offset != 0) _scroll.jumpTo(0);
  }

  void _syncVisibleContinuousMonth() {
    final scrollBox =
        _continuousScrollKey.currentContext?.findRenderObject() as RenderBox?;
    if (scrollBox == null || !scrollBox.hasSize) return;
    final viewportTop = scrollBox.localToGlobal(Offset.zero).dy;
    DateTime? bestMonth;
    double bestDistance = double.infinity;
    final stale = <DateTime>[];
    for (final entry in _monthContexts.entries) {
      final ctx = entry.value;
      if (!ctx.mounted) {
        stale.add(entry.key);
        continue;
      }
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize || !box.attached) continue;
      final top = box.localToGlobal(Offset.zero).dy;
      final bottom = top + box.size.height;
      if (bottom <= viewportTop + 8) continue;
      final distance = (top - viewportTop).abs();
      if (distance < bestDistance) {
        bestDistance = distance;
        bestMonth = entry.key;
      }
    }
    for (final key in stale) {
      _monthContexts.remove(key);
    }
    if (bestMonth != null && bestMonth != _continuousTabMonth) {
      _continuousTabMonth = bestMonth;
      final tab = _tabDate(bestMonth, _visibleEnd(bestMonth));
      if (_continuousTabDate != tab) {
        // Keep traversal in the visible month without rebuilding the slivers.
        _dayNodes[_continuousTabDate]?.skipTraversal = true;
        _continuousTabDate = tab;
        _dayNodes[tab]?.skipTraversal = false;
      }
    }
    if (bestMonth != null && _month(_view) != bestMonth) {
      if (widget.viewDate == null) {
        _view = bestMonth;
      }
      widget.onViewDateChanged?.call(bestMonth);
    }
  }

  void _scheduleContinuousMonthSync() {
    if (_continuousSyncScheduled) return;
    _continuousSyncScheduled = true;
    // jumpTo can dispatch scroll notifications before the new slivers lay out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _continuousSyncScheduled = false;
      if (mounted && widget.layout == SeedDatePickerLayout.continuous) {
        _syncVisibleContinuousMonth();
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Widget _continuousCalendar() {
    final first = _monthIndex(_continuousAnchor)
        .clamp(0, _monthIndex(_lastMonth));
    final anchor = DateTime(_firstMonth.year, _firstMonth.month + first);
    final tabMonth = _continuousTabMonth ?? anchor;
    _continuousTabDate = _tabDate(tabMonth, _visibleEnd(tabMonth));
    Widget monthAt(int delta) {
      final month = DateTime(anchor.year, anchor.month + delta);
      return Builder(
        builder: (context) {
          _monthContexts[month] = context;
          return _monthCalendar(month, heading: true, weekdays: false);
        },
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth == 0 &&
            ((notification is ScrollUpdateNotification &&
                    notification.dragDetails != null) ||
                notification is ScrollEndNotification)) {
          _scheduleContinuousMonthSync();
        }
        return false;
      },
      child: Stack(
        children: [
          CustomScrollView(
            key: _continuousScrollKey,
            controller: _scroll,
            primary: false,
            center: _continuousCenter,
            slivers: [
              if (first > 0)
                SliverList.builder(
                  itemCount: first,
                  itemBuilder: (context, index) => monthAt(-index - 1),
                ),
              SliverList.builder(
                key: _continuousCenter,
                itemCount: _monthIndex(_lastMonth) - first + 1,
                itemBuilder: (context, index) => monthAt(index),
              ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 96,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      context.seedColor.bg.layerFloating.withValues(alpha: 0),
                      context.seedColor.bg.layerFloating,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  SeedDateSelection _proposal(DateTime day) {
    if (widget.mode == SeedDatePickerMode.single) {
      return SeedDateSelection(date: day);
    }
    if (widget.mode == SeedDatePickerMode.multiple) {
      final dates = Set<DateTime>.of(_dates);
      dates.contains(day) ? dates.remove(day) : dates.add(day);
      return SeedDateSelection(dates: dates.toList()..sort());
    }
    if (widget.rangeStartReadOnly && _startDate != null) {
      return SeedDateSelection(start: _startDate, end: day);
    }
    if (_startDate == null || _endDate != null || day.isBefore(_startDate!)) {
      return SeedDateSelection(start: day);
    }
    return SeedDateSelection(start: _startDate, end: day);
  }

  bool _selectable(DateTime day) {
    if (widget.mode == SeedDatePickerMode.multiple && _dates.contains(day)) {
      final proposal = _proposal(day);
      return widget.constraints.every(
        (constraint) => constraint(day, proposal),
      );
    }
    if (!_canShow(day)) return false;
    if (widget.firstDate != null &&
        day.isBefore(seedDateOnly(widget.firstDate!))) {
      return false;
    }
    if (widget.lastDate != null &&
        day.isAfter(seedDateOnly(widget.lastDate!))) {
      return false;
    }
    if (widget.selectableDayPredicate?.call(day) == false) return false;
    if (widget.rangeStartReadOnly && _startDate == day) {
      return true;
    }
    if (widget.rangeStartReadOnly &&
        _startDate != null &&
        day.isBefore(_startDate!)) {
      return false;
    }
    final proposal = _proposal(day);
    return widget.constraints.every((constraint) => constraint(day, proposal));
  }

  void _notifyRange(DateTime? start, DateTime? end) {
    widget.onRangeValueChange?.call(
      start == null ? null : SeedDateRange(start: start, end: end),
    );
    widget.onRangeSelected?.call(start, end);
  }

  void _select(DateTime date) {
    final day = seedDateOnly(date);
    if (_isDisabled || widget.readOnly) return;
    if (widget.mode == SeedDatePickerMode.range && widget.rangeStartReadOnly) {
      if (_startDate == null || !day.isAfter(_startDate!) || day == _endDate) {
        return;
      }
    }
    if (!_selectable(day)) return;
    final unchanged = _selectedDate == day;
    final proposal = _proposal(day);
    setState(() {
      _focusedDate = day;
      if (widget.mode == SeedDatePickerMode.single && !_singleControlled) {
        _selectedDate = day;
      }
      if (widget.mode == SeedDatePickerMode.range && !_rangeControlled) {
        _startDate = proposal.start;
        _endDate = proposal.end;
      }
      if (widget.mode == SeedDatePickerMode.multiple && !_multipleControlled) {
        _dates = proposal.dates.toSet();
      }
    });
    switch (widget.mode) {
      case SeedDatePickerMode.single:
        widget.onDateSelected?.call(day);
        // React's selectDate does not change the value for the same date.
        if (!unchanged) widget.onValueChanged?.call(day);
      case SeedDatePickerMode.range:
        _notifyRange(proposal.start, proposal.end);
      case SeedDatePickerMode.multiple:
        widget.onDatesSelected?.call(List.unmodifiable(proposal.dates));
    }
  }

  void _toggleMonthPicker() {
    if (_isDisabled) return;
    final current = _monthPicker;
    if (current != null) {
      if (current.popover) {
        current.popPopover();
      } else {
        _finishMonthPicker(current);
      }
      return;
    }

    final month = _headerMonth;
    if (_weekLayout) {
      _openWeekMonthPicker(month);
    } else if (widget.layout == SeedDatePickerLayout.month) {
      setState(() {
        _monthPicker = _MonthPickerSession(month, height: _monthHeight(month));
      });
      _monthYearFocusNode.requestFocus();
    }
  }

  Future<void> _openWeekMonthPicker(DateTime month) async {
    final box = _headerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final session = _MonthPickerSession(month, height: 180, popover: true);
    setState(() => _monthPicker = session);
    await showSeedPopover<void>(
      context: context,
      anchorRect: box.localToGlobal(Offset.zero) & box.size,
      builder: (context) {
        session.attachRoute(ModalRoute.of<void>(context)!);
        if (!mounted || _monthPicker != session) {
          session.removePopover();
          return const SizedBox.shrink();
        }
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape):
                session.popPopover,
          },
          child: SizedBox(
            width: 240,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.seedColor.bg.layerFloating,
                borderRadius: SeedBorderRadius.r3,
                boxShadow: context.seedShadows.s3,
              ),
              child: ClipRRect(
                borderRadius: SeedBorderRadius.r3,
                child: SeedWheelPickerIndicatorScope(
                  child: _monthPickerContent(session),
                ),
              ),
            ),
          ),
        );
      },
    );
    if (session.route == null) session.dispose();
    if (mounted && _monthPicker == session) _finishMonthPicker(session);
  }

  void _refreshMonthPopover() {
    final session = _monthPicker;
    if (session == null || !session.popover) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _monthPicker == session) session.refresh();
    });
  }

  void _discardMonthPicker() {
    final session = _monthPicker;
    _monthPicker = null;
    if (session == null) return;
    if (session.popover) {
      session.removePopover();
    } else {
      session.dispose();
    }
  }

  void _finishMonthPicker(_MonthPickerSession? session) {
    if (session == null || _monthPicker != session) return;
    final month = _boundedWheelMonth(session.draft, _firstMonth, _lastMonth);
    setState(() => _monthPicker = null);
    if (!session.popover) session.dispose();
    _monthYearFocusNode.requestFocus();
    // The header can change externally while an untouched draft stays open.
    if (widget.commitWheelOnClose && session.edited && month != _headerMonth) {
      _setView(month);
    }
  }

  DateTime _boundedWheelMonth(DateTime month, DateTime first, DateTime last) {
    if (month.isBefore(first)) return first;
    if (month.isAfter(last)) return last;
    return month;
  }

  void _changeWheelDraft(_MonthPickerSession session, {int? year, int? month}) {
    if (!mounted || _monthPicker != session || _isDisabled || widget.readOnly) {
      return;
    }
    final first = _firstMonth;
    final last = _lastMonth;
    final current = _boundedWheelMonth(session.draft, first, last);
    final next = _boundedWheelMonth(
      DateTime(year ?? current.year, month ?? current.month),
      first,
      last,
    );
    if (next == current) return;
    session.draft = next;
    session.edited = true;
    session.refresh();
    if (!widget.commitWheelOnClose) _setView(next);
  }

  Widget _monthPickerContent(_MonthPickerSession session) => ListenableBuilder(
    listenable: session,
    builder: (context, _) => _buildMonthPicker(context, session),
  );

  Widget _buildMonthPicker(BuildContext context, _MonthPickerSession session) {
    final firstBound = _firstMonth;
    final lastBound = _lastMonth;
    // Immediate changes can arrive from both columns before the next build.
    // Start each new frame from the view the parent actually accepted.
    if (!widget.commitWheelOnClose && widget.viewDate != null) {
      session.draft = _headerMonth;
    }
    final draft = _boundedWheelMonth(session.draft, firstBound, lastBound);
    final year = draft.year;
    final firstMonth = firstBound.year == year ? firstBound.month : 1;
    final lastMonth = lastBound.year == year ? lastBound.month : 12;
    final monthCount = lastMonth - firstMonth + 1;
    final firstYear = firstBound.year;
    final yearCount = lastBound.year - firstYear + 1;
    final yearFormat = DateFormat.y(_locale);
    final monthFormat = DateFormat.LLLL(_locale);
    String yearLabel(int year) => yearFormat.format(DateTime(year));
    String monthLabel(int month) => monthFormat.format(DateTime(2024, month));
    final yearName = _korean ? '연도' : 'Year';
    final monthName = _korean ? '월' : 'Month';
    final small = session.popover;
    final size = small ? SeedWheelPickerSize.small : SeedWheelPickerSize.medium;

    final builder = widget.wheelBuilder;
    if (builder != null) {
      return builder(
        context,
        SeedDatePickerWheelRenderProps(
          size: size,
          height: session.height,
          enabled: !_isDisabled,
          readOnly: widget.readOnly,
          columns: [
            SeedDatePickerWheelColumn(
              id: SeedDatePickerWheelColumnId.year,
              semanticsLabel: yearName,
              options: [
                for (var value = firstYear; value <= lastBound.year; value++)
                  (value: value, label: yearLabel(value)),
              ],
              value: year,
              onValueChange: (value) => _changeWheelDraft(session, year: value),
              loop: false,
            ),
            SeedDatePickerWheelColumn(
              id: SeedDatePickerWheelColumnId.month,
              semanticsLabel: monthName,
              options: [
                for (var value = firstMonth; value <= lastMonth; value++)
                  (value: value, label: monthLabel(value)),
              ],
              value: draft.month,
              onValueChange: (value) =>
                  _changeWheelDraft(session, month: value),
              loop: monthCount == 12,
            ),
          ],
        ),
      );
    }
    return SeedWheelPicker(
      height: session.height,
      size: size,
      enabled: !_isDisabled,
      readOnly: widget.readOnly,
      columns: [
        SeedWheelColumn.typed<int>(
          items: List.generate(yearCount, (index) => firstYear + index),
          index: year - firstYear,
          semanticsLabel: yearName,
          semanticsValueFormatter: yearLabel,
          onChanged: (index) =>
              _changeWheelDraft(session, year: firstYear + index),
          itemBuilder: (context, value, selected) =>
              _wheelLabel(context, yearLabel(value), selected, small),
        ),
        SeedWheelColumn.typed<int>(
          items: List.generate(monthCount, (index) => firstMonth + index),
          index: draft.month - firstMonth,
          loop: monthCount == 12,
          semanticsLabel: monthName,
          semanticsValueFormatter: monthLabel,
          onChanged: (index) =>
              _changeWheelDraft(session, month: firstMonth + index),
          itemBuilder: (context, value, selected) =>
              _wheelLabel(context, monthLabel(value), selected, small),
        ),
      ],
    );
  }

  Widget _wheelLabel(
    BuildContext context,
    String label,
    bool selected,
    bool small,
  ) => Text(
    label,
    textScaler: TextScaler.noScaling,
    style:
        (small
                ? context.seedTypography.t7Medium
                : context.seedTypography.t10Medium)
            .copyWith(
              color: selected
                  ? context.seedColor.fg.neutral
                  : context.seedColor.fg.disabled,
            ),
  );
  KeyEventResult _onDayKey(DateTime day, KeyEvent event) {
    if (_isDisabled || (event is! KeyDownEvent && event is! KeyRepeatEvent)) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
      if (event is KeyDownEvent && !widget.readOnly) _select(day);
      return KeyEventResult.handled;
    }
    final rtl = Directionality.of(context) == TextDirection.rtl;
    DateTime? next;
    if (key == LogicalKeyboardKey.arrowLeft) {
      final step = rtl ? 1 : -1;
      next = _shiftDay(day, step, step);
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      final step = rtl ? -1 : 1;
      next = _shiftDay(day, step, step);
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      next = _shiftDay(day, -7, -1);
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      next = _shiftDay(day, 7, 1);
    }
    if (key == LogicalKeyboardKey.home) next = _week(day);
    if (key == LogicalKeyboardKey.end) {
      final first = _civilWeek(day);
      next = _shiftDay(first, 6, -1);
    }
    if (key == LogicalKeyboardKey.pageUp ||
        key == LogicalKeyboardKey.pageDown) {
      final direction = key == LogicalKeyboardKey.pageDown ? 1 : -1;
      if (HardwareKeyboard.instance.isShiftPressed) {
        final target = DateTime(day.year, day.month + direction * 12);
        next = DateTime(
          target.year,
          target.month,
          math.min(day.day, DateTime(target.year, target.month + 1, 0).day),
        );
      } else if (_weekCount != null) {
        next = DateTime(
          day.year,
          day.month,
          day.day + direction * 7 * _weekCount!,
        );
      } else {
        final monthStep = widget.layout == SeedDatePickerLayout.twoMonths
            ? 2
            : 1;
        final target = DateTime(day.year, day.month + direction * monthStep);
        next = DateTime(
          target.year,
          target.month,
          math.min(day.day, DateTime(target.year, target.month + 1, 0).day),
        );
      }
    }
    if (next == null) return KeyEventResult.ignored;
    if (widget.layout == SeedDatePickerLayout.month &&
        (key == LogicalKeyboardKey.pageUp ||
            key == LogicalKeyboardKey.pageDown)) {
      next = _clampMonthPageNavigation(next);
    } else if (widget.layout == SeedDatePickerLayout.twoWeeks) {
      next = _clampNavigationToMonths(next);
    }
    if (!_canShow(next)) return KeyEventResult.ignored;
    final start = _visibleStart;
    if (widget.layout != SeedDatePickerLayout.continuous &&
        !next.isBefore(start) &&
        next.isBefore(_visibleEnd(start))) {
      _focusCell(next, reveal: false);
      return KeyEventResult.handled;
    }
    _focusedDate = next;
    _setView(next, focus: true);
    return KeyEventResult.handled;
  }

  Widget _weekdays({double height = SeedDimension.x12}) {
    final first = _weekStartsOn - 1;
    final style = context.seedTypography.t4Medium.copyWith(
      color: context.seedColor.fg.neutralSubtle,
    );
    return Row(
      children: [
        for (var day = first; day < first + 7; day++)
          Expanded(
            child: SizedBox(
              height: height,
              child: Center(
                child: Semantics(
                  container: true,
                  label: _weekdayNames[day % 7].long,
                  excludeSemantics: true,
                  child: Text(_weekdayNames[day % 7].short, style: style),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _cell(DateTime date, DateTime? tabDate) => _SeedDateCell(
    key: ValueKey(date),
    picker: this,
    date: date,
    tabDate: tabDate,
  );

  Widget _buildDayCell(
    DateTime date,
    DateTime? tabDate,
    FocusNode node,
    ValueChanged<bool> onFocusChange,
  ) {
    final colors = context.seedColor;
    final single =
        widget.mode == SeedDatePickerMode.single && _selectedDate == date;
    final multi =
        widget.mode == SeedDatePickerMode.multiple && _dates.contains(date);
    final start = widget.mode == SeedDatePickerMode.range && _startDate == date;
    final end = widget.mode == SeedDatePickerMode.range && _endDate == date;
    final endpointSelected = single || multi || start || end;
    final rangeComplete =
        widget.mode == SeedDatePickerMode.range &&
        _startDate != null &&
        _endDate != null;
    final inRange =
        rangeComplete && date.isAfter(_startDate!) && date.isBefore(_endDate!);
    final selected = endpointSelected || inRange;
    final today = date == seedDateOnly((widget.today ?? DateTime.now()));
    final unavailable = !_selectable(date);
    final isRangeStartReadOnly = widget.rangeStartReadOnly && start;
    final readOnly = widget.readOnly || isRangeStartReadOnly;
    final info = SeedDateCellInfo(
      date: date,
      label: _dayNumberFormat.format(date.day),
      selected: selected,
      today: today,
      inRange: inRange,
      rangeStart: start,
      rangeEnd: end,
      unavailable: unavailable,
      readOnly: readOnly,
      disabled: _isDisabled,
      focused: node.hasFocus,
    );
    final foreground = _isDisabled || unavailable
        ? colors.fg.disabled
        : endpointSelected
        ? colors.fg.onNeutralSolid
        : colors.fg.neutralMuted;
    BoxDecoration? decoration(bool engaged) => endpointSelected
        ? BoxDecoration(
            color: isRangeStartReadOnly
                ? (colors.isDark
                      ? SeedPalette.gray600Dark
                      : SeedPalette.gray600Light)
                : colors.bg.neutralSolid,
            shape: BoxShape.circle,
          )
        : engaged
        ? BoxDecoration(
            color: colors.bg.transparentPressed,
            shape: BoxShape.circle,
          )
        : !inRange && today
        ? BoxDecoration(color: colors.bg.neutralWeak, shape: BoxShape.circle)
        : null;
    final showLineThrough = unavailable && !(start && !rangeComplete);
    final label = Text(
      info.label,
      maxLines: 1,
      softWrap: false,
      style: context.seedTypography.t5Medium.copyWith(
        color: foreground,
        decoration: showLineThrough ? TextDecoration.lineThrough : null,
        decorationColor: foreground,
      ),
    );
    final customContent = widget.dateCellContent?.call(context, info);
    final supplement = customContent == null
        ? widget.dateCellSupplement?.call(context, info)
        : null;
    final unavailableButton =
        _isDisabled || unavailable || isRangeStartReadOnly;
    final showRangeSpan =
        rangeComplete && _startDate != _endDate && (inRange || start || end);
    final showFocus =
        !_isDisabled &&
        node.hasFocus &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Focus(
      focusNode: node,
      skipTraversal: date != (tabDate ?? _continuousTabDate),
      canRequestFocus: !_isDisabled,
      includeSemantics: false,
      onKeyEvent: (_, event) => _onDayKey(date, event),
      onFocusChange: onFocusChange,
      child: Semantics(
        container: true,
        label: _fullDateFormat.format(date),
        button: true,
        enabled: !unavailableButton,
        selected: selected,
        focusable: !_isDisabled,
        focused: node.hasFocus,
        readOnly: readOnly,
        onFocus: _isDisabled ? null : node.requestFocus,
        child: _SeedDateCellGesture(
          onTap: unavailableButton
              ? null
              : widget.readOnly
              ? node.requestFocus
              : () {
                  node.requestFocus();
                  _select(date);
                },
          builder: (engaged) {
            final visual = Stack(
              alignment: Alignment.center,
              children: [
                if (showRangeSpan)
                  Positioned.fill(
                    child: Align(
                      alignment: inRange
                          ? Alignment.center
                          : start
                          ? AlignmentDirectional.centerEnd
                          : AlignmentDirectional.centerStart,
                      child: FractionallySizedBox(
                        widthFactor: inRange ? 1.0 : 0.5,
                        child: SizedBox(
                          height: 42,
                          child: ColoredBox(color: colors.bg.neutralWeak),
                        ),
                      ),
                    ),
                  ),
                Center(
                  child: Container(
                    width: 42,
                    constraints: BoxConstraints(
                      minHeight: customContent == null
                          ? 42
                          : math.max(42, widget.cellHeight),
                    ),
                    decoration: decoration(engaged),
                    foregroundDecoration: showFocus
                        ? BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              width: SeedDimension.x0_5,
                              color: colors.stroke.focusRing,
                            ),
                          )
                        : null,
                    alignment: Alignment.center,
                    child: ExcludeSemantics(
                      child:
                          customContent ??
                          FittedBox(fit: BoxFit.scaleDown, child: label),
                    ),
                  ),
                ),
              ],
            );
            if (supplement == null) return visual;
            return ConstrainedBox(
              constraints: BoxConstraints(minHeight: widget.cellHeight),
              child: Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(height: 42, child: visual),
                    const SizedBox(height: 3),
                    ExcludeSemantics(child: supplement),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  DateTime _tabDate(DateTime first, DateTime end) {
    for (final candidate in [
      _focusedDate,
      _selectedDate,
      _startDate,
      seedDateOnly((widget.today ?? DateTime.now())),
      first,
    ]) {
      if (candidate != null &&
          !candidate.isBefore(first) &&
          candidate.isBefore(end)) {
        return candidate;
      }
    }
    return first;
  }

  Widget _grid(DateTime month, DateTime? tab, {int weeks = 0}) {
    final grid = _gridRows(month, tab, weeks: weeks);
    return widget.layout == SeedDatePickerLayout.continuous
        ? grid
        : _viewEnterTransition(grid);
  }

  Widget _gridRows(DateTime month, DateTime? tab, {int weeks = 0}) {
    final week = weeks > 0;
    final first = week
        ? _civilWeek(month)
        : DateTime.utc(month.year, month.month);
    final count = week
        ? 7 * weeks
        : DateTime.utc(month.year, month.month + 1, 0).day;
    final offset = week ? 0 : (first.weekday - _weekStartsOn) % 7;
    Widget cellAt(int index) {
      final day = index - offset;
      if (day < 0 || day >= count) return const SizedBox.shrink();
      final civilDate = DateTime.utc(first.year, first.month, first.day + day);
      final date = _localDateIfPresent(civilDate);
      return date == null ? const SizedBox.shrink() : _cell(date, tab);
    }

    if (widget.dateCellSupplement != null || widget.dateCellContent != null) {
      return Table(
        children: [
          for (var row = 0; row < (offset + count + 6) ~/ 7; row++)
            TableRow(
              children: [
                for (var col = 0; col < 7; col++) cellAt(row * 7 + col),
              ],
            ),
        ],
      );
    }
    return GridView.builder(
      primary: false,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: offset + count,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisExtent: widget.cellHeight,
      ),
      itemBuilder: (context, index) => cellAt(index),
    );
  }

  Widget _twoMonthHeader(DateTime month, {required bool isFirst}) {
    final colors = context.seedColor;
    final target = DateTime(_view.year, _view.month + (isFirst ? -1 : 1));
    final canMove = !_isDisabled && !_showMonthPicker && _canShow(target);
    final icon = isFirst ? Icons.chevron_left : Icons.chevron_right;
    final tooltip = isFirst
        ? (_korean ? '이전 달' : 'Previous month')
        : (_korean ? '다음 달' : 'Next month');
    return SizedBox(
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Center(
            child: Text(
              DateFormat.yMMMM(_locale).format(month),
              style: context.seedTypography.t5Bold.copyWith(
                color: colors.fg.neutral,
              ),
            ),
          ),
          Align(
            alignment: isFirst
                ? AlignmentDirectional.centerStart
                : AlignmentDirectional.centerEnd,
            child: _SeedDateNavButton(
              icon: icon,
              label: tooltip,
              onPressed: canMove ? () => _setView(target) : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _monthCalendar(
    DateTime month, {
    DateTime? tab,
    bool heading = false,
    Widget? customHeader,
    bool weekdays = true,
  }) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      ?customHeader,
      if (heading)
        SizedBox(
          height: SeedDimension.x12,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              DateFormat.yMMMM(_locale).format(month),
              style: context.seedTypography.t5Bold.copyWith(
                color: context.seedColor.fg.neutral,
              ),
            ),
          ),
        ),
      if (weekdays) _weekdays(),
      _grid(month, tab),
      if (heading) const SizedBox(height: SeedDimension.x4),
    ],
  );

  /// Two-week navigation names. [SeedLocalizations] supplies them when the
  /// picker formats in the app language; an explicit picker [Locale] in
  /// another language uses that language's built-in copy, like the other
  /// navigation names.
  String _twoWeeksLabel(SeedLabel key) {
    final appLanguage = Localizations.maybeLocaleOf(context)?.languageCode;
    if (appLanguage != null && appLanguage == Intl.shortLocale(_locale)) {
      return SeedLocalizations.label(context, key);
    }
    final previous = key == SeedLabel.previousTwoWeeks;
    return _korean
        ? (previous ? '이전 2주' : '다음 2주')
        : (previous ? 'Previous two weeks' : 'Next two weeks');
  }

  String get _resetLabel {
    final locale = widget.locale;
    return widget.resetLabel ??
        (locale == null || locale == Localizations.maybeLocaleOf(context)
            ? SeedLocalizations.datePickerResetLabelOf(context)
            : null) ??
        (_korean ? '초기화' : 'Reset');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final month = _headerMonth;
    final week = widget.layout == SeedDatePickerLayout.week;
    final twoWeeks = widget.layout == SeedDatePickerLayout.twoWeeks;
    final weekStep = 7 * (_weekCount ?? 0);
    final twoMonths = widget.layout == SeedDatePickerLayout.twoMonths;
    final weekStart = _civilWeek(_view);
    final navigationBase = twoWeeks ? weekStart : _view;
    final prev = _weekLayout
        ? DateTime(
            navigationBase.year,
            navigationBase.month,
            navigationBase.day - weekStep,
          )
        : DateTime(month.year, month.month - 1);
    final next = _weekLayout
        ? DateTime(
            navigationBase.year,
            navigationBase.month,
            navigationBase.day + weekStep,
          )
        : DateTime(month.year, month.month + 1);
    final lower = _lowerMonthBound;
    final upper = _upperMonthBound;
    final canMovePrevious = twoWeeks
        ? lower == null ||
              weekStart.isAfter(DateTime.utc(lower.year, lower.month))
        : _canShow(prev);
    final canMoveNext = twoWeeks
        ? upper == null ||
              weekStart
                  .add(const Duration(days: 13))
                  .isBefore(DateTime.utc(upper.year, upper.month + 1, 0))
        : _canShow(next);
    final nextTarget = twoWeeks ? _clampNavigationToMonths(next) : next;
    final continuous = widget.layout == SeedDatePickerLayout.continuous;
    final monthPicker = _monthPicker;
    final canNavigate = !_isDisabled && monthPicker == null;
    final title = DateFormat.yMMMM(_locale).format(month);
    final header = Row(
      children: [
        Expanded(
          child: SeedPressable(
            key: _headerKey,
            focusNode: _monthYearFocusNode,
            enabled: !_isDisabled,
            semanticsLabel: _korean ? '연도와 월 선택' : 'Choose month and year',
            semanticsValue: title,
            expanded: _showMonthPicker || _weekOverlayOpen,
            enableScale: false,
            onTap: _isDisabled ? null : _toggleMonthPicker,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: SeedDimension.x1),
              child: SizedBox(
                height: 48,
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: context.seedTypography.t5Bold.copyWith(
                          color: _isDisabled
                              ? colors.fg.disabled
                              : colors.fg.neutral,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _showMonthPicker || _weekOverlayOpen
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      size: 20,
                      color: _isDisabled
                          ? colors.fg.disabled
                          : colors.fg.neutral,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        _SeedDateNavButton(
          icon: Icons.chevron_left,
          label: twoWeeks
              ? _twoWeeksLabel(SeedLabel.previousTwoWeeks)
              : _korean
              ? (week ? '이전 주' : '이전 달')
              : (week ? 'Previous week' : 'Previous month'),
          onPressed: canNavigate && canMovePrevious
              ? () => _setView(prev)
              : null,
        ),
        _SeedDateNavButton(
          icon: Icons.chevron_right,
          label: twoWeeks
              ? _twoWeeksLabel(SeedLabel.nextTwoWeeks)
              : _korean
              ? (week ? '다음 주' : '다음 달')
              : (week ? 'Next week' : 'Next month'),
          onPressed: canNavigate && canMoveNext
              ? () => _setView(nextTarget)
              : null,
        ),
      ],
    );
    final secondMonth = DateTime(month.year, month.month + 1);
    final start = _visibleStart;
    final tab = _tabDate(start, _visibleEnd(start));
    final body = _showMonthPicker
        ? _monthPickerContent(_monthPicker!)
        : switch (widget.layout) {
            SeedDatePickerLayout.month => _monthCalendar(month, tab: tab),
            SeedDatePickerLayout.twoMonths => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _monthCalendar(
                    month,
                    tab: tab,
                    customHeader: _twoMonthHeader(month, isFirst: true),
                  ),
                ),
                const SizedBox(width: SeedDimension.x6),
                Expanded(
                  child: _monthCalendar(
                    secondMonth,
                    tab: tab,
                    customHeader: _twoMonthHeader(secondMonth, isFirst: false),
                  ),
                ),
              ],
            ),
            SeedDatePickerLayout.week ||
            SeedDatePickerLayout.twoWeeks => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _weekdays(height: SeedDimension.x6),
                _grid(_view, tab, weeks: _weekCount!),
              ],
            ),
            SeedDatePickerLayout.continuous => Expanded(
              child: _continuousCalendar(),
            ),
          };
    return CallbackShortcuts(
      bindings: {
        if (_showMonthPicker)
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              _finishMonthPicker(monthPicker),
      },
      child: Semantics(
        label: widget.semanticsLabel,
        enabled: _isDisabled ? false : null,
        child: Container(
          constraints: BoxConstraints(
            minHeight: widget.minHeight ?? 0,
            maxHeight: widget.maxHeight ?? double.infinity,
          ),
          height: continuous
              ? (widget.height ?? widget.maxHeight ?? widget.minHeight)
              : null,
          color: colors.bg.layerFloating,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!continuous && !twoMonths)
                header
              else if (continuous)
                _weekdays(),
              body,
              if (widget.showReset)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: SeedTextButton(
                    label: _resetLabel,
                    onPressed: _isDisabled || widget.readOnly
                        ? null
                        : () {
                            setState(() {
                              if (!_singleControlled) {
                                _selectedDate = null;
                              }
                              if (!_rangeControlled) {
                                if (!widget.rangeStartReadOnly) {
                                  _startDate = null;
                                }
                                _endDate = null;
                              }
                              if (!_multipleControlled) {
                                _dates = {};
                              }
                            });
                            switch (widget.mode) {
                              case SeedDatePickerMode.single:
                                widget.onValueChanged?.call(null);
                              case SeedDatePickerMode.range:
                                _notifyRange(
                                  widget.rangeStartReadOnly ? _startDate : null,
                                  null,
                                );
                              case SeedDatePickerMode.multiple:
                                widget.onDatesSelected?.call(
                                  List<DateTime>.unmodifiable([]),
                                );
                            }
                            widget.onReset?.call();
                          },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthPickerSession extends ChangeNotifier {
  _MonthPickerSession(this.draft, {required this.height, this.popover = false});

  DateTime draft;
  bool edited = false;
  final double height;
  final bool popover;
  ModalRoute<void>? route;

  void refresh() => notifyListeners();

  void attachRoute(ModalRoute<void> value) {
    if (route != null) return;
    route = value;
    value.completed.then((_) => dispose());
  }

  void popPopover() {
    final current = route;
    if (current != null && current.isCurrent) current.navigator!.pop();
  }

  void removePopover() {
    final current = route;
    if (current == null) return;
    // Layout changes and disposal can happen while the navigator is building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (current.isActive) current.navigator?.removeRoute(current);
    });
  }
}

class _SeedDateCell extends StatefulWidget {
  const _SeedDateCell({
    required super.key,
    required this.picker,
    required this.date,
    required this.tabDate,
  });

  final _SeedDatePickerState picker;
  final DateTime date;
  final DateTime? tabDate;

  @override
  State<_SeedDateCell> createState() => _SeedDateCellState();
}

class _SeedDateCellState extends State<_SeedDateCell> {
  final FocusNode _node = FocusNode();
  bool _listeningForHighlight = false;

  @override
  void initState() {
    super.initState();
    widget.picker._dayNodes[widget.date] = _node;
  }

  void _onFocusChange(bool focused) {
    if (focused == _listeningForHighlight) return;
    if (focused) {
      FocusManager.instance.addHighlightModeListener(_onHighlightChange);
      _listeningForHighlight = true;
    } else {
      _stopListeningForHighlight();
    }
    setState(() {});
    if (focused) widget.picker._recordFocusedDate(widget.date);
  }

  void _onHighlightChange(FocusHighlightMode _) => setState(() {});

  void _stopListeningForHighlight() {
    if (!_listeningForHighlight) return;
    FocusManager.instance.removeHighlightModeListener(_onHighlightChange);
    _listeningForHighlight = false;
  }

  @override
  void dispose() {
    _stopListeningForHighlight();
    final nodes = widget.picker._dayNodes;
    // A date can move to another grid when the visible range advances.
    if (identical(nodes[widget.date], _node)) nodes.remove(widget.date);
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.picker._buildDayCell(
    widget.date,
    widget.tabDate,
    _node,
    _onFocusChange,
  );
}

/// Press state of a date cell. The official pressed color fills the 42px date
/// visual rather than the whole cell, so it is drawn by the cell's builder.
class _SeedDateCellGesture extends StatefulWidget {
  const _SeedDateCellGesture({required this.onTap, required this.builder});
  final VoidCallback? onTap;
  final Widget Function(bool engaged) builder;

  @override
  State<_SeedDateCellGesture> createState() => _SeedDateCellGestureState();
}

class _SeedDateCellGestureState extends State<_SeedDateCellGesture> {
  bool _pressed = false, _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (event) {
        if (enabled && event.kind != PointerDeviceKind.touch) {
          setState(() => _hovered = true);
        }
      },
      onExit: (_) {
        if (_hovered) setState(() => _hovered = false);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: widget.onTap,
        child: widget.builder(enabled && (_pressed || _hovered)),
      ),
    );
  }
}

class _SeedDateNavButton extends StatelessWidget {
  const _SeedDateNavButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    return Tooltip(
      message: label,
      child: SeedPressable(
        enabled: onPressed != null,
        semanticsLabel: label,
        focusBorderRadius: SeedBorderRadius.r2,
        onTap: onPressed,
        builder: (context, engaged) => Container(
          width: SeedDimension.x10,
          height: SeedDimension.x10,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: engaged
                ? colors.bg.transparentPressed
                : colors.bg.transparent,
            borderRadius: SeedBorderRadius.r2,
          ),
          child: Icon(
            icon,
            size: 20,
            color: onPressed != null ? colors.fg.neutral : colors.fg.disabled,
          ),
        ),
      ),
    );
  }
}
