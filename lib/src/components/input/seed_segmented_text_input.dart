import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show SemanticsAction;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, listEquals;
import 'package:flutter/rendering.dart'
    show FlexParentData, OverflowBoxFit, RenderFlex, RenderProxyBox;
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart'
    show SemanticsConfiguration, SemanticsNode, SemanticsValidationResult;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/feedback/seed_control.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../theme/seed_theme.dart';
import 'seed_editable_semantics_stub.dart'
    if (dart.library.js_interop) 'seed_editable_semantics_web.dart';
import 'seed_field.dart';
import 'seed_text_field.dart';

/// Size options for [SeedSegmentedTextInput] (React `size`).
///
/// [large] is the default for every viewport. [medium] is the compact
/// desktop size (breakpoint `lg` and above).
enum SeedSegmentedTextInputSize {
  /// Compact desktop size: 40 px min height, r2 corners, t4 text.
  medium,

  /// Default size: 52 px min height, r3 corners, t5 text.
  large,
}

/// How a [SeedSegmentedTextInputSegment] shares the root width
/// (React `sizing`).
enum SeedSegmentedTextInputSizing {
  /// The segment is as wide as its content (default).
  fit,

  /// The segment divides the remaining width with other `fill` segments.
  fill,
}

/// How the content of a [SeedSegmentedTextInputSegment] is aligned inside
/// the segment (React `align`). This aligns the input and its static text as
/// a group; it is not the text alignment inside the input.
enum SeedSegmentedTextInputAlign {
  /// Content starts at the leading edge (default).
  start,

  /// Content is centered in the segment.
  center,
}

// Soft keyboards normally report empty Backspace by deleting this character.
// iOS text entry needs a genuinely empty value during unmarked IME edits.
const String _kEmptySentinel = '​';

String _digitsOnly(String value) => value.replaceAll(RegExp(r'\D'), '');

String _identity(String value) => value;

// In Unicode mode a valid surrogate pair matches as one non-BMP scalar.
final _unpairedSurrogate = RegExp(r'[\uD800-\uDFFF]', unicode: true);

String _wellFormed(String value) =>
    value.replaceAll(_unpairedSurrogate, '\uFFFD');

final RegExp _separatedDate = RegExp(
  r'^\s*(\d{4})\D+(\d{1,2})\D+(\d{1,2})\D*$',
);
final RegExp _compactDate = RegExp(r'^\s*(\d{4})(\d{2})(\d{2})\s*$');

/// Port of the official headless `normalizeBirthDate` (internal, not public).
///
/// Fits an OS-provided date (`yyyy-MM-dd`, `yyyy. MM. dd.`, `yyyyMMdd`) to
/// a 6 (`yyMMdd`) or 8 (`yyyyMMdd`) digit segment; null when not a date.
String? _normalizeBirthDate(
  String value,
  int length, {
  bool allowCompact = true,
}) {
  if (length != 6 && length != 8) return null;
  final match =
      _separatedDate.firstMatch(value) ??
      (allowCompact ? _compactDate.firstMatch(value) : null);
  if (match == null) return null;
  final date =
      '${match[1]}${match[2]!.padLeft(2, '0')}${match[3]!.padLeft(2, '0')}';
  return length == 6 ? date.substring(2) : date;
}

/// Segmented text input component of SEED Design System
/// (React `SegmentedTextInput.Root`).
///
/// Splits one value into fixed-length segments, such as a resident
/// registration number (`6 - 1`) or a card number (`4 - 4 - 4 - 4`).
/// [children] lists [SeedSegmentedTextInputSegment]s,
/// [SeedSegmentedTextInputSeparator]s and an optional
/// [SeedSegmentedTextInputSuffix] in visual order. Segments must be direct
/// children: the order of editable segments in [children] is the order of
/// the value list (React uses DOM order).
///
/// The value is a `List<String>` containing one entry per editable segment,
/// in order. Static segments, separators, prefixes and suffixes are not part
/// of it. With [value] the parent owns the value: a proposed change that the
/// parent does not apply is reverted to the previous [value]. Without it,
/// [defaultValue] seeds internal state. A paste or an autofill that spans
/// several segments calls [onValueChange] exactly once.
///
/// Behavior follows the official headless hook: typing that fills a segment
/// at its end moves to the next segment; multi-character input (paste,
/// autofill) is distributed over following segments and stops before a
/// masked, read-only or disabled segment; Backspace in an empty segment
/// moves to the previous segment and deletes its last character; arrow keys
/// at a segment edge move between segments. Korean IME composition is never
/// rewritten while it is composing. Only the committed value is normalized
/// and proposed. Reordering keyed segments preserves value positions except
/// when moving an active IME draft, which retains its keyed backing value.
///
/// Inside a [SeedField] the field label names the group, and the field's
/// disabled, read-only, invalid and required states apply as in
/// [SeedTextInput]. The first segment receives label-tap focus.
///
/// Each segment is its own [TextField], so platform autofill, obscuring,
/// accessibility labels, caret, selection handles and focus traversal stay
/// native per segment. See `doc/PUBLIC_API_CONTRACT.md` for why this
/// structure was chosen over a single hidden editor.
class SeedSegmentedTextInput extends StatefulWidget {
  /// Creates a segmented input from [children].
  ///
  /// [value] is the controlled value list (one entry per editable segment);
  /// [defaultValue] (default empty) seeds the uncontrolled value.
  /// [onValueChange] receives every proposed value as an unmodifiable list.
  /// [disabled], [readOnly], [invalid] and [required] default to false and
  /// combine with an enclosing [SeedField], [SeedFieldset] or
  /// [SeedControlScope]. [size] defaults to large. [semanticsLabel] names
  /// the group (React `aria-label`); inside a Field the field label is used
  /// when it is null.
  const SeedSegmentedTextInput({
    super.key,
    required this.children,
    this.value,
    this.defaultValue = const [],
    this.onValueChange,
    this.disabled = false,
    this.readOnly = false,
    this.invalid = false,
    this.required = false,
    this.size = SeedSegmentedTextInputSize.large,
    this.semanticsLabel,
  }) : _form = null;

  const SeedSegmentedTextInput._form(
    this._form, {
    required this.children,
    required this.value,
    required this.onValueChange,
    required this.size,
    required this.semanticsLabel,
  }) : defaultValue = const [],
       disabled = false,
       readOnly = false,
       invalid = false,
       required = false;

  final FormFieldState<List<String>>? _form;

  // Custom FormFieldState implementations own their reset behavior.
  void _attachEditor(_SeedSegmentedTextInputState? editor) {
    final form = _form;
    if (form is _SegmentedFormFieldState) form.editor = editor;
  }

  /// Segments, separators and suffix in visual order.
  final List<Widget> children;

  /// Controlled value: one string per editable segment, in order.
  final List<String>? value;

  /// Initial uncontrolled value (React `defaultValue`, default empty).
  final List<String> defaultValue;

  /// Called with each proposed value (React `onValueChange`).
  final ValueChanged<List<String>>? onValueChange;

  /// Whether every segment is disabled (default false).
  final bool disabled;

  /// Whether every segment is read-only (default false). Read-only
  /// segments still support navigation and selection.
  final bool readOnly;

  /// Whether to paint the invalid stroke and expose invalid semantics.
  final bool invalid;

  /// Required semantics on each segment; no validation is installed.
  final bool required;

  /// Visual size (default [SeedSegmentedTextInputSize.large]).
  final SeedSegmentedTextInputSize size;

  /// Accessible name of the group (React `aria-label`).
  final String? semanticsLabel;

  @override
  State<SeedSegmentedTextInput> createState() => _SeedSegmentedTextInputState();
}

