import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../overlay/seed_anchored_overlay.dart';
import 'seed_field.dart';
import 'seed_input_button.dart';
import 'seed_select.dart';
import 'seed_text_field.dart';

/// Flutter Form adapter for SEED Select, including validation, save and reset.
///
/// Uses the official list-valued selection API in single and multiple mode.
/// With [value] (or [controlled]), the parent remains authoritative on reset.
class SeedSelectFormField<T> extends SeedFormField<List<T>> {
  /// Creates a [Form]-registered Select backed by a list-valued field.
  ///
  /// [groups] provides the options. A non-null [value] controls the
  /// selection, including an empty list; [controlled] also makes null an
  /// explicitly controlled empty value. Otherwise [defaultValue] seeds the
  /// local form value (default empty), and form reset restores this seed.
  /// [onValueChange] receives an unmodifiable selection list after changes.
  ///
  /// The inherited [validator], [onSaved], [onReset], [autovalidateMode],
  /// and [restorationId] connect to Flutter's [Form] lifecycle.
  /// With a [restorationId] and a restoration scope, uncontrolled selection
  /// is restored using [restorationValueCodec] or the built-in scalar support.
  /// [errorMessage] overrides validation error text when supplied.
  /// [enabled] controls interaction, while [readOnly] leaves it viewable but
  /// uneditable. [multiple] enables selecting several items.
  ///
  /// [required] marks the trigger for accessibility, defaulting to the
  /// enclosing Field or false. Validation remains with [validator].
  /// [showRequiredIndicator] independently shows a mark beside [label].
  /// [label] and [description] render the field text; [placeholder] and
  /// [prefixIcon] customize the trigger. [suffixIcon] replaces the default
  /// chevron, and null hides it. [size] defaults to medium.
  /// [showClear] adds a clear-selection action. [matchWidth] defaults to true.
  /// [maxMenuHeight] defaults to 480 logical pixels. [side] and [align] place
  /// the popup below the trigger and centered on it by default.
  /// [open], [defaultOpen], and [onOpenChange] control and observe
  /// popup visibility separately from the selection.
  /// [valueBuilder] and [formatValue] customize selected-value rendering.
  SeedSelectFormField({
    super.key,
    required List<SeedSelectGroup<T>> groups,
    List<T>? value,
    List<T> defaultValue = const [],
    super.controlled,
    ValueChanged<List<T>>? onValueChange,
    super.validator,
    super.onSaved,
    super.onReset,
    super.autovalidateMode,
    super.restorationId,
    this.restorationValueCodec,
    String? errorMessage,
    super.enabled,
    bool readOnly = false,
    bool? required,
    bool showRequiredIndicator = false,
    bool multiple = false,
    String? label,
    String? description,
    String? placeholder,
    Widget? prefixIcon,
    Widget? suffixIcon = const Icon(Icons.keyboard_arrow_down),
    SeedInputButtonSize size = SeedInputButtonSize.medium,
    bool showClear = false,
    bool matchWidth = true,
    double maxMenuHeight = 480,
    SeedOverlaySide? side,
    SeedOverlayAlign align = SeedOverlayAlign.center,
    double overflowPadding = 8,
    bool? open,
    bool defaultOpen = false,
    SeedOverlayOpenChanged? onOpenChange,
    Widget Function(BuildContext, List<SeedSelectItem<T>>)? valueBuilder,
    String Function(List<SeedSelectItem<T>>)? formatValue,
    String Function(List<SeedSelectSelectedItem<T>>)? formatSelectedValue,
  }) : super(
         value: value == null ? null : List<T>.unmodifiable(value),
         initialValue: List<T>.unmodifiable(defaultValue),
         forceErrorText: errorMessage,
         onValueChanged: (next) =>
             onValueChange?.call(List<T>.unmodifiable(next ?? <T>[])),
         builder: (field) {
           final parent = SeedFieldScope.maybeOf(field.context);
           final usesParentLabel = label == null;
           // Keep the trigger and open option list mounted as errors appear
           // or clear, including when the form has no label or description.
           return SeedField(
             label: label,
             helperText: description,
             required: required ?? parent?.required ?? false,
             showRequiredIndicator: showRequiredIndicator,
             errorMessage: field.errorText,
             disabled: parent?.disabled ?? false,
             readOnly: parent?.readOnly ?? false,
             invalid: parent?.isInvalid ?? false,
             focusNode: usesParentLabel ? parent?.focusNode : null,
             child: SeedSelect<T>(
               groups: groups,
               value: field.value ?? <T>[],
               onValueChange: field.didChange,
               enabled: enabled,
               readOnly: readOnly,
               multiple: multiple,
               semanticsLabel: usesParentLabel ? parent?.label : null,
               placeholder: placeholder,
               prefixIcon: prefixIcon,
               suffixIcon: suffixIcon,
               size: size,
               isError: field.hasError,
               showClear: showClear,
               matchWidth: matchWidth,
               maxMenuHeight: maxMenuHeight,
               side: side,
               align: align,
               overflowPadding: overflowPadding,
               open: open,
               defaultOpen: defaultOpen,
               onOpenChange: onOpenChange,
               valueBuilder: valueBuilder,
               formatValue: formatValue,
               formatSelectedValue: formatSelectedValue,
             ),
           );
         },
       );

