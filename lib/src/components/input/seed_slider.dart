import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb, listEquals;
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kPrimaryMouseButton, kTouchSlop;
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
/// Explicit list values are displayed as supplied within the slider bounds.
/// Interactions snap to [allowedValues] if supplied, otherwise to [step] (default
/// one) or [divisions]. [min] and [max] bound both thumbs. Range mode enforces
/// [minStepsBetweenThumbs] unless using [allowedValues]. [onValuesChange] proposes values during interaction,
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
    this.getValueIndicatorLabel,
    this.valueIndicatorBuilder,
    this.tipRadius = 2,
    this.dragStartDelayInMilliseconds = 150,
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
    this.getValueIndicatorLabel,
    this.valueIndicatorBuilder,
    this.tipRadius = 2,
    this.dragStartDelayInMilliseconds = 150,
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
  /// Both receive immutable lists of one or two values. Drags commit on
  /// release or cancellation. Keyboard adjustments and quick track clicks
  /// commit immediately, before the change callback, as in React.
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

  /// Display text, including explicit line breaks, for an individual thumb.
  /// Takes precedence over [label] and [valueFormatter] in the bubble only.
  final String Function(double value, int thumbIndex)? getValueIndicatorLabel;

  /// Builds the visible bubble content instead of [getValueIndicatorLabel].
  ///
  /// Use non-interactive content that sizes itself vertically. Width is limited
  /// to the track minus padding. The bubble is excluded from focus and semantics.
  /// Use [semanticsValueFormatter] to announce the value independently.
  final Widget Function(BuildContext context, double value, int thumbIndex)?
  valueIndicatorBuilder;

  /// Radius of the value indicator arrow tip in logical pixels.
  ///
  /// Defaults to 2. Use 0 for a sharp tip.
  final double tipRadius;

  /// Delay before holding the track starts dragging. Movement starts it
  /// immediately, except for touch jitter inside a vertical scrollable.
  final int dragStartDelayInMilliseconds;

  /// Formats an accessible value for the thumb at the given zero-based index.
  final String Function(double, int)? semanticsValueFormatter;

  /// Returns an accessibility name by thumb index: 0 for a single or start
  /// thumb and 1 for the end thumb, including when the two values are equal.
  ///
  /// A null result falls back to [semanticsLabel], then [fieldLabel].
  /// Accessible values are formatted separately by [semanticsValueFormatter].
  final String? Function(int thumbIndex)? thumbSemanticsLabelBuilder;

  /// Common accessibility name, visible field label, hint, and error text.
  /// The error replaces the hint only when [invalid] is true.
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
    super.getValueIndicatorLabel,
    super.valueIndicatorBuilder,
    super.tipRadius,
    super.dragStartDelayInMilliseconds,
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
  late double _value =
      widget.defaultValues?.firstOrNull ??
      snap(widget.defaultValue ?? _midpoint);
  late RangeValues _range = switch (widget.defaultValues) {
    [final start, final end] => RangeValues(start, end),
    _ => widget.defaultRangeValues ?? RangeValues(widget.min, widget.max),
  };
  int? _pointer;
  bool _pointerRange = false;
  Timer? _dragTimer;
  Offset? _touchOrigin;
  double? _trackPress;
  bool _pointerFocus = false;
  List<double>? _pendingPointerValues;
  bool _active = false;
  int? _draggedThumb, _hoveredThumb, _focusedThumb;
  final _sliderFocus = FocusNode(canRequestFocus: false);
  bool _watchingFocus = false;
  List<double> _allowedSnapshot = const [];
  List<double> _allowedInInputOrder = const [];
  List<double> _sortedAllowed = const [];
  late double _step;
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
    if (!widget.enabled) {
      _hoveredThumb = null;
      _pointerFocus = false;
    }
    // Both widgets may reference the same list mutated by the parent.
    final modeChanged = _pointer != null && _pointerRange != widget._range;
    if (!_editable || modeChanged) {
      _dragTimer?.cancel();
      _trackPress = null;
      if (modeChanged) {
        _touchOrigin = null;
        _pointer = null;
        _active = false;
        _draggedThumb = null;
        _pendingPointerValues = null;
      }
    }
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
    final fractionDigits = point < 0 || mantissa.endsWith('.0')
        ? 0
        : mantissa.length - point - 1;
    final exponent = stepText.length == 2 ? int.parse(stepText.last) : 0;
    final decimals = math.max(0, fractionDigits - exponent);
    _stepDecimalScale = decimals <= 308
        ? math.pow(10.0, decimals).toDouble()
        : null;

    // Bound Material's integer index to the exact range shared with Dart web.
    const maxDivisions = 0x1fffffffffffff;
    _stepDivisions = null;
    if (!_step.isFinite || _step <= 0) return;
    if (widget.step == null && divisions != null) {
      // Reconstructing the count from a rounded step can lose an interval.
      if (divisions > 0 && divisions <= maxDivisions) {
        _stepDivisions = divisions;
      }
      return;
    }
    final count = span / _step;
    if (!count.isFinite || count > maxDivisions) return;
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

  int? get _keyboardThumb =>
      widget.enabled &&
          !_pointerFocus &&
          FocusManager.instance.highlightMode == FocusHighlightMode.traditional
      ? _focusedThumb
      : null;

  void _updateFocusedThumb() {
    final index = _primaryThumb;
    if (index == _focusedThumb) return;
    setState(() => _focusedThumb = index);
    if (!widget._range || _pointer != null || _keyboardThumb == null) return;

    // RangeSlider's focus nodes have zero size at the top of the track.
    // Reveal the whole track, including the focus ring's 1dp overhang.
    final track = _sliderFocus.context?.findRenderObject();
    if (track is RenderBox && track.attached && track.hasSize) {
      track.showOnScreen(rect: track.paintBounds.inflate(1));
    }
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
      _pointerFocus = false;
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
    _dragTimer?.cancel();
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

  void _focusThumb(int index) {
    _sliderFocus.traversalDescendants.skip(index).firstOrNull?.requestFocus();
  }

  void _startPointer(PointerDownEvent event, double requested, int? hit) {
    if (!widget.enabled ||
        _pointer != null ||
        event.buttons != kPrimaryMouseButton) {
      return;
    }
    final index =
        widget._range &&
            (requested - range.end).abs() < (requested - range.start).abs()
        ? 1
        : 0;
    setState(() {
      _pointerFocus = true;
      _hoveredThumb = event.kind == PointerDeviceKind.mouse ? hit : null;
    });
    _focusThumb(index);
    if (!_editable) return;
    _pointer = event.pointer;
    _pointerRange = widget._range;
    _touchOrigin = event.kind == PointerDeviceKind.touch
        ? event.position
        : null;
    _draggedThumb = index;
    if (widget._range) {
      widget.onRangeChangeStart?.call(range);
    } else {
      widget.onChangeStart?.call(value);
    }
    if (hit != null) {
      _active = true;
      return;
    }
    _trackPress = requested;
    _dragTimer = Timer(
      Duration(milliseconds: widget.dragStartDelayInMilliseconds),
      () {
        if (!mounted || _trackPress == null || !_editable) return;
        _dragTo(requested);
      },
    );
  }

  void _movePointer(PointerMoveEvent event, double requested) {
    if (_pointer != event.pointer || !_editable) return;
    // The root listener also sees gestures won by a vertical scrollable.
    // Do not convert that scroll into a track click or a thumb move.
    final origin = _touchOrigin;
    if (origin != null) {
      final delta = event.position - origin;
      final slop =
          MediaQuery.gestureSettingsOf(context).touchSlop ?? kTouchSlop;
      if (delta.dy.abs() > delta.dx.abs()) {
        if (delta.dy.abs() > slop) {
          _trackPress = null;
          _releasePointer(event);
        }
        return;
      }
      if (delta.dx.abs() <= slop &&
          Scrollable.maybeOf(context, axis: Axis.vertical) != null) {
        return;
      }
      // A track hold can propose a value before either axis wins.
      _touchOrigin = null;
    }
    _dragTo(requested);
  }

  void _dragTo(double requested) {
    _dragTimer?.cancel();
    _trackPress = null;
    if (!_active) setState(() => _active = true);
    _moveThumb((_) => snap(requested), thumb: _draggedThumb!, pointer: true);
  }

  void _releasePointer(PointerEvent event) {
    if (_pointer != event.pointer) return;
    _dragTimer?.cancel();
    final press = _trackPress;
    if (press != null && event is PointerUpEvent && _editable) {
      _moveThumb((_) => snap(press), thumb: _draggedThumb!, pointer: true);
    }
    final pending = _pendingPointerValues;
    _pendingPointerValues = null;
    setState(() {
      _pointer = null;
      _trackPress = null;
      _active = false;
      _draggedThumb = null;
    });
    if (_pointerRange != widget._range) return;
    if (pending != null && press == null) {
      _notifyCommit(pending);
    } else {
      _notifyLegacyEnd(pending ?? _displayed);
    }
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
    final snapped = widget.min + _roundNearest(steps) * _step;
    return _roundToStepPrecision(snapped).clamp(widget.min, widget.max);
  }

  // JavaScript Math.round resolves halfway cases towards positive infinity.
  double _roundNearest(double value) {
    final floor = value.floorToDouble();
    return value - floor < .5 ? floor : floor + 1;
  }

  double _roundToStepPrecision(double value) {
    final scale = _stepDecimalScale;
    if (scale == null) return value;
    final scaled = value * scale;
    // Scaling above this limit adds floating-point error without exposing
    // another fractional digit to round.
    return scaled.abs() < 0x10000000000000
        ? _roundNearest(scaled) / scale
        : value;
  }

  // Material reports accessibility steps as a value change.
  // Preserve an untouched range thumb, and translate continuous-slider
  // increments to React's step or next allowed value.
  double _nextValue(double proposed, double current) {
    if (proposed == current) return current;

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
      _sortedAllowed.isEmpty &&
          _stepDivisions != null &&
          _displayed.every((v) => snap(v) == v)
      ? _stepDivisions
      : null;

  void change(double v) {
    if (!_editable) return;
    _moveThumb((old) => _nextValue(v, old), thumb: 0, semantics: true);
  }

  void _notifyValueChange(double next) {
    if (!_controlled) setState(() => _value = next);
    widget.onValuesChange?.call(List.unmodifiable([next]));
    widget.onChanged?.call(next);
  }

  void changeRange(RangeValues v) {
    if (!_editable) return;
    final current = range;
    final index = v.start != current.start ? 0 : 1;
    _moveThumb(
      (old) => _nextValue(index == 0 ? v.start : v.end, old),
      thumb: index,
      semantics: true,
    );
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
      final previous = next;
      next = _nextAllowed(next, direction);
      if (previous == next) break;
    }
    return next;
  }

  void _moveThumb(
    double Function(double current) target, {
    required int thumb,
    bool pointer = false,
    bool semantics = false,
  }) {
    if (pointer && _pointerRange != widget._range) return;
    final values = _displayed;
    final next = target(values[thumb]);
    if (next == values[thumb]) return;
    values[thumb] = next;
    if (values.length == 2) {
      values.sort();
      if (values.last - values.first < _minThumbGap) return;
    }
    // React resolves ties to the first thumb after sorting, and focuses
    // the moved thumb so subsequent keyboard or drag events follow it.
    final index = values.indexOf(next);
    if (pointer) {
      if (_draggedThumb != index) setState(() => _draggedThumb = index);
      _pendingPointerValues = values;
    } else if (!semantics) {
      _pendingPointerValues = null;
    }
    // Immediate React commits run inside the state updater, before change.
    // Accessibility uses Flutter's change-then-complete convention.
    if (!semantics && (!pointer || !_active)) {
      widget.onValuesCommit?.call(List.unmodifiable(values));
    }
    if (!semantics && index != _primaryThumb) _focusThumb(index);
    if (values.length == 2) {
      _notifyRangeChange(RangeValues(values.first, values.last));
    } else {
      _notifyValueChange(next);
    }
    if (semantics) {
      _notifyCommit(values);
    } else if (!pointer) {
      _notifyLegacyEnd(values);
    }
  }

  String _formatSemantics(double value, int index) =>
      widget.semanticsValueFormatter?.call(value, index) ?? format(value);

  String? get _semanticsName => widget.semanticsLabel ?? widget.fieldLabel;

  String? _thumbName(int index) =>
      widget.thumbSemanticsLabelBuilder?.call(index) ?? _semanticsName;

  SemanticsValidationResult get _validationResult => widget.invalid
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
      semantics: true,
    );
  }

  // Material's thumb semantics have no per-thumb naming, validation, or indexed formatting.
  // Keep its rendering and focus nodes.
  Widget _thumbSemantics(
    int index,
    double value,
    double center,
    double width,
    RangeValues? endpoints,
    ScrollPosition? scroll,
  ) {
    final isRange = endpoints != null;
    final editable = _editable;
    final label = isRange && widget.thumbSemanticsLabelBuilder == null
        ? null
        : _thumbName(index);
    final hitWidth = math.min(width, kMinInteractiveDimension);
    final semantics = Semantics(
      container: true,
      slider: true,
      focusable: widget.enabled,
      focused: widget.enabled ? _focusedThumb == index : null,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      label: isRange ? label : label ?? widget.label ?? format(value),
      validationResult: _validationResult,
      sortKey: OrdinalSortKey(index.toDouble()),
      value: _formatSemantics(value, index),
      increasedValue: editable
          ? _formatSemantics(_thumbNeighbor(value, endpoints, index, 1), index)
          : null,
      decreasedValue: editable
          ? _formatSemantics(_thumbNeighbor(value, endpoints, index, -1), index)
          : null,
      onIncrease: editable ? () => _adjustSemantics(index, 1) : null,
      onDecrease: editable ? () => _adjustSemantics(index, -1) : null,
      onFocus: widget.enabled ? () => _focusThumb(index) : null,
    );
    return Positioned(
      left: (center - hitWidth / 2).clamp(0.0, width - hitWidth),
      width: hitWidth,
      top: 0,
      bottom: 0,
      // During a touch scroll, IgnorePointer temporarily removes the
      // increment/decrement actions. The web engine recreates its range
      // input afterwards without restoring unchanged values or validity.
      // Refresh just the thumb semantics, keeping the control and focus.
      child: scroll == null
          ? semantics
          : ValueListenableBuilder<bool>(
              valueListenable: scroll.isScrollingNotifier,
              child: semantics,
              builder: (_, scrolling, child) => KeyedSubtree(
                key: ValueKey(scrolling && scroll.shouldIgnorePointer),
                child: child!,
              ),
            ),
    );
  }

  // The focused Material slider has its own shortcuts inside this Focus.
  // Handle arrows before those shortcuts apply Material's RTL direction.
  KeyEventResult _handleArrowKey(KeyEvent event) {
    final thumb = _primaryThumb;
    if (_pointerFocus && event.logicalKey == LogicalKeyboardKey.tab) {
      setState(() => _pointerFocus = false);
    }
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
        vertical &&
        MediaQuery.navigationModeOf(context) == NavigationMode.directional) {
      return KeyEventResult.ignored;
    }
    if (_pointerFocus) setState(() => _pointerFocus = false);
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
    final allowed = _allowedInInputOrder;
    final focusedThumb = _primaryThumb ?? 0;
    if (key == LogicalKeyboardKey.home) {
      _moveThumb(
        (_) => allowed.isEmpty ? snap(widget.min) : allowed.first,
        thumb: 0,
      );
    } else if (key == LogicalKeyboardKey.end) {
      _moveThumb(
        (_) => allowed.isEmpty ? snap(widget.max) : allowed.last,
        thumb: widget._range ? 1 : 0,
      );
    } else if (key == LogicalKeyboardKey.pageUp) {
      _moveThumb((current) => _jump(current, 1), thumb: focusedThumb);
    } else if (key == LogicalKeyboardKey.pageDown) {
      _moveThumb((current) => _jump(current, -1), thumb: focusedThumb);
    } else {
      return KeyEventResult.ignored;
    }
    if (_pointerFocus) setState(() => _pointerFocus = false);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    // List.length cannot be evaluated by a const constructor.
    assert((widget._values?.length ?? 0) <= 2);
    assert((widget._defaultValues?.length ?? 0) <= 2);
    final isRange = widget._range;
    final hasThumbLabels = widget.thumbSemanticsLabelBuilder != null;
    final scroll = kIsWeb && _editable
        ? Scrollable.maybeOf(context)?.position
        : null;
    final customSemantics =
        scroll != null ||
        widget.readOnly ||
        _effectiveDivisions == null ||
        (isRange && _minThumbGap > 0) ||
        (isRange &&
            (hasThumbLabels ||
                widget.semanticsValueFormatter != null ||
                _validationResult == SemanticsValidationResult.invalid));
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
    final keyboardThumb = _keyboardThumb;
    bool showIndicator(int index) =>
        widget.enabled &&
        !widget.hideValueIndicator &&
        (keyboardThumb == index ||
            (_active
                ? _draggedThumb == index
                : widget.valueIndicatorTrigger !=
                          SeedValueIndicatorTrigger.active &&
                      _hoveredThumb == index));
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
              );
        double requested(PointerEvent event) {
          final fraction = width <= 0
              ? 0.0
              : (event.localPosition.dx / width).clamp(0.0, 1.0);
          return widget.min +
              (rtl ? 1 - fraction : fraction) * (widget.max - widget.min);
        }

        int? hitThumb(Offset position) {
          if ((position.dy - _controlHeight / 2).abs() > _thumbInset) {
            return null;
          }
          final index = values.indexWhere(
            (v) => (position.dx - thumbCenter(v)).abs() <= _thumbInset,
          );
          return index < 0 ? null : index;
        }

        Widget buildIndicator(int index) {
          final shown = showIndicator(index);
          final value = values[index];
          final child = shown
              ? widget.valueIndicatorBuilder?.call(context, value, index)
              : null;
          return _SeedSliderValueIndicator(
            label: shown && child == null
                ? widget.getValueIndicatorLabel?.call(value, index) ??
                      widget.label ??
                      format(value)
                : null,
            tipRadius: widget.tipRadius,
            thumbCenter: thumbCenter(value),
            trackWidth: width,
            child: child,
          );
        }

        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) => _startPointer(
            event,
            requested(event),
            hitThumb(event.localPosition),
          ),
          onPointerMove: (event) => _movePointer(event, requested(event)),
          onPointerUp: (event) {
            if (_pointer == event.pointer &&
                event.kind == PointerDeviceKind.mouse) {
              _hoveredThumb = hitThumb(event.localPosition);
            }
            _releasePointer(event);
          },
          onPointerCancel: _releasePointer,
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            // Compete with ancestor tap and scroll recognizers while keeping
            // raw pointer identity and position across thumb crossovers.
            onTap: _editable ? () {} : null,
            onHorizontalDragUpdate: _editable ? (_) {} : null,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MouseRegion(
                  onHover: (event) {
                    // Flutter Web can send a touch hover just after pointer
                    // up. It must not reopen the indicator for that thumb.
                    if (event.kind == PointerDeviceKind.touch) return;
                    final thumb = widget.enabled
                        ? hitThumb(event.localPosition)
                        : null;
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
                        SizedBox(
                          height: _controlHeight,
                          child: ExcludeSemantics(
                            excluding: customSemantics,
                            // Material keeps an indicator portal even with
                            // ShowValueIndicator.never. On Web its empty semantics
                            // node can intercept taps across the entire overlay.
                            child: kIsWeb
                                ? Overlay.wrap(
                                    alwaysSizeToContent: true,
                                    clipBehavior: Clip.none,
                                    child: slider,
                                  )
                                : slider,
                          ),
                        ),
                        // Route pointer input through the full root (including markers).
                        // AbsorbPointer would also suppress adjustable semantics.
                        const Positioned.fill(
                          child: Listener(behavior: HitTestBehavior.opaque),
                        ),
                        if (customSemantics)
                          for (var i = 0; i < values.length; i++)
                            _thumbSemantics(
                              i,
                              values[i],
                              thumbCenter(values[i]),
                              width,
                              endpoints,
                              scroll,
                            ),
                        for (var i = 0; i < values.length; i++)
                          buildIndicator(i),
                      ],
                    ),
                  ),
                ),
                if (widget.markers.isNotEmpty) ...[
                  const SizedBox(height: SeedDimension.x0_5),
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
                                      SeedSliderMarkerAlign.end =>
                                        TextAlign.end,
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
              ],
            ),
          ),
        );
      },
    );
    final name = isRange && !hasThumbLabels ? _semanticsName : null;
    final ticks = widget.ticks.isEmpty
        ? null
        : _SeedSliderTicks(
            widget.ticks
                .map(
                  (v) => ((v - widget.min) / (widget.max - widget.min)).clamp(
                    0.0,
                    1.0,
                  ),
                )
                .toList(),
            colors.fg.onNeutralSolid,
            widget.tickWeight == SeedSliderTickWeight.thick ? 4 : 1,
          );
    final ring = keyboardThumb == null ? null : colors.stroke.focusRing;
    control = Semantics(
      label: name,
      readOnly: widget.readOnly,
      validationResult: customSemantics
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
            trackShape: _SeedSliderTrackShape(ticks),
            rangeTrackShape: _SeedRangeSliderTrackShape(ticks),
            thumbShape: _SeedSliderThumbShape(thumbScale, ring),
            rangeThumbShape: _SeedRangeSliderThumbShape(
              thumbScale,
              _draggedThumb,
              keyboardThumb,
              ring,
            ),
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
      errorMessage: widget.invalid ? widget.errorMessage : null,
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
  const _SeedSliderTrackShape(this.ticks);
  final _SeedSliderTicks? ticks;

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
    ticks?.paint(context.canvas, travel, textDirection);
  }
}

