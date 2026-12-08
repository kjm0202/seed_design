import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart'
    show OrdinalSortKey, SemanticsValidationResult;
import 'package:flutter/services.dart';

import '../../foundations/colors/seed_palette.dart';
import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../foundations/typography/seed_typography.dart';
import '../../theme/seed_theme.dart';
import 'seed_field.dart';

/// Thickness of scale marks along a [SeedSlider].
enum SeedSliderTickWeight {
  /// Subtle tick marks.
  thin,

  /// Emphasized tick marks.
  thick,
}

/// Conditions under which a slider's value indicator appears.
enum SeedValueIndicatorTrigger {
  /// Let the slider determine when to display the indicator.
  auto,

  /// Display the indicator when the control is hovered.
  hover,

  /// Display the indicator while a thumb is being manipulated.
  active,
}

/// Horizontal positioning of a [SeedSliderMarker] label.
enum SeedSliderMarkerAlign {
  /// Align the start of the label with its numeric position.
  start,

  /// Center the label over its numeric position.
  center,

  /// Align the end of the label with its numeric position.
  end,
}

/// Labeled reference mark positioned at a numeric value on a [SeedSlider].
class SeedSliderMarker {
  /// Creates a marker at [value] with the visible [label].
  ///
  /// When [align] is null (the default), the official slider snippet rule
  /// applies: a marker at `min` aligns to its start, one at `max` to its end,
  /// and any other marker is centered.
  const SeedSliderMarker(this.value, this.label, {this.align});

  /// Numeric location of the marker on the slider track.
  final double value;

  /// Text displayed at the marker.
  final String label;

  /// Positioning of [label] relative to [value]; null selects it by value.
  final SeedSliderMarkerAlign? align;

  /// The alignment used on a slider spanning [min]..[max].
  SeedSliderMarkerAlign resolveAlign(double min, double max) =>
      align ??
      (value <= min
          ? SeedSliderMarkerAlign.start
          : value >= max
          ? SeedSliderMarkerAlign.end
          : SeedSliderMarkerAlign.center);
}

/// One or two thumbs using React values/defaultValues and list callbacks.
/// Scalar inputs and callbacks are deprecated; RangeValues inputs remain adapters.
///
/// Values snap to [allowedValues] if supplied, otherwise to [step] (default
/// one) or [divisions]. [min] and [max] bound both thumbs; range mode enforces
/// [minStepsBetweenThumbs]. [onValuesChange] proposes values during interaction,
/// and [onValuesCommit] reports the completed gesture.
class SeedSlider extends StatefulWidget {
  /// Creates a slider with one or two values in the React-compatible list API.
  ///
  /// [values] controls the selection and [defaultValues] seeds local state.
  /// Omitted or empty lists use a single thumb at the snapped midpoint of
  /// [min] and [max]. An empty [values] list still controls the selection.
  /// Two values are displayed in ascending order.
  /// [value], [defaultValue], and [onChanged] are legacy scalar alternatives
  /// and cannot be combined with their list counterparts.
  const SeedSlider({
    super.key,
    List<double>? values,
    List<double>? defaultValues,
    this.onValuesChange,
    this.onValuesCommit,
    this.minStepsBetweenThumbs = 0,
    this.jumpMultiplier = 10,
    @Deprecated('Use values: [value] instead.') this.value,
    @Deprecated('Use defaultValues: [value] instead.') this.defaultValue,
    @Deprecated('Use onValuesChange instead.') this.onChanged,
    this.onChangeStart,
    @Deprecated('Use onValuesCommit instead.') this.onChangeEnd,
    this.min = 0,
    this.max = 100,
    this.divisions,
    this.label,
    this.isBrand = false,
    this.enabled = true,
    this.readOnly = false,
    this.invalid = false,
    this.step,
    this.allowedValues,
    this.ticks = const [],
    this.markers = const [],
    this.tickWeight = SeedSliderTickWeight.thin,
    this.showActiveTrack = true,
    this.hideValueIndicator = false,
    this.valueIndicatorTrigger = SeedValueIndicatorTrigger.auto,
    this.valueFormatter,
    this.semanticsValueFormatter,
    this.thumbSemanticsLabelBuilder,
    this.semanticsLabel,
    this.fieldLabel,
    this.labelWeight = SeedFieldLabelWeight.medium,
    this.indicator,
    this.showRequiredIndicator = false,
    this.description,
    this.errorMessage,
  }) : _values = values,
       _defaultValues = defaultValues,
       assert(minStepsBetweenThumbs >= 0),
       assert(values == null || value == null),
       assert(defaultValues == null || defaultValue == null),
       assert(onValuesChange == null || onChanged == null),
       assert(onValuesCommit == null || onChangeEnd == null),
       assert(min < max),
       assert(step == null || step > 0),
       assert(divisions == null || divisions > 0),
       rangeValues = null,
       defaultRangeValues = null,
       onRangeChanged = null,
       onRangeChangeStart = null,
       onRangeChangeEnd = null,
       _rangeMode = false;