/// One segment of a [SeedSegmentedTextInput] (React
/// `SegmentedTextInput.Segment`).
///
/// The default constructor creates an editable segment of [length]
/// characters. [SeedSegmentedTextInputSegment.staticText] creates a segment
/// that only shows fixed content and is not part of the value.
///
/// This widget is a configuration: it must be a direct child of
/// [SeedSegmentedTextInput], which builds it.
class SeedSegmentedTextInputSegment extends StatelessWidget {
  /// Creates an editable segment.
  ///
  /// [length] is the number of characters (enforced by the component, not a
  /// native max length, so autofill is never truncated). [masked] paints
  /// dots instead of characters and keeps the caret at the end (default
  /// false). [inputMode] defaults to [TextInputType.number] (React
  /// `inputMode="numeric"`), which also makes the default [normalize] drop
  /// every non-digit; other input modes keep input as is unless [normalize]
  /// is given. [autofillHints] is React `autoComplete`: it defaults to
  /// participating without a hint, a masked segment treats an empty list as
  /// autofill off, and [AutofillHints.birthday] (`bday`) normalizes pasted or
  /// autofilled dates to `yyMMdd`/`yyyyMMdd`. [semanticsLabel] is React
  /// `aria-label`; give every segment one so segments can be told apart.
  ///
  /// [placeholder] (text) or [placeholderWidget] (for example
  /// [SeedSegmentedTextInputDots]) shows while the segment is empty; masked
  /// segments ignore both and show placeholder dots. [staticPrefix] and
  /// [staticSuffix] show fixed content around the input and are hidden from
  /// assistive technologies. [sizing] (default fit) and [align] (default
  /// start) lay out the segment. [disabled] and [readOnly] apply to this
  /// segment only. Omit either to inherit that restriction from [SeedField].
  /// An explicit false overrides the Field but never unlocks a disabled or
  /// read-only root, form or control scope.
  const SeedSegmentedTextInputSegment({
    super.key,
    required this.length,
    this.masked = false,
    this.inputMode = TextInputType.number,
    this.autofillHints = const <String>[],
    this.normalize,
    this.semanticsLabel,
    this.placeholder,
    this.placeholderWidget,
    this.staticPrefix,
    this.staticSuffix,
    this.sizing = SeedSegmentedTextInputSizing.fit,
    this.align = SeedSegmentedTextInputAlign.start,
    bool? disabled,
    bool? readOnly,
    this.onTap,
    this.onFocus,
  }) : disabled = disabled ?? false,
       readOnly = readOnly ?? false,
       _inheritsDisabled = disabled == null,
       _inheritsReadOnly = readOnly == null,
       staticText = null,
       assert(length > 0),
       assert(placeholder == null || placeholderWidget == null);

  /// Creates a static segment that shows [staticText] (React `staticText`).
  ///
  /// It is not part of the value and is hidden from assistive technologies.
  /// [sizing] defaults to fit and [align] to start.
  const SeedSegmentedTextInputSegment.staticText({
    super.key,
    required Widget this.staticText,
    this.sizing = SeedSegmentedTextInputSizing.fit,
    this.align = SeedSegmentedTextInputAlign.start,
  }) : length = 0,
       masked = false,
       inputMode = TextInputType.number,
       autofillHints = null,
       normalize = null,
       semanticsLabel = null,
       placeholder = null,
       placeholderWidget = null,
       staticPrefix = null,
       staticSuffix = null,
       disabled = false,
       readOnly = false,
       _inheritsDisabled = true,
       _inheritsReadOnly = true,
       onFocus = null,
       onTap = null;

  /// Number of user-perceived characters (grapheme clusters) in this segment.
  ///
  /// A base letter with combining marks or a joined emoji uses one position.
  /// Each digit uses one position. Static segments have length zero.
  final int length;

  /// Whether characters are painted as dots (default false).
  final bool masked;

  /// Keyboard type (React `inputMode`, default numeric).
  final TextInputType inputMode;

  /// Platform autofill hints (React `autoComplete`).
  final Iterable<String>? autofillHints;

  /// Custom input normalization; defaults to digits only for numeric input.
  final String Function(String value)? normalize;

  /// Accessible name of this segment (React `aria-label`).
  final String? semanticsLabel;

  /// Text shown while the segment is empty.
  final String? placeholder;

  /// Widget shown while the segment is empty, painted over the input.
  final Widget? placeholderWidget;

  /// Fixed content before the input, hidden from assistive technologies.
  final Widget? staticPrefix;

  /// Fixed content after the input, hidden from assistive technologies.
  final Widget? staticSuffix;

  /// Content of a static segment; null for an editable segment.
  final Widget? staticText;

  /// How the segment shares the root width (default fit).
  final SeedSegmentedTextInputSizing sizing;

  /// Alignment of the segment content (default start).
  final SeedSegmentedTextInputAlign align;

  final bool _inheritsDisabled, _inheritsReadOnly;

  /// Called when the segment gains focus, including keyboard navigation
  /// and automatic advancement from the preceding segment.
  final VoidCallback? onFocus;

  /// Omit to inherit [SeedField.disabled]. An explicit false enables this
  /// segment unless the root, form or control scope disables it.
  final bool disabled;

  /// Omit to inherit [SeedField.readOnly]. An explicit false permits editing
  /// unless the root or form is read-only.
  final bool readOnly;

  /// Called for each tap on the editable part of this segment, including
  /// repeated taps while focused and taps when read-only. Disabled segments
  /// do not call it. Use this to open an external keypad.
  final VoidCallback? onTap;

  bool get _isStatic => staticText != null;

  @override
  Widget build(BuildContext context) {
    assert(
      false,
      'SeedSegmentedTextInputSegment must be a direct child of '
      'SeedSegmentedTextInput.',
    );
    return const SizedBox.shrink();
  }
}

/// Decorative separator between segments (React
/// `SegmentedTextInput.Separator`), for example `Text(' - ')`.
///
/// Painted with the separator token style and hidden from assistive
/// technologies. Must be a direct child of [SeedSegmentedTextInput].
class SeedSegmentedTextInputSeparator extends StatelessWidget {
  /// Creates a separator showing [child].
  const SeedSegmentedTextInputSeparator({super.key, required this.child});

  /// Separator content, usually a [Text].
  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: child);
}

/// Trailing accessory such as a card brand logo (React
/// `SegmentedTextInput.Suffix`), pinned to the end of the root.
///
/// Must be a direct child of [SeedSegmentedTextInput].
class SeedSegmentedTextInputSuffix extends StatelessWidget {
  /// Creates a suffix showing [child]; its size comes from [child].
  const SeedSegmentedTextInputSuffix({super.key, required this.child});

  /// Suffix content.
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// Row of 7 px dots for hidden digits (React `SegmentedTextInput.Dots`),
/// such as the last six digits of a resident registration number.
///
/// Use it in `staticText`, `staticPrefix`, `staticSuffix` or
/// `placeholderWidget`. Dots take the ambient text color and are hidden
/// from assistive technologies.
class SeedSegmentedTextInputDots extends StatelessWidget {
  /// Creates [count] dots.
  const SeedSegmentedTextInputDots({super.key, required this.count});

  /// Number of dots.
  final int count;

  @override
  Widget build(BuildContext context) {
    final color = DefaultTextStyle.of(context).style.color;
    return _clipAffix(
      ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < count; i++) ...[
              if (i > 0) const SizedBox(width: SeedDimension.x2),
              _Dot(color: color),
            ],
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    width: 7,
    height: 7,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// Flutter [Form] adapter for [SeedSegmentedTextInput] inside a [SeedField].
///
/// The value is the official `List<String>` of editable segments. With
/// [value] (or [controlled]) the parent stays authoritative on reset.
class SeedSegmentedTextInputFormField extends SeedFormField<List<String>> {
  /// Creates a [Form]-registered segmented input.
  ///
  /// [children] are the segments as in [SeedSegmentedTextInput]. A non-null
  /// [value] controls the value; [controlled] also makes null an explicitly
  /// controlled empty value. Otherwise [defaultValue] (default empty) seeds
  /// the form value and form reset restores it. [onValueChange] receives an
  /// unmodifiable list after changes. [validator], [onSaved], [onReset],
  /// [autovalidateMode] and [restorationId] have their [FormField] meanings;
  /// [errorMessage] overrides the validation error text. [enabled],
  /// [readOnly] and [required] apply to the field; [label] and [description]
  /// render the field text. [size] defaults to large and [semanticsLabel]
  /// names the group when [label] is absent.
  SeedSegmentedTextInputFormField({
    super.key,
    required List<Widget> children,
    List<String>? value,
    List<String> defaultValue = const [],
    super.controlled,
    ValueChanged<List<String>>? onValueChange,
    super.validator,
    super.onSaved,
    super.onReset,
    super.autovalidateMode,
    super.restorationId,
    String? errorMessage,
    super.enabled,
    bool readOnly = false,
    bool required = false,
    String? label,
    String? description,
    SeedSegmentedTextInputSize size = SeedSegmentedTextInputSize.large,
    String? semanticsLabel,
  }) : super(
         value: value == null ? null : List<String>.unmodifiable(value),
         initialValue: List<String>.unmodifiable(defaultValue),
         forceErrorText: errorMessage,
         onValueChanged: (next) => onValueChange?.call(
           List<String>.unmodifiable(next ?? const <String>[]),
         ),
         builder: (field) => SeedField(
           label: label,
           description: description,
           required: required,
           errorMessage: field.errorText,
           invalid: field.hasError,
           disabled: !enabled,
           readOnly: readOnly,
           child: SeedSegmentedTextInput._form(
             field,
             value: field.value ?? const <String>[],
             onValueChange: field.didChange,
             size: size,
             semanticsLabel: semanticsLabel,
             children: children,
           ),
         ),
       );

  @override
  FormFieldState<List<String>> createState() => _SegmentedFormFieldState();
}

class _SegmentedFormFieldState extends FormFieldState<List<String>> {
  _SeedSegmentedTextInputState? editor;

  @override
  SeedSegmentedTextInputFormField get widget =>
      super.widget as SeedSegmentedTextInputFormField;

  bool get _controlled => widget.controlled || widget.value != null;

  // A keyed layout change is not a user edit. Keep save/validate in sync
  // without marking the field dirty or dispatching another change callback.
  void _reorder(List<String> values) => setValue(List.unmodifiable(values));

  @override
  void didUpdateWidget(SeedSegmentedTextInputFormField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controlled) setValue(widget.value);
  }

  @override
  void didChange(List<String>? value) {
    super.didChange(_controlled ? widget.value : value);
    widget.onValueChanged?.call(value);
  }

  @override
  void reset() {
    editor?._resetEditors(widget.initialValue ?? const []);
    super.reset();
    if (_controlled) setValue(widget.value);
  }
}

Widget _clipAffix(Widget child) => ClipRect(
  child: OverflowBox(
    minWidth: 0,
    maxWidth: double.infinity,
    fit: OverflowBoxFit.deferToChild,
    alignment: AlignmentDirectional.centerStart,
    child: child,
  ),
);

class _Snapshot {
  const _Snapshot(this.start, this.end, this.value);

