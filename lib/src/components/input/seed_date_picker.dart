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

/// Partial overrides for the calendar's localized accessibility labels.
class SeedDatePickerAriaLabels {
  /// Unspecified labels use the calendar defaults.
  const SeedDatePickerAriaLabels({
    this.root,
    this.previousMonth,
    this.nextMonth,
    this.previousWeek,
    this.nextWeek,
    this.previousTwoWeeks,
    this.nextTwoWeeks,
    this.yearWheel,
    this.monthWheel,
    this.readOnlyRangeStart,
  });

  /// Calendar group name. An explicit [SeedDatePicker.semanticsLabel] wins.
  final String? root;

  /// Names for the previous and next page buttons in each layout.
  final String? previousMonth,
      nextMonth,
      previousWeek,
      nextWeek,
      previousTwoWeeks,
      nextTwoWeeks;

  /// Names of the year and month wheel columns.
  final String? yearWheel, monthWheel;

  /// Description of the fixed start day of a range.
  final String? readOnlyRangeStart;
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
    this.leftIcon,
    this.rightIcon,
    this.headerIcon,
    this.calendarLeftIcon,
    this.calendarRightIcon,
    this.semanticsLabel,
    this.ariaLabels,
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
    Widget? leftIcon,
    Widget? rightIcon,
    Widget? headerIcon,
    Widget? calendarLeftIcon,
    Widget? calendarRightIcon,
    bool commitWheelOnClose = true,
    String? semanticsLabel,
    SeedDatePickerAriaLabels? ariaLabels,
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
         leftIcon: leftIcon,
         rightIcon: rightIcon,
         headerIcon: headerIcon,
         calendarLeftIcon: calendarLeftIcon,
         calendarRightIcon: calendarRightIcon,
         commitWheelOnClose: commitWheelOnClose,
         semanticsLabel: semanticsLabel,
         ariaLabels: ariaLabels,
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
    Widget? leftIcon,
    Widget? rightIcon,
    Widget? headerIcon,
    Widget? calendarLeftIcon,
    Widget? calendarRightIcon,
    bool commitWheelOnClose = true,
    String? semanticsLabel,
    SeedDatePickerAriaLabels? ariaLabels,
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
         leftIcon: leftIcon,
         rightIcon: rightIcon,
         headerIcon: headerIcon,
         calendarLeftIcon: calendarLeftIcon,
         calendarRightIcon: calendarRightIcon,
         commitWheelOnClose: commitWheelOnClose,
         semanticsLabel: semanticsLabel,
         ariaLabels: ariaLabels,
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

  /// Inclusive calendar bounds. Defaults to 100 years either side of [today].
  final ({int start, int end})? yearRange;

  /// Inclusive month bounds for calendar navigation when set.
  final DateTimeRange? monthRange;

  /// Calendar height and minimum/maximum height constraints.
  /// A continuous layout requires at least one to be set.
  final double? height, minHeight, maxHeight;

  /// Calendar day used to highlight today. It may lie outside [yearRange].
  /// The initial view stays within the bounds. Null uses the current date.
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

  /// Left-pointing header icon (previous in LTR, next in RTL).
  /// Supply a physical glyph. The picker handles direction and button actions.
  final Widget? leftIcon;

  /// Right-pointing header icon (next in LTR, previous in RTL).
  final Widget? rightIcon;

  /// Month/year trigger icon. Rotates 180 degrees while the wheel is open.
  final Widget? headerIcon;

  /// Left-pointing icon for the two-month calendar, independent of [leftIcon].
  final Widget? calendarLeftIcon;

  /// Right-pointing icon for the two-month calendar, independent of [rightIcon].
  final Widget? calendarRightIcon;

