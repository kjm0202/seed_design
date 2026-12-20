import 'dart:async' show scheduleMicrotask;
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/rendering.dart' show PipelineOwner;
import 'package:flutter/semantics.dart' show SemanticsBinding, SemanticsOwner;
import 'package:flutter/widgets.dart' show BuildContext, TextInputType, View;

extension type _Element(JSObject _) implements JSObject {
  external bool get isConnected;
  external bool matches(String selector);
  external String get type;
  external bool get readOnly;
  external set readOnly(bool value);
  external String get inputMode;
  external set inputMode(String value);
  external void removeAttribute(String name);
  external bool hasAttribute(String name);
  external String get value;
  external set value(String text);
  external void addEventListener(
    String name,
    JSFunction listener,
    bool capture,
  );
  external void removeEventListener(
    String name,
    JSFunction listener,
    bool capture,
  );
  external _Element? closest(String selector);
  external _Element? querySelector(String selector);
  external void setAttribute(String name, String value);
}

extension type _KeyDown(JSObject _) implements JSObject {
  external String? get key;
  external int get keyCode;
  external bool get isComposing;
  external _Element? get target;
  external void stopPropagation();
}

/// Keeps a Flutter Web accessibility input in sync with its editor.
///
/// Flutter Web 3.50 resets type=search via type=text on each semantics
/// update, interrupting IME composition. It also sends an early editing
/// action for IME confirmation and only populates the focused field when
/// an edit spans several inputs.
class SeedEditableSemantics {
  /// Uses focus to identify the owner of Flutter Web's shared text editor.
  SeedEditableSemantics(
    this._hasFocus,
    this._text, {
    this.search = false,
    this.emptyMarker,
    this.onCompositionEnd,
  });

  static int _nextId = 0;

  /// Whether this editor exposes a search box.
  final bool search;

  /// A soft-keyboard placeholder used only by segmented inputs.
  final String? emptyMarker;

  /// Notifies segmented editors when the browser finishes an accessibility
  /// composition. The boolean indicates whether focus can advance.
  final void Function(bool)? onCompositionEnd;

  /// True while the browser has an uncommitted draft in this editor.
  bool get composing => _composing;
  bool _composing = false;
  bool _readOnly = false;
  String? _mode;
  bool _syncValue = true;
  String? _previous;
  final bool Function() _hasFocus;
  final String Function() _text;
  late final _listener = _onKeyDown.toJS;
  late final _startListener = _start.toJS;
  late final _endListener = _end.toJS;
  late final _blurListener = _blur.toJS;

  /// Identifies a field even when multiple inputs share a label.
  final id = 'seed-editor-${_nextId++}';
  late final _scope = '[flt-semantics-identifier="$id"]';
  PipelineOwner? _pipeline;
  SemanticsOwner? _owner;
  _Element? _host;
  _Element? _input;

  /// Tracks the accessibility tree of the field's current Flutter view.
  void attach(
    BuildContext context, {
    bool readOnly = false,
    TextInputType? inputMode,
    bool syncValue = true,
  }) {
    final mode = inputMode?.index == TextInputType.number.index
        ? (inputMode?.decimal == true ? 'decimal' : 'numeric')
        : inputMode == TextInputType.none
        ? 'none'
        : null;
    final changed = _mode != mode || _readOnly != readOnly;
    _readOnly = readOnly;
    _mode = mode;
    if (!syncValue) _previous = null;
    _syncValue = syncValue;
    final pipeline = View.pipelineOwnerOf(context);
    if (_pipeline == pipeline) {
      // Numeric and decimal are both exposed to Flutter as plain text.
      if (changed) scheduleMicrotask(_sync);
      return;
    }
    if (_pipeline == null) {
      SemanticsBinding.instance.addSemanticsEnabledListener(_bind);
    }
    _pipeline = pipeline;
    final viewId = View.of(context).viewId;
    final host = ui_web.views.getHostElement(viewId);
    _host?.removeEventListener('keydown', _listener, true);
    _host = host == null
        ? null
        : _Element(host as JSObject)
              .querySelector(':scope > flutter-view[flt-view-id="$viewId"]');
    _host?.addEventListener('keydown', _listener, true);
    _bind();
  }

