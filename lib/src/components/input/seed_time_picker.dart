import 'package:intl/intl.dart' show DateFormat, Intl, NumberFormat;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import '../../foundations/dimensions/seed_dimension.dart';
import '../../localization/seed_picker_locale.dart';
import '../../theme/seed_theme.dart';
import 'seed_wheel_picker.dart';

/// Period for 12-hour format: [am] (오전) or [pm] (오후).
enum SeedTimePeriod {
  /// Ante meridiem (오전), for hours before noon.
  am('오전'),

  /// Post meridiem (오후), for noon and later.
  pm('오후');

  /// Creates a period with its Korean display [label].
  const SeedTimePeriod(this.label);

  /// Korean short label of the day period.
  final String label;
}

/// The three columns returned by the official time picker hook.
enum SeedTimePickerColumnType {
  /// AM or PM.
  period,

  /// Display hour from 1 to 12.
  hour,

  /// Minute aligned to [SeedTimePicker.minuteStep].
  minute,
}

/// A localized column for [SeedTimePicker.wheelBuilder].
///
/// Option values are `am`/`pm` or unpadded decimal strings. Use the localized
/// labels for display. An hour selection without details keeps the current
/// period. Pass signed wheel travel details to cross noon or midnight.
typedef SeedTimePickerColumn = ({
  SeedTimePickerColumnType type,
  String semanticsLabel,
  List<({String value, String label})> options,
  String value,
  bool loop,
  void Function(String value, [SeedWheelPickerValueChangeDetails? details])
  onValueChange,
});

/// The rounded time and columns in locale order for a custom time picker.
typedef SeedTimePickerWheelRenderProps = ({
  TimeOfDay value,
  List<SeedTimePickerColumn> columns,
  String semanticsLabel,
  double height,
  bool enabled,
  bool readOnly,
});

/// A SEED Design Time Picker component.
///
/// Implements the 3-column wheel:
/// - Period Column (오전 / 오후)
/// - Hour Column (1 ~ 12)
/// - Minute Column (00 ~ 59 with optional [minuteStep])
///
/// Hour labels are end-aligned as in React 3.4.0, so one-digit hours line up
/// with "10".."12" on their trailing edge (the leading edge in RTL); the
/// period and minute labels remain centered.
///
/// Like React's TimePicker, the default time is 00:00 and [minuteStep] is five.
/// Flutter represents the value with [TimeOfDay] and follows the app locale
/// when [locale] is omitted.
class SeedTimePicker extends StatefulWidget {
  /// Creates a three-column [SeedWheelPicker]-based time selector.
  ///
  /// [value] controls the current time. [defaultValue] initializes local
  /// selection once and defaults to midnight; [initialTime] is deprecated.
  /// [onValueChange] reports a selected [TimeOfDay] after the wheel settles,
  /// while [onChanged] is a compatibility alias. Valid [minuteStep] values are
  /// 1, 5, 10, 15, and 30. The four semantics labels identify the full picker
  /// and its period, hour, and minute wheels, respectively.
  const SeedTimePicker({
    super.key,
    TimeOfDay? defaultValue,
    @Deprecated('Use defaultValue instead.') TimeOfDay? initialTime,
    this.minuteStep = 5,
    ValueChanged<TimeOfDay>? onValueChange,
    @Deprecated('Use onValueChange instead.')
    ValueChanged<TimeOfDay>? onChanged,
    this.height = 220.0,
    this.value,
    this.enabled = true,
    this.readOnly = false,
    this.locale,
    this.semanticsLabel,
    this.periodSemanticsLabel,
    this.hourSemanticsLabel,
    this.minuteSemanticsLabel,
    this.wheelBuilder,
  }) : onChanged = onValueChange ?? onChanged,
       assert(onValueChange == null || onChanged == null),
       initialTime =
           defaultValue ?? initialTime ?? const TimeOfDay(hour: 0, minute: 0),
       assert(defaultValue == null || initialTime == null);

  /// The initially selected time.
  @Deprecated('Use defaultValue instead.')
  final TimeOfDay initialTime;

  /// One-time uncontrolled seed; [initialTime] is a compatibility alias.
  TimeOfDay get defaultValue => initialTime;

  /// Interval between selectable minutes: 1, 5, 10, 15, or 30 (default 5).
  ///
  /// Rounds the initial local selection to the nearest step. Later interval
  /// changes round the display without overwriting the stored time or calling
  /// [onValueChange]. A user selection uses the displayed time as its basis.
  final int minuteStep;