  /// Optional localized accessibility overrides for the group and controls.
  final SeedDatePickerAriaLabels? ariaLabels;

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
  // Keep the stored week anchor when the locale regroups the visible rows.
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
  DateTime? _continuousTabMonth, _scrollDrivenMonth;
  DateTime? _continuousTabDate;
  bool _continuousSyncScheduled = false;
  bool _continuousUserScroll = false;
  bool _resettingScroll = false;
  int _viewRequest = 0;
  final GlobalKey _monthBodyKey = GlobalKey();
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
    // UTC is the fallback for dates with no local cell.
    return localDate.isUtc ? null : localDate;
  }

  DateTime _shiftDay(DateTime day, int offset, int direction) {
    var civilDate = DateTime.utc(day.year, day.month, day.day + offset);
    while (true) {
      final localDate = _localDateIfPresent(civilDate);
      if (localDate != null) return localDate;
      civilDate = civilDate.add(Duration(days: direction));
    }
  }

  int get _todayYear => (widget.today ?? DateTime.now()).year;

  DateTime get _firstMonth => [
    DateTime(widget.yearRange?.start ?? _todayYear - 100),
    if (widget.monthRange != null) _month(widget.monthRange!.start),
    if (widget.firstDate != null) _month(widget.firstDate!),
  ].reduce((a, b) => a.isAfter(b) ? a : b);

  DateTime get _upperMonthBound => [
    DateTime(widget.yearRange?.end ?? _todayYear + 100, 12),
    if (widget.monthRange != null) _month(widget.monthRange!.end),
    if (widget.lastDate != null) _month(widget.lastDate!),
  ].reduce((a, b) => a.isBefore(b) ? a : b);

  // Keep a renderable wheel even when the supplied bounds do not intersect.
  DateTime get _lastMonth {
    final upper = _upperMonthBound;
    final lower = _firstMonth;
    return upper.isBefore(lower) ? lower : upper;
  }

  DateTime get _headerMonth {
    if (widget.layout == SeedDatePickerLayout.twoWeeks) {
      // Official rule: the month of the first row's middle day, falling back
      // to the row end/start when that month is before/after the bounds.
      final start = _civilWeek(_view);
      final middle = start.add(const Duration(days: 3));
      final lower = _firstMonth, upper = _upperMonthBound;
      if (_month(middle).isBefore(lower)) {
        return _month(start.add(const Duration(days: 6)));
      }
      if (_month(middle).isAfter(upper)) return _month(start);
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
    _focusedDate =
        _selectedDate ??
        _startDate ??
        (_dates.isEmpty
            ? null
            : (_dates.toList()..sort(seedCompareDates)).first);
    _view = _clampView(
      widget.viewDate ??
          widget.defaultViewDate ??
          _focusedDate ??
          widget.today ??
          DateTime.now(),
    );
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
    if (widget.viewDate != null) _view = _clampView(widget.viewDate!);
    if (_viewBaseline == null || widget.viewDate != null) _view = _visibleStart;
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
      return DateTime.utc(start.year, start.month, start.day + 7 * _weekCount!);
    }
    return DateTime(
      start.year,
      start.month + (widget.layout == SeedDatePickerLayout.twoMonths ? 2 : 1),
    );
  }

  bool _inVisibleRange(DateTime day) {
    final start = _visibleStart;
    return seedCompareDates(day, start) >= 0 &&
        seedCompareDates(day, _visibleEnd(start)) < 0;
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
    if (current.layout != SeedDatePickerLayout.continuous) {
      // React checks focus against the stored week, even when a new first
      // weekday temporarily hides the target. Only change the Tab stop.
      final start = _weekLayout ? _view : current.start;
      _focusedDate = _tabDate(start, _visibleEnd(start));
    }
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
    final isNext = seedCompareDates(current.start, previous.start) > 0;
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
    final previous = _visibleStart;
    final source = widget.viewDate ?? _view;
    _view = _clampView(source);
    if (widget.viewDate != null || !seedIsSameDate(source, _view)) {
      _view = _visibleStart;
    }
    if (widget.viewDate != null && previous != _view) {
      if (_scrollDrivenMonth != _view) {
        _continuousSyncScheduled = false;
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo(_view));
      }
      _scrollDrivenMonth = null;
    } else if (widget.viewDate == null && previous != _visibleStart) {
      // A narrower range can move the uncontrolled view during parent build.
      final corrected = _view;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.viewDate == null && _view == corrected) {
          widget.onViewDateChanged?.call(corrected);
        }
      });
    }
    if (widget.layout == SeedDatePickerLayout.continuous &&
        (oldWidget.layout != widget.layout ||
            oldWidget.monthRange != widget.monthRange ||
            oldWidget.yearRange != widget.yearRange ||
            (widget.yearRange == null &&
                oldWidget.today?.year != widget.today?.year) ||
            oldWidget.firstDate != widget.firstDate ||
            oldWidget.lastDate != widget.lastDate)) {
      _continuousAnchor = _month(_view);
      _continuousTabMonth = null;
      _scrollDrivenMonth = null;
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
    final lower = _firstMonth;
    final upper = _upperMonthBound;
    if (lower.isAfter(upper) || _month(day).isBefore(lower)) return lower;
    if (_month(day).isAfter(upper)) {
      return seedDateOnly(DateTime.utc(upper.year, upper.month + 1, 0));
    }
    return seedDateOnly(day);
  }

  DateTime _clampMonthPageNavigation(DateTime day) {
    final clamped = _clampView(day);
    final first = widget.firstDate;
    final last = widget.lastDate;
    if (first != null && seedCompareDates(clamped, first) < 0) {
      return _shiftDay(first, 0, 1);
    }
    if (last != null && seedCompareDates(clamped, last) > 0) {
      return _shiftDay(last, 0, -1);
    }
    return clamped;
  }

  bool _canShow(DateTime day) {
    final month = _month(day);
    return !month.isBefore(_firstMonth) && !month.isAfter(_upperMonthBound);
  }

  void _setView(DateTime day, {bool focus = false}) {
    final next = _clampView(day);
    final normalized = _weekLayout ? _week(next) : _month(next);
    _scrollDrivenMonth = null;
    final request = ++_viewRequest;
    setState(() {
      _focusedDate = next;
      if (widget.viewDate != null) return;
      _view = normalized;
      if (widget.layout == SeedDatePickerLayout.continuous) {
        _continuousAnchor = normalized;
        _continuousTabMonth = null;
      }
      _noteViewChange();
    });
    widget.onViewDateChanged?.call(normalized);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || request != _viewRequest) return;
      _scrollTo(widget.viewDate == null ? next : _view);
      if (!focus) return;
      if (widget.viewDate != null && !_inVisibleRange(next)) return;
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
  void _scrollTo(DateTime day) {
    if (!mounted || widget.layout != SeedDatePickerLayout.continuous) return;
    // An ordinary SliverList must lay out every intervening month when jumping
    // from the first year to the current date. Anchor the viewport at the target
    // month instead: months before it grow upward, and later months grow down.
    // Only visible/cache months are built, even with variable-height cells.
    final anchor = _month(_clampView(day));
    if (_continuousAnchor != anchor ||
        (_continuousTabMonth != null && _continuousTabMonth != anchor)) {
      setState(() {
        _continuousAnchor = anchor;
        _continuousTabMonth = null;
      });
    }
    _continuousSyncScheduled = false;
    _continuousUserScroll = false;
    if (_scroll.hasClients && _scroll.offset != 0) {
      _resettingScroll = true;
      try {
        _scroll.jumpTo(0);
      } finally {
        _resettingScroll = false;
      }
    }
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
      if (bottom <= viewportTop) continue;
      // Use the month containing the top edge, including its trailing gap.
      final distance = math.max(0.0, top - viewportTop);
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
      if (_month(_view) != bestMonth) _focusedDate = bestMonth;
      final tab = _tabDate(bestMonth, _visibleEnd(bestMonth));
      if (_continuousTabDate != tab) {
        // Update mounted nodes immediately, including cached sliver children.
        _dayNodes[_continuousTabDate]?.skipTraversal = true;
        _continuousTabDate = tab;
        _dayNodes[tab]?.skipTraversal = false;
        // Refresh the live month title and custom focusTarget values.
        setState(() {});
      }
    }
    if (bestMonth == _month(_view)) _scrollDrivenMonth = null;
    if (bestMonth != null &&
        _month(_view) != bestMonth &&
        _scrollDrivenMonth != bestMonth) {
      if (widget.viewDate == null) {
        _view = bestMonth;
      } else {
        _scrollDrivenMonth = bestMonth;
      }
      widget.onViewDateChanged?.call(bestMonth);
    }
  }

  void _scheduleContinuousMonthSync() {
    if (_continuousSyncScheduled) return;
    _continuousSyncScheduled = true;
    // jumpTo can dispatch scroll notifications before the new slivers lay out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_continuousSyncScheduled) return;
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
        if (notification.depth != 0 || _resettingScroll) return false;
        if (notification is ScrollUpdateNotification) {
          // Ballistic updates after release no longer carry drag details.
          if (notification.dragDetails != null) _continuousUserScroll = true;
          if (_continuousUserScroll) _scheduleContinuousMonthSync();
        } else if (notification is ScrollEndNotification) {
          _continuousUserScroll = false;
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
      return SeedDateSelection(
        date: day,
        previous: SeedDateSelection(date: _selectedDate),
      );
    }
    if (widget.mode == SeedDatePickerMode.multiple) {
      final dates = Set<DateTime>.of(_dates);
      dates.contains(day) ? dates.remove(day) : dates.add(day);
      return SeedDateSelection(
        dates: dates.toList()..sort(seedCompareDates),
        previous: SeedDateSelection(
          dates: List.unmodifiable(_dates.toList()..sort(seedCompareDates)),
        ),
      );
    }
    final previous = SeedDateSelection(start: _startDate, end: _endDate);
    if (widget.rangeStartReadOnly && _startDate != null) {
      return SeedDateSelection(previous: previous, start: _startDate, end: day);
    }
    if (_startDate == null ||
        _endDate != null ||
        seedCompareDates(day, _startDate!) < 0) {
      return SeedDateSelection(previous: previous, start: day);
    }
    return SeedDateSelection(previous: previous, start: _startDate, end: day);
  }

  bool _selectable(DateTime day) {
    if (!_canShow(day)) return false;
    if (widget.mode == SeedDatePickerMode.multiple && _dates.contains(day)) {
      if (widget.constraints.isEmpty) return true;
      final proposal = _proposal(day);
      return widget.constraints.every(
        (constraint) => constraint(day, proposal),
      );
    }
    if (widget.firstDate != null &&
        seedCompareDates(day, widget.firstDate!) < 0) {
      return false;
    }
    if (widget.lastDate != null &&
        seedCompareDates(day, widget.lastDate!) > 0) {
      return false;
    }
    if (widget.selectableDayPredicate?.call(day) == false) return false;
    if (widget.rangeStartReadOnly && _startDate == day) {
      return true;
    }
    if (widget.rangeStartReadOnly &&
        _startDate != null &&
        seedCompareDates(day, _startDate!) < 0) {
      return false;
    }
    if (widget.constraints.isEmpty) return true;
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
      if (_startDate == null ||
          seedCompareDates(day, _startDate!) <= 0 ||
          day == _endDate) {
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
      // Custom day content can change each row's height. Freeze the rendered
      // body for this session, including when the draft changes month.
      final height = _monthBodyKey.currentContext?.size?.height;
      if (height == null) return;
      setState(() {
        _monthPicker = _MonthPickerSession(month, height: height);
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
    if (!mounted || _monthPicker != session || _isDisabled) {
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
    final yearName = widget.ariaLabels?.yearWheel ?? (_korean ? '연도' : 'Year');
    final monthName =
        widget.ariaLabels?.monthWheel ?? (_korean ? '월' : 'Month');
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
          readOnly: false,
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
    final style = small
        ? context.seedTypography.t7Medium
        : context.seedTypography.t10Medium;
    double columnWidth(double minimum, Iterable<String> labels) {
      final painter = TextPainter(
        textDirection: Directionality.of(context),
        maxLines: 1,
      );
      var width = minimum;
      for (final label in labels) {
        painter.text = TextSpan(text: label, style: style);
        painter.layout();
        width = math.max(width, painter.width + 2 * SeedDimension.x4);
      }
      painter.dispose();
      return width;
    }

    final wheel = SeedWheelPicker(
      height: small ? session.height : 308,
      scrollFogSize: small ? null : 102,
      size: size,
      enabled: !_isDisabled,
      readOnly: false,
      columns: [
        SeedWheelColumn.typed<int>(
          width: columnWidth(120, [
            yearLabel(firstYear),
            yearLabel(lastBound.year),
          ]),
          alignment: AlignmentDirectional.centerEnd,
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
          width: columnWidth(
            96,
            List.generate(monthCount, (i) => monthLabel(firstMonth + i)),
          ),
          alignment: AlignmentDirectional.centerStart,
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
    if (small) return wheel;
    // The calendar reserves its measured height while the wheel always
    // displays a centered seven-row viewport, clipped for shorter months.
    return ClipRect(
      child: OverflowBox(minHeight: 308, maxHeight: 308, child: wheel),
    );
  }

  Widget _wheelLabel(
    BuildContext context,
    String label,
    bool selected,
    bool small,
  ) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: SeedDimension.x4),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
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
      ),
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
    if (key == LogicalKeyboardKey.home) next = _shiftDay(_civilWeek(day), 0, 1);
    if (key == LogicalKeyboardKey.end) {
      final first = _civilWeek(day);
      next = _shiftDay(first, 6, -1);
    }
    if (key == LogicalKeyboardKey.pageUp ||
        key == LogicalKeyboardKey.pageDown) {
      final direction = key == LogicalKeyboardKey.pageDown ? 1 : -1;
      final yearStep = HardwareKeyboard.instance.isShiftPressed;
      if (!yearStep && _weekCount != null) {
        next = _shiftDay(day, direction * 7 * _weekCount!, direction);
      } else {
        final monthStep = yearStep
            ? 12
            : widget.layout == SeedDatePickerLayout.twoMonths
            ? 2
            : 1;
        final month = day.month + direction * monthStep;
        final lastDay = DateTime.utc(day.year, month + 1, 0).day;
        final target = DateTime.utc(
          day.year,
          month,
          math.min(day.day, lastDay),
        );
        next = _shiftDay(target, 0, direction);
      }
    }
    if (next == null) return KeyEventResult.ignored;
    if (widget.layout == SeedDatePickerLayout.month &&
        (key == LogicalKeyboardKey.pageUp ||
            key == LogicalKeyboardKey.pageDown)) {
      next = _clampMonthPageNavigation(next);
    } else {
      next = _clampView(next);
    }
    if (!_canShow(next)) return KeyEventResult.ignored;
    if (_inVisibleRange(next)) {
      _focusCell(
        next,
        reveal: widget.layout == SeedDatePickerLayout.continuous,
      );
      return KeyEventResult.handled;
    }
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
        rangeComplete &&
        seedCompareDates(date, _startDate!) > 0 &&
        seedCompareDates(date, _endDate!) < 0;
    final selected = endpointSelected || inRange;
    final today = seedIsSameDate(date, widget.today ?? DateTime.now());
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
      focusTarget: date == (tabDate ?? _continuousTabDate),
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
      skipTraversal: !info.focusTarget,
      canRequestFocus: !_isDisabled,
      includeSemantics: false,
      onKeyEvent: (_, event) => _onDayKey(date, event),
      onFocusChange: onFocusChange,
      child: Semantics(
        container: true,
        label: _fullDateFormat.format(date),
        value: [
          if (today) _korean ? '오늘' : 'Today',
          if (isRangeStartReadOnly)
            widget.ariaLabels?.readOnlyRangeStart ??
                (_korean ? '읽기 전용 시작일' : 'read-only start date'),
        ].join(', '),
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
                    height: 42,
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
                    child: customContent == null
                        ? ExcludeSemantics(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: label,
                            ),
                          )
                        : null,
                  ),
                ),
              ],
            );
            if (customContent != null) {
              return ConstrainedBox(
                constraints: BoxConstraints(minHeight: widget.cellHeight),
                child: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      SizedBox(height: 42, child: visual),
                      ExcludeSemantics(child: customContent),
                    ],
                  ),
                ),
              );
            }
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
    final candidate = _focusedDate;
    if (candidate != null &&
        !candidate.isUtc &&
        seedCompareDates(candidate, first) >= 0 &&
        seedCompareDates(candidate, end) < 0) {
      return candidate;
    }
    final lower = _firstMonth;
    if (seedCompareDates(first, lower) < 0 &&
        seedCompareDates(lower, end) < 0) {
      return lower;
    }
    return first.isUtc ? _shiftDay(first, 0, 1) : first;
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
    final tooltip = _navigationLabel(previous: isFirst);
    return SizedBox(
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Center(
            child: Text(
              DateFormat.yMMMM(_locale).format(month),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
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
              previous: isFirst,
              leftIcon: widget.calendarLeftIcon,
              rightIcon: widget.calendarRightIcon,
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
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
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

  String _navigationLabel({required bool previous}) {
    final labels = widget.ariaLabels;
    return switch (widget.layout) {
      SeedDatePickerLayout.twoWeeks =>
        previous
            ? labels?.previousTwoWeeks ??
                  _twoWeeksLabel(SeedLabel.previousTwoWeeks)
            : labels?.nextTwoWeeks ?? _twoWeeksLabel(SeedLabel.nextTwoWeeks),
      SeedDatePickerLayout.week =>
        previous
            ? labels?.previousWeek ?? (_korean ? '이전 주' : 'Previous week')
            : labels?.nextWeek ?? (_korean ? '다음 주' : 'Next week'),
      _ =>
        previous
            ? labels?.previousMonth ?? (_korean ? '이전 달' : 'Previous month')
            : labels?.nextMonth ?? (_korean ? '다음 달' : 'Next month'),
    };
  }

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
    final weekStep = 7 * (_weekCount ?? 0);
    final twoMonths = widget.layout == SeedDatePickerLayout.twoMonths;
    final weekStart = _civilWeek(_view);
    final prev = _weekLayout
        ? weekStart.subtract(Duration(days: weekStep))
        : DateTime(month.year, month.month - 1);
    final next = _weekLayout
        ? weekStart.add(Duration(days: weekStep))
        : DateTime(month.year, month.month + 1);
    final lower = _firstMonth;
    final upper = _upperMonthBound;
    final canMovePrevious = _weekLayout
        ? weekStart.isAfter(DateTime.utc(lower.year, lower.month))
        : _canShow(prev);
    final canMoveNext = _weekLayout
        ? weekStart
              .add(Duration(days: weekStep - 1))
              .isBefore(DateTime.utc(upper.year, upper.month + 1, 0))
        : _canShow(next);
    final continuous = widget.layout == SeedDatePickerLayout.continuous;
    final monthPicker = _monthPicker;
    final canNavigate = !_isDisabled && monthPicker == null;
    final title = DateFormat.yMMMM(_locale).format(month);
    final expanded = _showMonthPicker || _weekOverlayOpen;
    final header = Row(
      children: [
        Expanded(
          child: SeedPressable(
            key: _headerKey,
            focusNode: _monthYearFocusNode,
            enabled: !_isDisabled,
            semanticsLabel: _korean ? '연도와 월 선택' : 'Choose month and year',
            semanticsValue: title,
            expanded: expanded,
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
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: context.seedTypography.t5Bold.copyWith(
                          color: _isDisabled
                              ? colors.fg.disabled
                              : colors.fg.neutral,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    _datePickerIcon(
                      widget.headerIcon,
                      fallback: expanded
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      expanded: expanded,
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
          previous: true,
          leftIcon: widget.leftIcon,
          rightIcon: widget.rightIcon,
          label: _navigationLabel(previous: true),
          onPressed: canNavigate && canMovePrevious
              ? () => _setView(prev)
              : null,
        ),
        _SeedDateNavButton(
          previous: false,
          leftIcon: widget.leftIcon,
          rightIcon: widget.rightIcon,
          label: _navigationLabel(previous: false),
          onPressed: canNavigate && canMoveNext ? () => _setView(next) : null,
        ),
      ],
    );
    final secondMonth = DateTime(month.year, month.month + 1);
    final start = _visibleStart;
    final tab = _tabDate(start, _visibleEnd(start));
    final body = _showMonthPicker
        ? SizedBox(
            height: _monthPicker!.height,
            child: _monthPickerContent(_monthPicker!),
          )
        : switch (widget.layout) {
            SeedDatePickerLayout.month => KeyedSubtree(
              key: _monthBodyKey,
              child: _monthCalendar(month, tab: tab),
            ),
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
        container: true,
        liveRegion: true,
        value: twoMonths
            ? '$title – ${DateFormat.yMMMM(_locale).format(secondMonth)}'
            : title,
        label:
            widget.semanticsLabel ??
            widget.ariaLabels?.root ??
            (_korean ? '날짜 선택' : 'Select date'),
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

Widget _datePickerIcon(
  Widget? icon, {
  required IconData fallback,
  required Color color,
  bool expanded = false,
}) {
  if (icon == null) return Icon(fallback, size: 20, color: color);
  return ExcludeFocus(
    child: IgnorePointer(
      child: SizedBox.square(
        dimension: 20,
        child: IconTheme.merge(
          data: IconThemeData(size: 20, color: color),
          child: RotatedBox(quarterTurns: expanded ? 2 : 0, child: icon),
        ),
      ),
    ),
  );
}

class _SeedDateNavButton extends StatelessWidget {
  const _SeedDateNavButton({
    required this.previous,
    required this.leftIcon,
    required this.rightIcon,
    required this.label,
    required this.onPressed,
  });
  final bool previous;
  final Widget? leftIcon;
  final Widget? rightIcon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    // Custom slots are physical glyphs. Avoid mirroring directional Icons twice.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final icon = previous != rtl ? leftIcon : rightIcon;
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
          child: _datePickerIcon(
            icon == null
                ? null
                : Directionality(textDirection: TextDirection.ltr, child: icon),
            fallback: previous ? Icons.chevron_left : Icons.chevron_right,
            color: onPressed != null ? colors.fg.neutral : colors.fg.disabled,
          ),
        ),
      ),
    );
  }
}