  /// Creates a two-thumb range slider using Flutter [RangeValues] inputs.
  ///
  /// [values] and [defaultValues] are range adapters; [onValuesChange] and
  /// [onValuesCommit] use the React-compatible list callbacks.
  /// Range endpoints are displayed in ascending order.
  /// The [SeedRangeSlider] subclass provides the same range behavior.
  const SeedSlider.range({
    super.key,
    RangeValues? values,
    RangeValues? defaultValues,
    this.onValuesChange,
    this.onValuesCommit,
    @Deprecated('Use onValuesChange instead.')
    ValueChanged<RangeValues>? onChanged,
    ValueChanged<RangeValues>? onChangeStart,
    @Deprecated('Use onValuesCommit instead.')
    ValueChanged<RangeValues>? onChangeEnd,
    this.min = 0,
    this.max = 100,
    this.divisions,
    this.isBrand = false,
    this.enabled = true,
    this.readOnly = false,
    this.invalid = false,
    this.step,
    this.allowedValues,
    this.ticks = const [],
    this.markers = const [],
    this.tickWeight = SeedSliderTickWeight.thin,
    this.showActiveTrack = true,
    this.hideValueIndicator = false,
    this.valueIndicatorTrigger = SeedValueIndicatorTrigger.auto,
    this.valueFormatter,
    this.semanticsValueFormatter,
    this.thumbSemanticsLabelBuilder,
    this.semanticsLabel,
    this.fieldLabel,
    this.labelWeight = SeedFieldLabelWeight.medium,
    this.indicator,
    this.showRequiredIndicator = false,
    this.description,
    this.errorMessage,
    this.minStepsBetweenThumbs = 0,
    this.jumpMultiplier = 10,
  }) : assert(min < max),
       assert(step == null || step > 0),
       assert(divisions == null || divisions > 0),
       assert(minStepsBetweenThumbs >= 0),
       assert(onValuesChange == null || onChanged == null),
       assert(onValuesCommit == null || onChangeEnd == null),
       _values = null,
       _defaultValues = null,
       rangeValues = values,
       defaultRangeValues = defaultValues,
       onRangeChanged = onChanged,
       onRangeChangeStart = onChangeStart,
       onRangeChangeEnd = onChangeEnd,
       value = null,
       defaultValue = null,
       onChanged = null,
       onChangeStart = null,
       onChangeEnd = null,
       label = null,
       _rangeMode = true;

  final List<double>? _values, _defaultValues;

  /// Controlled thumb values. An empty list represents the snapped midpoint.
  List<double>? get values =>
      _values ??
      (rangeValues == null
          ? null
          : List.unmodifiable([rangeValues!.start, rangeValues!.end]));

  /// Initial uncontrolled thumb values. An empty list uses the default midpoint.
  List<double>? get defaultValues =>
      _defaultValues ??
      (defaultRangeValues == null
          ? null
          : List.unmodifiable([
              defaultRangeValues!.start,
              defaultRangeValues!.end,
            ]));

  /// Callbacks for proposed thumb positions and final committed positions.
  ///
  /// Both receive a list of one or two values; commit occurs after a gesture.
  final ValueChanged<List<double>>? onValuesChange, onValuesCommit;

  /// Deprecated controlled scalar thumb position; prefer [values].
  @Deprecated('Use values instead.')
  final double? value;

  /// Deprecated uncontrolled scalar seed; prefer [defaultValues].
  @Deprecated('Use defaultValues instead.')
  final double? defaultValue;

  /// Deprecated range input; prefer [values] or [SeedSlider.range].
  @Deprecated('Use values instead.')
  final RangeValues? rangeValues;

  /// Deprecated range seed; prefer [defaultValues].
  @Deprecated('Use defaultValues instead.')
  final RangeValues? defaultRangeValues;

  /// Legacy scalar change callback; prefer [onValuesChange].
  @Deprecated('Use onValuesChange instead.')
  final ValueChanged<double>? onChanged;

  /// Legacy scalar callback invoked at the start of an interaction.
  final ValueChanged<double>? onChangeStart;

  /// Legacy scalar completion callback; prefer [onValuesCommit].
  @Deprecated('Use onValuesCommit instead.')
  final ValueChanged<double>? onChangeEnd;

  /// Deprecated range change callback; prefer [onValuesChange].
  @Deprecated('Use onValuesChange instead.')
  final ValueChanged<RangeValues>? onRangeChanged;

  /// Legacy callback invoked at the start of a range interaction.
  final ValueChanged<RangeValues>? onRangeChangeStart;

  /// Deprecated range completion callback; prefer [onValuesCommit].
  @Deprecated('Use onValuesCommit instead.')
  final ValueChanged<RangeValues>? onRangeChangeEnd;

  /// Minimum and maximum selectable numeric values (defaults 0 and 100).
  final double min, max;

  /// Flutter-compatible uniform division count, when specified.
  final int? divisions;

  /// Legacy value-indicator label for the scalar slider.
  final String? label;

  /// Respectively: brand color treatment, interactions enabled, read-only
  /// state, invalid styling, active-track visibility, and indicator hiding.
  /// Defaults: false, true, false, false, true, false.
  final bool isBrand,
      enabled,
      readOnly,
      invalid,
      showActiveTrack,
      hideValueIndicator;

  /// Positive, finite step size. Defaults to the interval from [divisions],
  /// or one when [divisions] is absent.
  final double? step;

  /// Explicit selectable values; when present they take precedence over [step].
  final List<double>? allowedValues;

  /// Tick positions drawn on the track (default empty).
  final List<double> ticks;

  /// Labeled marker positions drawn along the track (default empty).
  final List<SeedSliderMarker> markers;

  /// Tick visual weight (default [SeedSliderTickWeight.thin]).
  final SeedSliderTickWeight tickWeight;

  /// When value indicators appear (default [SeedValueIndicatorTrigger.auto]).
  final SeedValueIndicatorTrigger valueIndicatorTrigger;

  /// Converts a numeric thumb value to visible display text.
  final String Function(double)? valueFormatter;

  /// Formats an accessible value for the thumb at the given zero-based index.
  final String Function(double, int)? semanticsValueFormatter;

  /// Returns an accessibility name by thumb index: 0 for a single or start
  /// thumb and 1 for the end thumb, including when the two values are equal.
  ///
  /// A null result falls back to [semanticsLabel], then [fieldLabel].
  /// Accessible values are formatted separately by [semanticsValueFormatter].
  final String? Function(int thumbIndex)? thumbSemanticsLabelBuilder;

  /// Common accessibility name, visible field label, hint, and error text.
  /// A range without [thumbSemanticsLabelBuilder] uses [semanticsLabel] or
  /// [fieldLabel] as the group name. All default to null.
  final String? semanticsLabel, fieldLabel, description, errorMessage;

  /// The official `labelWeight`.
  final SeedFieldLabelWeight labelWeight;

  /// The official `indicator`: text after the field label, such as '선택'.
  final String? indicator;

  /// The official `showRequiredIndicator`: the Field required mark after the
  /// label (default false). Visual/semantic only.
  final bool showRequiredIndicator;

  /// Minimum distance between two thumbs expressed in step units (default 0).
  final int minStepsBetweenThumbs;