class _SeedRangeSliderTrackShape extends RangeSliderTrackShape {
  const _SeedRangeSliderTrackShape(this.ticks);
  final _SeedSliderTicks? ticks;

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
    ticks?.paint(
      context.canvas,
      getPreferredRect(
        parentBox: parentBox,
        offset: offset,
        sliderTheme: sliderTheme,
      ),
      textDirection,
    );
  }
}

void _paintFocusRing(Canvas canvas, Offset center, Color color) {
  canvas.drawCircle(
    center,
    _thumbInset + 3,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2,
  );
}

class _SeedSliderThumbShape extends SliderComponentShape {
  const _SeedSliderThumbShape(this.scale, this.ring);
  final Color? ring;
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
    if (ring != null) _paintFocusRing(context.canvas, center, ring!);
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
  const _SeedRangeSliderThumbShape(
    this.scale,
    this.dragged,
    this.focused,
    this.ring,
  );
  final Color? ring;
  final int? dragged, focused;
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
    final index = thumb == Thumb.start ? 0 : 1;
    if (focused == index && ring != null) {
      _paintFocusRing(context.canvas, center, ring!);
    }
    context.canvas.drawCircle(
      center,
      _thumbInset * (dragged == index ? scale : 1),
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
    required this.tipRadius,
    required this.thumbCenter,
    required this.trackWidth,
    required this.child,
  });
  final Widget? child;
  final String? label;
  final double tipRadius;
  final double thumbCenter, trackWidth;
  bool get shown => child != null || label != null;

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

  Widget? _lastBody;

  Widget _body(BuildContext context) {
    final colors = context.seedColor;
    final style = context.seedTypography.t3Medium.copyWith(
      color: colors.fg.onNeutralSolid,
    );
    Widget? content = widget.child;
    if (widget.label case final text?) {
      final direction = Directionality.of(context);
      final scaler = MediaQuery.textScalerOf(context);
      final label = (text, style, direction, scaler);
      if (label != _measuredLabel) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: direction,
          textScaler: scaler,
        )..layout();
        _labelWidth = math.max(24.0, painter.width + 16);
        _measuredLabel = label;
        painter.dispose();
      }
      content = SizedBox(
        width: _labelWidth - 16,
        child: Text(text, textAlign: TextAlign.center, style: style),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.bg.neutralSolid,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: DefaultTextStyle(
          style: style,
          textAlign: TextAlign.center,
          child: content!,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.shown && _controller.isDismissed) {
      _lastBody = null;
      return const SizedBox.shrink();
    }
    if (widget.shown) _lastBody = _body(context);
    const arrowSize = Size(SeedDimension.x2, SeedDimension.x1_5);
    return Positioned(
      left: 0,
      width: widget.trackWidth,
      bottom:
          _controlHeight / 2 +
          _thumbInset +
          SeedDimension.x3 -
          arrowSize.height,
      child: ExcludeSemantics(
        child: ExcludeFocus(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                if (_controller.value == 0) return const SizedBox.shrink();
                final entering = _controller.status != AnimationStatus.reverse;
                return Opacity(
                  opacity: _controller.value,
                  child: Transform.scale(
                    origin: Offset(
                      widget.thumbCenter - widget.trackWidth / 2,
                      0,
                    ),
                    scale: entering
                        ? 0.9 +
                              0.1 *
                                  SeedCurves.enter.transform(_controller.value)
                        : 1,
                    child: child,
                  ),
                );
              },
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  SizedBox(
                    height: arrowSize.height,
                    child: CustomSingleChildLayout(
                      delegate: _IndicatorLayout(widget.thumbCenter),
                      child: _lastBody,
                    ),
                  ),
                  Positioned(
                    left: widget.thumbCenter - arrowSize.width / 2,
                    child: CustomPaint(
                      size: arrowSize,
                      painter: _SeedSliderIndicatorArrow(
                        context.seedColor.bg.neutralSolid,
                        widget.tipRadius,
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

// Lay out the body above the arrow without reserving its height in the field.
class _IndicatorLayout extends SingleChildLayoutDelegate {
  const _IndicatorLayout(this.center);
  final double center;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        minWidth: math.min(24, constraints.maxWidth),
        maxWidth: constraints.maxWidth,
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    (center - childSize.width / 2).clamp(
      0.0,
      math.max(0, size.width - childSize.width),
    ),
    -childSize.height,
  );

  @override
  bool shouldRelayout(_IndicatorLayout oldDelegate) =>
      oldDelegate.center != center;
}

class _SeedSliderIndicatorArrow extends CustomPainter {
  const _SeedSliderIndicatorArrow(this.color, this.tipRadius);
  final double tipRadius;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (!tipRadius.isFinite) return;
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
    // Like the SVG viewport, keep oversized tips inside the arrow box.
    final clip = tipRadius < 0 || tipRadius > size.width / 2;
    if (clip) {
      canvas.save();
      canvas.clipRect(Offset.zero & size);
    }
    canvas.drawPath(path, Paint()..color = color);
    if (clip) canvas.restore();
  }

  @override
  bool shouldRepaint(_SeedSliderIndicatorArrow oldDelegate) =>
      color != oldDelegate.color || tipRadius != oldDelegate.tipRadius;
}

class _SeedSliderTicks {
  _SeedSliderTicks(this.positions, this.color, this.width);
  final List<double> positions;
  final Color color;
  final double width;

  void paint(Canvas canvas, Rect travel, TextDirection direction) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width;
    for (final f in positions) {
      final x =
          travel.left +
          (direction == TextDirection.rtl ? 1 - f : f) * travel.width;
      canvas.drawLine(Offset(x, travel.top), Offset(x, travel.bottom), paint);
    }
  }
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
