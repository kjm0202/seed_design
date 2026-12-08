import 'dart:math' as math;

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

  /// Whether the owning overlay is visibly open.
  final bool isOpen;

  /// Optional resolved anchor point in overlay coordinates.
  final Offset? anchorPoint;

  /// Whether a menu was opened with the upward arrow key.
  final bool focusLastMenuItem;

  /// Reads the nearest scope, or null outside overlay content.
  static SeedOverlayScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SeedOverlayScope>();
  @override
  bool updateShouldNotify(SeedOverlayScope oldWidget) =>
      side != oldWidget.side ||
      isOpen != oldWidget.isOpen ||
      tapGroup != oldWidget.tapGroup ||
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
    this.shift = true,
    this.maxWidth,
    this.maxHeight,
    this.fitMinExtent,
    this.autoFocus = true,
    this.contentFocusable = true,
    this.restoreFocus = true,
    this.closeOnInteractOutside = true,
    this.closeOnFocusOut = false,
    this.tabExitsContent = false,
    this.skipAnimation = false,
    this.enterScale = 0.95,
    this.exitScale,
    this.enterCurve = Curves.linear,
    this.exitCurve = Curves.linear,
    this.scaleFromAnchor = false,
    this.enterDuration = SeedDuration.d3,
    this.exitDuration = SeedDuration.d2,
  }) : onOpenChanged = onOpenChange ?? onOpenChanged,
       assert(onOpenChange == null || onOpenChanged == null);

  /// Enables menu-specific arrow-key opening and expanded trigger semantics.
  @protected
  bool get isMenuTrigger => false;

  bool get _consumeOutsideTapsInModal => true;
  bool get _consumeOnlyModalBarrier => false;
  bool get _confirmOutsideTap => false;
  bool _skipTransition(bool opening, {bool Function()? finishExit}) =>
      skipAnimation;
  double get _horizontalOffset => 0;
  bool get _matchAnchorWidth => false;

  /// Builds the trigger with its current visibility and a toggle callback.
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

  /// Optional upper bounds on floating content width and height.
  final double? maxWidth, maxHeight;

  /// Shrinks to the requested side instead of flipping, until less than this
  /// extent remains, like floating-ui's size middleware before flip.
  final double? fitMinExtent;

  /// Whether the overlay content can receive keyboard or accessibility focus.
  /// Disable for descriptive content such as a tooltip.
  final bool contentFocusable;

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

  /// Entrance and exit durations; defaults are `d3` and `d2`.
  final Duration enterDuration, exitDuration;
  @override
  State<SeedAnchoredOverlay> createState() => _SeedAnchoredOverlayState();
}