  /// Steps moved by PageUp, PageDown and Shift+Arrow keys.
  final int jumpMultiplier;
  final bool _rangeMode;
  bool get _range => _rangeMode || (values ?? defaultValues)?.length == 2;
  @override
  State<SeedSlider> createState() => _SeedSliderState();
}

/// Convenience two-thumb [SeedSlider] using range inputs and callbacks.
///
/// Prefer [SeedSlider.range] or the list-valued [SeedSlider] API for new code.
class SeedRangeSlider extends SeedSlider {
  /// Creates a range slider with the same options as [SeedSlider.range].
  const SeedRangeSlider({
    super.key,
    super.values,
    super.defaultValues,
    super.onValuesChange,
    super.onValuesCommit,
    @Deprecated('Use onValuesChange instead.') super.onChanged,
    super.onChangeStart,
    @Deprecated('Use onValuesCommit instead.') super.onChangeEnd,
    super.min,
    super.max,
    super.divisions,
    super.step,
    super.allowedValues,
    super.ticks,
    super.markers,
    super.tickWeight,
    super.enabled,
    super.readOnly,
    super.invalid,
    super.isBrand,
    super.showActiveTrack,
    super.hideValueIndicator,
    super.valueIndicatorTrigger,
    super.valueFormatter,
    super.semanticsValueFormatter,
    super.thumbSemanticsLabelBuilder,
    super.semanticsLabel,
    super.fieldLabel,
    super.labelWeight,
    super.indicator,
    super.showRequiredIndicator,
    super.description,
    super.errorMessage,
    super.minStepsBetweenThumbs,
    super.jumpMultiplier,
  }) : super.range();
}

class _SeedSliderState extends State<SeedSlider> {
  late double _value = snap(
    widget.defaultValues?.firstOrNull ?? widget.defaultValue ?? _midpoint,
  );
  late RangeValues _range = switch (widget.defaultValues) {
    [final start, final end] => RangeValues(start, end),
    _ => widget.defaultRangeValues ?? RangeValues(widget.min, widget.max),
  };
  int? _pointer;
  List<double>? _pendingPointerValues;
  bool _active = false;
  int? _draggedThumb, _hoveredThumb, _focusedThumb;
  final _sliderFocus = FocusNode(canRequestFocus: false);
  bool _watchingFocus = false;
  List<double> _allowedSnapshot = const [];
  List<double> _allowedInInputOrder = const [];
  List<double> _sortedAllowed = const [];
  late double _step;
  late int _stepDecimals;
  double? _stepDecimalScale;
  int? _stepDivisions;

  @override
  void initState() {
    super.initState();
    _updateStep();
    _updateAllowedValues();
  }

  @override
  void didUpdateWidget(SeedSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    final boundsChanged =
        oldWidget.min != widget.min || oldWidget.max != widget.max;
    if (boundsChanged ||
        oldWidget.step != widget.step ||
        oldWidget.divisions != widget.divisions) {
      _updateStep();
    }
    _updateAllowedValues(boundsChanged: boundsChanged);
  }

  void _updateStep() {
    final span = widget.max - widget.min;
    final divisions = widget.divisions;
    _step =
        widget.step ??
        (divisions != null && divisions > 0 ? span / divisions : 1.0);

    final stepText = _step.toString().split('e');
    final mantissa = stepText.first;
    final point = mantissa.indexOf('.');
    final fractionDigits = point < 0 ? 0 : mantissa.length - point - 1;
    final exponent = stepText.length == 2 ? int.parse(stepText.last) : 0;
    _stepDecimals = math.max(0, fractionDigits - exponent);
    _stepDecimalScale = _stepDecimals > 20 && _stepDecimals <= 308
        ? math.pow(10.0, _stepDecimals).toDouble()
        : null;

    // Bound Material's integer index to the exact range shared with Dart web.
    final count = span / _step;
    _stepDivisions = null;
    if (!count.isFinite || count > 0x1fffffffffffff) return;
    final rounded = count.round();
    if (rounded > 0 && (count - rounded).abs() < 1e-8) {
      _stepDivisions = rounded;
    }
  }

  void _updateAllowedValues({bool boundsChanged = false}) {
    final values = widget.allowedValues ?? const <double>[];
    final valuesChanged = !listEquals(values, _allowedSnapshot);
    if (!valuesChanged && !boundsChanged) return;
    if (valuesChanged) _allowedSnapshot = List.of(values);
    _allowedInInputOrder = _allowedSnapshot
        .where((value) => value >= widget.min && value <= widget.max)
        .toList();
    _sortedAllowed = _allowedInInputOrder.toSet().toList()..sort();
  }

  // Material owns the focus nodes. Its range slider attaches the start
  // detector before the end detector under this dedicated Focus.
  int? get _primaryThumb {
    if (!_sliderFocus.hasFocus) return null;
    var index = 0;
    for (final thumb in _sliderFocus.traversalDescendants) {
      if (thumb.hasPrimaryFocus) return index;
      index++;
    }
    return null;
  }

  void _updateFocusedThumb() {
    final index = _primaryThumb;
    if (index != _focusedThumb) setState(() => _focusedThumb = index);
  }

  void _handleFocusChange(bool hasFocus) {
    if (_watchingFocus == hasFocus) return;
    _watchingFocus = hasFocus;
    final manager = FocusManager.instance;
    if (hasFocus) {
      manager.addEarlyKeyEventHandler(_handleArrowKey);
      manager.addListener(_updateFocusedThumb);
      manager.addHighlightModeListener(_handleHighlightModeChange);
    } else {
      manager.removeEarlyKeyEventHandler(_handleArrowKey);
      manager.removeListener(_updateFocusedThumb);
      manager.removeHighlightModeListener(_handleHighlightModeChange);
    }
    _updateFocusedThumb();
  }