  final int start;
  final int end;
  final String value;
}

class _SegmentFormatter extends TextInputFormatter {
  _SegmentFormatter(this.state, this.editor);

  final _SeedSegmentedTextInputState state;
  final _Editor editor;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final formatted = state._format(editor, oldValue, newValue);
    // Keep the platform's editing state intact whenever normalization and
    // navigation leave its text, composition and selection offsets intact.
    if (formatted.text == newValue.text &&
        formatted.composing == newValue.composing &&
        formatted.selection.baseOffset == newValue.selection.baseOffset &&
        formatted.selection.extentOffset == newValue.selection.extentOffset) {
      return newValue;
    }
    return formatted;
  }
}

class _Editor {
  _Editor(
    _SeedSegmentedTextInputState state,
    this.index,
    this.usesSentinel,
    String body,
  ) : focusNode = FocusNode(debugLabel: 'SeedSegmentedTextInput[$index]') {
    controller = TextEditingController.fromValue(displayValue(body));
    controller.addListener(() => state._editorChanged(this));
    formatter = _SegmentFormatter(state, this);
    focusNode.addListener(() {
      if (!focusNode.hasFocus) pasteRequest = null;
    });
  }

  int index;
  bool usesSentinel;
  late final TextEditingController controller;
  final FocusNode focusNode;
  late final _SegmentFormatter formatter;
  _Snapshot? composition;
  Object? pasteRequest;
  bool adjusting = false;
  SeedEditableSemantics? webSemantics;

  void syncWebSemantics(
    _SeedSegmentedTextInputState state,
    BuildContext context, {
    required bool syncValue,
  }) {
    webSemantics ??= SeedEditableSemantics(
      () => focusNode.hasPrimaryFocus,
      () => _strip(controller.text),
      emptyMarker: _kEmptySentinel,
      onCompositionEnd: (advance) {
        if (composition == null) {
          // A cancelled browser composition may have produced no input.
          // Apply any parent value deferred while this editor was busy.
          state._scheduleResync();
        } else {
          state._editorChanged(this, advance: advance && focusNode.hasFocus);
        }
      },
    );
    webSemantics!.attach(
      context,
      inputMode: state._configs[index].inputMode,
      readOnly: state._segReadOnly(index),
      syncValue: syncValue,
    );
  }

  bool get composing {
    final composingRange = controller.value.composing;
    return (composingRange.isValid && !composingRange.isCollapsed) ||
        webSemantics?.composing == true;
  }

  TextEditingValue displayValue(String body, {TextSelection? selection}) {
    if (body.isEmpty && usesSentinel) {
      return const TextEditingValue(
        text: _kEmptySentinel,
        selection: TextSelection.collapsed(offset: 1),
      );
    }
    final sel = selection ?? TextSelection.collapsed(offset: body.length);
    return TextEditingValue(
      text: body,
      selection: sel.copyWith(
        baseOffset: sel.baseOffset.clamp(0, body.length),
        extentOffset: sel.extentOffset.clamp(0, body.length),
      ),
    );
  }

  void dispose() {
    webSemantics?.dispose();
    controller.dispose();
    focusNode.dispose();
  }
}

String _strip(String text) =>
    text.startsWith(_kEmptySentinel) ? text.substring(1) : text;

/// The body value and selection (in body offsets) of an editing value.
_Snapshot _snapshotOf(TextEditingValue value) {
  if (value.text == _kEmptySentinel || value.text.isEmpty) {
    return const _Snapshot(0, 0, '');
  }
  final body = value.text;
  final sel = value.selection;
  if (!sel.isValid) return _Snapshot(body.length, body.length, body);
  return _Snapshot(
    sel.start.clamp(0, body.length),
    sel.end.clamp(0, body.length),
    body,
  );
}

/// Aligns a UTF-16 selection to whole graphemes before editing the value.
(int, int) _pasteRange(String value, _Snapshot snapshot) {
  final start = math.min(snapshot.start, value.length);
  final end = math.min(snapshot.end, value.length);
  if (end == 0 || end == value.length && (start == 0 || start == end)) {
    return (start, end);
  }
  final range = CharacterRange.at(value, start, end);
  final alignedEnd = value.length - range.stringAfterLength;
  return (start == end ? alignedEnd : range.stringBeforeLength, alignedEnd);
}

class _SeedSegmentedTextInputState extends State<SeedSegmentedTextInput> {
  late List<String> _uncontrolled = List<String>.of(widget.defaultValue);
  final List<_Editor> _editors = [];
  final _contentKey = GlobalKey();
  List<SeedSegmentedTextInputSegment> _configs = const [];
  bool _controlDisabled = false;
  bool _rootDisabled = false;
  bool _rootReadOnly = false;
  TextDirection _textDirection = TextDirection.ltr;
  bool _focused = false;
  bool _resyncScheduled = false;
  bool _valuesChanged = false;
  SeedFieldScope? _fieldScope;
  FocusNode? _registeredNode;

  // The Form may have accepted edits since the last widget build.
  List<String> get _values {
    final form = widget._form;
    return form != null
        ? form.value ?? const []
        : widget.value ?? _uncontrolled;
  }

  static String _at(List<String> values, int index) =>
      index < values.length ? values[index] : '';

  String _valueAt(int index) => _at(_values, index);

  bool _segDisabled(int index) {
    final segment = _configs[index];
    return segment.disabled ||
        (_rootDisabled &&
            (segment._inheritsDisabled || widget.disabled || _controlDisabled));
  }

  bool _segReadOnly(int index) {
    final segment = _configs[index];
    return segment.readOnly ||
        (_rootReadOnly &&
            (segment._inheritsReadOnly ||
                widget.readOnly ||
                widget._form != null));
  }

  String Function(String) _normalizer(SeedSegmentedTextInputSegment config) =>
      config.normalize ??
      (config.inputMode == TextInputType.number ? _digitsOnly : _identity);

  bool _isBirthDate(SeedSegmentedTextInputSegment config) =>
      config.autofillHints?.any(
        (hint) => hint == AutofillHints.birthday || hint == 'bday',
      ) ??
      false;

  @override
  void initState() {
    super.initState();
    widget._attachEditor(this);
  }