  /// Converts each selected value to a stable string and back for restoration.
  ///
  /// By default, strings, booleans, integers, doubles and null values of a
  /// nullable [T] can be restored. Supply a codec for custom values. Decoded
  /// values must compare equal to their corresponding option values. The codec
  /// can throw [FormatException] for incompatible saved strings.
  ///
  /// An unsupported or incompatible selection falls back to [initialValue]
  /// as a whole. Parent-controlled selections always use the parent value.
  final Codec<T, String>? restorationValueCodec;

  bool get _isControlled => controlled || value != null;

  @override
  FormFieldState<List<T>> createState() => _SeedSelectFormFieldState<T>();
}

class _SeedSelectFormFieldState<T> extends FormFieldState<List<T>> {
  final _restorableSelection = _RestorableSelectSelection();

  @override
  SeedSelectFormField<T> get widget => super.widget as SeedSelectFormField<T>;

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    super.restoreState(oldBucket, initialRestore);
    registerForRestoration(_restorableSelection, 'selection');
    if (widget._isControlled) {
      _restorableSelection.value = null;
    } else if (bucket != null) {
      final selection = _decodeSelection(_restorableSelection.value);
      setValue(selection ?? widget.initialValue);
      if (selection == null) _restorableSelection.value = null;
    }
  }

  @override
  void didToggleBucket(RestorationBucket? oldBucket) {
    super.didToggleBucket(oldBucket);
    _persistSelection();
  }

  @override
  void didUpdateWidget(SeedSelectFormField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget._isControlled) setValue(widget.value);
    if (widget._isControlled != oldWidget._isControlled) _persistSelection();
  }

  @override
  void didChange(List<T>? value) {
    super.didChange(widget._isControlled ? widget.value : value);
    _persistSelection();
    widget.onValueChanged?.call(value);
  }

  @override
  void reset() {
    super.reset();
    if (widget._isControlled) setValue(widget.value);
    _persistSelection();
  }

  void _persistSelection() {
    if (bucket == null) return;
    final selection = widget._isControlled ? null : value;
    _restorableSelection.value = _encodeSelection(selection);
  }

  List<Object?>? _encodeSelection(List<T>? selection) {
    if (selection == null) return null;
    final codec = widget.restorationValueCodec;
    if (codec != null) return selection.map(codec.encode).toList();
    if (!selection.every(_isScalar)) return null;
    return List<Object?>.of(selection);
  }

  List<T>? _decodeSelection(List<Object?>? selection) {
    if (selection == null) return null;
    final codec = widget.restorationValueCodec;
    if (codec == null) {
      if (!selection.every((entry) => entry is T && _isScalar(entry))) {
        return null;
      }
      return List<T>.unmodifiable(selection);
    }
    if (!selection.every((entry) => entry is String)) return null;
    try {
      return List<T>.unmodifiable(selection.cast<String>().map(codec.decode));
    } on FormatException {
      return null;
    }
  }

  static bool _isScalar(Object? value) =>
      value == null || value is String || value is bool || value is num;

  @override
  void dispose() {
    _restorableSelection.dispose();
    super.dispose();
  }
}

class _RestorableSelectSelection extends RestorableValue<List<Object?>?> {
  @override
  bool get enabled => value != null;

  @override
  List<Object?>? createDefaultValue() => null;

  @override
  List<Object?>? fromPrimitives(Object? data) =>
      data is List<Object?> ? data : null;

  @override
  Object? toPrimitives() => value;

  @override
  void didUpdateValue(List<Object?>? oldValue) => notifyListeners();
}