  void _handleHighlightModeChange(FocusHighlightMode _) => setState(() {});

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_handleArrowKey);
    FocusManager.instance.removeListener(_updateFocusedThumb);
    FocusManager.instance.removeHighlightModeListener(
      _handleHighlightModeChange,
    );
    _sliderFocus.dispose();
    super.dispose();
  }

  double get _midpoint {
    final sum = widget.min + widget.max;
    return sum.isFinite ? sum / 2 : widget.min / 2 + widget.max / 2;
  }

  double get value {
    final values = widget.values;
    final selected = values == null
        ? widget.value ?? _value
        : values.firstOrNull ?? snap(_midpoint);
    return selected.clamp(widget.min, widget.max);
  }

  bool get _controlled =>
      widget.rangeValues != null ||
      widget.values != null ||
      widget.value != null;
  List<double> get _displayed {
    if (!widget._range) return [value];
    final endpoints = range;
    return [endpoints.start, endpoints.end];
  }

  bool get _editable => widget.enabled && !widget.readOnly;

  void _beginPointer() {
    if (_pointer == null || _active) return;
    setState(() => _active = true);
  }

  void _endPointer() {
    if (!_active) return;
    final pending = _pendingPointerValues;
    _pendingPointerValues = null;
    setState(() {
      _active = false;
      _draggedThumb = null;
    });
    if (pending != null) {
      _notifyCommit(pending);
    } else {
      _notifyLegacyEnd(_displayed);
    }
  }

  void _releasePointer(PointerEvent event) {
    if (_pointer != event.pointer) return;
    // Let tap/drag recognizers process this event first. A raw cancel may not
    // produce a Material onChangeEnd, but still closes the SEED interaction.
    scheduleMicrotask(() {
      if (!mounted || _pointer != event.pointer) return;
      _pointer = null;
      _endPointer();
    });
  }

  void _notifyCommit(List<double> next) {
    widget.onValuesCommit?.call(List.unmodifiable(next));
    _notifyLegacyEnd(next);
  }

  void _notifyLegacyEnd(List<double> next) {
    if (next.length == 1) {
      widget.onChangeEnd?.call(next.single);
    } else {
      widget.onRangeChangeEnd?.call(RangeValues(next[0], next[1]));
    }
  }

  RangeValues get range {
    final endpoints = switch (widget.values) {
      [final start, final end] => RangeValues(start, end),
      _ => widget.rangeValues ?? _range,
    };
    final start = endpoints.start.clamp(widget.min, widget.max);
    final end = endpoints.end.clamp(widget.min, widget.max);
    return start <= end ? RangeValues(start, end) : RangeValues(end, start);
  }

  String format(double value) =>
      widget.valueFormatter?.call(value) ??
      (value == 0
          ? '0'
          : value == value.roundToDouble()
          ? value.toStringAsFixed(0)
          : value.toString());
  double snap(double value) {
    if (_allowedInInputOrder.isNotEmpty) {
      return _allowedInInputOrder.reduce(
        (a, b) => (a - value).abs() <= (b - value).abs() ? a : b,
      );
    }
    final steps = (value - widget.min) / _step;
    // A double index this large has no fractional precision. Multiplying
    // it back can move an already usable value by one representable number.
    if (!steps.isFinite || steps.abs() >= 0x10000000000000) {
      return value.clamp(widget.min, widget.max);
    }
    final snapped = widget.min + steps.roundToDouble() * _step;
    return _roundToStepPrecision(snapped).clamp(widget.min, widget.max);
  }

  double _roundToStepPrecision(double value) {
    if (_stepDecimals <= 20) {
      return double.parse(value.toStringAsFixed(_stepDecimals));
    }
    final scale = _stepDecimalScale;
    if (scale == null) return value;
    final scaled = value * scale;
    // Scaling above this limit adds floating-point error without exposing
    // another fractional digit to round.
    return scaled.abs() < 0x10000000000000
        ? scaled.roundToDouble() / scale
        : value;
  }

  // Material reports keyboard and accessibility steps as a value change.
  // Preserve an untouched range thumb, and translate continuous-slider
  // increments to React's step or next allowed value.
  double _nextValue(double proposed, double current) {
    if (proposed == current) return current;
    if (_pointer != null) return snap(proposed);
    if (_sortedAllowed.isEmpty) {
      if (_effectiveDivisions != null) return snap(proposed);
      return snap(current + (proposed > current ? _step : -_step));
    }
    return _nextAllowed(current, proposed > current ? 1 : -1);
  }

  double _nextAllowed(double current, int direction) {
    final allowed = _sortedAllowed;
    var low = 0;
    var high = allowed.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (allowed[middle] < current) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    var index = low;
    if (index == allowed.length ||
        (index > 0 &&
            current - allowed[index - 1] <= allowed[index] - current)) {
      index--;
    }
    final nextIndex = index + direction;
    if (nextIndex >= 0 && nextIndex < allowed.length) {
      return allowed[nextIndex];
    }
    return allowed[index];
  }

  // Keep Material's keyboard and accessibility increments in the same units
  // as pointer snapping, rather than its continuous-slider default of 5%.
  int? get _effectiveDivisions =>
      _sortedAllowed.isEmpty ? _stepDivisions : null;

  void change(double v) {
    if (!_editable) return;
    final current = value;
    final next = _nextValue(v, current);
    if (next == current) return;
    final values = [next];
    final pointerChange = _active;
    if (pointerChange) _pendingPointerValues = values;
    _notifyValueChange(next);
    if (!pointerChange) _notifyCommit(values);
  }

  void _notifyValueChange(double next) {
    if (!_controlled) setState(() => _value = next);
    widget.onValuesChange?.call(List.unmodifiable([next]));
    widget.onChanged?.call(next);
  }

  void changeRange(RangeValues v) {
    if (!_editable) return;
    final current = range;
    var start = _nextValue(v.start, current.start),
        end = _nextValue(v.end, current.end);
    if (_sortedAllowed.isEmpty) {
      final gap = _minThumbGap;
      if (end - start < gap) {
        if (v.start != current.start) {
          start = math.max(widget.min, end - gap);
        } else {
          end = math.min(widget.max, start + gap);
        }
      }
    }
    // React's updateValues skips minStepsBetweenThumbs with allowedValues.
    final next = RangeValues(math.min(start, end), math.max(start, end));
    if (next == current) return;
    final values = [next.start, next.end];
    final pointerChange = _active;
    if (pointerChange) {
      _draggedThumb = next.start != current.start ? 0 : 1;
      _pendingPointerValues = values;
    }
    _notifyRangeChange(next);
    if (!pointerChange) _notifyCommit(values);
  }

  void _notifyRangeChange(RangeValues next) {
    if (!_controlled) setState(() => _range = next);
    widget.onValuesChange?.call(List.unmodifiable([next.start, next.end]));
    widget.onRangeChanged?.call(next);
  }

  double get _minThumbGap =>
      _sortedAllowed.isEmpty ? widget.minStepsBetweenThumbs * _step : 0.0;

  double _jump(double current, int direction) {
    if (_sortedAllowed.isEmpty) {
      return snap(current + _step * widget.jumpMultiplier * direction);
    }
    var next = current;
    for (var i = 0; i < widget.jumpMultiplier; i++) {
      next = _nextAllowed(next, direction);
    }
    return next;
  }

  void _moveThumb(
    double Function(double current) target, {
    required int thumb,
  }) {
    if (widget._range) {
      final current = range;
      final next = target(thumb == 0 ? current.start : current.end);
      final updated = thumb == 0
          ? RangeValues(next, current.end)
          : RangeValues(current.start, next);
      if (updated == current || updated.end - updated.start < _minThumbGap) {
        return;
      }
      _notifyRangeChange(updated);
      _notifyCommit([updated.start, updated.end]);
      return;
    }
    final current = value;
    final next = target(current);
    if (next == current) return;
    _notifyValueChange(next);
    _notifyCommit([next]);
  }

  String _formatSemantics(double value, int index) =>
      widget.semanticsValueFormatter?.call(value, index) ?? format(value);

  String? get _semanticsName => widget.semanticsLabel ?? widget.fieldLabel;

  String? _thumbName(int index) =>
      widget.thumbSemanticsLabelBuilder?.call(index) ?? _semanticsName;

  SemanticsValidationResult get _validationResult =>
      widget.invalid || widget.errorMessage != null
      ? SemanticsValidationResult.invalid
      : SemanticsValidationResult.none;

  double _neighbor(double value, int direction) => _sortedAllowed.isEmpty
      ? snap(value + direction * _step)
      : _nextAllowed(value, direction);

  double _thumbNeighbor(
    double value,
    RangeValues? current,
    int index,
    int direction,
  ) {
    final next = _neighbor(value, direction);
    if (current == null) return next;
    final distance = index == 0 ? current.end - next : next - current.start;
    return distance < _minThumbGap ? value : next;
  }

  void _adjustSemantics(int index, int direction) {
    if (!_editable) return;
    final endpoints = widget._range ? range : null;
    _moveThumb(
      (current) => _thumbNeighbor(current, endpoints, index, direction),
      thumb: index,
    );
  }

  // Material's thumb semantics have no per-thumb naming or indexed formatting.
  // Keep its rendering and focus nodes.
  Widget _thumbSemantics(
    int index,
    double value,
    double center,
    double width,
    RangeValues? endpoints,
  ) {
    final isRange = endpoints != null;
    final editable = _editable;
    final label = isRange && widget.thumbSemanticsLabelBuilder == null
        ? null
        : _thumbName(index);
    final hitWidth = math.min(width, kMinInteractiveDimension);
    return Positioned(
      left: (center - hitWidth / 2).clamp(0.0, width - hitWidth),
      width: hitWidth,
      top: 0,
      bottom: 0,
      child: Semantics(
        container: true,
        slider: true,
        focusable: widget.enabled,
        focused: widget.enabled ? _focusedThumb == index : null,
        enabled: widget.enabled,
        readOnly: widget.readOnly,
        label: isRange ? label : label ?? widget.label ?? format(value),
        validationResult: isRange
            ? SemanticsValidationResult.none
            : _validationResult,
        sortKey: OrdinalSortKey(index.toDouble()),
        value: _formatSemantics(value, index),
        increasedValue: editable
            ? _formatSemantics(
                _thumbNeighbor(value, endpoints, index, 1),
                index,
              )
            : null,
        decreasedValue: editable
            ? _formatSemantics(
                _thumbNeighbor(value, endpoints, index, -1),
                index,
              )
            : null,
        onIncrease: editable ? () => _adjustSemantics(index, 1) : null,
        onDecrease: editable ? () => _adjustSemantics(index, -1) : null,
        onFocus: widget.enabled && !isRange
            ? () =>
                  _sliderFocus.traversalDescendants.firstOrNull?.requestFocus()
            : null,
      ),
    );
  }

  // The focused Material slider has its own shortcuts inside this Focus.
  // Handle arrows before those shortcuts apply Material's RTL direction.
  KeyEventResult _handleArrowKey(KeyEvent event) {
    final thumb = _primaryThumb;
    if (thumb == null ||
        !_editable ||
        (event is! KeyDownEvent && event is! KeyRepeatEvent)) {
      return KeyEventResult.ignored;
    }
    final direction = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.arrowRight => 1,
      LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.arrowLeft => -1,
      _ => 0,
    };
    final keyboard = HardwareKeyboard.instance;
    if (direction == 0 ||
        keyboard.isAltPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final context = _sliderFocus.context!;
    final jump = keyboard.isShiftPressed;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final vertical =
        event.logicalKey == LogicalKeyboardKey.arrowUp ||
        event.logicalKey == LogicalKeyboardKey.arrowDown;
    if (!jump &&
        (!rtl ||
            !vertical ||
            MediaQuery.navigationModeOf(context) ==
                NavigationMode.directional)) {
      return KeyEventResult.ignored;
    }
    final delta = rtl ? -direction : direction;
    _moveThumb(
      (current) => jump ? _jump(current, delta) : _neighbor(current, delta),
      thumb: thumb,
    );
    return KeyEventResult.handled;
  }

  KeyEventResult _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (!widget.enabled || widget.readOnly) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final allowed = _sortedAllowed;
    final focusedThumb = _primaryThumb ?? 0;
    if (key == LogicalKeyboardKey.home) {
      _moveThumb((_) => allowed.isEmpty ? widget.min : allowed.first, thumb: 0);
    } else if (key == LogicalKeyboardKey.end) {
      _moveThumb(
        (_) => allowed.isEmpty ? widget.max : allowed.last,
        thumb: widget._range ? 1 : 0,
      );
    } else if (key == LogicalKeyboardKey.pageUp) {
      _moveThumb((current) => _jump(current, 1), thumb: focusedThumb);
    } else if (key == LogicalKeyboardKey.pageDown) {
      _moveThumb((current) => _jump(current, -1), thumb: focusedThumb);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    // List.length cannot be evaluated by a const constructor.
    assert((widget._values?.length ?? 0) <= 2);
    assert((widget._defaultValues?.length ?? 0) <= 2);
    final isRange = widget._range;
    final hasThumbLabels = widget.thumbSemanticsLabelBuilder != null;
    final customSemantics =
        widget.readOnly ||
        _sortedAllowed.isNotEmpty ||
        (isRange && (hasThumbLabels || widget.semanticsValueFormatter != null));
    final singleThumbName = isRange ? null : _thumbName(0);
    final colors = context.seedColor;
    final activeRange = widget.isBrand
        ? colors.bg.brandSolid
        : colors.fg.neutral;
    final activeThumb = widget.isBrand
        ? colors.bg.brandSolid
        : colors.bg.neutralSolid;
    final inactive = colors.isDark
        ? SeedPalette.gray400Dark
        : SeedPalette.gray400Light;
    // React shows one indicator: the keyboard-focused or dragged thumb, or the
    // hovered thumb unless the trigger is limited to active.
    final keyboardThumb =
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional
        ? _focusedThumb
        : null;
    final indicatorThumb = !widget.enabled || widget.hideValueIndicator
        ? null
        : _active
        ? _draggedThumb ?? _focusedThumb ?? 0
        : keyboardThumb ??
              (widget.valueIndicatorTrigger == SeedValueIndicatorTrigger.active
                  ? null
                  : _hoveredThumb);
    Widget control = LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final rtl = Directionality.of(context) == TextDirection.rtl;
        double fraction(double value) {
          final f = ((value - widget.min) / (widget.max - widget.min)).clamp(
            0.0,
            1.0,
          );
          return rtl ? 1 - f : f;
        }

        double thumbCenter(double value) =>
            _thumbInset + fraction(value) * (width - _thumbInset * 2);

        final endpoints = isRange ? range : null;
        final values = endpoints == null
            ? [value]
            : [endpoints.start, endpoints.end];
        final slider = endpoints != null
            ? RangeSlider(
                values: endpoints,
                min: widget.min,
                max: widget.max,
                divisions: _effectiveDivisions,
                labels: RangeLabels(
                  format(endpoints.start),
                  format(endpoints.end),
                ),
                semanticFormatterCallback: format,
                onChanged: widget.enabled ? changeRange : null,
                onChangeStart: _editable
                    ? (v) {
                        _beginPointer();
                        widget.onRangeChangeStart?.call(v);
                      }
                    : null,
                onChangeEnd: (_) => _endPointer(),
              )
            : Slider(
                value: values.single,
                min: widget.min,
                max: widget.max,
                divisions: _effectiveDivisions,
                // The native slider exposes this label on its adjustable node.
                // The visible indicator below uses the original display label.
                label: singleThumbName ?? widget.label ?? format(values.single),
                semanticFormatterCallback: (v) => _formatSemantics(v, 0),
                onChanged: widget.enabled ? change : null,
                onChangeStart: _editable
                    ? (v) {
                        _beginPointer();
                        widget.onChangeStart?.call(snap(v));
                      }
                    : null,
                onChangeEnd: (_) => _endPointer(),
              );
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MouseRegion(
              onHover: (event) {
                final hovered = values.indexWhere(
                  (v) =>
                      (event.localPosition.dx - thumbCenter(v)).abs() <=
                      _thumbInset,
                );
                final thumb = hovered < 0 ? null : hovered;
                if (thumb != _hoveredThumb) {
                  setState(() => _hoveredThumb = thumb);
                }
              },
              onExit: (_) {
                if (_hoveredThumb != null) {
                  setState(() => _hoveredThumb = null);
                }
              },
              child: Focus(
                focusNode: _sliderFocus,
                canRequestFocus: false,
                includeSemantics: false,
                onFocusChange: _handleFocusChange,
                onKeyEvent: (_, event) => _handleKey(event),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Listener(
                      onPointerDown: (event) {
                        if (_editable) _pointer ??= event.pointer;
                      },
                      onPointerUp: _releasePointer,
                      onPointerCancel: _releasePointer,
                      child: SizedBox(
                        height: _controlHeight,
                        child: ExcludeSemantics(
                          excluding: customSemantics,
                          child: slider,
                        ),
                      ),
                    ),
                    if (customSemantics)
                      for (var i = 0; i < values.length; i++)
                        _thumbSemantics(
                          i,
                          values[i],
                          thumbCenter(values[i]),
                          width,
                          endpoints,
                        ),
                    if (widget.ticks.isNotEmpty)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _SeedSliderTicks(
                              widget.ticks.map(fraction).toList(),
                              colors.fg.onNeutralSolid,
                              widget.tickWeight == SeedSliderTickWeight.thick
                                  ? 4
                                  : 1,
                            ),
                          ),
                        ),
                      ),
                    for (var i = 0; i < values.length; i++)
                      _SeedSliderValueIndicator(
                        label: widget.label ?? format(values[i]),
                        thumbCenter: thumbCenter(values[i]),
                        trackWidth: width,
                        shown: i == indicatorThumb,
                      ),
                  ],
                ),
              ),
            ),
            if (widget.markers.isNotEmpty)
              SizedBox(
                height:
                    MediaQuery.textScalerOf(context).scale(
                      context.seedTypography.t3Regular.fontSize ??
                          SeedFontSize.t3,
                    ) *
                    (context.seedTypography.t3Regular.height ??
                        SeedLineHeight.t3 / SeedFontSize.t3),
                child: ExcludeSemantics(
                  child: Stack(
                    children: [
                      for (final marker in widget.markers)
                        Positioned(
                          // React pins the end markers to the track's edges.
                          left: marker.value <= widget.min
                              ? (rtl ? width : 0)
                              : marker.value >= widget.max
                              ? (rtl ? 0 : width)
                              : thumbCenter(marker.value),
                          top: 0,
                          bottom: 0,
                          child: FractionalTranslation(
                            translation: Offset(switch (marker.resolveAlign(
                              widget.min,
                              widget.max,
                            )) {
                              SeedSliderMarkerAlign.start => rtl ? -1 : 0,
                              SeedSliderMarkerAlign.center => -0.5,
                              SeedSliderMarkerAlign.end => rtl ? 0 : -1,
                            }, 0),
                            child: Center(
                              child: Text(
                                marker.label,
                                textAlign: switch (marker.resolveAlign(
                                  widget.min,
                                  widget.max,
                                )) {
                                  SeedSliderMarkerAlign.start =>
                                    TextAlign.start,
                                  SeedSliderMarkerAlign.center =>
                                    TextAlign.center,
                                  SeedSliderMarkerAlign.end => TextAlign.end,
                                },
                                style: context.seedTypography.t3Regular
                                    .copyWith(
                                      color: widget.enabled
                                          ? colors.fg.neutralMuted
                                          : colors.fg.disabled,
                                    ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
    final name = isRange && !hasThumbLabels ? _semanticsName : null;
    control = Semantics(
      label: name,
      readOnly: widget.readOnly,
      validationResult: customSemantics && !isRange
          ? SemanticsValidationResult.none
          : _validationResult,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: _active ? 1.2 : 1.0),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : SeedDuration.d3,
        curve: SeedCurves.easing,
        builder: (context, thumbScale, child) => SliderTheme(
          data: SliderThemeData(
            trackHeight: 4,
            activeTrackColor: widget.showActiveTrack ? activeRange : inactive,
            inactiveTrackColor: inactive,
            disabledActiveTrackColor: widget.showActiveTrack
                ? colors.fg.disabled
                : colors.bg.disabled,
            disabledInactiveTrackColor: colors.bg.disabled,
            disabledThumbColor: colors.fg.disabled,
            thumbColor: activeThumb,
            overlayShape: SliderComponentShape.noOverlay,
            trackShape: const _SeedSliderTrackShape(),
            rangeTrackShape: const _SeedRangeSliderTrackShape(),
            thumbShape: _SeedSliderThumbShape(thumbScale),
            rangeThumbShape: _SeedRangeSliderThumbShape(thumbScale),
            tickMarkShape: widget.divisions == null
                ? const _SeedNoTickMarkShape()
                : const RoundSliderTickMarkShape(tickMarkRadius: 2),
            // RangeSlider reads its own tick shape. Without this, a stepped
            // range (e.g. step: 50000) shows Material's default step dots,
            // which the official slider never draws.
            rangeTickMarkShape: widget.divisions == null
                ? const _SeedNoTickMarkShape()
                : const RoundRangeSliderTickMarkShape(tickMarkRadius: 2),
            activeTickMarkColor: colors.fg.onNeutralSolid,
            inactiveTickMarkColor: colors.fg.onNeutralSolid,
            showValueIndicator: ShowValueIndicator.never,
          ),
          child: child!,
        ),
        child: control,
      ),
    );
    // A single thumb is one role="slider" named by its label, like the
    // official <input type="range" aria-labelledby>.
    if (!isRange && !customSemantics && singleThumbName != null) {
      control = MergeSemantics(child: control);
    }
    // Error text changes the field footer while the slider keeps its gesture.
    return SeedField(
      label: widget.fieldLabel,
      labelWeight: widget.labelWeight,
      indicatorText: widget.indicator,
      required: widget.showRequiredIndicator,
      helperText: widget.description,
      errorMessage: widget.errorMessage,
      isInvalid: widget.invalid,
      child: control,
    );
  }
}

/// Half of the official 20px thumb, which stays inside the full-width track.
const double _thumbInset = 10;
const double _controlHeight = 26;

Rect _sliderThumbTravel(RenderBox parentBox, Offset offset, double height) =>
    Rect.fromLTWH(
      offset.dx + _thumbInset,
      offset.dy + (parentBox.size.height - height) / 2,
      math.max(0, parentBox.size.width - _thumbInset * 2),
      height,
    );

void _paintSliderTrack(
  PaintingContext context,
  Rect travel,
  SliderThemeData theme,
  Animation<double> enableAnimation,
  double activeStart,
  double activeEnd,
) {
  final inactive = ColorTween(
    begin: theme.disabledInactiveTrackColor,
    end: theme.inactiveTrackColor,
  ).evaluate(enableAnimation)!;
  final active = ColorTween(
    begin: theme.disabledActiveTrackColor,
    end: theme.activeTrackColor,
  ).evaluate(enableAnimation)!;
  final radius = Radius.circular(travel.height / 2);
  final track = Rect.fromLTRB(
    travel.left - _thumbInset,
    travel.top,
    travel.right + _thumbInset,
    travel.bottom,
  );
  context.canvas.drawRRect(
    RRect.fromRectAndRadius(track, radius),
    Paint()..color = inactive,
  );
  context.canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTRB(activeStart, track.top, activeEnd, track.bottom),
      radius,
    ),
    Paint()..color = active,
  );
}

class _SeedSliderTrackShape extends SliderTrackShape {
  const _SeedSliderTrackShape();

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) => _sliderThumbTravel(parentBox, offset, sliderTheme.trackHeight!);

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isEnabled = false,
    bool isDiscrete = false,
    required TextDirection textDirection,
  }) {
    final travel = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
    );
    final ltr = textDirection == TextDirection.ltr;
    _paintSliderTrack(
      context,
      travel,
      sliderTheme,
      enableAnimation,
      ltr ? travel.left - _thumbInset : thumbCenter.dx,
      ltr ? thumbCenter.dx : travel.right + _thumbInset,
    );
  }
}