  @override
  void didUpdateWidget(SeedSegmentedTextInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget._form, oldWidget._form)) {
      oldWidget._attachEditor(null);
      widget._attachEditor(this);
    }
    _valuesChanged = !listEquals(widget.value, oldWidget.value);
  }

  @override
  void dispose() {
    widget._attachEditor(null);
    if (_registeredNode != null) {
      _fieldScope?.unregisterFocusNode?.call(_registeredNode!);
    }
    for (final editor in _editors) {
      editor.dispose();
    }
    super.dispose();
  }

  void _ensureEditors(List<SeedSegmentedTextInputSegment> previousConfigs) {
    final previous = List<_Editor>.of(_editors);
    final keyed = {
      for (var i = 0; i < previousConfigs.length; i++)
        if (previousConfigs[i].key case final Key key) key: previous[i],
    };
    final matched = <_Editor?>[
      for (var i = 0; i < _configs.length; i++)
        if (_configs[i].key case final Key key)
          keyed[key]
        else if (i < previous.length && previousConfigs[i].key == null)
          previous[i]
        else
          null,
    ];
    final moved = <int>{
      for (var i = 0; i < matched.length; i++)
        if (matched[i] case final _Editor editor when editor.index != i)
          editor.index,
    };
    // Normally values are positional. Keep active IME drafts with their
    // editors, and never transfer a masked value to a different plain field.
    // Explicitly revealing the same field still works.
    final form = widget._form;
    final uncontrolled = form is _SegmentedFormFieldState
        ? !form._controlled
        : widget.value == null;
    bool displacedSecret(int i) =>
        i < previousConfigs.length &&
        previousConfigs[i].masked &&
        (i >= matched.length ||
            (!_configs[i].masked && matched[i] != previous[i]));
    if (uncontrolled &&
        (moved.any((i) => previous[i].composing) ||
            previousConfigs.asMap().keys.any(displacedSecret))) {
      final values = _values;
      final reordered = [
        for (var i = 0; i < matched.length; i++)
          if (matched[i] case final _Editor editor)
            _at(values, editor.index)
          else
            moved.contains(i) || displacedSecret(i) ? '' : _at(values, i),
        ...values.skip(math.max(previous.length, matched.length)),
      ];
      if (form is _SegmentedFormFieldState) {
        form._reorder(reordered);
      } else {
        _uncontrolled = reordered;
      }
      _valuesChanged = true;
    }

    // A paste may update a plain segment without ever giving it focus.
    // Leave grouped autofill, explicit hints and masked inputs to the engine.
    final syncPlain = kIsWeb && AutofillGroup.maybeOf(context) == null;
    final removed = previous.toSet();
    _editors.clear();
    for (var i = 0; i < _configs.length; i++) {
      final config = _configs[i];
      final usesSentinel =
          defaultTargetPlatform != TargetPlatform.iOS ||
          config.masked ||
          config.inputMode.index == TextInputType.number.index;
      final match = matched[i];
      final editor = match ?? _Editor(this, i, usesSentinel, _valueAt(i));
      removed.remove(editor);
      if (editor.pasteRequest != null &&
          (editor.index != i ||
              !Widget.canUpdate(previousConfigs[editor.index], config) ||
              _segReadOnly(i) ||
              _segDisabled(i))) {
        editor.pasteRequest = null;
      }
      _valuesChanged |=
          editor.index != i || editor.usesSentinel != usesSentinel;
      editor.index = i;
      editor.usesSentinel = usesSentinel;
      if (kIsWeb) {
        editor.syncWebSemantics(
          this,
          context,
          syncValue:
              syncPlain &&
              !config.masked &&
              (config.autofillHints?.isEmpty ?? true),
        );
      }
      _editors.add(editor);
    }
    if (removed.isNotEmpty) {
      for (final editor in removed) {
        editor.webSemantics?.dispose();
        editor.webSemantics = null;
        editor.index = -1;
        editor.pasteRequest = null;
        editor.composition = null;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final editor in removed) {
          editor.dispose();
        }
      });
    }
    if (_valuesChanged) {
      _valuesChanged = false;
      _syncEditors();
    }
  }

  void _syncFieldRegistration(SeedFieldScope? field) {
    final node = _editors.isEmpty ? null : _editors.first.focusNode;
    if (identical(field, _fieldScope) && node == _registeredNode) return;
    if (_registeredNode != null) {
      _fieldScope?.unregisterFocusNode?.call(_registeredNode!);
    }
    _fieldScope = field;
    _registeredNode = node;
    if (node != null) field?.registerFocusNode?.call(node);
  }

  /// Sets every non-composing editor to the effective value.
  void _syncEditors() {
    for (var i = 0; i < _editors.length; i++) {
      final editor = _editors[i];
      if (editor.composing) continue;
      final body = _valueAt(i);
      final text = editor.controller.text;
      final display = editor.displayValue(body);
      if (text != display.text) {
        editor.controller.value = display;
      }
    }
  }

  void _resetEditors(List<String> values) {
    for (final editor in _editors) {
      editor.composition = null;
      editor.pasteRequest = null;
      editor.controller.value = editor.displayValue(_at(values, editor.index));
    }
  }

  // A controlled parent that rejects a change does not rebuild, so the
  // optimistic display is corrected after the frame.
  void _scheduleResync() {
    if (_resyncScheduled) return;
    _resyncScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _resyncScheduled = false;
      if (mounted) _syncEditors();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  /// React `setSegmentValues`: one proposal for several segments.
  void _propose(Map<int, String> updates) {
    final values = _values;
    final count = math.max(_configs.length, values.length);
    final next = List<String>.generate(
      count,
      (i) => updates[i] ?? (i < values.length ? values[i] : ''),
    );
    var same = true;
    for (var i = 0; i < count; i++) {
      if (i >= values.length || next[i] != values[i]) {
        same = false;
        break;
      }
    }
    if (same) return;
    if (widget.value == null) setState(() => _uncontrolled = next);
    widget.onValueChange?.call(List<String>.unmodifiable(next));
    if (widget.value != null) _scheduleResync();
  }

  void _setEditorBody(int index, String body, {int? caret}) {
    if (index >= _editors.length) return;
    final editor = _editors[index];
    if (editor.composing) return;
    editor.controller.value = editor.displayValue(
      body,
      selection: caret == null ? null : TextSelection.collapsed(offset: caret),
    );
  }

  /// React `focusSegment`; [caret] null means the end.
  void _focusSegment(int index, {int? caret}) {
    if (index < 0 || index >= _editors.length) return;
    final editor = _editors[index];
    final text = editor.controller.text;
    final offset = text == _kEmptySentinel || _configs[index].masked
        ? text.length
        : caret ?? text.length;
    editor.adjusting = true;
    editor.controller.selection = TextSelection.collapsed(offset: offset);
    editor.adjusting = false;
    editor.focusNode.requestFocus();
  }

  void _editorChanged(_Editor editor, {bool advance = false}) {
    if (editor.adjusting || !mounted || editor.composing) return;
    final index = editor.index;
    if (index < 0) return;
    final value = editor.controller.value;
    final composition = editor.composition;
    if (composition != null) {
      // Done and blur clear a draft outside the formatter. Only advance
      // for an explicit browser composition end in the active editor.
      editor.composition = null;
      editor.controller.value = _commitComposition(
        editor,
        composition,
        _strip(value.text),
        advance: advance,
      );
      return;
    }
    // Keep the caret off the sentinel and at the end of a masked segment.
    final sel = value.selection;
    if (!sel.isValid) return;
    TextSelection? fix;
    if (value.text == _kEmptySentinel) {
      if (!sel.isCollapsed || sel.baseOffset != 1) {
        fix = const TextSelection.collapsed(offset: 1);
      }
    } else if (_configs[index].masked) {
      final end = value.text.length;
      final atEnd = sel.isCollapsed && sel.baseOffset == end;
      final selectsAll = sel.start == 0 && sel.end == end;
      if (!atEnd && !selectsAll) fix = TextSelection.collapsed(offset: end);
    }
    if (fix == null) return;
    editor.adjusting = true;
    editor.controller.selection = fix;
    editor.adjusting = false;
  }

  TextEditingValue _format(
    _Editor editor,
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final index = editor.index;
    if (index < 0) return oldValue;
    final config = _configs[index];

    if (_unpairedSurrogate.hasMatch(newValue.text)) return oldValue;
    if (_segReadOnly(index) || _segDisabled(index)) return oldValue;
    // Never rewrite text or selection while an IME is composing.
    if ((newValue.composing.isValid && !newValue.composing.isCollapsed) ||
        editor.webSemantics?.composing == true) {
      editor.pasteRequest = null;
      editor.composition ??= _snapshotOf(oldValue);
      return newValue;
    }
    final composition = editor.composition;
    if (composition != null) {
      editor.composition = null;
      return _commitComposition(editor, composition, _strip(newValue.text));
    }

    final snapshot = _snapshotOf(oldValue);
    final String raw;
    final TextSelection selection;
    if (oldValue.text == _kEmptySentinel) {
      if (newValue.text.isEmpty) {
        _backspaceAtStart(index);
        return editor.displayValue('');
      }
      if (!newValue.text.startsWith(_kEmptySentinel)) {
        // The whole value was replaced (autofill, select-all + type).
        return _replaceAll(index, newValue.text);
      }
      raw = newValue.text.substring(1);
      selection = TextSelection(
        baseOffset: math.max(0, newValue.selection.baseOffset - 1),
        extentOffset: math.max(0, newValue.selection.extentOffset - 1),
      );
    } else {
      raw = newValue.text;
      selection = newValue.selection;
    }

    final normalize = _normalizer(config);
    final oldBody = snapshot.value;
    final prefix = oldBody.substring(0, snapshot.start);
    final suffix = oldBody.substring(snapshot.end);
    final keepsSuffix = snapshot.end < oldBody.length;

    if (raw.length >= prefix.length + suffix.length &&
        raw.startsWith(prefix) &&
        raw.endsWith(suffix)) {
      final inserted = raw.substring(prefix.length, raw.length - suffix.length);
      final singleCharacter =
          inserted.isNotEmpty && !inserted.characters.iterator.moveNext(2);
      if (singleCharacter) {
        // React blocks a single-character insertion in `beforeinput`.
        if (normalize(inserted).isEmpty) {
          return editor.displayValue(
            oldBody,
            selection: TextSelection(
              baseOffset: snapshot.start,
              extentOffset: snapshot.end,
            ),
          );
        }
        return _commitTyping(index, raw, selection, snapshot);
      }
      if (inserted.isNotEmpty) {
        // The system menu supplies an edit instead of a paste intent.
        // Inspect the inserted portion before mixing in existing digits.
        if (_isBirthDate(config)) {
          // Only a whole replacement can be a compact OS autofill.
          final date = _normalizeBirthDate(
            inserted,
            config.length,
            allowCompact: prefix.isEmpty && suffix.isEmpty,
          );
          if (date != null) return _distribute(index, date, inFormatter: true);
        }
        final pasted = normalize(inserted);
        if (pasted.isEmpty) return oldValue;
        if (!keepsSuffix) {
          return _distribute(index, prefix + pasted, inFormatter: true);
        }
        final next = _wellFormed(prefix + pasted + suffix);
        if (next.characters.length > config.length) return oldValue;
        _propose({index: next});
        return editor.displayValue(
          next,
          selection: TextSelection.collapsed(
            offset: prefix.length + pasted.length,
          ),
        );
      }
      return _commitTyping(index, raw, selection, snapshot);
    }
    if (raw.length < oldBody.length && _isRangeRemoval(oldBody, raw)) {
      return _commitTyping(index, raw, selection, snapshot);
    }
    // iOS can replace the previous syllable without reporting a composing
    // range. Keep it in this editor even when the segment is already full.
    if (!editor.usesSentinel &&
        snapshot.start == snapshot.end &&
        selection.isValid &&
        selection.isCollapsed &&
        selection.end <= raw.length &&
        _replacesPreviousGrapheme(oldBody, snapshot.end, raw, selection.end)) {
      return _commitTyping(index, raw, selection, snapshot);
    }
    return _replaceAll(index, raw);
  }

  static bool _replacesPreviousGrapheme(
    String oldText,
    int oldCaret,
    String newText,
    int newCaret,
  ) {
    final before = CharacterRange.at(oldText, oldCaret);
    final after = CharacterRange.at(newText, newCaret);
    return before.currentCharacters.isEmpty &&
        after.currentCharacters.isEmpty &&
        before.moveBack() &&
        after.moveBack() &&
        before.stringBefore == after.stringBefore &&
        before.stringAfter == after.stringAfter;
  }

  static bool _isRangeRemoval(String oldText, String newText) {
    var prefix = 0;
    while (prefix < newText.length && newText[prefix] == oldText[prefix]) {
      prefix++;
    }
    var suffix = 0;
    while (suffix < newText.length - prefix &&
        newText[newText.length - 1 - suffix] ==
            oldText[oldText.length - 1 - suffix]) {
      suffix++;
    }
    return prefix + suffix == newText.length;
  }

  TextEditingValue _replaceAll(int index, String raw) {
    final config = _configs[index];
    final text =
        (_isBirthDate(config)
            ? _normalizeBirthDate(raw, config.length)
            : null) ??
        _normalizer(config)(raw);
    if (raw.isNotEmpty && text.isEmpty) return _editors[index].controller.value;
    return _distribute(index, text, inFormatter: true);
  }

  TextEditingValue _commitTyping(
    int index,
    String raw,
    TextSelection selection,
    _Snapshot snapshot,
  ) {
    final editor = _editors[index];
    final config = _configs[index];
    final next = _wellFormed(_normalizer(config)(raw));
    final length = next.characters.length;
    if (length > config.length) {
      return editor.displayValue(
        snapshot.value,
        selection: TextSelection(
          baseOffset: snapshot.start,
          extentOffset: snapshot.end,
        ),
      );
    }
    _propose({index: next});

    if (length == config.length &&
        index + 1 < _configs.length &&
        !_segDisabled(index + 1) &&
        snapshot.start == snapshot.value.length &&
        length > snapshot.value.characters.length) {
      _focusSegment(index + 1, caret: 0);
      return editor.displayValue(next);
    }
    return editor.displayValue(
      next,
      selection: next == raw
          ? selection
          : TextSelection.collapsed(
              offset: math.min(selection.extentOffset, next.length),
            ),
    );
  }

  /// React `distribute`: fills segments from [start] and moves focus.
  TextEditingValue _distribute(
    int start,
    String text, {
    required bool inFormatter,
  }) {
    final updates = <int, String>{};
    final graphemes = text.characters.iterator;
    var target = start;
    var targetAtStart = false;
    for (var i = start; i < _configs.length; i++) {
      final length = _configs[i].length;
      final isFull = graphemes.moveNext(length);
      updates[i] = _wellFormed(graphemes.current);

      final next = i + 1 < _configs.length ? i + 1 : null;
      if (isFull && next != null && !_segDisabled(next)) {
        target = next;
        targetAtStart = true;
      } else {
        target = i;
        targetAtStart = false;
      }
      final canFillNext =
          next != null &&
          !_configs[next].masked &&
          !_segReadOnly(next) &&
          !_segDisabled(next);
      if (!isFull || graphemes.stringAfterLength == 0 || !canFillNext) break;
    }

    _propose(updates);
    for (final entry in updates.entries) {
      if (entry.key != start || !inFormatter) {
        _setEditorBody(entry.key, entry.value);
      }
    }
    if (target != start || !inFormatter) {
      _focusSegment(target, caret: targetAtStart ? 0 : null);
    }
    return _editors[start].displayValue(updates[start] ?? '');
  }

  bool _backspaceAtStart(int index) {
    final prev = index - 1;
    if (_segReadOnly(index) || prev < 0 || _segDisabled(prev)) {
      return false;
    }
    if (!_segReadOnly(prev)) {
      final value = _valueAt(prev);
      final next = value.characters.skipLast(1).string;
      _propose({prev: next});
      if (value.isNotEmpty) _setEditorBody(prev, next);
    }
    _focusSegment(prev);
    return true;
  }

  TextEditingValue _commitComposition(
    _Editor editor,
    _Snapshot snapshot,
    String raw, {
    bool advance = true,
  }) {
    final index = editor.index;
    // A controller clearing its composing range on blur can finish a draft
    // entered before a Field lock. Never replace a newer parent value.
    final current = _valueAt(index);
    if ((_segReadOnly(index) || _segDisabled(index)) &&
        current != snapshot.value) {
      return editor.displayValue(current);
    }
    final config = _configs[index];
    final normalize = _normalizer(config);
    final prefix = snapshot.value.substring(0, snapshot.start);
    final suffix = snapshot.value.substring(snapshot.end);
    final keepsSurroundings =
        raw.length >= prefix.length + suffix.length &&
        raw.startsWith(prefix) &&
        raw.endsWith(suffix);
    final inserted = keepsSurroundings
        ? normalize(raw.substring(prefix.length, raw.length - suffix.length))
        : null;
    final next = _wellFormed(
      inserted != null ? '$prefix$inserted$suffix' : normalize(raw),
    );

    final length = next.characters.length;
    if (length > config.length) {
      if (current != snapshot.value) return editor.displayValue(current);
      return editor.displayValue(
        snapshot.value,
        selection: TextSelection(
          baseOffset: snapshot.start,
          extentOffset: snapshot.end,
        ),
      );
    }
    // Cancelling a draft in a previously unfilled segment must not turn
    // the default empty list into a list of empty strings, or overwrite a
    // newer value supplied by the parent while the IME was active.
    if (next != snapshot.value) {
      _propose({index: next});
    } else if (current != next) {
      return editor.displayValue(current);
    }

    if (advance &&
        length == config.length &&
        index + 1 < _configs.length &&
        !_segDisabled(index + 1) &&
        snapshot.start == snapshot.value.length &&
        length > snapshot.value.characters.length) {
      _focusSegment(index + 1, caret: 0);
      return editor.displayValue(next);
    }
    return editor.displayValue(
      next,
      selection: TextSelection.collapsed(
        offset: inserted != null
            ? prefix.length + inserted.length
            : next.length,
      ),
    );
  }

  bool _canPaste(_Editor editor) {
    final index = editor.index;
    return mounted &&
        index >= 0 &&
        index < _editors.length &&
        identical(editor, _editors[index]) &&
        editor.focusNode.hasFocus &&
        !editor.composing &&
        !_segReadOnly(index) &&
        !_segDisabled(index);
  }

  /// React `onPaste` for keyboard and toolbar paste.
  Future<void> _paste(_Editor editor) async {
    if (!_canPaste(editor)) return;
    final request = Object();
    editor.pasteRequest = request;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!identical(editor.pasteRequest, request)) return;
    editor.pasteRequest = null;
    final text = data?.text;
    if (text == null || !_canPaste(editor)) return;
    final index = editor.index;
    final config = _configs[index];

    var pasted = _normalizer(config)(text);
    var replaceAll = false;
    if (_isBirthDate(config)) {
      final date = _normalizeBirthDate(
        text,
        config.length,
        allowCompact: false,
      );
      if (date != null) {
        pasted = date;
        replaceAll = true;
      }
    }
    if (pasted.isEmpty) return;

    final value = _valueAt(index);
    final (start, end) = replaceAll
        ? (0, value.length)
        : _pasteRange(value, _snapshotOf(editor.controller.value));

    if (end < value.length) {
      final next = _wellFormed(value.replaceRange(start, end, pasted));
      if (next.characters.length > config.length) return;
      _propose({index: next});
      _setEditorBody(index, next, caret: start + pasted.length);
      return;
    }
    _distribute(index, value.substring(0, start) + pasted, inFormatter: false);
  }

  KeyEventResult _handleKey(int index, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (index >= _editors.length) return KeyEventResult.ignored;
    final editor = _editors[index];
    if (editor.composing) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    final modified =
        keyboard.isAltPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isShiftPressed;
    final snapshot = _snapshotOf(editor.controller.value);
    if (event.logicalKey == LogicalKeyboardKey.backspace &&
        snapshot.value.isEmpty) {
      // Some EditableText shortcuts would otherwise delete the sentinel.
      if (modified || _backspaceAtStart(index)) return KeyEventResult.handled;
    }
    if (modified) return KeyEventResult.ignored;
    final rtl = _textDirection == TextDirection.rtl;
    final forward = rtl
        ? LogicalKeyboardKey.arrowLeft
        : LogicalKeyboardKey.arrowRight;
    final backward = rtl
        ? LogicalKeyboardKey.arrowRight
        : LogicalKeyboardKey.arrowLeft;
    final masked = _configs[index].masked;
    final collapsed = snapshot.start == snapshot.end;

    if (event.logicalKey == forward) {
      final next = index + 1;
      if (next >= _editors.length || _segDisabled(next)) {
        return KeyEventResult.ignored;
      }
      if (!masked && (!collapsed || snapshot.end != snapshot.value.length)) {
        return KeyEventResult.ignored;
      }
      _focusSegment(next, caret: 0);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == backward) {
      final prev = index - 1;
      if (prev < 0 || _segDisabled(prev)) return KeyEventResult.ignored;
      if (!masked && (!collapsed || snapshot.start != 0)) {
        return KeyEventResult.ignored;
      }
      _focusSegment(prev);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _contextMenu(_Editor editor, EditableTextState state) {
    if (SystemContextMenu.isSupportedByField(state)) {
      // Native paste arrives as a text insertion and is distributed then.
      return SystemContextMenu.editableText(editableTextState: state);
    }
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: state.contextMenuAnchors,
      buttonItems: [
        for (final item in state.contextMenuButtonItems)
          item.type == ContextMenuButtonType.paste
              ? item.copyWith(
                  onPressed: () {
                    state.hideToolbar();
                    _paste(editor);
                  },
                )
              : item,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final field = SeedFieldScope.maybeOf(context);
    _controlDisabled =
        !SeedControlScope.enabledOf(context) ||
        widget._form?.widget.enabled == false;
    _rootDisabled =
        widget.disabled || (field?.disabled ?? false) || _controlDisabled;
    _rootReadOnly = widget.readOnly || (field?.readOnly ?? false);
    final invalid = widget.invalid || (field?.isInvalid ?? false);
    final required = widget.required || (field?.required ?? false);
    _textDirection = Directionality.of(context);
    final previousConfigs = _configs;
    _configs = [
      for (final child in widget.children)
        if (child is SeedSegmentedTextInputSegment && !child._isStatic) child,
    ];
    _ensureEditors(previousConfigs);
    _syncFieldRegistration(field);

    final colors = context.seedColor;
    final typography = context.seedTypography;
    final isLarge = widget.size == SeedSegmentedTextInputSize.large;
    final baseStyle = (isLarge ? typography.t5Regular : typography.t4Regular)
        .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final styles = _Styles(
      value: baseStyle.copyWith(
        color: _rootDisabled ? colors.fg.disabled : colors.fg.neutral,
      ),
      placeholder: baseStyle.copyWith(
        color: _rootDisabled ? colors.fg.disabled : colors.fg.placeholder,
      ),
      separator: baseStyle.copyWith(
        color: _rootDisabled ? colors.fg.disabled : colors.fg.placeholder,
      ),
      staticText: baseStyle.copyWith(
        color: _rootDisabled ? colors.fg.disabled : colors.fg.neutral,
      ),
      caretWidth: isLarge ? 1.5 : 1.0,
      caretHeight: isLarge ? 20.0 : 17.0,
      contentMinHeight: (isLarge ? SeedDimension.x13 : SeedDimension.x10) - 4,
      required: required,
      hint: field?.hint,
      invalid: invalid,
    );

    final hasFill = widget.children.any(
      (child) =>
          child is SeedSegmentedTextInputSegment &&
          child.sizing == SeedSegmentedTextInputSizing.fill,
    );
    final gap = isLarge ? SeedDimension.x2_5 : SeedDimension.x2;
    final items = <Widget>[];
    final suffixes = <Widget>[];
    var editableIndex = 0;
    for (final child in widget.children) {
      if (child is SeedSegmentedTextInputSegment) {
        items.add(
          child._isStatic
              ? _buildStaticSegment(child, styles)
              : _buildSegment(child, editableIndex++, styles),
        );
      } else if (child is SeedSegmentedTextInputSeparator) {
        items.add(
          _clipAffix(DefaultTextStyle(style: styles.separator, child: child)),
        );
      } else if (child is SeedSegmentedTextInputSuffix) {
        suffixes.add(
          Padding(
            padding: EdgeInsetsDirectional.only(start: gap),
            child: _clipAffix(child),
          ),
        );
      } else {
        items.add(child);
      }
    }

    // Fill lays out within the available width. Fit can scale down the
    // natural width. The row keeps its editors across the wrapper change.
    final row = _SegmentRow(key: _contentKey, children: items);
    final Widget content = hasFill
        ? row
        : FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: row,
          );

    final showFocus = _focused && !_rootReadOnly;
    final radius = isLarge ? SeedBorderRadius.r3 : SeedBorderRadius.r2;
    final strokeColor = invalid
        ? colors.stroke.criticalSolid
        : showFocus
        ? colors.stroke.neutralContrast
        : Colors.transparent;
    final paddingX = isLarge ? SeedDimension.x4 : SeedDimension.x3_5;

    final Widget root = AnimatedContainer(
      duration: SeedDuration.d2,
      curve: SeedCurves.easing,
      constraints: BoxConstraints(
        minHeight: isLarge ? SeedDimension.x13 : SeedDimension.x10,
      ),
      // React paints the stroke as an overlay; keep content in place.
      padding: EdgeInsets.symmetric(horizontal: paddingX - 1),
      decoration: BoxDecoration(
        color: _rootDisabled || _rootReadOnly
            ? colors.bg.disabled
            : colors.bg.transparent,
        borderRadius: radius,
        border: Border.all(color: colors.stroke.neutralWeak),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: strokeColor, width: 2),
      ),
      clipBehavior: Clip.hardEdge,
      child: _SegmentRow(
        fill: true,
        children: [
          Expanded(child: content),
          ...suffixes,
        ],
      ),
    );

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.semanticsLabel ?? field?.label,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        // The row only tracks focus. Its semantics would absorb the bounds
        // of a lone editor or suffix that can merge into a parent node.
        includeSemantics: false,
        onFocusChange: (focused) {
          if (_focused != focused) setState(() => _focused = focused);
        },
        child: FocusTraversalGroup(child: root),
      ),
    );
  }

  Widget _buildStaticSegment(
    SeedSegmentedTextInputSegment config,
    _Styles styles,
  ) {
    final fill = config.sizing == SeedSegmentedTextInputSizing.fill;
    final content = DefaultTextStyle(
      style: styles.staticText,
      child: ExcludeSemantics(child: config.staticText!),
    );
    return Flexible(
      key: config.key,
      flex: fill ? 1 : 0,
      fit: FlexFit.tight,
      child: fill
          ? Align(
              alignment: config.align == SeedSegmentedTextInputAlign.center
                  ? Alignment.center
                  : AlignmentDirectional.centerStart,
              child: content,
            )
          : _clipAffix(content),
    );
  }

  Widget _buildStaticAffix(Widget child, _Styles styles, {required bool end}) {
    Widget content = child;
    if (child is SeedSegmentedTextInputDots) {
      content = Padding(
        padding: end
            ? const EdgeInsetsDirectional.only(start: SeedDimension.x2)
            : const EdgeInsetsDirectional.only(end: SeedDimension.x2),
        child: child,
      );
    }
    return _clipAffix(
      DefaultTextStyle(
        style: styles.staticText,
        child: ExcludeSemantics(child: content),
      ),
    );
  }

  Widget _buildSegment(
    SeedSegmentedTextInputSegment config,
    int index,
    _Styles styles,
  ) {
    final editor = _editors[index];
    final disabled = _segDisabled(index);
    final readOnly = _segReadOnly(index);
    final onTap = disabled ? null : config.onTap;
    final colors = context.seedColor;
    final valueStyle = disabled
        ? styles.value.copyWith(color: colors.fg.disabled)
        : styles.value;
    final placeholderStyle = disabled
        ? styles.placeholder.copyWith(color: colors.fg.disabled)
        : styles.placeholder;
    final hints = config.masked && (config.autofillHints?.isEmpty ?? true)
        ? null
        : config.autofillHints;

    Widget input = TextField(
      controller: editor.controller,
      focusNode: editor.focusNode,
      enabled: !disabled,
      readOnly: readOnly,
      onTap: onTap,
      onTapAlwaysCalled: onTap != null,
      // Web selects the entire value on focus, overriding the caret chosen
      // by _focusSegment and making the next edit replace the whole segment.
      selectAllOnFocus: kIsWeb ? false : null,
      obscureText: config.masked,
      keyboardType: config.inputMode,
      autofillHints: hints,
      autocorrect: false,
      enableSuggestions: false,
      maxLines: 1,
      inputFormatters: [editor.formatter],
      style: config.masked
          ? valueStyle.copyWith(color: Colors.transparent)
          : valueStyle,
      cursorColor: config.masked ? Colors.transparent : valueStyle.color,
      cursorWidth: styles.caretWidth,
      cursorHeight: styles.caretHeight,
      contextMenuBuilder: (context, state) => _contextMenu(editor, state),
      // The app's InputDecorationTheme (including the Seed one) may style
      // enabled/focused borders; a segment never draws its own frame.
      decoration: const InputDecoration.collapsed(hintText: null).copyWith(
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
      ),
    );
    if (config.masked) {
      input = TextSelectionTheme(
        data: const TextSelectionThemeData(selectionColor: Colors.transparent),
        child: input,
      );
    }
    input = Actions(
      actions: <Type, Action<Intent>>{
        PasteTextIntent: CallbackAction<PasteTextIntent>(
          onInvoke: (_) {
            _paste(editor);
            return null;
          },
        ),
      },
      child: input,
    );
    input = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (focused) config.onFocus?.call();
      },
      onKeyEvent: (_, event) => _handleKey(index, event),
      child: input,
    );
    input = Semantics(
      // A non-empty identifier creates a semantics boundary. Masked
      // segments already own one to map selections to whole graphemes.
      identifier: config.masked ? null : editor.webSemantics?.id,
      label: config.semanticsLabel,
      hint: styles.hint,
      isRequired: styles.required ? true : null,
      validationResult: styles.invalid
          ? SemanticsValidationResult.invalid
          : SemanticsValidationResult.none,
      child: input,
    );
    if (config.masked) {
      input = ValueListenableBuilder<TextEditingValue>(
        valueListenable: editor.controller,
        builder: (context, value, child) => _MaskedSegmentSemantics(
          text: value.text,
          identifier: editor.webSemantics?.id,
          child: child!,
        ),
        child: input,
      );
    }

    final fill = config.sizing == SeedSegmentedTextInputSizing.fill;
    final stretchValue =
        fill &&
        config.align == SeedSegmentedTextInputAlign.start &&
        config.staticSuffix == null;
    final Widget visual = ListenableBuilder(
      listenable: Listenable.merge([editor.controller, editor.focusNode]),
      builder: (context, _) {
        final body = _strip(editor.controller.text);
        if (config.masked) {
          return _clipAffix(
            _MaskedDots(
              length: config.length,
              filled: body.characters.length,
              showCaret: editor.focusNode.hasFocus && !readOnly,
              filledColor: valueStyle.color!,
              emptyColor: placeholderStyle.color!,
              caretWidth: styles.caretWidth,
              caretHeight: styles.caretHeight,
              lineStyle: valueStyle,
            ),
          );
        }
        return Stack(
          alignment: AlignmentDirectional.centerStart,
          children: [
            Visibility(
              visible: false,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: Padding(
                padding: EdgeInsetsDirectional.only(end: 1 + styles.caretWidth),
                child: Text(
                  '0' * config.length,
                  style: valueStyle,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.clip,
                ),
              ),
            ),
            if (body.isEmpty && config.placeholder != null)
              PositionedDirectional(
                start: 0,
                end: 0,
                child: ExcludeSemantics(
                  child: Text(
                    config.placeholder!,
                    style: placeholderStyle,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.clip,
                  ),
                ),
              ),
            if (body.isEmpty && config.placeholderWidget != null)
              PositionedDirectional(
                start: 0,
                end: 0,
                child: Align(
                  alignment: config.staticSuffix != null
                      ? AlignmentDirectional.centerEnd
                      : AlignmentDirectional.centerStart,
                  child: DefaultTextStyle(
                    style: placeholderStyle,
                    child: ExcludeSemantics(child: config.placeholderWidget!),
                  ),
                ),
              ),
          ],
        );
      },
    );

    final valueContainer = GestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      onTap: disabled
          ? null
          : () {
              _focusSegment(index);
              onTap?.call();
            },
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: styles.contentMinHeight),
        child: Stack(
          // Give the placeholder the same width as the editor in a fill slot.
          fit: stretchValue ? StackFit.passthrough : StackFit.loose,
          alignment: AlignmentDirectional.centerStart,
          children: [
            visual,
            PositionedDirectional(start: 0, end: 0, child: input),
          ],
        ),
      ),
    );

    return Flexible(
      key: config.key,
      flex: fill ? 1 : 0,
      fit: FlexFit.tight,
      child: _SegmentRow(
        fill: fill,
        center: config.align == SeedSegmentedTextInputAlign.center,
        children: [
          if (config.staticPrefix != null)
            _buildStaticAffix(config.staticPrefix!, styles, end: false),
          Flexible(
            key: const ValueKey('value'),
            // Measure a compact editor before capping its trailing decoration.
            flex: stretchValue ? 1 : 0,
            fit: stretchValue ? FlexFit.tight : FlexFit.loose,
            child: valueContainer,
          ),
          if (config.staticSuffix != null)
            _buildStaticAffix(config.staticSuffix!, styles, end: true),
        ],
      ),
    );
  }
}