  /// Deprecated callback for the selected time; use [onValueChange].
  @Deprecated('Use onValueChange instead.')
  final ValueChanged<TimeOfDay>? onChanged;

  /// Reports the proposed 24-hour time when a wheel selection changes.
  /// With [value] set, each proposal is based on that value rounded to the
  /// current [minuteStep]. The parent applies the proposal by updating [value].
  ValueChanged<TimeOfDay>? get onValueChange => onChanged;

  /// Overall height of the picker.
  final double height;

  /// Controlled 24-hour time; null uses [defaultValue] as the local seed.
  /// Removing a controlled value keeps the last time supplied by the parent.
  final TimeOfDay? value;

  /// Whether interaction is enabled (default true), and whether the user may
  /// view but not change the time (default false).
  final bool enabled, readOnly;

  /// Locale for numerals, period labels, and 12-hour column order. Null
  /// follows the app locale. When the full locale is unavailable, the picker
  /// tries the requested language and script before the region or language,
  /// then falls back to English (`en_US`).
  final Locale? locale;

  /// Optional accessible name of the entire picker.
  final String? semanticsLabel;

  /// Accessible name of the AM/PM wheel.
  final String? periodSemanticsLabel;

  /// Accessible name of the hour wheel.
  final String? hourSemanticsLabel;

  /// Accessible name of the minute wheel.
  final String? minuteSemanticsLabel;

  /// Replaces the built-in wheel layout with a custom view of the same state.
  /// The builder provides its own semantics and interaction affordances.
  /// Changes are ignored while disabled or read-only.
  final Widget Function(BuildContext, SeedTimePickerWheelRenderProps)?
  wheelBuilder;

  @override
  State<SeedTimePicker> createState() => _SeedTimePickerState();
}

// Day-period position in Intl.DateTimeFormat's h12 hour/minute output.
// Dart Intl's jm skeleton uses the locale's preferred hour cycle, and its
// pattern data does not expose the forced 12-hour hm skeleton. The remaining
// locales in Dart Intl's date data put the period after the minute.
const _localesWithLeadingDayPeriod = {
  'as',
  'hu',
  'ja',
  'ko',
  'my',
  'si',
  'tr',
  'zh',
  'zh_CN',
  'zh_HK',
  'zh_TW',
};

typedef _TimeWheelMeasurementInput = ({
  String locale,
  int minuteStep,
  TextStyle style,
  TextDirection direction,
  Locale? fontLocale,
});

typedef _MeasuredTimeColumn = ({List<String> labels, double width});
typedef _MeasuredTimeWheels = ({
  _MeasuredTimeColumn period,
  _MeasuredTimeColumn hour,
  _MeasuredTimeColumn minute,
});

class _SeedTimePickerState extends State<SeedTimePicker> {
  late TimeOfDay _localTime;
  late List<int> _minutes;
  ({_TimeWheelMeasurementInput input, _MeasuredTimeWheels wheels})?
  _measuredWheels;

