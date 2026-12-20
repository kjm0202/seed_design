import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Directly nested triggers register here, even when pushed on another Navigator.
class SeedModalParent extends InheritedWidget {
  /// Associates child triggers with the closest enclosing modal.
  const SeedModalParent({
    super.key,
    required this.children,
    required super.child,
    this.isOpen,
    this.portalAnimation,
    this.panelBodyKey,
    this.fromRight = true,
    this.dismissible = true,
    this.fixed = false,
    this.repositionInputs = true,
    this.onHandleClose,
  });

  /// Notifications to send once when this parent closes.
  final Set<VoidCallback> children;

  /// Reads the current owner state even before its exit animation finishes.
  final bool Function()? isOpen;

  /// The owner's transition when a sheet is presented without a route.
  final Animation<double>? portalAnimation;

  /// The panel's content boundary, when this parent is a side panel.
  final GlobalKey? panelBodyKey;

  /// Whether the panel enters from the physical right edge.
  final bool fromRight;

  /// Whether a child may pass a dismissal request to this parent.
  final bool dismissible;

  /// Keyboard layout for the directly managed sheet.
  final bool fixed, repositionInputs;

  /// A final handle tap has a distinct drawer callback from other actions.
  final VoidCallback? onHandleClose;

  @override
  bool updateShouldNotify(SeedModalParent oldWidget) =>
      children != oldWidget.children ||
      isOpen != oldWidget.isOpen ||
      portalAnimation != oldWidget.portalAnimation ||
      panelBodyKey != oldWidget.panelBodyKey ||
      fromRight != oldWidget.fromRight ||
      dismissible != oldWidget.dismissible ||
      fixed != oldWidget.fixed ||
      repositionInputs != oldWidget.repositionInputs ||
      onHandleClose != oldWidget.onHandleClose ||
      child != oldWidget.child;
}

/// Tracks dismissal order for floating surfaces in the same route.
class SeedOverlayEscapeLayer {
  /// Creates a registration owned by a single overlay state.
  SeedOverlayEscapeLayer();

  static final List<SeedOverlayEscapeLayer> _layers = [];
  static PointerDownEvent? _handledOutside;
  // FocusManager calls every early handler before combining their results.
  // Claim the event before a callback can synchronously change the stack.
  static KeyEvent? _handledEscape;

  ModalRoute<dynamic>? _route;
  FocusScopeNode? _scope;
  VoidCallback? _dismissPanel;
  VoidCallback? _dismissAnchor;
  bool _captureEscape = false;
  bool Function()? _isVisible;

  /// Registers the overlay in opening order within its route.
  void show(
    BuildContext context, {
    VoidCallback? dismissPanel,
    VoidCallback? dismissAnchor,
    bool captureEscape = false,
    bool Function()? isVisible,
  }) {
    assert(_scope == null);
    _route = ModalRoute.of(context);
    _scope = FocusScope.of(_route?.subtreeContext ?? context);
    _dismissPanel = dismissPanel;
    _dismissAnchor = dismissAnchor;
    _captureEscape = captureEscape;
    _isVisible = isVisible;
    if (_layers.isEmpty) {
      FocusManager.instance.addEarlyKeyEventHandler(_handleCapturedEscape);
      FocusManager.instance.addLateKeyEventHandler(_handleLateKeyEvent);
    }
    _layers.add(this);
  }

  /// Removes the registration when the overlay closes or is disposed.
  void hide() {
    if (_scope == null) return;
    _layers.remove(this);
    if (_layers.isEmpty) {
      FocusManager.instance.removeEarlyKeyEventHandler(_handleCapturedEscape);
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

  /// Whether this anchor is above every active layer in its route.
  bool get ownsOutsidePress => _dismissAnchor != null && isTop;

  /// Whether this is the foremost active layer in its enclosing route.
  bool get isTop {
    if (!_active) return false;
    // Persistent panels and sheets let taps through to background controls,
    // but still shield earlier anchors from outside dismissal.
    for (final layer in _layers.reversed) {
      if (!identical(layer._scope, _scope) || !layer._active) continue;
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

  /// A persistent drawer leaves controls interactive but owns outside presses.
  static bool hasPanelAbove(ModalRoute<dynamic> route) => _layers.any(
    (layer) =>
        identical(layer._route, route) &&
        layer._dismissPanel != null &&
        layer._active,
  );

  // Flutter key events lack isComposing. Consult the focused editor only.
  static bool get _composing {
    final context = FocusManager.instance.primaryFocus?.context;
    final editor = context?.findAncestorStateOfType<EditableTextState>();
    final range = editor?.widget.controller.value.composing;
    return range != null && range.isValid && !range.isCollapsed;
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

  static KeyEventResult _handleCapturedEscape(KeyEvent event) {
    if (!_isEscape(event)) return KeyEventResult.ignored;
    if (identical(event, _handledEscape)) return KeyEventResult.handled;
    final top = _topInFocusedRoute;
    if (top == null) return KeyEventResult.ignored;
    final dismiss =
        top._dismissAnchor ?? (top._captureEscape ? top._dismissPanel : null);
    if (dismiss == null) return KeyEventResult.ignored;
    // Resolve the stack before the focused trigger or its enclosing route
    // handles the same key.
    _handledEscape = event;
    if (!_composing) dismiss();
    return KeyEventResult.handled;
  }

  static KeyEventResult _handleLateKeyEvent(KeyEvent event) {
    if (!_isEscape(event)) return KeyEventResult.ignored;
    final dismiss = _topInFocusedRoute?._dismissPanel;
    if (dismiss == null) return KeyEventResult.ignored;
    if (!_composing) dismiss();
    return KeyEventResult.handled;
  }

  /// Claims a managed route's Escape, returning false for route dismissal.
  static bool handleAbove(ModalRoute<dynamic> route, KeyDownEvent event) {
    if (identical(event, _handledEscape)) return true;
    _handledEscape = event;
    if (_composing) return true;
    for (final layer in _layers.reversed) {
      if (!identical(layer._route, route) || !layer._active) continue;
      final dismiss = layer._dismissAnchor ?? layer._dismissPanel;
      if (dismiss == null) continue;
      dismiss();
      return true;
    }
    return false;
  }

  /// Handles Escape within a panel or its enclosing managed modal route.
  static bool handleInRoute(BuildContext context) {
    if (_composing) return true;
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