/// Horizontal slots with the usual flex allocation after capping each fixed
/// slot at the available width. Decorative children can clip at that cap.
class _SegmentRow extends Flex {
  const _SegmentRow({
    super.key,
    required super.children,
    bool fill = false,
    bool center = false,
  }) : super(
         direction: Axis.horizontal,
         mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
         mainAxisAlignment: center
             ? MainAxisAlignment.center
             : MainAxisAlignment.start,
       );

  @override
  RenderFlex createRenderObject(BuildContext context) => _RenderSegmentRow(
    size: mainAxisSize,
    alignment: mainAxisAlignment,
    direction: Directionality.of(context),
  );
}

class _RenderSegmentRow extends RenderFlex {
  _RenderSegmentRow({
    required MainAxisSize size,
    required MainAxisAlignment alignment,
    required TextDirection direction,
  }) : super(
         mainAxisSize: size,
         mainAxisAlignment: alignment,
         textDirection: direction,
       );

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _measure(constraints, dry: true);

  @override
  void performLayout() {
    size = _measure(constraints, dry: false);
    var width = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      width += child.size.width;
    }
    final rtl = textDirection == TextDirection.rtl;
    var x = mainAxisAlignment == MainAxisAlignment.center
        ? (size.width - width) / 2
        : 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as FlexParentData;
      data.offset = Offset(
        rtl ? size.width - x - child.size.width : x,
        (size.height - child.size.height) / 2,
      );
      x += child.size.width;
    }
  }

  Size _measure(BoxConstraints constraints, {required bool dry}) {
    var width = 0.0;
    var height = 0.0;
    final flexible = <RenderBox>[];
    var totalFlex = 0;

    void layout(RenderBox child, double maxWidth, {bool tight = false}) {
      final childConstraints = BoxConstraints(
        minWidth: tight ? maxWidth : 0,
        maxWidth: maxWidth,
        maxHeight: constraints.maxHeight,
      );
      final Size childSize;
      if (dry) {
        childSize = child.getDryLayout(childConstraints);
      } else {
        child.layout(childConstraints, parentUsesSize: true);
        childSize = child.size;
      }
      width += childSize.width;
      height = math.max(height, childSize.height);
    }

    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as FlexParentData;
      final flex = data.flex ?? 0;
      if (flex > 0 && constraints.hasBoundedWidth) {
        flexible.add(child);
        totalFlex += flex;
      } else {
        layout(child, math.max(0, constraints.maxWidth - width));
      }
    }
    final remaining = math.max(0.0, constraints.maxWidth - width);
    for (final child in flexible) {
      final data = child.parentData! as FlexParentData;
      layout(
        child,
        remaining * data.flex! / totalFlex,
        tight: data.fit == FlexFit.tight,
      );
    }
    if (mainAxisSize == MainAxisSize.max && constraints.hasBoundedWidth) {
      width = constraints.maxWidth;
    }
    return constraints.constrain(Size(width, height));
  }
}

