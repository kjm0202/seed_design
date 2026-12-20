import 'dart:async' show scheduleMicrotask;
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart' show listEquals, protected;
import 'package:flutter/gestures.dart'
    show
        GestureArenaMember,
        GestureBinding,
        GestureDisposition,
        HitTestResult,
        PointerCancelEvent,
        PointerDownEvent,
        PointerEvent,
        PointerMoveEvent,
        PointerRoute,
        PointerUpEvent,
        computeHitSlop,
        kPrimaryButton;
import 'package:flutter/rendering.dart'
    show
        BoxParentData,
        MatrixUtils,
        RenderBlockSemantics,
        RenderBox,
        RenderIgnorePointer,
        RenderObject,
        RenderOffstage,
        RenderShiftedBox;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../disclosure/seed_accordion.dart';
import '../../foundations/motion/seed_motion.dart';
import '../button/seed_button.dart';
import 'seed_overlay_escape_layer.dart';

/// Preferred side of an anchor on which floating content is placed:
/// `top` above, `bottom` below, `left` to the left, or `right` to the right.
enum SeedOverlaySide {
  /// Above the anchor.
  top,

  /// Below the anchor.
  bottom,

  /// To the left of the anchor.
  left,

  /// To the right of the anchor.
  right,
}

/// Cross-axis alignment: `start`/`end` respect text direction and `center`
/// centers the content on the anchor.
enum SeedOverlayAlign {
  /// Leading edge of the anchor.
  start,

  /// Center of the anchor.
  center,

  /// Trailing edge of the anchor.
  end,
}

/// A floating side with its own cross-axis alignment, e.g. bottom-end.
typedef SeedOverlayPlacement = ({SeedOverlaySide side, SeedOverlayAlign align});

/// Why an overlay was asked to open or dismiss.
enum SeedOverlayDismissReason {
  /// The trigger was activated.
  trigger,

  /// The close button was activated.
  closeButton,

  /// An overlay action requested dismissal.
  action,

  /// A menu item was selected; corresponds to React Menu's item-click reason.
  itemClick,

  /// Escape was pressed.
  escapeKey,

  /// A pointer interaction occurred outside the overlay.
  outside,

  /// Focus left the overlay's dismissal boundary.
  focusOut,

  /// An enclosing overlay closed.
  parentClosed,

  /// Code requested a state change or dismissed a route.
  programmatic,

  /// A sheet was dismissed by dragging.
  drag,

  /// Enter or Space closed a Select without a highlighted option.
  keyboardClose,
}

/// Reports a proposed change to overlay visibility and its [reason].
///
/// When an `open` value is supplied, callers must update that value for the
/// requested change to take effect. Flutter represents React's open-change
/// details as a [SeedOverlayDismissReason].
typedef SeedOverlayOpenChanged = void Function(
  bool open,
  SeedOverlayDismissReason reason,
);

/// Imperative owner of an overlay's open state when `open` is absent.
///
/// The creator owns disposal. Changes notify listeners; they do not invoke the
/// widget's `onOpenChange` callback as user interaction would.
class SeedOverlayController extends ChangeNotifier {
  /// Creates a closed controller by default.
  SeedOverlayController({this._open = false});
  bool _open;

  /// The reason associated with the most recent controller state change.
  SeedOverlayDismissReason reason = SeedOverlayDismissReason.programmatic;

  /// Whether the controller currently requests an open overlay.
  bool get isOpen => _open;

  /// Requests opening with [SeedOverlayDismissReason.programmatic].
  void open() {
    if (!_open) {
      _open = true;
      reason = SeedOverlayDismissReason.programmatic;
      notifyListeners();
    }
  }

  /// Requests closure using [reason], which defaults to `programmatic`.
  void close([
    SeedOverlayDismissReason reason = SeedOverlayDismissReason.programmatic,
  ]) {
    if (_open) {
      _open = false;
      this.reason = reason;
      notifyListeners();
    }
  }

  /// Opens when closed or closes with [SeedOverlayDismissReason.trigger].
  void toggle() => _open ? close(SeedOverlayDismissReason.trigger) : open();
}

/// Shares an overlay's dismissal callback and placement with its descendants.
///
/// Overlay-aware actions can call [maybeOf] to dismiss with a specific reason.
class SeedOverlayScope extends InheritedWidget {
  /// Creates a descendant scope for an open or closing overlay.
  const SeedOverlayScope({
    super.key,
    required this.close,
    required this.side,
    this.tapGroup,
    this.isPopover = false,
    this.isOpen = true,
    this.anchorPoint,
    this.focusLastMenuItem = false,
    required super.child,
  });

  /// Requests dismissal with the supplied reason.
  final void Function(SeedOverlayDismissReason) close;

  /// Resolved side used by content and directional adornments.
  final SeedOverlaySide side;

  /// Pointer grouping used to distinguish nested dismissal boundaries.
  final Object? tapGroup;

  /// Whether this scope provides Popover card and action defaults.
  final bool isPopover;

  /// Whether the owning overlay is visibly open.
  final bool isOpen;

  /// Optional resolved anchor point in overlay coordinates.
  final Offset? anchorPoint;

  /// Whether a menu was opened with the upward arrow key.
  final bool focusLastMenuItem;

  /// Reads the nearest scope within the current popup, or null outside it.
  static SeedOverlayScope? maybeOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<SeedOverlayScope>();
    if (scope == null) return null;
    // A helper route in a nested Navigator inherits the surrounding trigger.
    // Its actions must target the popup itself, even if the parent stays open.
    final route = ModalRoute.of(context);
    if (route is PopupRoute) {
      final owner = context
          .getElementForInheritedWidgetOfExactType<SeedOverlayScope>()!;
      if (ModalRoute.of(owner) != route) return null;
    }
    return scope;
  }

  @override
  bool updateShouldNotify(SeedOverlayScope oldWidget) =>
      side != oldWidget.side ||
      isOpen != oldWidget.isOpen ||
      tapGroup != oldWidget.tapGroup ||
      isPopover != oldWidget.isPopover ||
      anchorPoint != oldWidget.anchorPoint ||
      focusLastMenuItem != oldWidget.focusLastMenuItem;
}

/// Anchored non-modal overlay with native focus, outside, Escape, flip and shift behavior.
///
/// `open` takes precedence over [controller], which takes precedence over the
/// internal state initially seeded by [defaultOpen]. [onOpenChange] reports
/// requests with [SeedOverlayDismissReason]; a parent-controlled `open` must
/// be updated by the caller. This low-level Flutter primitive defaults to
/// `lazyMount: true` and `unmountOnExit: true`; `SeedPopoverTrigger` uses the
/// different React Popover defaults.
class SeedAnchoredOverlay extends StatefulWidget {
  /// Creates an anchored overlay around [triggerBuilder].
  ///
  /// [overlayBuilder] builds its content. [anchor] optionally supplies a
  /// separate positioning target; otherwise the trigger is the anchor.
  /// [lazyMount] defers initial content insertion, whereas [unmountOnExit]
  /// removes the portal after closing. [autoFocus] focuses content on open,
  /// [restoreFocus] restores focus for eligible dismissal causes, and
  /// [tabExitsContent] lets menus leave their floating content with Tab.
  /// [closeOnInteractOutside] handles pointer dismissal; [closeOnFocusOut]
  /// separately handles keyboard focus leaving the overlay.
  const SeedAnchoredOverlay({
    super.key,
    required this.triggerBuilder,
    required this.overlayBuilder,
    this.anchor,
    this.controller,
    this.open,
    this.defaultOpen = false,
    this.lazyMount = true,
    this.unmountOnExit = true,
    SeedOverlayOpenChanged? onOpenChange,
    @Deprecated('Use onOpenChange instead.')
    SeedOverlayOpenChanged? onOpenChanged,
    this.canClose,
    this.side = SeedOverlaySide.bottom,
    this.align = SeedOverlayAlign.center,
    this.gap = 8,
    this.overflowPadding = 16,
    this.arrowPadding = 12,
    this.flip = true,
    this.flipFallbackSides,
    this.flipFallbackPlacements,
    this.shift = true,
    this.maxWidth,
    this.maxHeight,
    this.fitMinExtent,
    this.autoFocus = true,
    this.contentFocusable = true,
    this.restoreFocus = true,
    this.closeOnInteractOutside = true,
    this.dismissOnTouchDrag = false,
    this.closeOnFocusOut = false,
    this.sharedFocusNode,
    this.tabExitsContent = false,
    this.skipAnimation = false,
    this.enterScale = 0.95,
    this.exitScale,
    this.enterCurve = Curves.linear,
    this.exitCurve = Curves.linear,
    this.scaleFromAnchor = false,
    this.scaleFromPlacement = false,
    this.enterDuration = SeedDuration.d3,
    this.exitDuration = SeedDuration.d2,
  }) : onOpenChanged = onOpenChange ?? onOpenChanged,
       assert(onOpenChange == null || onOpenChanged == null);

  /// Whether Tab from the open trigger enters the floating surface.
  ///
  /// Defaults to [autoFocus]. Interactive popovers and help bubbles also
  /// allow Tab entry when initial focus stays on the trigger. Setting
  /// [contentFocusable] to false always prevents entry.
  @protected
  bool get tabEntersContent => autoFocus;

  /// Enables menu-specific arrow-key opening and expanded trigger semantics.
  @protected
  bool get isMenuTrigger => false;

