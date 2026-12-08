import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Tracks dismissal order for floating surfaces in the same route.
class SeedOverlayEscapeLayer {
  /// Creates a registration owned by a single overlay state.
  SeedOverlayEscapeLayer();

  static final List<SeedOverlayEscapeLayer> _layers = [];
  static PointerDownEvent? _handledOutside;

  ModalRoute<dynamic>? _route;
  FocusScopeNode? _scope;
  VoidCallback? _dismissPanel;
  VoidCallback? _dismissAnchor;
  bool Function()? _isVisible;

  /// Registers the overlay in opening order within its route.
  void show(
    BuildContext context, {
    VoidCallback? dismissPanel,
    VoidCallback? dismissAnchor,
    bool Function()? isVisible,
  }) {
    assert(_scope == null);
    _route = ModalRoute.of(context);
    _scope = FocusScope.of(_route?.subtreeContext ?? context);
    _dismissPanel = dismissPanel;
    _dismissAnchor = dismissAnchor;
    _isVisible = isVisible;
    if (_layers.isEmpty) {
      FocusManager.instance.addEarlyKeyEventHandler(_handleAnchoredEscape);
      FocusManager.instance.addLateKeyEventHandler(_handleLateKeyEvent);
    }
    _layers.add(this);
  }

  /// Removes the registration when the overlay closes or is disposed.
  void hide() {
    if (_scope == null) return;
    _layers.remove(this);
    if (_layers.isEmpty) {
      FocusManager.instance.removeEarlyKeyEventHandler(_handleAnchoredEscape);
      FocusManager.instance.removeLateKeyEventHandler(_handleLateKeyEvent);
    }
    _route = null;
    _scope = null;
    _dismissPanel = null;
    _dismissAnchor = null;
    _isVisible = null;
  }

  bool get _active =>
      _scope != null &&
      _route?.isCurrent != false &&
      (_isVisible?.call() ?? true);

  bool get _inFocusedRoute => _active && _scope!.hasFocus;

  /// Whether this layer is the topmost anchored overlay in its active route.
  bool get ownsOutsidePress {
    if (!_active) return false;
    for (final layer in _layers.reversed) {
      if (layer._dismissAnchor == null ||
          !identical(layer._scope, _scope) ||
          !layer._active) {
        continue;
      }
      return identical(layer, this);
    }
    return false;
  }

  /// Claims one outside press for the active anchored overlay in this route.
  bool claimOutsidePress(PointerDownEvent event) {
    if (identical(_handledOutside, event) || !ownsOutsidePress) return false;
    // TapRegion can still notify other regions after this layer closes.
    _handledOutside = event;
    return true;
  }

  static ModalRoute<dynamic>? get _focusedRoute {
    final context = FocusManager.instance.primaryFocus?.context;
    return context == null ? null : ModalRoute.of(context);
  }

  static bool _isEscape(KeyEvent event) =>
      event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape;

  static SeedOverlayEscapeLayer? get _topInFocusedRoute {
    final route = _focusedRoute;
    return _layers.reversed
        .where(
          (layer) => identical(layer._route, route) && layer._inFocusedRoute,
        )
        .firstOrNull;
  }

  static KeyEventResult _handleAnchoredEscape(KeyEvent event) {
    if (!_isEscape(event)) return KeyEventResult.ignored;
    final dismiss = _topInFocusedRoute?._dismissAnchor;
    if (dismiss == null) return KeyEventResult.ignored;
    // Resolve the stack before the focused trigger or its enclosing route
    // handles the same key.
    dismiss();
    return KeyEventResult.handled;
  }

  static KeyEventResult _handleLateKeyEvent(KeyEvent event) {
    if (!_isEscape(event)) return KeyEventResult.ignored;
    final dismiss = _topInFocusedRoute?._dismissPanel;
    if (dismiss == null) return KeyEventResult.ignored;
    dismiss();
    return KeyEventResult.handled;
  }

  /// Handles Escape within a panel or its enclosing managed modal route.
  static bool handleInRoute(BuildContext context) {
    if (_layers.isEmpty) return false;
    final route = ModalRoute.of(context);
    if (!identical(route, _focusedRoute)) return false;
    final scope = FocusScope.of(route?.subtreeContext ?? context);
    SeedOverlayEscapeLayer? top;
    for (final layer in _layers.reversed) {
      if (!identical(layer._scope, scope) || !layer._inFocusedRoute) continue;
      top ??= layer;
      if (layer._dismissPanel != null) {
        top._dismissPanel?.call();
        return true;
      }
    }
    return false;
  }
}