class _MaskedSegmentSemantics extends SingleChildRenderObjectWidget {
  const _MaskedSegmentSemantics({
    required this.text,
    required this.identifier,
    required Widget child,
  }) : super(child: child);

  final String text;
  final String? identifier;

  @override
  _RenderMaskedSegmentSemantics createRenderObject(BuildContext context) =>
      _RenderMaskedSegmentSemantics(text, identifier);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMaskedSegmentSemantics renderObject,
  ) {
    renderObject
      ..text = text
      ..identifier = identifier;
  }
}

class _RenderMaskedSegmentSemantics extends RenderProxyBox {
  _RenderMaskedSegmentSemantics(this._text, this._identifier);

  String _text;
  String? _identifier;

  set identifier(String? value) {
    if (_identifier == value) return;
    _identifier = value;
    markNeedsSemanticsUpdate();
  }

  set text(String value) {
    if (_text == value) return;
    _text = value;
    markNeedsSemanticsUpdate();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.isSemanticBoundary = true;
    if (_identifier != null) config.identifier = _identifier!;
  }

  @override
  void assembleSemanticsNode(
    SemanticsNode node,
    SemanticsConfiguration config,
    Iterable<SemanticsNode> children,
  ) {
    // Keep TextField's semantics actions. Only the value and its offsets
    // differ from the editor, which retains the empty-Backspace sentinel.
    final body = _strip(_text);
    final length = body.characters.length;
    if (length == _text.length) {
      super.assembleSemanticsNode(node, config, children);
      return;
    }

    // Map the positions between accessible bullets to UTF-16 editor offsets.
    var offset = _text.length - body.length;
    final offsets = [offset];
    for (final character in body.characters) {
      offset += character.length;
      offsets.add(offset);
    }
    int semanticOffset(int offset) {
      final next = offsets.indexWhere((boundary) => boundary > offset);
      return next == -1 ? length : math.max(0, next - 1);
    }

    final adjusted = config.copy()
      ..locale = config.locale
      ..value = '•' * length
      ..currentValueLength = length;
    final selection = config.textSelection;
    if (selection != null) {
      adjusted.textSelection = TextSelection(
        baseOffset: semanticOffset(selection.baseOffset),
        extentOffset: semanticOffset(selection.extentOffset),
      );
    }
    final setSelection = config.getActionHandler(SemanticsAction.setSelection);
    if (setSelection != null) {
      adjusted.onSetSelection = (selection) {
        setSelection(<String, int>{
          'base': offsets[selection.baseOffset.clamp(0, length)],
          'extent': offsets[selection.extentOffset.clamp(0, length)],
        });
      };
    }
    super.assembleSemanticsNode(node, adjusted, children);
  }
}