  bool get _consumeOutsideTapsInModal => true;
  bool get _dragOutside => isMenuTrigger || dismissOnTouchDrag;
  bool get _confirmOutsideTap => false;
  bool _skipTransition(bool opening, {bool Function()? finishExit}) =>
      skipAnimation;
  double get _horizontalOffset => 0;

  /// Blocks new trigger requests while preserving externally supplied state.
  @protected
  bool get disabled => false;

  /// Constrain the floating surface to the current reference width.
  @protected
  bool get matchReferenceWidth => false;

  /// Builds the trigger with its current visibility and a toggle callback.
  ///
  /// For independent controls, return a root
  /// `Semantics(explicitChildNodes: true, child: ...)` to avoid merging actions.
  /// At the content boundary, Shift+Tab prefers the focused opener while
  /// Tab continues past the group of trigger controls.
  final Widget Function(BuildContext, bool, VoidCallback) triggerBuilder;

  /// Builds the floating content in the overlay's own context.
  final WidgetBuilder overlayBuilder;

  /// Optional widget acting as a separate positional anchor.
  final Widget? anchor;

  /// Imperative state owner used in the absence of [open].
  final SeedOverlayController? controller;

  /// Parent-controlled visibility; null delegates to [controller] or local state.
  final bool? open;

  /// Initial local visibility when neither [open] nor [controller] is supplied.
  final bool defaultOpen;

  /// Initial lazy mounting and post-exit removal; both default to `true` here.
  final bool lazyMount, unmountOnExit;

  /// Deprecated spelling of [onOpenChange], retained for compatibility.
  @Deprecated('Use onOpenChange instead.')
  final SeedOverlayOpenChanged? onOpenChanged;

  /// Callback for visibility requests and their dismiss reasons.
  SeedOverlayOpenChanged? get onOpenChange => onOpenChanged;

  /// Optional veto for close requests, receiving the attempted dismiss reason.
  final bool Function(SeedOverlayDismissReason)? canClose;

  /// Preferred placement side, before flipping.
  final SeedOverlaySide side;

  /// Cross-axis alignment of the floating content.
  final SeedOverlayAlign align;

  /// Anchor gap, viewport overflow padding, and arrow clearance, in pixels.
  final double gap, overflowPadding, arrowPadding;

  /// Whether to flip sides or shift within the available viewport bounds.
  final bool flip, shift;

  /// Ordered placements considered when the preferred side cannot fit.
  ///
  /// Only used when [flip] is true. A null list preserves the legacy behavior
  /// of considering only the preferred side and its opposite. Each side is
  /// tried at most once; callers may include [side] as their first entry to
  /// mirror React's explicit `flip` placement array.
  final List<SeedOverlaySide>? flipFallbackSides;

  /// Ordered side/alignment pairs. Takes precedence over [flipFallbackSides].
  final List<SeedOverlayPlacement>? flipFallbackPlacements;

  /// Optional upper bounds on floating content width and height.
  final double? maxWidth, maxHeight;

  /// Shrinks to the requested side instead of flipping, until less than this
  /// extent remains, like floating-ui's size middleware before flip.
  final double? fitMinExtent;

  /// Whether the overlay content can receive keyboard or accessibility focus.
  /// Disable for descriptive content such as a tooltip.
  final bool contentFocusable;

  /// Wait for touch release or a drag beyond 10 logical pixels before
  /// dismissing. Mouse and stylus presses are still immediate.
  final bool dismissOnTouchDrag;

  /// Optional external focus subtree treated as inside this overlay.
  ///
  /// The caller owns this node. For pointer interactions, also wrap the
  /// external controls in a [TapRegion] using [SeedOverlayScope.tapGroup].
  final FocusNode? sharedFocusNode;

  /// Focus, interaction, keyboard traversal, and animation policies.
  ///
  /// [autoFocus] initially focuses content. [restoreFocus] restores focus
  /// when an eligible close occurs. Enabling it while the overlay is open
  /// updates the return target if the trigger currently has focus.
  /// [closeOnInteractOutside] tracks outside taps, [closeOnFocusOut] tracks
  /// focus leaving, and [tabExitsContent] is intended for menu-style traversal.
  /// [skipAnimation] suppresses motion.
  final bool autoFocus,
      restoreFocus,
      closeOnInteractOutside,
      closeOnFocusOut,
      tabExitsContent,
      skipAnimation;

  /// Starting scale for entrance, `0.95` by default.
  final double enterScale;

  /// Optional ending scale for dismissal.
  final double? exitScale;

  /// Entrance and exit easing curves.
  final Curve enterCurve, exitCurve;

  /// Whether transform origin follows the resolved anchor.
  final bool scaleFromAnchor;

  /// Scale from the facing edge and physical placement alignment, taking
  /// precedence over [scaleFromAnchor] (as in NavigationMenu).
  final bool scaleFromPlacement;

  /// Entrance and exit durations; defaults are `d3` and `d2`.
  final Duration enterDuration, exitDuration;
  @override
  State<SeedAnchoredOverlay> createState() => _SeedAnchoredOverlayState();
}

/// Internal anchored overlay for Popover's completed outside taps.
class SeedPopoverAnchoredOverlay extends SeedAnchoredOverlay {
  /// Attaches the expanded state to a single trigger as in React's asChild.
  /// The trigger keeps its own activation handler and the portal stays separate.
  static Widget describeTrigger(bool open, Widget child) {
    if (child is MultiChildRenderObjectWidget ||
        (child is Semantics && child.explicitChildNodes)) {
      return Semantics(expanded: open, container: true, child: child);
    }
    return MergeSemantics(
      child: Semantics(expanded: open, child: child),
    );
  }

  /// Uses the shared positioning, focus and presence behavior.
  const SeedPopoverAnchoredOverlay({
    super.key,
    required super.triggerBuilder,
    required super.overlayBuilder,
    super.anchor,
    super.controller,
    super.open,
    super.defaultOpen,
    super.onOpenChange,
    super.side,
    super.gap,
    super.align,
    super.flip,
    super.flipFallbackSides,
    super.flipFallbackPlacements,
    super.overflowPadding,
    super.shift,
    super.lazyMount,
    super.unmountOnExit,
    super.maxWidth,
    super.maxHeight,
    super.autoFocus,
    super.enterCurve,
    super.exitCurve,
    super.closeOnInteractOutside,
    super.closeOnFocusOut,
    super.sharedFocusNode,
  });

  @override
  bool get tabEntersContent => true;

  @override
  bool get _confirmOutsideTap => true;
}

/// Internal anchored overlay for the hover/focus tooltip.
class SeedTooltipAnchoredOverlay extends SeedAnchoredOverlay {
  /// Applies tooltip positioning, focus, and outside-press behavior.
  const SeedTooltipAnchoredOverlay({
    super.key,
    required super.triggerBuilder,
    required super.overlayBuilder,
    required super.controller,
    required super.open,
    required super.side,
    required super.align,
    required super.flip,
    super.flipFallbackSides,
    super.overflowPadding,
    required super.maxWidth,
    required super.onOpenChange,
    required this.skipTransition,
    required bool keepOpenOnContentHover,
  }) : _consumeOutsideTapsInModal = keepOpenOnContentHover,
       super(
         gap: 4 + 8, // Gutter plus the out-of-flow arrow tip.
         arrowPadding: 14,
         enterScale: 0.9,
         exitScale: 1,
         enterCurve: SeedCurves.enter,
         exitCurve: SeedCurves.easing,
         scaleFromAnchor: true,
         enterDuration: SeedDuration.d4,
         exitDuration: SeedDuration.d4,
         autoFocus: false,
         contentFocusable: false,
         restoreFocus: false,
       );

  @override
  final bool _consumeOutsideTapsInModal;

  /// Sets motion for this transition. The group may finish a running exit
  /// when another tooltip opens.
  final bool Function(bool opening, {bool Function()? finishExit})
  skipTransition;

  @override
  bool _skipTransition(bool opening, {bool Function()? finishExit}) =>
      skipTransition(opening, finishExit: finishExit);
}

/// Internal anchored overlay for Select's trigger and option list.
class SeedSelectAnchoredOverlay extends SeedAnchoredOverlay {
  /// Applies Select's popup geometry, focus and dismissal policies.
  SeedSelectAnchoredOverlay({
    super.key,
    required super.triggerBuilder,
    required super.overlayBuilder,
    required super.controller,
    required super.open,
    required super.side,
    required super.align,
    required Offset menuOffset,
    required bool matchWidth,
    required super.overflowPadding,
    required super.flip,
    required super.shift,
    required super.contentFocusable,
    required super.onOpenChange,
  }) : _horizontalOffset = menuOffset.dx,
       matchReferenceWidth = matchWidth,
       super(
         gap: menuOffset.dy,
         dismissOnTouchDrag: true,
         // Select manages option focus after opening.
         autoFocus: false,
         enterCurve: SeedCurves.enter,
         exitCurve: SeedCurves.exit,
         exitScale: 0.95,
         scaleFromAnchor: true,
       );

  @override
  final double _horizontalOffset;

  @override
  final bool matchReferenceWidth;