  void _onKeyDown(_KeyDown event) {
    if (event.key != 'Enter' || (!event.isComposing && event.keyCode != 229)) {
      return;
    }
    final target = event.target;
    if (target == null || !_hasFocus()) return;
    if (target == _input || target.closest('flt-text-editing-host') != null) {
      // Keep the browser's default IME behavior. Only prevent the engine's
      // input listener from submitting or closing the editor too early.
      event.stopPropagation();
    }
  }

  // Flutter's shared editor tracks composition, but its per-field web
  // accessibility editor can send input with an empty composing range.
  // Observe only the identified editor. Keep the engine's input listeners
  // in charge of text, selection, and autofill.
  void _start() {
    if (_hasFocus()) _composing = true;
  }

  void _end() => _finish(true);
  void _blur() => _finish(false);

  void _finish(bool advance) {
    if (!_composing) return;
    _composing = false;
    onCompositionEnd?.call(advance);
  }

  void _observe(_Element? next) {
    if (_input == next) return;
    if (onCompositionEnd != null) {
      _input?.removeEventListener('compositionstart', _startListener, true);
      _input?.removeEventListener('compositionend', _endListener, true);
      _input?.removeEventListener('blur', _blurListener, true);
      next?.addEventListener('compositionstart', _startListener, true);
      next?.addEventListener('compositionend', _endListener, true);
      next?.addEventListener('blur', _blurListener, true);
      if (_composing) scheduleMicrotask(_blur);
    }
    _input = next;
    _previous = null;
    if (search) next?.setAttribute('role', 'searchbox');
  }

  void _bind() {
    _owner?.removeListener(_sync);
    _observe(null);
    _owner = _pipeline?.semanticsOwner;
    _owner?.addListener(_sync);
  }

  void _sync() {
    // The owner notifies listeners after the engine updates the DOM.
    // Modals and keyed reordering can replace or reassign the input.
    if (_owner == null) return;
    if (_input?.isConnected != true || _input!.closest(_scope) == null) {
      _observe(
        _host?.querySelector(
          'flt-semantics-host $_scope > input[data-semantics-role="text-field"]',
        ),
      );
    }
    final input = _input;
    if (input == null) return;
    if (input.readOnly != _readOnly) input.readOnly = _readOnly;
    final mode = _mode;
    if (mode != null) {
      if (input.inputMode != mode) input.inputMode = mode;
    } else if (input.inputMode == 'numeric' ||
        input.inputMode == 'decimal' ||
        input.inputMode == 'none') {
      input.removeAttribute('inputmode');
    }
    // Metadata and composition do not require access to the field's value.
    if (!_syncValue || _composing || input.type == 'password') return;
    final text = _text();
    final value = input.value;
    if (value == text || (value == emptyMarker && text.isEmpty)) {
      _previous = text;
      return;
    }
    // Only replace a known value in this field's inactive proxy. A third
    // value may be pending browser autofill. An empty editor may still
    // contain its soft-keyboard marker after the engine moves focus.
    if (_hasFocus() ||
        input.matches(':focus') ||
        input.hasAttribute('name') ||
        (value != (_previous ?? '') && value != emptyMarker)) {
      return;
    }
    input.value = text;
    _previous = text;
  }

  /// Releases the view's key listener and accessibility subscriptions.
  void dispose() {
    _host?.removeEventListener('keydown', _listener, true);
    SemanticsBinding.instance.removeSemanticsEnabledListener(_bind);
    _owner?.removeListener(_sync);
    _owner = null;
    _composing = false;
    _observe(null);
  }
}
