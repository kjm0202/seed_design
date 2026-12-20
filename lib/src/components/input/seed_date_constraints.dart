import 'package:material_ui/material_ui.dart';

import 'seed_wheel_picker.dart';

/// Discards time without converting [date] to another time zone.
///
/// Returns local midnight (or its local adjustment for a clock change).
/// If the entire date was skipped locally, returns UTC midnight on that date.
DateTime seedDateOnly(DateTime date) {
  final local = DateTime(date.year, date.month, date.day);
  return seedIsSameDate(local, date)
      ? local
      : DateTime.utc(date.year, date.month, date.day);
}

/// Compares calendar dates by year, month and day, ignoring time and zone.
///
/// Returns a negative value if [a] precedes [b], zero for the same calendar
/// date and a positive value if [a] follows [b].
int seedCompareDates(DateTime a, DateTime b) {
  if (a.year != b.year) return a.year.compareTo(b.year);
  if (a.month != b.month) return a.month.compareTo(b.month);
  return a.day.compareTo(b.day);
}

/// Whether both dates are present and share the same year, month and day.
/// Returns false even when both arguments are null.
bool seedIsSameDate(DateTime? a, DateTime? b) =>
    a != null && b != null && seedCompareDates(a, b) == 0;

/// The SEED calendar key with an unpadded year and two-digit month and day.
String seedDateKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// Counts calendar days from [start] through [end], including both endpoints.
///
/// Each endpoint contributes its year, month, and day, independently of
/// daylight-saving transitions.
int seedCalendarDayCount(DateTime start, DateTime end) =>
    _calendarDayIndex(end) - _calendarDayIndex(start) + 1;

int _calendarDayIndex(DateTime date) {
  // Gregorian dates repeat every 400 years. Use a representative UTC date
  // so even local civil dates at the DateTime extremes can be counted.
  final cycleYear = date.year % 400;
  final cycles = (date.year - cycleYear) ~/ 400;
  final midnight = DateTime.utc(cycleYear, date.month, date.day);
  return cycles * 146097 +
      midnight.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
}

/// A range selection whose [start] is required and [end] may be unset.
///
/// [SeedDatePicker.range] uses this value for controlled and default selection.
class SeedDateRange {
  /// Creates a range, including a range with no selected [end] yet.
  const SeedDateRange({required this.start, this.end});

  /// Selected beginning of the range.
  final DateTime start;

  /// Selected end, or null while the range is still being chosen.
  final DateTime? end;
}

/// Proposed selection passed to date constraints before the change is accepted.
class SeedDateSelection {
  /// Describes the proposed single [date], range [start]/[end], or [dates].
  ///
  /// An absent selection is null; [dates] defaults to an empty list.
  const SeedDateSelection({
    this.date,
    this.start,
    this.end,
    this.dates = const [],
    this.previous,
  });

  /// Snapshot before the proposed change, supplied by the picker.
  /// Its own [previous] is null. In multiple mode the list is immutable.
  final SeedDateSelection? previous;

  /// Single date, range start, and range end in the proposed selection.
  final DateTime? date, start, end;

  /// Proposed selection in multiple-date mode; defaults to an empty list.
  final List<DateTime> dates;
}

/// How excluded dates are checked for a range selection.
enum SeedExcludeDatesScope {
  /// Check the directly selected date without inspecting intervening days.
  selection,

  /// Reject a range when any day from its start through end is excluded.
  range,
}

/// Returns whether [date] may be selected under the proposed [selection].
///
/// Returning false rejects the proposed change. Flutter's [SeedDateSelection]
/// supplies the current proposal in place of React's date-picker context.
typedef SeedDateConstraint = bool Function(
  DateTime date,
  SeedDateSelection selection,
);

/// Accepts dates on or after [first], inclusive, ignoring the time of day.
SeedDateConstraint seedDateOnOrAfter(DateTime first) =>
    (date, _) => seedCompareDates(date, first) >= 0;

/// Accepts dates on or before [last], inclusive, ignoring the time of day.
SeedDateConstraint seedDateOnOrBefore(DateTime last) =>
    (date, _) => seedCompareDates(date, last) <= 0;

/// Rejects dates for which [excluded] returns true.
///
/// With the default [SeedExcludeDatesScope.range], a proposed selection with
/// both range endpoints checks every included day. [SeedExcludeDatesScope.selection]
/// checks only the proposed date. For a day skipped entirely in local time,
/// [excluded] receives the corresponding UTC calendar date.
SeedDateConstraint seedExcludeDates(
  bool Function(DateTime) excluded, {
  SeedExcludeDatesScope scope = SeedExcludeDatesScope.range,
}) => (date, selection) {
  if (excluded(date)) return false;
  if (scope == SeedExcludeDatesScope.range &&
      selection.start != null &&
      selection.end != null) {
    final start = selection.start!;
    final count = seedCalendarDayCount(start, selection.end!);
    for (var offset = 0; offset < count; offset++) {
      final civil = DateTime.utc(start.year, start.month, start.day + offset);
      if (excluded(seedDateOnly(civil))) return false;
    }
  }
  return true;
};

/// Requires at least [count] calendar days in a completed range.
///
/// Both endpoints count. Incomplete ranges are allowed; [count] below one
/// throws [RangeError]. Corresponds to React's `rangeDayCountAtLeast`.
SeedDateConstraint seedRangeDayCountAtLeast(int count) {
  if (count < 1) {
    throw RangeError.value(count, 'count', 'Must be at least 1');
  }
  return (date, selection) =>
      selection.start == null ||
      selection.end == null ||
      seedCalendarDayCount(selection.start!, selection.end!) >= count;
}