  /// Consumes a pointer aimed at the enclosing popup route's scrim.
  static bool protectModalBarrier(
    BuildContext context,
    PointerDownEvent event,
  ) {
    final route = ModalRoute.of(context);
    if (route is! PopupRoute<dynamic> ||
        !route.isCurrent ||
        !route.barrierDismissible) {
      return false;
    }
    final page = route.subtreeContext?.findRenderObject();
    if (page == null) return false;
    final hit = HitTestResult();
    GestureBinding.instance.hitTestInView(hit, event.position, event.viewId);
    // ModalBarrier puts BlockSemantics on its hit-test path. A Flutter
    // control in the route body can also use it, so first exclude page hits.
    if (hit.path.any((entry) => identical(entry.target, page)) ||
        !hit.path.any((entry) => entry.target is RenderBlockSemantics)) {
      return false;
    }
    _consumeOutsideTap(event);
    return true;
  }
}

class _MenuEscapeScopeBinding {
  _MenuEscapeScopeBinding(this.previous);

  final KeyEventResult Function(FocusNode, KeyEvent)? previous;
  late final KeyEventResult Function(FocusNode, KeyEvent) handler;
  final List<_SeedAnchoredOverlayState> owners = [];
}

class _SeedOutsideTap implements GestureArenaMember {
  const _SeedOutsideTap();

  @override
  void acceptGesture(int pointer) {}

  @override
  void rejectGesture(int pointer) {}
}

void _consumeOutsideTap(PointerDownEvent event) {
  GestureBinding.instance.gestureArena
      .add(event.pointer, const _SeedOutsideTap())
      .resolve(GestureDisposition.accepted);
}