class _SeedRangeSliderTrackShape extends RangeSliderTrackShape {
  const _SeedRangeSliderTrackShape();

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) => _sliderThumbTravel(parentBox, offset, sliderTheme.trackHeight!);

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset startThumbCenter,
    required Offset endThumbCenter,
    bool isEnabled = false,
    bool isDiscrete = false,
    required TextDirection textDirection,
  }) {
    _paintSliderTrack(
      context,
      getPreferredRect(
        parentBox: parentBox,
        offset: offset,
        sliderTheme: sliderTheme,
      ),
      sliderTheme,
      enableAnimation,
      math.min(startThumbCenter.dx, endThumbCenter.dx),
      math.max(startThumbCenter.dx, endThumbCenter.dx),
    );
  }
}

class _SeedSliderThumbShape extends SliderComponentShape {
  const _SeedSliderThumbShape(this.scale);
  final double scale;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.square(_thumbInset * 2);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    context.canvas.drawCircle(
      center,
      _thumbInset * scale,
      Paint()
        ..color = ColorTween(
          begin: sliderTheme.disabledThumbColor,
          end: sliderTheme.thumbColor,
        ).evaluate(enableAnimation)!,
    );
  }
}

class _SeedRangeSliderThumbShape extends RangeSliderThumbShape {
  const _SeedRangeSliderThumbShape(this.scale);
  final double scale;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.square(_thumbInset * 2);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    bool isDiscrete = false,
    bool isEnabled = false,
    bool isOnTop = false,
    TextDirection textDirection = TextDirection.ltr,
    required SliderThemeData sliderTheme,
    Thumb thumb = Thumb.start,
    bool isPressed = false,
  }) {
    context.canvas.drawCircle(
      center,
      _thumbInset * (isPressed ? scale : 1),
      Paint()
        ..color = ColorTween(
          begin: sliderTheme.disabledThumbColor,
          end: sliderTheme.thumbColor,
        ).evaluate(enableAnimation)!,
    );
  }
}