  @override
  void initState() {
    super.initState();
    initializeDateFormatting();
    _configureMinutes();
    _localTime = _normalizeTime(widget.defaultValue);
    PaintingBinding.instance.systemFonts.addListener(_invalidateWidths);
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_invalidateWidths);
    super.dispose();
  }

  void _invalidateWidths() {
    setState(() => _measuredWheels = null);
  }

  @override
  void didUpdateWidget(SeedTimePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.minuteStep != widget.minuteStep) _configureMinutes();
    if (oldWidget.value case final previous? when widget.value == null) {
      _localTime = previous;
    }
  }

  void _configureMinutes() {
    if (!const {1, 5, 10, 15, 30}.contains(widget.minuteStep)) {
      throw ArgumentError.value(
        widget.minuteStep,
        'minuteStep',
        'Must be one of 1, 5, 10, 15, 30',
      );
    }
    _minutes = [for (var i = 0; i < 60; i += widget.minuteStep) i];
  }

  TimeOfDay _normalizeTime(TimeOfDay source) {
    final step = widget.minuteStep;
    if (source.minute % step == 0) return source;
    // React's normalizeValueToMinuteStep: ties round up, across the hour and day.
    final totalMinutes = source.hour * 60 + source.minute;
    final rounded = (totalMinutes / step).round() * step % (24 * 60);
    return TimeOfDay(hour: rounded ~/ 60, minute: rounded % 60);
  }

  TimeOfDay get _displayTime => _normalizeTime(widget.value ?? _localTime);

  void _selectTime(TimeOfDay nextTime) {
    if (!mounted ||
        !widget.enabled ||
        widget.readOnly ||
        nextTime == _displayTime) {
      return;
    }
    if (widget.value == null) setState(() => _localTime = nextTime);
    widget.onValueChange?.call(nextTime);
  }

  _MeasuredTimeWheels _measureWheels(_TimeWheelMeasurementInput input) {
    final locale = input.locale;
    final language = Intl.shortLocale(locale);
    final periodFormatter = DateFormat('a', locale);
    final hourFormatter = NumberFormat('0', locale);
    final minuteFormatter = NumberFormat('00', locale);
    final painter = TextPainter(
      textDirection: input.direction,
      locale: input.fontLocale,
      // The wheel uses SEED's static t10 typography and fixed row height.
      textScaler: TextScaler.noScaling,
      maxLines: 1,
    );

    // Keep the localized columns at their intrinsic widths. The script-aware
    // floor gives late-loading web fonts room when fallback glyphs are narrower.
    _MeasuredTimeColumn measure(List<String> labels, double minGlyphRatio) {
      var widest = 0.0;
      final minGlyphWidth = (input.style.fontSize ?? 26.0) * minGlyphRatio;
      for (final label in labels) {
        painter.text = TextSpan(text: label, style: input.style);
        painter.layout();
        if (painter.width > widest) widest = painter.width;
        final textFloor = label.runes.length * minGlyphWidth;
        if (textFloor > widest) widest = textFloor;
      }
      return (labels: labels, width: widest + SeedDimension.x4 * 2);
    }

    try {
      return (
        period: measure([
          periodFormatter.format(DateTime.utc(2020, 1, 1)),
          periodFormatter.format(DateTime.utc(2020, 1, 1, 12)),
        ], language == 'ko' || language == 'ja' ? 1.0 : 0.65),
        hour: measure([
          for (var i = 0; i < 12; i++) hourFormatter.format(i == 0 ? 12 : i),
        ], 0.65),
        minute: measure(_minutes.map(minuteFormatter.format).toList(), 0.65),
      );
    } finally {
      painter.dispose();
    }
  }

  _MeasuredTimeWheels _wheelsForLocale(BuildContext context, String locale) {
    var style = context.seedTypography.t10Medium.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    // Match the Text widgets in the wheel, including inherited glyph metrics.
    if (style.inherit) style = DefaultTextStyle.of(context).style.merge(style);
    style = style.copyWith(
      fontWeight: MediaQuery.boldTextOf(context) ? FontWeight.bold : null,
      letterSpacing: MediaQuery.maybeLetterSpacingOverrideOf(context),
      wordSpacing: MediaQuery.maybeWordSpacingOverrideOf(context),
    );
    final input = (
      locale: locale,
      minuteStep: widget.minuteStep,
      style: style,
      direction: Directionality.of(context),
      fontLocale: Localizations.maybeLocaleOf(context),
    );
    final cached = _measuredWheels;
    if (cached != null && cached.input == input) return cached.wheels;
    final wheels = _measureWheels(input);
    _measuredWheels = (input: input, wheels: wheels);
    return wheels;
  }

  @override
  Widget build(BuildContext context) {
    final locale = resolveSeedPickerLocale(context, widget.locale);
    final lang = Intl.shortLocale(locale);
    final korean = lang == 'ko';
    final japanese = lang == 'ja';

    final displayed = _displayTime;
    final periodIndex = displayed.hour ~/ 12;
    final hourIndex = displayed.hour % 12; // 12, 1, …, 11
    final minuteIndex = displayed.minute ~/ widget.minuteStep;

    final defaultRootLabel = korean
        ? '시간 선택'
        : japanese
        ? '時刻を選択'
        : 'Select time';
    final defaultPeriodLabel = korean
        ? '오전/오후'
        : japanese
        ? '午前/午後'
        : 'AM/PM';
    final defaultHourLabel = korean
        ? '시'
        : japanese
        ? '時'
        : 'Hour';
    final defaultMinuteLabel = korean
        ? '분'
        : japanese
        ? '分'
        : 'Minute';

    final wheels = _wheelsForLocale(context, locale);
    final periodColumn = TimePickerWheelColumn(
      items: wheels.period.labels,
      semanticsLabel: widget.periodSemanticsLabel ?? defaultPeriodLabel,
      initialIndex: periodIndex,
      id: SeedTimePickerColumnType.period.name,
      valueChangeBehavior: SeedWheelPickerValueChangeBehavior.smooth,
      index: periodIndex,
      width: wheels.period.width,
      onChanged: (idx) {
        final current = _displayTime;
        _selectTime(
          TimeOfDay(hour: current.hour % 12 + 12 * idx, minute: current.minute),
        );
      },
    );

    final hourColumn = TimePickerWheelColumn(
      items: wheels.hour.labels,
      isHour: true,
      semanticsLabel: widget.hourSemanticsLabel ?? defaultHourLabel,
      initialIndex: hourIndex,
      id: SeedTimePickerColumnType.hour.name,
      index: hourIndex,
      looping: true,
      width: wheels.hour.width,
      // React 3.4.0 sets the hour column's item justify-content to flex-end,
      // so one-digit hours share a trailing edge with "10".."12". centerEnd
      // is the inline end, flipping to the left in RTL like the CSS recipe.
      alignment: AlignmentDirectional.centerEnd,
      onStepChanged: (_, stepDelta) {
        final current = _displayTime;
        final hour = (current.hour + stepDelta) % 24;
        _selectTime(TimeOfDay(hour: hour, minute: current.minute));
      },
    );

    final minuteColumn = TimePickerWheelColumn(
      items: wheels.minute.labels,
      semanticsLabel: widget.minuteSemanticsLabel ?? defaultMinuteLabel,
      initialIndex: minuteIndex,
      id: SeedTimePickerColumnType.minute.name,
      index: minuteIndex,
      looping: _minutes.length > 1,
      width: wheels.minute.width,
      onChanged: (idx) {
        _selectTime(TimeOfDay(hour: _displayTime.hour, minute: _minutes[idx]));
      },
    );

    final periodFollowsMinute = !_localesWithLeadingDayPeriod.contains(locale);
    List<T> inLocaleOrder<T>(T period, T hour, T minute) =>
        periodFollowsMinute ? [hour, minute, period] : [period, hour, minute];

    final builder = widget.wheelBuilder;
    if (builder != null) {
      return builder(context, (
        value: displayed,
        columns: List<SeedTimePickerColumn>.unmodifiable(
          inLocaleOrder(
            _renderColumn(SeedTimePickerColumnType.period, periodColumn),
            _renderColumn(SeedTimePickerColumnType.hour, hourColumn),
            _renderColumn(SeedTimePickerColumnType.minute, minuteColumn),
          ),
        ),
        semanticsLabel: widget.semanticsLabel ?? defaultRootLabel,
        height: widget.height,
        enabled: widget.enabled,
        readOnly: widget.readOnly,
      ));
    }

    return SeedWheelPicker(
      height: widget.height,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      semanticsLabel: widget.semanticsLabel ?? defaultRootLabel,
      columns: inLocaleOrder(periodColumn, hourColumn, minuteColumn),
    );
  }

  SeedTimePickerColumn _renderColumn(
    SeedTimePickerColumnType type,
    TimePickerWheelColumn wheel,
  ) {
    // The built-in wheel puts 12 at index zero. Expose 1…12 in hook order.
    final step = widget.minuteStep;
    final values = switch (type) {
      SeedTimePickerColumnType.period => const ['am', 'pm'],
      SeedTimePickerColumnType.hour => [for (var i = 1; i <= 12; i++) '$i'],
      SeedTimePickerColumnType.minute => [
        for (final minute in _minutes) '$minute',
      ],
    };
    int wheelIndex(int i) => wheel.isHour ? (i + 1) % 12 : i;
    return (
      type: type,
      semanticsLabel: wheel.semanticsLabel!,
      options: List<({String value, String label})>.unmodifiable([
        for (var i = 0; i < values.length; i++)
          (value: values[i], label: wheel.semanticValue(wheelIndex(i))),
      ]),
      value: values[wheel.isHour ? (wheel.index! - 1) % 12 : wheel.index!],
      loop: wheel.loop,
      onValueChange: (value, [details]) {
        final index = values.indexOf(value);
        if (index < 0 || !mounted || step != widget.minuteStep) return;
        if (wheel.isHour) {
          final hour = wheelIndex(index);
          wheel.onStepChanged!(
            hour,
            details?.stepDelta ?? hour - _displayTime.hour % 12,
          );
        } else {
          wheel.onChanged!(index);
        }
      },
    );
  }
}