class _SeedAnchoredOverlayState extends State<SeedAnchoredOverlay>
    with SingleTickerProviderStateMixin {
  // A collapsed, controlled Accordion can exclude both the trigger and the
  // still-open Menu from the focus tree. Keep its route-scope fallback.
  static final Map<FocusScopeNode, _MenuEscapeScopeBinding> _menuEscapeScopes =
      {};
  FocusScopeNode? _menuEscapeScope;

  void _bindMenuEscapeScope() {
    if (!widget.tabExitsContent || !_open) return;
    final scope = _triggerFocus.nearestScope;
    if (scope == null || identical(_menuEscapeScope, scope)) return;
    _unbindMenuEscapeScope();
    final binding = _menuEscapeScopes.putIfAbsent(scope, () {
      final binding = _MenuEscapeScopeBinding(scope.onKeyEvent);
      binding.handler = (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          // Most recently opened child owns Escape. In normal focusable
          // states, its local CallbackShortcuts handle the event first.
          for (final overlay in binding.owners.reversed) {
            if (overlay.mounted &&
                overlay._open &&
                overlay.widget.tabExitsContent &&
                (!overlay._contentFocus.canRequestFocus ||
                    overlay._accordionContentHidden) &&
                !overlay._overlayFocus.hasFocus &&
                !overlay._triggerFocus.hasFocus) {
              overlay._request(false, SeedOverlayDismissReason.escapeKey);
              return KeyEventResult.handled;
            }
          }
        }
        return binding.previous?.call(node, event) ?? KeyEventResult.ignored;
      };
      scope.onKeyEvent = binding.handler;
      return binding;
    });
    binding.owners.add(this);
    _menuEscapeScope = scope;
  }

  void _unbindMenuEscapeScope() {
    final scope = _menuEscapeScope;
    if (scope == null) return;
    _menuEscapeScope = null;
    final binding = _menuEscapeScopes[scope];
    if (binding == null) return;
    binding.owners.remove(this);
    if (binding.owners.isEmpty) {
      if (identical(scope.onKeyEvent, binding.handler)) {
        scope.onKeyEvent = binding.previous;
      }
      _menuEscapeScopes.remove(scope);
    }
  }

  final OverlayPortalController _portal = OverlayPortalController();
  final _escapeLayer = SeedOverlayEscapeLayer();
  final GlobalKey _floatingKey = GlobalKey();
  final GlobalKey _anchorKey = GlobalKey();
  final GlobalKey _contentPointerKey = GlobalKey();
  final Object _ownTapGroup = Object();
  final Set<Object> _ancestorTapGroups = {};
  Set<VoidCallback>? _modalChildren;
  Object? _closedParentCycle;

  void _onModalClosed() {
    if (!mounted || !_open) return;
    _request(false, SeedOverlayDismissReason.parentClosed);
  }

  final Map<int, PointerRoute> _outsideTapRoutes = {};
  // Each overlay needs an independent dismissal boundary. Reusing the
  // ancestor's group makes a tap in the exposed parent count as INSIDE the
  // nested child, so the child never receives onTapOutside.
  Object get _tapGroup => _ownTapGroup;
  final FocusScopeNode _overlayFocus = FocusScopeNode(
    traversalEdgeBehavior: TraversalEdgeBehavior.stop,
  );
  // React PopoverContent itself receives initial focus before its actions.
  final FocusNode _contentFocus = FocusNode(debugLabel: 'Seed overlay content');
  final FocusNode _triggerFocus = FocusNode();
  bool _focusLastMenuItem = false;
  final List<ScrollPosition> _scrollPositions = [];
  // OverlayPortal does not rebuild its overlay when only the anchor's render
  // position changes (e.g. AnimatedPositioned). React floating-ui observes
  // layout shifts through autoUpdate; sample after *existing* Flutter frames
  // while open. This callback never schedules frames merely to poll.
  (Rect, EdgeInsets, Size)? _lastGeometry;
  bool _anchorCheckQueued = false;

  // Insets are measured from the window edges, not the edges of a nested
  // Overlay. SafeArea can also consume the anchor's MediaQuery.padding.
  (Rect, EdgeInsets, Size) _geometry(RenderBox anchor, RenderBox overlay) {
    final view = View.of(context);
    final ratio = view.devicePixelRatio;
    final window = Offset.zero & (view.physicalSize / ratio);
    final padding = EdgeInsets.fromViewPadding(view.padding, ratio);
    final keyboard = EdgeInsets.fromViewPadding(view.viewInsets, ratio);
    final media = MediaQuery.of(context);
    final safe = padding
        .deflateRect(window)
        .intersect(keyboard.deflateRect(window))
        .intersect(media.padding.deflateRect(window))
        .intersect(media.viewInsets.deflateRect(window));
    final start = overlay.globalToLocal(safe.topLeft);
    final end = overlay.globalToLocal(safe.bottomRight);
    return (
      MatrixUtils.transformRect(
        anchor.getTransformTo(overlay),
        Offset.zero & anchor.size,
      ),
      EdgeInsets.fromLTRB(
            math.max(0, start.dx),
            math.max(0, start.dy),
            math.max(0, overlay.size.width - end.dx),
            math.max(0, overlay.size.height - end.dy),
          ) +
          EdgeInsets.all(widget.overflowPadding),
      overlay.size,
    );
  }

  (Rect, EdgeInsets, Size)? _readGeometry() {
    final anchor = _anchorKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (anchor == null ||
        overlay == null ||
        !anchor.attached ||
        !overlay.attached) {
      return null;
    }
    // Transform ancestors can be unlaid even when the anchor has a size.
    for (final endpoint in [anchor, overlay]) {
      for (RenderObject? node = endpoint; node != null; node = node.parent) {
        if (node is RenderBox && !node.hasSize) return null;
      }
    }
    return _geometry(anchor, overlay);
  }

  void _observeAnchorAfterFrame() {
    if (_anchorCheckQueued || !_portal.isShowing || !mounted) return;
    _anchorCheckQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _anchorCheckQueued = false;
      if (!mounted || !_portal.isShowing) return;
      // A route transition can insert a transform whose layout has not run
      // during the portal build. Read its matrix only after layout.
      final geometry = _readGeometry();
      if (geometry != null && geometry != _lastGeometry) {
        setState(() => _lastGeometry = geometry);
      }
      if (_open || _animation.isAnimating || _lastGeometry == null) {
        _observeAnchorAfterFrame();
      }
    });
  }

  bool _accordionContentHidden = false;
  bool _accordionWasHiddenWhileOpen = false;
  bool _anchorVisible = true;
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: widget.enterDuration,
    reverseDuration: widget.exitDuration,
  );
  late final CurvedAnimation _curved = CurvedAnimation(
    parent: _animation,
    curve: widget.enterCurve,
    reverseCurve: widget.exitCurve,
  );
  Alignment _scaleAlignment = Alignment.center;
  Offset? _anchorPoint;
  bool _open = false;
  bool _wasEverOpen = false;
  FocusNode? _returnFocus;
  SeedOverlayDismissReason? _requestedDismissReason;
  bool _overlayHadFocus = false;
  bool _triggerHadFocus = false;
  bool _menuTabExited = false;
  late SeedOverlayPlacement _placement = (
    side: widget.side,
    align: widget.align,
  );
  SeedOverlaySide get _resolvedSide => _placement.side;
  Alignment get _transformOrigin {
    if (!widget.scaleFromPlacement &&
        !widget.isMenuTrigger &&
        widget is! SeedPopoverAnchoredOverlay) {
      return widget.scaleFromAnchor ? _scaleAlignment : Alignment.center;
    }
    final cross = switch (_placement.align) {
      SeedOverlayAlign.start => -1.0,
      SeedOverlayAlign.center => 0.0,
      SeedOverlayAlign.end => 1.0,
    };
    return switch (_resolvedSide) {
      SeedOverlaySide.top => Alignment(cross, 1),
      SeedOverlaySide.bottom => Alignment(cross, -1),
      SeedOverlaySide.left => Alignment(1, cross),
      SeedOverlaySide.right => Alignment(-1, cross),
    };
  }

  bool get _desired => widget.open ?? widget.controller?.isOpen ?? _open;
  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_controllerChanged);
    _listenToSharedFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          (widget.open ?? widget.controller?.isOpen ?? widget.defaultOpen)) {
        _show();
      } else if (mounted && !widget.lazyMount) {
        // The retained child needs its anchor and overlay laid out first.
        setState(() => _lastGeometry = _readGeometry());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = Visibility.of(context);
    if (visible != _anchorVisible) {
      _anchorVisible = visible;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || (!_open && !_animation.isAnimating)) return;
        if (_anchorVisible) {
          _portal.show();
          _observeAnchorAfterFrame();
        } else {
          _portal.hide();
        }
        setState(() {});
      });
    }
    _accordionContentHidden =
        SeedAccordionContentFocusScope.maybeOf(context)?.hidden ?? false;
    if (_accordionContentHidden && _open && widget.tabExitsContent) {
      _accordionWasHiddenWhileOpen = true;
      // The Accordion removed its content from traversal, not from the focus
      // tree. Its floating Menu retains keyboard focus while visually hidden.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _open && _accordionContentHidden) {
          final owners = _menuEscapeScopes[_menuEscapeScope]?.owners;
          if (owners != null && owners.length > 1) {
            // Multiple simultaneously open child menus retain the route's
            // existing topmost-only Escape dispatcher, not competing popup
            // focus requests from sibling portals.
            _menuEscapeScope?.requestFocus();
          } else {
            _contentFocus.requestFocus();
          }
        }
      });
    }
    final parent = SeedOverlayScope.maybeOf(context);
    // The nearest anchored parent already cascades via its own scope. Only
    // direct children should also observe a modal route leaving the stack.
    final children = parent?.tapGroup == null && parent?.isPopover != true
        ? context
              .dependOnInheritedWidgetOfExactType<SeedModalParent>()
              ?.children
        : null;
    if (!identical(children, _modalChildren)) {
      _modalChildren?.remove(_onModalClosed);
      _modalChildren = children;
      children?.add(_onModalClosed);
    }
    // A controlled child may decline dismissal. Placement updates during
    // the same parent exit must not send the request again.
    if (children != null || parent == null || parent.isOpen) {
      _closedParentCycle = null;
    } else if (_open && _closedParentCycle == null) {
      final cycle = Object();
      _closedParentCycle = cycle;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(cycle, _closedParentCycle)) {
          _request(false, SeedOverlayDismissReason.parentClosed);
        }
      });
    }
    for (final position in _scrollPositions) {
      position.removeListener(_refresh);
    }
    _scrollPositions.clear();
    _ancestorTapGroups.clear();
    context.visitAncestorElements((element) {
      if (element.widget case SeedOverlayScope(:final tapGroup?)) {
        _ancestorTapGroups.add(tapGroup);
      }
      if (element is StatefulElement && element.state is ScrollableState) {
        final position = (element.state as ScrollableState).position;
        _scrollPositions.add(position);
        position.addListener(_refresh);
      }
      return true;
    });
  }

  void _refresh() {
    if (mounted && (_open || _animation.isAnimating)) setState(() {});
  }

  // A composite trigger may have several independent buttons. Prefer the
  // opener on return only while it is still a usable member of this trigger.
  Iterable<FocusNode> get _triggerCandidates => _triggerFocus.descendants.where(
    (node) =>
        node is! FocusScopeNode && node.context != null && node.canRequestFocus,
  );

  Iterable<FocusNode> get _triggerStops => _triggerCandidates.where(
    (node) => !node.skipTraversal || _accordionContentHidden,
  );

  bool _focusAtTriggerBoundary({required bool backwards}) {
    if (!backwards && !_accordionContentHidden) return _focusAfterTrigger();
    final stops = _triggerStops;
    final opener = _returnFocus;
    final target = opener != null && stops.contains(opener)
        ? opener
        : stops.firstOrNull;
    if (target == null) return false;
    target.requestFocus();
    return true;
  }

  bool _traverseContent({required bool backwards}) {
    final current = FocusManager.instance.primaryFocus;
    if (current == null) return false;
    if (current != _contentFocus) {
      if (backwards ? current.previousFocus() : current.nextFocus()) {
        return true;
      }
      if (backwards) {
        _contentFocus.requestFocus();
        return true;
      }
    } else if (!backwards) {
      // The surface itself comes before the controls. Let Flutter find the
      // first control using the consumer's traversal groups and policy.
      final policy = FocusTraversalGroup.maybeOfNode(current);
      if (policy != null) {
        final first = policy.findFirstFocus(current, ignoreCurrentFocus: true);
        if (first != null &&
            first != current &&
            first.canRequestFocus &&
            !first.skipTraversal) {
          policy.requestFocusCallback(first);
          return true;
        }
      }
    }
    return _focusAtTriggerBoundary(backwards: backwards);
  }

  // Focus also notifies when focusability changes. Only act on real losses.
  void _onContentFocusChange(bool focused) {
    final lost = _overlayHadFocus && !focused;
    _overlayHadFocus = focused;
    if (focused) _menuTabExited = false;
    if (!lost) return;
    if (widget.closeOnFocusOut) {
      _checkFocusOut();
    } else if ((widget.isMenuTrigger || widget is SeedSelectAnchoredOverlay) &&
        widget.contentFocusable &&
        !_accordionContentHidden &&
        FocusManager.instance.primaryFocus != null &&
        FocusManager.instance.primaryFocus is! FocusScopeNode &&
        _escapeLayer.ownsOutsidePress &&
        _requestedDismissReason == null &&
        _outsideTapRoutes.isEmpty) {
      // A nested popup taking focus must not close its parent.
      _checkFocusOut();
    }
  }

  void _onTriggerFocusChange(bool focused) {
    final lost = _triggerHadFocus && !focused;
    _triggerHadFocus = focused;
    // Menu handles Tab in content itself, but reverse Tab returns to the
    // trigger first. The next move can leave without notifying content.
    if (lost && (widget.isMenuTrigger || widget.closeOnFocusOut)) {
      _checkFocusOut();
    }
  }

  bool _sharedHadFocus = false;

  void _listenToSharedFocus() {
    widget.sharedFocusNode?.addListener(_onSharedFocusChange);
    _onSharedFocusChange();
  }

  void _onSharedFocusChange() {
    final focused = widget.sharedFocusNode?.hasFocus ?? false;
    final lost = _sharedHadFocus && !focused;
    _sharedHadFocus = focused;
    if (lost && (widget.closeOnFocusOut || widget.isMenuTrigger)) {
      _checkFocusOut();
    }
  }

  bool get _hasBoundaryFocus =>
      _overlayFocus.hasFocus ||
      _triggerFocus.hasFocus ||
      (widget.sharedFocusNode?.hasFocus ?? false);

  void _checkFocusOut() {
    if (!_open || _menuTabExited || _hasBoundaryFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_open || _menuTabExited || _hasBoundaryFocus) return;
      if (!widget.closeOnFocusOut &&
          (!_escapeLayer.ownsOutsidePress ||
              _outsideTapRoutes.isNotEmpty ||
              _requestedDismissReason != null)) {
        return;
      }
      _request(false, SeedOverlayDismissReason.focusOut);
    });
  }

  // React's non-modal FloatingFocusManager always lets Tab leave the menu
  // for the tab stop after its trigger. Resolve it after the parent rebuilds
  // so controlled dismissal and changes to the page's focus order can commit.
  void _focusAfterMenuTrigger() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusAfterTrigger();
    });
  }

  bool _focusAfterTrigger() {
    final route = ModalRoute.of(context);
    if (route?.isCurrent == false) return false;
    // A menu opened with the pointer may have no Tab stop. Use its
    // skipped control as the origin without adding it to the Tab order.
    final trigger =
        _triggerStops.lastOrNull ??
        (widget.isMenuTrigger ? _triggerCandidates.lastOrNull : null);
    if (trigger == null) return false;
    // The portal can still be in the focus tree when a controlled parent
    // accepts next frame, or indefinitely when it refuses.
    final triggerTraversable = _triggerFocus.descendantsAreTraversable;
    final traversable = _overlayFocus.descendantsAreTraversable;
    _overlayFocus.skipTraversal = true;
    _overlayFocus.descendantsAreTraversable = false;
    try {
      trigger.requestFocus();
      final routeScope = FocusScope.of(route?.subtreeContext ?? context);
      FocusNode current = trigger;
      FocusNode traversalStart = trigger;
      var scope = trigger.nearestScope;
      while (scope != null && scope != routeScope) {
        final policy = FocusTraversalGroup.maybeOfNode(traversalStart);
        if (policy?.findLastFocus(traversalStart, ignoreCurrentFocus: true) !=
            current) {
          break;
        }
        // An inner scope's last control continues after that scope while
        // the enclosing route retains its own traversal edge behavior.
        final parent = scope.enclosingScope;
        if (parent == null || parent == FocusManager.instance.rootScope) {
          break;
        }
        current = scope;
        traversalStart = parent;
        scope = parent;
      }
      // The traversal policy may order siblings differently from the
      // widget tree. Keep only the current stop as the starting point.
      _triggerFocus.descendantsAreTraversable = false;
      traversalStart.nextFocus();
      return true;
    } finally {
      _triggerFocus.descendantsAreTraversable = triggerTraversable;
      _overlayFocus.descendantsAreTraversable = traversable;
      _overlayFocus.skipTraversal = false;
    }
  }

  @override
  void didUpdateWidget(SeedAnchoredOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sharedFocusNode != widget.sharedFocusNode) {
      oldWidget.sharedFocusNode?.removeListener(_onSharedFocusChange);
      _listenToSharedFocus();
    }
    _curved.curve = widget.enterCurve;
    _curved.reverseCurve = widget.exitCurve;
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_controllerChanged);
      widget.controller?.addListener(_controllerChanged);
    }
    if (_open && _desired && !oldWidget.restoreFocus && widget.restoreFocus) {
      // A hover-opened flyout can take keyboard focus without reopening.
      _captureFocusedTrigger();
    }
    if (_desired != _open) {
      final reason =
          _requestedDismissReason ??
          widget.controller?.reason ??
          SeedOverlayDismissReason.programmatic;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _desired ? _show() : _hide(reason);
        }
      });
    }
  }

  void _controllerChanged() {
    if (!mounted || widget.open != null) return;
    widget.controller!.isOpen ? _show() : _hide(widget.controller!.reason);
  }

  void _request(bool open, SeedOverlayDismissReason reason) {
    if (open && widget.disabled) return;
    if (!open &&
        (!_open || !_desired || widget.canClose?.call(reason) == false)) {
      return;
    }
    if (!open && widget.open != null) {
      _requestedDismissReason = reason;
      // A controlled parent commits its response during the next build. Keep
      // that request's reason through the build, but discard rejected requests.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _requestedDismissReason = null;
      });
    }
    widget.onOpenChanged?.call(open, reason);
    if (widget.open != null) return;
    if (widget.controller != null) {
      open ? widget.controller!.open() : widget.controller!.close(reason);
    } else {
      open ? _show() : _hide(reason);
    }
  }

  void _show() {
    if (_open) return;
    _wasEverOpen = true;
    _menuTabExited = false;
    _accordionWasHiddenWhileOpen = false;
    _returnFocus = FocusManager.instance.primaryFocus;
    setState(() => _open = true);
    _syncContentPointer();
    if (_anchorVisible) _portal.show();
    _escapeLayer.show(
      context,
      dismissAnchor: () => _request(false, SeedOverlayDismissReason.escapeKey),
      isVisible: _isAnchorVisible,
    );
    _observeAnchorAfterFrame();
    _bindMenuEscapeScope();
    _animation.duration =
        widget._skipTransition(true) || MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : widget.enterDuration;
    _animation.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_open) return;
      _bindMenuEscapeScope();
      // SeedPressable requests focus before invoking its callback. Flutter
      // applies that request asynchronously, so the opening callback may still
      // see the outside control that was focused before the trigger was tapped.
      _captureFocusedTrigger();
      if (_anchorVisible && widget.autoFocus && widget.contentFocusable) {
        _contentFocus.requestFocus();
      }
    });
  }

  void _captureFocusedTrigger() {
    final focused = FocusManager.instance.primaryFocus;
    if (focused != null && focused.ancestors.contains(_triggerFocus)) {
      _returnFocus = focused;
    }
  }

  bool _isAnchorVisible() {
    if (!_anchorVisible) return false;
    final anchor = _anchorKey.currentContext?.findRenderObject();
    if (anchor == null || !anchor.attached) return false;
    for (var node = anchor.parent; node != null; node = node.parent) {
      if (node is RenderOffstage && node.offstage) return false;
    }
    return true;
  }

  void _onTapOutside(PointerDownEvent event) {
    if (widget._confirmOutsideTap && event.buttons != kPrimaryButton) return;
    if (!_escapeLayer.claimOutsidePress(event)) return;
    final drag = widget._dragOutside && event.kind == PointerDeviceKind.touch;
    final defer = widget._confirmOutsideTap || drag;
    if (defer && widget.closeOnInteractOutside) {
      _trackOutsideTap(event, drag: drag);
    }
    if (widget._confirmOutsideTap || widget._dragOutside) {
      SeedSelectAnchoredOverlay.protectModalBarrier(context, event);
    } else if (widget._consumeOutsideTapsInModal) {
      final route = ModalRoute.of(context);
      if (route is PopupRoute<dynamic> && route.barrierDismissible) {
        // Claim the press before consuming it, so an inactive layer cannot
        // interfere with the gesture owned by its descendant.
        _consumeOutsideTap(event);
      }
    }
    if (!defer && widget.closeOnInteractOutside) {
      _request(false, SeedOverlayDismissReason.outside);
    }
  }

  void _trackOutsideTap(PointerDownEvent down, {required bool drag}) {
    final router = GestureBinding.instance.pointerRouter;
    final slop = drag
        ? 10.0
        : computeHitSlop(down.kind, MediaQuery.maybeGestureSettingsOf(context));
    void track(PointerEvent event) {
      final movedTooFar = (event.position - down.position).distance > slop;
      if (event is PointerMoveEvent && !movedTooFar) return;
      if (event is! PointerMoveEvent &&
          event is! PointerUpEvent &&
          event is! PointerCancelEvent) {
        return;
      }
      router.removeRoute(down.pointer, _outsideTapRoutes.remove(down.pointer)!);
      final dismiss = drag
          ? event is! PointerCancelEvent
          : event is PointerUpEvent && !movedTooFar;
      if (dismiss &&
          widget.closeOnInteractOutside &&
          _escapeLayer.ownsOutsidePress) {
        _request(false, SeedOverlayDismissReason.outside);
      }
    }

    _outsideTapRoutes[down.pointer] = track;
    router.addRoute(down.pointer, track);
  }

  void _cancelOutsideTaps() {
    final router = GestureBinding.instance.pointerRouter;
    _outsideTapRoutes.forEach(router.removeRoute);
    _outsideTapRoutes.clear();
  }

  void _syncContentPointer() {
    // A second pointer can arrive before Flutter rebuilds the portal.
    final pointer =
        _contentPointerKey.currentContext?.findRenderObject()
            as RenderIgnorePointer?;
    pointer?.ignoring = !_open;
  }

  bool _finishExit() {
    if (!mounted || _open || !_animation.isAnimating) return false;
    // Complete the pending reverse future so _hide can clean up its portal.
    _animation.stop(canceled: false);
    _animation.value = 0;
    return true;
  }

  Future<void> _hide(SeedOverlayDismissReason reason) async {
    if (!_open) return;
    _unbindMenuEscapeScope();
    _escapeLayer.hide();
    _cancelOutsideTaps();
    setState(() {
      _open = false;
      _focusLastMenuItem = false;
    });
    // Disabling a focused scope restores its previously focused sibling
    // (usually the trigger). A blank outside press should restart traversal
    // in the enclosing scope. Respect a pending focus request from the press.
    if (reason == SeedOverlayDismissReason.outside &&
        _overlayFocus.hasFocus &&
        _overlayFocus.enclosingScope?.focusedChild == _overlayFocus) {
      _overlayFocus.unfocus(disposition: UnfocusDisposition.scope);
    }
    _syncContentPointer();
    _animation.reverseDuration =
        widget._skipTransition(false, finishExit: _finishExit) ||
            MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : widget.exitDuration;
    try {
      await _animation.reverse().orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted || _open) return;
    if (_portal.isShowing) _portal.hide();
    setState(() {});
    if (widget.restoreFocus &&
        reason != SeedOverlayDismissReason.outside &&
        reason != SeedOverlayDismissReason.focusOut &&
        reason != SeedOverlayDismissReason.parentClosed) {
      var target = _returnFocus;
      // A Menu that outlived a temporarily collapsed Accordion should return
      // Escape focus to its original trigger even if the parent reopened in
      // the meantime. Ordinary overlays retain their existing return target.
      if (_accordionWasHiddenWhileOpen &&
          widget.tabExitsContent &&
          reason == SeedOverlayDismissReason.escapeKey) {
        for (final node in _triggerFocus.descendants) {
          if (node.canRequestFocus) {
            target = node;
            break;
          }
        }
      }
      // Touch activation need not focus a Flutter button before it opens the
      // overlay. Returning to a parent focus container loses the trigger's tab
      // stop; React Popover returns to its trigger in this path as well.
      // Preserve a previously focused control, including explicit external
      // focus, and use the trigger only when no control had focus on opening.
      if (target == null ||
          target is FocusScopeNode ||
          _triggerFocus.ancestors.contains(target)) {
        for (final node in _triggerFocus.descendants) {
          if (node.canRequestFocus &&
              (!node.skipTraversal || _accordionContentHidden)) {
            target = node;
            break;
          }
        }
      }
      if (target?.context != null) target!.requestFocus();
    }
  }

  @override
  void dispose() {
    widget.sharedFocusNode?.removeListener(_onSharedFocusChange);
    _modalChildren?.remove(_onModalClosed);
    _unbindMenuEscapeScope();
    _escapeLayer.hide();
    _cancelOutsideTaps();
    widget.controller?.removeListener(_controllerChanged);
    for (final position in _scrollPositions) {
      position.removeListener(_refresh);
    }
    _curved.dispose();
    _animation.dispose();
    _overlayFocus.dispose();
    _contentFocus.dispose();
    _triggerFocus.dispose();
    super.dispose();
  }

  Widget _includeInAncestorTapRegions(Widget child) {
    // A portal paints outside its ancestors' render subtrees. Register it
    // with each ancestor's group while keeping its own dismissal boundary.
    for (final group in _ancestorTapGroups) {
      child = TapRegion(
        enabled: _open && _anchorVisible,
        groupId: group,
        child: child,
      );
    }
    return child;
  }

  @override
  Widget build(BuildContext context) {
    Widget floatingBuilder() {
      final geometry = _readGeometry() ?? _lastGeometry;
      if (geometry == null) {
        return const Positioned.fill(child: SizedBox.shrink());
      }
      _lastGeometry = geometry;
      final (rect, insets, overlaySize) = geometry;
      final content = Builder(builder: widget.overlayBuilder);
      final floating = KeyedSubtree(
        key: _floatingKey,
        child: Offstage(
          offstage:
              !_portal.isShowing ||
              !_anchorVisible ||
              (!_open && !_animation.isAnimating),
          child: TickerMode(
            enabled: _open || _animation.isAnimating,
            child: _SeedFloatingLayout(
              delegate: SeedOverlayPositionDelegate(
                anchor: rect.translate(widget._horizontalOffset, 0),
                side: widget.side,
                align: widget.align,
                gap: widget.gap,
                flip: widget.flip,
                flipFallbackSides: widget.flipFallbackSides,
                flipFallbackPlacements: widget.flipFallbackPlacements,
                shift: widget.shift,
                limitShift:
                    !widget.isMenuTrigger &&
                    widget is! SeedSelectAnchoredOverlay,
                textDirection: Directionality.of(context),
                maxWidth: widget.maxWidth,
                maxHeight: widget.maxHeight,
                fitMinExtent: widget.fitMinExtent,
                insets: insets,
                onPosition: (offset, size) {
                  // Floating UI caps each inset at half the remaining space
                  // minus a pixel so even a narrow card has a valid interval.
                  double arrowStart(double center, double extent) {
                    final travel = math.max(0.0, extent - 12);
                    final padding = widget.arrowPadding.clamp(
                      0.0,
                      math.max(0.0, travel / 2 - 1),
                    );
                    return (center - 6)
                        .clamp(padding, travel - padding)
                        .toDouble();
                  }

                  final point = Offset(
                    arrowStart(rect.center.dx - offset.dx, size.width),
                    arrowStart(rect.center.dy - offset.dy, size.height),
                  );
                  final x = size.width > 0
                      ? ((point.dx + 6) / size.width * 2 - 1).clamp(-1.0, 1.0)
                      : 0.0;
                  final y = size.height > 0
                      ? ((point.dy + 6) / size.height * 2 - 1).clamp(-1.0, 1.0)
                      : 0.0;
                  final origin = switch (_resolvedSide) {
                    SeedOverlaySide.top => Alignment(x, 1),
                    SeedOverlaySide.bottom => Alignment(x, -1),
                    SeedOverlaySide.left => Alignment(1, y),
                    SeedOverlaySide.right => Alignment(-1, y),
                  };
                  if (_anchorPoint != point || _scaleAlignment != origin) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted &&
                          (_anchorPoint != point ||
                              _scaleAlignment != origin)) {
                        setState(() {
                          _anchorPoint = point;
                          _scaleAlignment = origin;
                        });
                      }
                    });
                  }
                },
                onResolvedPlacement: (placement) {
                  if (placement != _placement) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && _placement != placement) {
                        setState(() => _placement = placement);
                      }
                    });
                  }
                },
              ),
              child: TapRegion(
                enabled: _open && _anchorVisible,
                groupId: _tapGroup,
                onTapOutside:
                    widget.closeOnInteractOutside || widget._confirmOutsideTap
                    ? _onTapOutside
                    : null,
                child: _includeInAncestorTapRegions(
                  CallbackShortcuts(
                    // Escape also reaches the scope itself when it is focused.
                    bindings: {
                      const SingleActivator(LogicalKeyboardKey.escape): () =>
                          _request(false, SeedOverlayDismissReason.escapeKey),
                    },
                    child: FocusScope(
                      canRequestFocus:
                          _open && _anchorVisible && widget.contentFocusable,
                      descendantsAreFocusable:
                          _open && _anchorVisible && widget.contentFocusable,
                      // The focusability gate already removes closed stops.
                      // Toggling inherited skipTraversal can stick to Focus
                      // widgets that reuse an external node across openings.
                      node: _overlayFocus,
                      onFocusChange: _onContentFocusChange,
                      child: Focus(
                        focusNode: _contentFocus,
                        skipTraversal: true,
                        canRequestFocus:
                            _open && _anchorVisible && widget.contentFocusable,
                        onKeyEvent: (node, event) {
                          if (_open &&
                              event is KeyDownEvent &&
                              event.logicalKey == LogicalKeyboardKey.tab) {
                            // React Menu uses Tab to leave its roving menu
                            // items, closing the popup and continuing to the
                            // next control in the parent dialog. Ordinary
                            // Popovers retain their internal tab traversal.
                            if (widget.tabExitsContent) {
                              if (HardwareKeyboard.instance.isShiftPressed) {
                                // React reverse-Tab returns to MenuTrigger
                                // while keeping the popup open.
                                if (_focusAtTriggerBoundary(backwards: true)) {
                                  return KeyEventResult.handled;
                                }
                              } else {
                                _menuTabExited = true;
                                if (_accordionContentHidden) {
                                  _focusAtTriggerBoundary(backwards: false);
                                } else {
                                  _focusAfterMenuTrigger();
                                }
                                _request(
                                  false,
                                  SeedOverlayDismissReason.focusOut,
                                );
                                return KeyEventResult.handled;
                              }
                            }
                            if (_traverseContent(
                              backwards:
                                  HardwareKeyboard.instance.isShiftPressed,
                            )) {
                              return KeyEventResult.handled;
                            }
                          }
                          return KeyEventResult.ignored;
                        },
                        child: FadeTransition(
                          opacity: _curved,
                          child: AnimatedBuilder(
                            animation: _animation,
                            builder: (context, child) => Transform.scale(
                              alignment: _transformOrigin,
                              scale: Tween<double>(
                                begin:
                                    _animation.status == AnimationStatus.reverse
                                    ? widget.exitScale ?? widget.enterScale
                                    : widget.enterScale,
                                end: 1,
                              ).evaluate(_curved),
                              child: child,
                            ),
                            child: IgnorePointer(
                              key: _contentPointerKey,
                              ignoring: !_open,
                              child: ExcludeSemantics(
                                excluding: !_open,
                                child: Material(
                                  type: MaterialType.transparency,
                                  child: SeedOverlayScope(
                                    side: _resolvedSide,
                                    isPopover:
                                        widget is SeedPopoverAnchoredOverlay,
                                    isOpen: _open,
                                    focusLastMenuItem: _focusLastMenuItem,
                                    anchorPoint: _anchorPoint,
                                    tapGroup: _tapGroup,
                                    close: (reason) {
                                      // Select proposes Tab dismissal before
                                      // traversal, even if its parent refuses.
                                      if (widget is SeedSelectAnchoredOverlay &&
                                          reason ==
                                              SeedOverlayDismissReason
                                                  .focusOut) {
                                        _menuTabExited = true;
                                      }
                                      _request(false, reason);
                                    },
                                    child: widget.matchReferenceWidth
                                        ? SizedBox(
                                            width: rect.width,
                                            child: content,
                                          )
                                        : content,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      return _portal.isShowing
          ? Positioned.fill(child: floating)
          : Positioned.fromRect(
              rect: Offset.zero & overlaySize,
              child: floating,
            );
    }

    // OverlayPortal creates a viewport-sized semantics node even when its
    // child is offstage. Move the same subtree beside the trigger while
    // hidden, keeping the overlay's layout bounds and the trigger's size.
    final retain = _wasEverOpen ? !widget.unmountOnExit : !widget.lazyMount;
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        _buildPortal((_) => floatingBuilder()),
        if (!_portal.isShowing && (retain || _open || _animation.isAnimating))
          floatingBuilder(),
      ],
    );
  }

  // The trigger is inside the TapRegion. A touch drag there still counts
  // as an outside interaction, while an ordinary tap belongs to the toggle.
  PointerDownEvent? _referenceTouch;
  bool _referenceDragged = false;
  bool _referenceDismissed = false;

  Widget _reference(Widget child) {
    if (!widget.isMenuTrigger) return child;
    return Listener(
      onPointerDown: (event) {
        if (_open &&
            event.kind == PointerDeviceKind.touch &&
            _referenceTouch == null &&
            _escapeLayer.ownsOutsidePress) {
          _referenceTouch = event;
          _referenceDragged = false;
          _referenceDismissed = false;
        }
      },
      onPointerMove: (event) {
        final down = _referenceTouch;
        if (down == null || down.pointer != event.pointer) return;
        final distance = (event.position - down.position).distance;
        if (distance > 5) _referenceDragged = true;
        if (distance > 10) _finishReferenceTouch(event);
      },
      onPointerUp: _finishReferenceTouch,
      onPointerCancel: _finishReferenceTouch,
      child: child,
    );
  }

  void _finishReferenceTouch(PointerEvent event) {
    if (_referenceTouch?.pointer != event.pointer) return;
    if (event is! PointerMoveEvent) {
      _referenceTouch = null;
      // Tap recognizers run after raw pointer dispatch. Suppress only the
      // synthetic activation from this drag, including after a rebuild.
      scheduleMicrotask(() {
        if (_referenceTouch == null) _referenceDragged = false;
      });
    }
    if (_referenceDragged &&
        !_referenceDismissed &&
        event is! PointerCancelEvent &&
        _escapeLayer.ownsOutsidePress) {
      _referenceDismissed = true;
      _request(false, SeedOverlayDismissReason.outside);
    }
  }

  Widget _trigger() {
    final child = widget.triggerBuilder(context, _open, () {
      if (_referenceDragged) return;
      _focusLastMenuItem = false;
      _request(!_open, SeedOverlayDismissReason.trigger);
    });
    return widget.isMenuTrigger
        ? SeedPopoverAnchoredOverlay.describeTrigger(_open, child)
        : Semantics(child: child);
  }

  Widget _buildPortal(WidgetBuilder builder) => OverlayPortal(
    controller: _portal,
    overlayChildBuilder: builder,
    child: CallbackShortcuts(
      // Tooltip / HelpBubble autoFocus=false retains focus at its trigger.
      bindings: _open
          ? {
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  _request(false, SeedOverlayDismissReason.escapeKey),
            }
          : const {},
      child: TapRegion(
        groupId: _tapGroup,
        child: Focus(
          focusNode: _triggerFocus,
          onFocusChange: _onTriggerFocusChange,
          canRequestFocus: false,
          onKeyEvent: (node, event) {
            if (widget.isMenuTrigger &&
                !widget.disabled &&
                !_open &&
                event is KeyDownEvent &&
                (event.logicalKey == LogicalKeyboardKey.arrowDown ||
                    event.logicalKey == LogicalKeyboardKey.arrowUp)) {
              _focusLastMenuItem =
                  event.logicalKey == LogicalKeyboardKey.arrowUp;
              _request(true, SeedOverlayDismissReason.trigger);
              return KeyEventResult.handled;
            }
            // An open React popover stays immediately after its trigger in the
            // keyboard tab order. Flutter Web can otherwise advance from the
            // trigger straight to the following page button after a reverse
            // Tab exits the portal, leaving the still-open popup behind.
            if (!_open ||
                !widget.tabEntersContent ||
                !widget.contentFocusable ||
                event is! KeyDownEvent ||
                event.logicalKey != LogicalKeyboardKey.tab ||
                HardwareKeyboard.instance.isShiftPressed) {
              return KeyEventResult.ignored;
            }
            final focused = FocusManager.instance.primaryFocus;
            if (focused == null || !focused.ancestors.contains(node)) {
              return KeyEventResult.ignored;
            }
            _contentFocus.requestFocus();
            return KeyEventResult.handled;
          },
          // A single trigger must receive its parent's *vertical* constraints.
          // Wrapping it in a Column would measure it with an unbounded main
          // axis: a 50px intrinsic InputButton then overflows a 40px toolbar
          // (e.g. TablePagination at a large text scale). Only use a Column
          // when the caller explicitly supplies a separate anchor widget.
          child: _reference(
            widget.anchor == null
                ? KeyedSubtree(key: _anchorKey, child: _trigger())
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      KeyedSubtree(key: _anchorKey, child: widget.anchor!),
                      _trigger(),
                    ],
                  ),
          ),
        ),
      ),
    ),
  );
}

/// Positions content relative to [anchor] within inset viewport bounds.
///
/// The delegate applies [flip], [flipFallbackSides] and [shift] as requested;
/// layout callback hooks expose the chosen side and position.
class SeedOverlayPositionDelegate extends SingleChildLayoutDelegate {
  /// Configures viewport positioning and optional resolved-position callbacks.
  SeedOverlayPositionDelegate({
    required this.anchor,
    required this.insets,
    this.side = SeedOverlaySide.bottom,
    this.align = SeedOverlayAlign.center,
    this.gap = 8,
    this.flip = true,
    this.flipFallbackSides,
    this.flipFallbackPlacements,
    this.shift = true,
    this.textDirection = TextDirection.ltr,
    this.maxWidth,
    this.maxHeight,
    this.fitMinExtent,
    this.onResolved,
    this.onResolvedPlacement,
    this.limitShift = true,
    this.onPosition,
  });

  /// Anchor bounds in this delegate's overlay coordinate space.
  final Rect anchor;

  /// Insets reserved from the available viewport.
  final EdgeInsets insets;

  /// Preferred side of the anchor.
  final SeedOverlaySide side;

  /// Placement alignment along the cross axis.
  final SeedOverlayAlign align;

  /// Distance from the anchor in logical pixels.
  final double gap;

  /// Side flipping and viewport shifting behavior.
  final bool flip, shift;

  /// Explicit ordered fallback sides; null keeps the legacy opposite-only flip.
  final List<SeedOverlaySide>? flipFallbackSides;

  /// Ordered side/alignment pairs. Takes precedence over [flipFallbackSides].
  final List<SeedOverlayPlacement>? flipFallbackPlacements;

  /// Determines start/end alignment for horizontal text flow.
  final TextDirection textDirection;

  /// Optional size limits and minimum preferred-side space before flipping.
  final double? maxWidth, maxHeight, fitMinExtent;

  /// Reports the selected side after resolving fallback placement.
  final ValueChanged<SeedOverlaySide>? onResolved;

  /// Reports the resolved side and alignment together.
  final ValueChanged<SeedOverlayPlacement>? onResolvedPlacement;

  /// Keep at least one edge touching the reference along the cross axis.
  final bool limitShift;

  bool get _orderedFlip =>
      flip && (flipFallbackPlacements != null || flipFallbackSides != null);

  /// Reports the final top-left offset and measured size.
  final void Function(Offset, Size)? onPosition;

  /// Computes the available viewport rectangle after applying [insets].
  Rect bounds(Size size) {
    final left = insets.left.clamp(0.0, size.width);
    final top = insets.top.clamp(0.0, size.height);
    return Rect.fromLTRB(
      left,
      top,
      (size.width - insets.right).clamp(left, size.width),
      (size.height - insets.bottom).clamp(top, size.height),
    );
  }

  /// Returns the geometrically opposite placement side.
  SeedOverlaySide opposite(SeedOverlaySide side) => switch (side) {
    SeedOverlaySide.top => SeedOverlaySide.bottom,
    SeedOverlaySide.bottom => SeedOverlaySide.top,
    SeedOverlaySide.left => SeedOverlaySide.right,
    SeedOverlaySide.right => SeedOverlaySide.left,
  };

  /// Returns available space between [anchor] and bounds [b] on [side].
  double space(SeedOverlaySide side, Rect b) => math.max(0, switch (side) {
    SeedOverlaySide.top => anchor.top - b.top - gap,
    SeedOverlaySide.bottom => b.bottom - anchor.bottom - gap,
    SeedOverlaySide.left => anchor.left - b.left - gap,
    SeedOverlaySide.right => b.right - anchor.right - gap,
  });
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final b = bounds(constraints.biggest);
    if (_orderedFlip) {
      // With perpendicular fallbacks, constraining width to the requested
      // horizontal side would crush the bubble before the vertical candidates
      // are evaluated. Measure within the viewport instead.
      return BoxConstraints.loose(
        Size(
          math.min(maxWidth ?? double.infinity, b.width),
          math.min(maxHeight ?? double.infinity, b.height),
        ),
      );
    }
    final fits = fitMinExtent != null && space(side, b) >= fitMinExtent!;
    final available = flip && !fits
        ? math.max(space(side, b), space(opposite(side), b))
        : space(side, b);
    final vertical =
        side == SeedOverlaySide.top || side == SeedOverlaySide.bottom;
    return BoxConstraints.loose(
      Size(
        math.min(maxWidth ?? double.infinity, vertical ? b.width : available),
        math.min(maxHeight ?? double.infinity, vertical ? available : b.height),
      ),
    );
  }

  Offset _unshiftedPosition(SeedOverlayPlacement placement, Size childSize) {
    final candidate = placement.side;
    final start = placement.align == SeedOverlayAlign.start;
    final end = placement.align == SeedOverlayAlign.end;
    final leading = textDirection == TextDirection.rtl
        ? anchor.right - childSize.width
        : anchor.left;
    final trailing = textDirection == TextDirection.rtl
        ? anchor.left
        : anchor.right - childSize.width;
    final vertical =
        candidate == SeedOverlaySide.top || candidate == SeedOverlaySide.bottom;
    final x = vertical
        ? (start
              ? leading
              : end
              ? trailing
              : anchor.center.dx - childSize.width / 2)
        : candidate == SeedOverlaySide.left
        ? anchor.left - gap - childSize.width
        : anchor.right + gap;
    final y = vertical
        ? (candidate == SeedOverlaySide.top
              ? anchor.top - gap - childSize.height
              : anchor.bottom + gap)
        : start
        ? anchor.top
        : end
        ? anchor.bottom - childSize.height
        : anchor.center.dy - childSize.height / 2;
    return Offset(x, y);
  }

  SeedOverlayPlacement _resolvePlacement(Size size, Size childSize) {
    final b = bounds(size);
    if (_orderedFlip) {
      final candidates = <SeedOverlayPlacement>{
        (side: side, align: align),
        ...?flipFallbackPlacements,
        if (flipFallbackPlacements == null)
          for (final fallback in flipFallbackSides!)
            (side: fallback, align: align),
      };
      // React's floating-ui flip runs before shift and checks both the main
      // axis and cross-axis overflows. A candidate may have room on its side
      // but still project beyond the top/bottom (or left/right) edge.
      //
      // Preserve the caller's order for the first fully fitting candidate;
      // with no perfect candidate, use floating-ui's bestFit approach:
      // minimize the sum of positive overflow distances.
      var best = candidates.first;
      var leastOverflow = double.infinity;
      for (final candidate in candidates) {
        final vertical =
            candidate.side == SeedOverlaySide.top ||
            candidate.side == SeedOverlaySide.bottom;
        final requiredExtent =
            fitMinExtent ?? (vertical ? childSize.height : childSize.width);
        final mainOverflow = math.max(
          0.0,
          requiredExtent - space(candidate.side, b),
        );
        final raw = _unshiftedPosition(candidate, childSize);
        final crossOverflow = vertical
            ? math.max(0.0, b.left - raw.dx) +
                  math.max(0.0, raw.dx + childSize.width - b.right)
            : math.max(0.0, b.top - raw.dy) +
                  math.max(0.0, raw.dy + childSize.height - b.bottom);
        final totalOverflow = mainOverflow + crossOverflow;
        if (totalOverflow <= 0) {
          best = candidate;
          break;
        }
        if (totalOverflow < leastOverflow) {
          leastOverflow = totalOverflow;
          best = candidate;
        }
      }
      return best;
    } else {
      final vertical =
          side == SeedOverlaySide.top || side == SeedOverlaySide.bottom;
      final extent = vertical ? childSize.height : childSize.width;
      // With fitMinExtent, React's size() first caps the content at
      // max(fitMinExtent, available). Content shorter than the requested
      // side's space never overflows, so flip() keeps that side.
      final resolved =
          flip &&
              extent > space(side, b) &&
              (fitMinExtent == null || space(side, b) < fitMinExtent!) &&
              space(opposite(side), b) > space(side, b)
          ? opposite(side)
          : side;
      return (side: resolved, align: align);
    }
  }

  Offset _positionForPlacement(
    Size size,
    Size childSize,
    SeedOverlayPlacement placement,
  ) {
    final resolved = placement.side;
    onResolvedPlacement?.call(placement);
    final b = bounds(size);
    onResolved?.call(resolved);
    final vertical =
        resolved == SeedOverlaySide.top || resolved == SeedOverlaySide.bottom;
    final raw = _unshiftedPosition(placement, childSize);
    var x = raw.dx;
    var y = raw.dy;
    if (shift) {
      // floating-ui's shift(mainAxis:true) is along the axis perpendicular
      // to placement. Clamping the placement axis instead would detach the
      // bubble from its anchor when even the best candidate has too little
      // room, breaking the directional arrow and requested gutter.
      // Its limitShift() limiter also prevents a viewport collision from
      // shifting the entire popup past the reference. During nested scrolling
      // the reference can be only partly visible: prefer attachment over
      // pushing the popup completely inside the viewport safe padding.
      if (vertical) {
        x = x.clamp(b.left, math.max(b.left, b.right - childSize.width));
        if (limitShift) {
          x = x.clamp(anchor.left - childSize.width, anchor.right);
        }
      } else {
        y = y.clamp(b.top, math.max(b.top, b.bottom - childSize.height));
        if (limitShift) {
          y = y.clamp(anchor.top - childSize.height, anchor.bottom);
        }
      }
    }
    onPosition?.call(Offset(x, y), childSize);
    return Offset(x, y);
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      _positionForPlacement(
        size,
        childSize,
        _resolvePlacement(size, childSize),
      );

  @override
  bool shouldRelayout(SeedOverlayPositionDelegate oldDelegate) =>
      anchor != oldDelegate.anchor ||
      insets != oldDelegate.insets ||
      side != oldDelegate.side ||
      align != oldDelegate.align ||
      textDirection != oldDelegate.textDirection ||
      gap != oldDelegate.gap ||
      flip != oldDelegate.flip ||
      !listEquals(flipFallbackSides, oldDelegate.flipFallbackSides) ||
      !listEquals(flipFallbackPlacements, oldDelegate.flipFallbackPlacements) ||
      onResolvedPlacement != oldDelegate.onResolvedPlacement ||
      limitShift != oldDelegate.limitShift ||
      shift != oldDelegate.shift ||
      maxWidth != oldDelegate.maxWidth ||
      maxHeight != oldDelegate.maxHeight ||
      fitMinExtent != oldDelegate.fitMinExtent ||
      onResolved != oldDelegate.onResolved ||
      onPosition != oldDelegate.onPosition;
}

/// Applies floating-ui's flip-before-size order when perpendicular, ordered
/// fallbacks are available. Measuring once at viewport size is necessary to
/// choose a placement without prematurely crushing its content. A second
/// child layout then applies the *chosen side's* remaining main-axis space,
/// equivalent to size() running after flip(). No pixels are silently clipped
/// or repositioned across the anchor's placement axis.
class _SeedFloatingLayout extends StatelessWidget {
  const _SeedFloatingLayout({required this.delegate, required this.child});

  final SeedOverlayPositionDelegate delegate;
  final Widget child;

  @override
  Widget build(BuildContext context) => delegate._orderedFlip
      ? _SeedAdaptiveFloatingLayout(delegate: delegate, child: child)
      : CustomSingleChildLayout(delegate: delegate, child: child);
}

class _SeedAdaptiveFloatingLayout extends SingleChildRenderObjectWidget {
  const _SeedAdaptiveFloatingLayout({
    required this.delegate,
    required super.child,
  });

  final SeedOverlayPositionDelegate delegate;

  @override
  _RenderSeedAdaptiveFloatingLayout createRenderObject(BuildContext context) =>
      _RenderSeedAdaptiveFloatingLayout(delegate);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSeedAdaptiveFloatingLayout renderObject,
  ) {
    renderObject.delegate = delegate;
  }
}

class _RenderSeedAdaptiveFloatingLayout extends RenderShiftedBox {
  _RenderSeedAdaptiveFloatingLayout(this._delegate) : super(null);

  SeedOverlayPositionDelegate _delegate;
  set delegate(SeedOverlayPositionDelegate next) {
    if (!_delegate.shouldRelayout(next) && !next.shouldRelayout(_delegate)) {
      _delegate = next;
      return;
    }
    _delegate = next;
    markNeedsLayout();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    final content = child;
    if (content == null) return;

    final b = _delegate.bounds(size);
    final fullWidth = math.min(_delegate.maxWidth ?? double.infinity, b.width);
    final fullHeight = math.min(
      _delegate.maxHeight ?? double.infinity,
      b.height,
    );
    content.layout(
      BoxConstraints.loose(Size(fullWidth, fullHeight)),
      parentUsesSize: true,
    );
    final placement = _delegate._resolvePlacement(size, content.size);
    final resolved = placement.side;
    final vertical =
        resolved == SeedOverlaySide.top || resolved == SeedOverlaySide.bottom;
    final remaining = _delegate.space(resolved, b);
    // Always use the measured placement, even when content shrinks enough
    // that a *different* placement could now fit. Re-flipping after size()
    // would reverse the middleware order and oscillate between sides.
    content.layout(
      BoxConstraints.loose(
        Size(
          vertical ? fullWidth : math.min(fullWidth, remaining),
          vertical ? math.min(fullHeight, remaining) : fullHeight,
        ),
      ),
      parentUsesSize: true,
    );
    (content.parentData! as BoxParentData).offset = _delegate
        ._positionForPlacement(size, content.size, placement);
  }
}

/// An action which participates in its nearest overlay's controlled close policy.
///
/// [onPressed] executes first. If [onAction] then returns `false`, dismissal is
/// cancelled; otherwise [closeOnPressed] requests an `action` close via the
/// nearest [SeedOverlayScope].
class SeedOverlayAction extends StatelessWidget {
  /// Creates an overlay-aware action button.
  const SeedOverlayAction({
    super.key,
    required this.label,
    this.onPressed,
    this.onAction,
    this.closeOnPressed = true,
    this.enabled = true,
    this.loading = false,
    this._variant,
    this.size = SeedButtonSize.medium,
  });

  /// Visible action label.
  final String label;

  /// Immediate button activation callback.
  final VoidCallback? onPressed;

  /// Optional gate evaluated after [onPressed]; `false` prevents dismissal.
  final bool Function()? onAction;

  /// Dismissal behavior, enabled state and loading state, respectively.
  final bool closeOnPressed, enabled, loading;

  final SeedButtonVariant? _variant;

  /// Explicit variant or the standalone default. In a Popover, an omitted
  /// variant renders as brandSolid without changing the other action aliases.
  SeedButtonVariant get variant => _variant ?? SeedButtonVariant.neutralSolid;

  /// Button size, `medium` by default.
  final SeedButtonSize size;
  @override
  Widget build(BuildContext context) => SeedButton(
    label: label,
    variant:
        _variant == null &&
            (SeedOverlayScope.maybeOf(context)?.isPopover ?? false)
        ? SeedButtonVariant.brandSolid
        : variant,
    size: size,
    enabled: enabled,
    loading: loading,
    onPressed: () {
      onPressed?.call();
      if (onAction?.call() == false) return;
      if (context.mounted && closeOnPressed) {
        SeedOverlayScope.maybeOf(context)
            ?.close(SeedOverlayDismissReason.action);
      }
    },
  );
}

/// Dialog action alias for the shared [SeedOverlayAction] behavior.
typedef SeedDialogAction = SeedOverlayAction;

/// Popover action alias for the shared [SeedOverlayAction] behavior.
typedef SeedPopoverAction = SeedOverlayAction;

/// Bottom-sheet action alias for the shared [SeedOverlayAction] behavior.
typedef SeedBottomSheetAction = SeedOverlayAction;