class _Styles {
  const _Styles({
    required this.value,
    required this.placeholder,
    required this.separator,
    required this.staticText,
    required this.caretWidth,
    required this.caretHeight,
    required this.contentMinHeight,
    required this.hint,
    required this.required,
    required this.invalid,
  });

  final TextStyle value, placeholder, separator, staticText;
  final double caretWidth, caretHeight, contentMinHeight;
  final String? hint;
  final bool required, invalid;
}

/// Masked segment: one dot per position, filled dots for entered
/// characters and a caret after the last entered character.
class _MaskedDots extends StatelessWidget {
  const _MaskedDots({
    required this.length,
    required this.filled,
    required this.showCaret,
    required this.filledColor,
    required this.emptyColor,
    required this.caretWidth,
    required this.caretHeight,
    required this.lineStyle,
  });

  final int length, filled;
  final bool showCaret;
  final Color filledColor, emptyColor;
  final double caretWidth, caretHeight;
  final TextStyle lineStyle;

  Widget _caret(bool visible) => SizedBox(
    width: 0,
    height: caretHeight,
    child: visible
        ? OverflowBox(
            minWidth: caretWidth,
            maxWidth: caretWidth,
            child: _BlinkingCaret(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: filledColor,
                  borderRadius: BorderRadius.circular(caretWidth),
                ),
                child: SizedBox(width: caretWidth, height: caretHeight),
              ),
            ),
          )
        : null,
  );

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: SeedDimension.x1),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Zero-width line box keeps the row at the text line height.
            Visibility(
              visible: false,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: SizedBox(width: 0, child: Text('0', style: lineStyle)),
            ),
            for (var i = 0; i < length; i++) ...[
              if (i > 0) const SizedBox(width: SeedDimension.x1),
              _caret(showCaret && i == filled),
              if (i > 0) const SizedBox(width: SeedDimension.x1),
              _Dot(color: i < filled ? filledColor : emptyColor),
            ],
            _caret(showCaret && filled >= length),
          ],
        ),
      ),
    );
  }
}

class _BlinkingCaret extends StatefulWidget {
  const _BlinkingCaret({required this.child});

  final Widget child;

  @override
  State<_BlinkingCaret> createState() => _BlinkingCaretState();
}

class _BlinkingCaretState extends State<_BlinkingCaret> {
  Timer? _timer;
  bool _visible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      _timer?.cancel();
      _timer = null;
      _visible = true;
    } else {
      _timer ??= Timer.periodic(const Duration(milliseconds: 500), (timer) {
        setState(() => _visible = timer.tick.isEven);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Opacity(opacity: _visible ? 1 : 0, child: widget.child);
}