/// The official value bubble: it enters at 0.9 scale, exits by fading in place,
/// stays within the track, and points its arrow at the thumb.
class _SeedSliderValueIndicator extends StatefulWidget {
  const _SeedSliderValueIndicator({
    required this.label,
    required this.thumbCenter,
    required this.trackWidth,
    required this.shown,
  });
  final String label;
  final double thumbCenter, trackWidth;
  final bool shown;

  @override
  State<_SeedSliderValueIndicator> createState() =>
      _SeedSliderValueIndicatorState();
}

class _SeedSliderValueIndicatorState extends State<_SeedSliderValueIndicator>
    with SingleTickerProviderStateMixin {
  (String, TextStyle, TextDirection, TextScaler)? _measuredLabel;
  double _labelWidth = 0;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: SeedDuration.d4,
    value: widget.shown ? 1 : 0,
  );

  @override
  void didUpdateWidget(_SeedSliderValueIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shown == oldWidget.shown) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = widget.shown ? 1 : 0;
    } else if (widget.shown) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.shown && _controller.isDismissed) {
      return const SizedBox.shrink();
    }

    final colors = context.seedColor;
    final style = context.seedTypography.t3Medium.copyWith(
      color: colors.fg.onNeutralSolid,
    );
    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final label = (widget.label, style, direction, scaler);
    if (label != _measuredLabel) {
      final painter = TextPainter(
        text: TextSpan(text: widget.label, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      _labelWidth = math.max(24.0, painter.width + 16);
      _measuredLabel = label;
      painter.dispose();
    }
    final labelWidth = _labelWidth;
    final left = (widget.thumbCenter - labelWidth / 2)
        .clamp(0.0, math.max(0.0, widget.trackWidth - labelWidth))
        .toDouble();
    const arrowSize = Size(SeedDimension.x2, SeedDimension.x1_5);
    return Positioned(
      left: left,
      // The label grows upward from the thumb, with the arrow inside the gap.
      bottom:
          _controlHeight / 2 +
          _thumbInset +
          SeedDimension.x3 -
          arrowSize.height,
      child: ExcludeSemantics(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              if (_controller.value == 0) return const SizedBox.shrink();
              final entering = _controller.status != AnimationStatus.reverse;
              return Opacity(
                opacity: _controller.value,
                child: Transform.scale(
                  scale: entering
                      ? 0.9 +
                            0.1 * SeedCurves.enter.transform(_controller.value)
                      : 1,
                  child: child,
                ),
              );
            },
            child: SizedBox(
              width: labelWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.bg.neutralSolid,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: SizedBox(
                        width: labelWidth - 16,
                        child: Text(
                          widget.label,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          softWrap: false,
                          style: style,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: math.max(0, widget.thumbCenter - left - 4),
                    ),
                    child: CustomPaint(
                      size: arrowSize,
                      painter: _SeedSliderIndicatorArrow(
                        colors.bg.neutralSolid,
                      ),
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

class _SeedSliderIndicatorArrow extends CustomPainter {
  const _SeedSliderIndicatorArrow(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    const tipRadius = 2.0;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2 + tipRadius, size.height - tipRadius)
      ..quadraticBezierTo(
        size.width / 2,
        size.height,
        size.width / 2 - tipRadius,
        size.height - tipRadius,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SeedSliderIndicatorArrow oldDelegate) =>
      color != oldDelegate.color;
}

class _SeedSliderTicks extends CustomPainter {
  _SeedSliderTicks(this.positions, this.color, this.width);
  final List<double> positions;
  final Color color;
  final double width;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    for (final f in positions) {
      final x = _thumbInset + f * (size.width - _thumbInset * 2);
      canvas.drawLine(
        Offset(x, size.height / 2 - 3),
        Offset(x, size.height / 2 + 3),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SeedSliderTicks oldDelegate) =>
      positions != oldDelegate.positions ||
      color != oldDelegate.color ||
      width != oldDelegate.width;
}

class _SeedNoTickMarkShape extends SliderTickMarkShape
    implements RangeSliderTickMarkShape {
  const _SeedNoTickMarkShape();

  // A positive width lets Material skip its tick loop for dense steps. The
  // thumb is wider, so this does not affect the slider's preferred size.
  @override
  Size getPreferredSize({
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
  }) => const Size(_thumbInset, 0);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    Offset? thumbCenter,
    Offset? startThumbCenter,
    Offset? endThumbCenter,
    bool isEnabled = false,
    required TextDirection textDirection,
  }) {}
}