/// Internal anchored overlay for Popover's completed outside taps.
class SeedPopoverAnchoredOverlay extends SeedAnchoredOverlay {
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
    super.align,
    super.flip,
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
  });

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
    required super.maxWidth,
    required super.onOpenChange,
    required this.skipTransition,
    required bool keepOpenOnContentHover,
  }) : _consumeOutsideTapsInModal = keepOpenOnContentHover,
       super(
         gap: 4,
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
       _matchAnchorWidth = matchWidth,
       super(
         gap: menuOffset.dy,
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
  final bool _matchAnchorWidth;

  @override
  bool get _consumeOnlyModalBarrier => true;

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
  final GlobalKey _anchorKey = GlobalKey();
  final GlobalKey _contentPointerKey = GlobalKey();
  final Object _ownTapGroup = Object();
  final Set<Object> _ancestorTapGroups = {};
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
  (Rect, EdgeInsets)? _lastGeometry;
  bool _anchorCheckQueued = false;

  // Insets are measured from the window edges, not the edges of a nested
  // Overlay. SafeArea can also consume the anchor's MediaQuery.padding.
  (Rect, EdgeInsets) _geometry(RenderBox anchor, RenderBox overlay) {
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
    );
  }

  (Rect, EdgeInsets)? _readGeometry() {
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
  // Whether the content scope held focus at its last focus notification.
  bool _overlayHadFocus = false;
  bool _menuTabExited = false;
  late SeedOverlaySide _resolvedSide = widget.side;
  bool get _desired => widget.open ?? widget.controller?.isOpen ?? _open;
  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_controllerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          (widget.open ?? widget.controller?.isOpen ?? widget.defaultOpen)) {
        _show();
      } else if (mounted) {
        _syncClosedPresence();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _anchorVisible = Visibility.of(context);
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
    if (parent != null && !parent.isOpen && _open) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _request(false, SeedOverlayDismissReason.parentClosed);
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
    if (mounted && _open) setState(() {});
  }

  // A non-modal popover participates in the page's tab order directly after
  // its trigger. OverlayPortal descendants can be excluded from Flutter's
  // default traversal, so move to a real page focus target at the boundary.
  bool _focusAtTriggerBoundary({required bool backwards}) {
    if (_accordionContentHidden) {
      for (final target in _triggerFocus.descendants) {
        if (target.canRequestFocus) {
          target.requestFocus();
          return true;
        }
      }
    }
    final scope = _triggerFocus.nearestScope;
    if (scope == null) return false;
    final outside = scope.descendants
        .where(
          (node) =>
              node.canRequestFocus &&
              !node.skipTraversal &&
              // The floating scope wraps the content and is not a page stop.
              !identical(node, _overlayFocus) &&
              !node.ancestors.contains(_overlayFocus),
        )
        .toList();
    final trigger = _triggerFocus.descendants.where(
      (node) => node.canRequestFocus && !node.skipTraversal,
    );
    if (trigger.isEmpty) return false;
    final index = outside.indexOf(trigger.first);
    if (index == -1) return false;
    final destination = backwards ? index : index + 1;
    if (destination >= outside.length) return false;
    outside[destination].requestFocus();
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

  // React's non-modal FloatingFocusManager always lets Tab leave the menu
  // for the tab stop after its trigger. Resolve it after the parent rebuilds
  // so controlled dismissal and changes to the page's focus order can commit.
  void _focusAfterMenuTrigger() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      if (route?.isCurrent == false) return;
      final trigger = _triggerFocus.descendants
          .where((node) => node.context != null && node.canRequestFocus)
          .firstOrNull;
      if (trigger == null) return;

      // The portal can still be in the focus tree when a controlled parent
      // accepts next frame, or indefinitely when it refuses.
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
        traversalStart.nextFocus();
      } finally {
        _overlayFocus.descendantsAreTraversable = traversable;
        _overlayFocus.skipTraversal = false;
      }
    });
  }

  void _syncClosedPresence() {
    if (_open || _animation.isAnimating) return;
    if (_wasEverOpen ? widget.unmountOnExit : widget.lazyMount) {
      if (_portal.isShowing) _portal.hide();
    } else if (!_portal.isShowing) {
      _portal.show();
      _observeAnchorAfterFrame();
    }
  }

  @override
  void didUpdateWidget(SeedAnchoredOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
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
    } else if (!_open &&
        (oldWidget.lazyMount != widget.lazyMount ||
            oldWidget.unmountOnExit != widget.unmountOnExit)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_desired) _syncClosedPresence();
      });
    }
  }

  void _controllerChanged() {
    if (!mounted || widget.open != null) return;
    widget.controller!.isOpen ? _show() : _hide(widget.controller!.reason);
  }

  void _request(bool open, SeedOverlayDismissReason reason) {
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
    _portal.show();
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
    if (widget._confirmOutsideTap) {
      if (widget.closeOnInteractOutside) {
        _trackOutsideTap(event);
      } else {
        // A pinned Popover still owns the press. Only shield the enclosing
        // scrim so ordinary controls in that dialog remain interactive.
        SeedSelectAnchoredOverlay.protectModalBarrier(context, event);
        return;
      }
    }
    if (widget._consumeOnlyModalBarrier) {
      SeedSelectAnchoredOverlay.protectModalBarrier(context, event);
    } else if (widget._consumeOutsideTapsInModal) {
      final route = ModalRoute.of(context);
      if (route is PopupRoute<dynamic> && route.barrierDismissible) {
        // Claim the press before consuming it, so an inactive layer cannot
        // interfere with the gesture owned by its descendant.
        _consumeOutsideTap(event);
      }
    }
    if (!widget._confirmOutsideTap) {
      _request(false, SeedOverlayDismissReason.outside);
    }
  }

  void _trackOutsideTap(PointerDownEvent down) {
    final router = GestureBinding.instance.pointerRouter;
    final slop = computeHitSlop(
      down.kind,
      MediaQuery.maybeGestureSettingsOf(context),
    );
    void track(PointerEvent event) {
      final movedTooFar = (event.position - down.position).distance > slop;
      if (event is PointerMoveEvent && !movedTooFar) return;
      if (event is! PointerMoveEvent &&
          event is! PointerUpEvent &&
          event is! PointerCancelEvent) {
        return;
      }
      router.removeRoute(down.pointer, _outsideTapRoutes.remove(down.pointer)!);
      if (event is PointerUpEvent &&
          !movedTooFar &&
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
    _syncClosedPresence();
    if (_portal.isShowing) setState(() {});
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
  Widget build(BuildContext context) => OverlayPortal(
    controller: _portal,
    overlayChildBuilder: (overlayContext) {
      final geometry = _readGeometry() ?? _lastGeometry;
      if (geometry == null) return const SizedBox.shrink();
      _lastGeometry = geometry;
      final (rect, insets) = geometry;
      final content = Builder(builder: widget.overlayBuilder);
      return Positioned.fill(
        child: Offstage(
          offstage: !_anchorVisible || (!_open && !_animation.isAnimating),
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
                shift: widget.shift,
                textDirection: Directionality.of(context),
                maxWidth: widget.maxWidth,
                maxHeight: widget.maxHeight,
                fitMinExtent: widget.fitMinExtent,
                insets: insets,
                onPosition: (offset, size) {
                  final point = Offset(
                    (rect.center.dx - offset.dx - 6).clamp(
                      widget.arrowPadding,
                      math.max(
                        widget.arrowPadding,
                        size.width - widget.arrowPadding - 12,
                      ),
                    ),
                    (rect.center.dy - offset.dy - 6).clamp(
                      widget.arrowPadding,
                      math.max(
                        widget.arrowPadding,
                        size.height - widget.arrowPadding - 12,
                      ),
                    ),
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
                onResolved: (side) {
                  if (side != _resolvedSide) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && _resolvedSide != side) {
                        setState(() => _resolvedSide = side);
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
                      onFocusChange: (focused) {
                        // Focus also notifies when canRequestFocus follows
                        // _open, reporting false for a scope that never held
                        // focus (e.g. a hover reopen). Only a real loss of
                        // focus is a focus-out.
                        final lost = _overlayHadFocus && !focused;
                        _overlayHadFocus = focused;
                        if (focused) _menuTabExited = false;
                        if (lost &&
                            !_menuTabExited &&
                            widget.closeOnFocusOut &&
                            _open) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted &&
                                _open &&
                                !_overlayFocus.hasFocus &&
                                !_triggerFocus.hasFocus) {
                              _request(
                                false,
                                SeedOverlayDismissReason.focusOut,
                              );
                            }
                          });
                        }
                      },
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
                                for (final target
                                    in _triggerFocus.descendants) {
                                  if (target.canRequestFocus &&
                                      (!target.skipTraversal ||
                                          _accordionContentHidden)) {
                                    target.requestFocus();
                                    return KeyEventResult.handled;
                                  }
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
                              alignment: widget.scaleFromAnchor
                                  ? _scaleAlignment
                                  : Alignment.center,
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
                                    isOpen: _open,
                                    focusLastMenuItem: _focusLastMenuItem,
                                    anchorPoint: _anchorPoint,
                                    tapGroup: _tapGroup,
                                    close: (reason) => _request(false, reason),
                                    child: widget._matchAnchorWidth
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
    },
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
          canRequestFocus: false,
          onKeyEvent: (node, event) {
            if (widget.isMenuTrigger &&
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
                !widget.autoFocus ||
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
          child: widget.anchor == null
              ? KeyedSubtree(
                  key: _anchorKey,
                  child: Semantics(
                    expanded: widget.isMenuTrigger ? _open : null,
                    child: widget.triggerBuilder(context, _open, () {
                      _focusLastMenuItem = false;
                      _request(!_open, SeedOverlayDismissReason.trigger);
                    }),
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KeyedSubtree(key: _anchorKey, child: widget.anchor!),
                    Semantics(
                      expanded: widget.isMenuTrigger ? _open : null,
                      child: widget.triggerBuilder(context, _open, () {
                        _focusLastMenuItem = false;
                        _request(!_open, SeedOverlayDismissReason.trigger);
                      }),
                    ),
                  ],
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
    this.shift = true,
    this.textDirection = TextDirection.ltr,
    this.maxWidth,
    this.maxHeight,
    this.fitMinExtent,
    this.onResolved,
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

  /// Determines start/end alignment for horizontal text flow.
  final TextDirection textDirection;

  /// Optional size limits and minimum preferred-side space before flipping.
  final double? maxWidth, maxHeight, fitMinExtent;

  /// Reports the selected side after resolving fallback placement.
  final ValueChanged<SeedOverlaySide>? onResolved;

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
    if (flip && flipFallbackSides != null) {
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

  Offset _unshiftedPosition(SeedOverlaySide candidate, Size childSize) {
    final start = align == SeedOverlayAlign.start;
    final end = align == SeedOverlayAlign.end;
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

  SeedOverlaySide _resolveSide(Size size, Size childSize) {
    final b = bounds(size);
    final SeedOverlaySide resolved;
    if (flip && flipFallbackSides != null) {
      final candidates = <SeedOverlaySide>{
        side,
        for (final candidate in flipFallbackSides!)
          if (candidate != side) candidate,
      }.toList();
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
            candidate == SeedOverlaySide.top ||
            candidate == SeedOverlaySide.bottom;
        final requiredExtent =
            fitMinExtent ?? (vertical ? childSize.height : childSize.width);
        final mainOverflow = math.max(
          0.0,
          requiredExtent - space(candidate, b),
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
      resolved = best;
    } else {
      final vertical =
          side == SeedOverlaySide.top || side == SeedOverlaySide.bottom;
      final extent = vertical ? childSize.height : childSize.width;
      // With fitMinExtent, React's size() first caps the content at
      // max(fitMinExtent, available). Content shorter than the requested
      // side's space never overflows, so flip() keeps that side.
      resolved =
          flip &&
              extent > space(side, b) &&
              (fitMinExtent == null || space(side, b) < fitMinExtent!) &&
              space(opposite(side), b) > space(side, b)
          ? opposite(side)
          : side;
    }
    return resolved;
  }

  Offset _positionForSide(Size size, Size childSize, SeedOverlaySide resolved) {
    final b = bounds(size);
    onResolved?.call(resolved);
    final vertical =
        resolved == SeedOverlaySide.top || resolved == SeedOverlaySide.bottom;
    final raw = _unshiftedPosition(resolved, childSize);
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
        x = x.clamp(anchor.left - childSize.width, anchor.right);
      } else {
        y = y.clamp(b.top, math.max(b.top, b.bottom - childSize.height));
        y = y.clamp(anchor.top - childSize.height, anchor.bottom);
      }
    }
    onPosition?.call(Offset(x, y), childSize);
    return Offset(x, y);
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      _positionForSide(size, childSize, _resolveSide(size, childSize));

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
  Widget build(BuildContext context) =>
      delegate.flip && delegate.flipFallbackSides != null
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
    final resolved = _delegate._resolveSide(size, content.size);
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
    (content.parentData! as BoxParentData).offset = _delegate._positionForSide(
      size,
      content.size,
      resolved,
    );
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
    this.variant = SeedButtonVariant.neutralSolid,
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

  /// Visual button variant, `neutralSolid` by default.
  final SeedButtonVariant variant;

  /// Button size, `medium` by default.
  final SeedButtonSize size;
  @override
  Widget build(BuildContext context) => SeedButton(
    label: label,
    variant: variant,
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