/// Allows at most [count] calendar days in a completed range.
///
/// Both endpoints count. Incomplete ranges are allowed; [count] below one
/// throws [RangeError]. Corresponds to React's `rangeDayCountAtMost`.
SeedDateConstraint seedRangeDayCountAtMost(int count) {
  if (count < 1) {
    throw RangeError.value(count, 'count', 'Must be at least 1');
  }
  return (date, selection) =>
      selection.start == null ||
      selection.end == null ||
      seedCalendarDayCount(selection.start!, selection.end!) <= count;
}

/// Rejects a multiple-date proposal containing more than [count] dates.
///
/// Existing selections can still be deselected; [count] below one throws
/// [RangeError]. Corresponds to React's `maxSelectionCount`.
SeedDateConstraint seedMaxSelectionCount(int count) {
  if (count < 1) {
    throw RangeError.value(count, 'count', 'Must be at least 1');
  }
  return (date, selection) =>
      !selection.dates.any((item) => seedIsSameDate(item, date)) ||
      selection.dates.length <= count;
}

/// Navigation leaves selection untouched. [focusDate] also moves keyboard focus.
///
/// Each picker attachment replays the latest stored request after its first
/// frame. A newer request supersedes a scheduled replay. A controlled picker
/// proposes the new view through its view callback and follows the supplied
/// `viewDate`.
class SeedDatePickerController extends ChangeNotifier {
  /// Creates a controller with no pending navigation or focus request.
  SeedDatePickerController();

  DateTime? _target;
  bool _focus = false;

  /// Most recently requested visible date, reduced to its calendar day.
  DateTime? get target => _target;

  /// Whether the latest navigation request should also move keyboard focus.
  bool get requestsFocus => _focus;

  /// Requests calendar navigation to [date] without changing the selection.
  void navigateToDate(DateTime date) {
    _target = seedDateOnly(date);
    _focus = false;
    notifyListeners();
  }

  /// Requests navigation and keyboard focus on [date] without selecting it.
  void focusDate(DateTime date) {
    _target = seedDateOnly(date);
    _focus = true;
    notifyListeners();
  }
}

/// Selection, availability, and focus state of a rendered calendar day cell.
///
/// Passed to [SeedDatePicker.dateCellSupplement] and
/// [SeedDatePicker.dateCellContent].
class SeedDateCellInfo {
  /// Describes the [date] cell and its accessible [label].
  ///
  /// [selected], [today], [inRange], [rangeStart], and [rangeEnd] describe
  /// selection visuals. [unavailable], [readOnly], and [disabled] describe
  /// interaction limits. [focused] reports actual keyboard focus.
  const SeedDateCellInfo({
    required this.date,
    required this.label,
    required this.selected,
    required this.today,
    required this.inRange,
    required this.rangeStart,
    required this.rangeEnd,
    required this.unavailable,
    required this.readOnly,
    this.disabled = false,
    required this.focused,
    this.focusTarget = false,
  });

  /// Whether this date is the grid's current Tab target, even before focus
  /// enters the calendar. Corresponds to React's `isFocused`.
  final bool focusTarget;

  /// Calendar date associated with this cell.
  final DateTime date;

  /// Localized day label.
  final String label;

  /// Whether the cell is selected, represents today, falls within a selected
  /// range, begins that range, ends that range, is unavailable, is read-only,
  /// is disabled, and has keyboard focus, respectively.
  final bool selected,
      today,
      inRange,
      rangeStart,
      rangeEnd,
      unavailable,
      readOnly,
      disabled,
      focused;
}

/// Which wheel a [SeedDatePickerWheelColumn] drives.
enum SeedDatePickerWheelColumnId {
  /// The year wheel.
  year,

  /// The month wheel.
  month,
}

/// The official `DatePickerWheelColumn`: one column of the year/month wheel
/// passed to [SeedDatePicker.wheelBuilder].
@immutable
class SeedDatePickerWheelColumn {
  /// Describes one wheel column.
  const SeedDatePickerWheelColumn({
    required this.id,
    required this.semanticsLabel,
    required this.options,
    required this.value,
    required this.onValueChange,
    required this.loop,
  });

  /// Whether this is the year or the month column.
  final SeedDatePickerWheelColumnId id;

  /// Accessible name of the column, the official `aria-label`.
  final String semanticsLabel;

  /// Selectable years, or month numbers from 1 to 12, with their labels.
  /// Months outside the picker's range are left out.
  final List<({int value, String label})> options;

  /// The year or month number currently selected in the wheel.
  final int value;

  /// Changes the year or month selected in the wheel. The calendar applies
  /// the draft when the wheel closes unless immediate navigation is enabled.
  final ValueChanged<int> onValueChange;

  /// Whether the column wraps around; true for a full 12-month column.
  final bool loop;
}

/// The official `DatePickerWheelRenderProps`: what a custom year/month wheel
/// needs to draw itself. Passed to [SeedDatePicker.wheelBuilder].
@immutable
class SeedDatePickerWheelRenderProps {
  /// Describes the wheel to draw.
  const SeedDatePickerWheelRenderProps({
    required this.size,
    required this.height,
    required this.enabled,
    required this.readOnly,
    required this.columns,
  });

  /// Medium in the month layout; small in the week and two-week popover.
  final SeedWheelPickerSize size;

  /// Height the default wheel occupies, in logical pixels. In Flutter this
  /// stands in for the official `itemSize` and `visibleItemCount`.
  final double height;

  /// False while the picker is disabled.
  final bool enabled;

  /// Always false for a date picker wheel. Read-only limits selection only.
  final bool readOnly;

  /// The year column followed by the month column.
  final List<SeedDatePickerWheelColumn> columns;
}
