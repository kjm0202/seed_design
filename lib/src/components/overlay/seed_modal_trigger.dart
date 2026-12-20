import 'dart:async' show Timer;
import 'dart:ui' show SemanticsHitTestBehavior;

import 'seed_sheet_drag.dart';
import 'seed_sheet_semantics.dart';
import 'seed_side_panel.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/scheduler.dart' show SchedulerPhase, TickerFuture;
import 'package:flutter/foundation.dart' show kIsWeb;

import '../../theme/seed_theme.dart';
import '../../foundations/breakpoint/seed_breakpoint.dart';
import '../../foundations/motion/seed_motion.dart';
import 'seed_anchored_overlay.dart';
import 'seed_bottom_sheet.dart';
import 'seed_dialog.dart';
import 'seed_dialog_barrier_animation.dart';
import 'seed_dialog_safe_area.dart';
import 'seed_overlay_escape_layer.dart';

/// Route surface selected by [SeedModalTrigger]: `dialog` is centered,
/// `bottomSheet` opens from below, and `sidePanel` slides horizontally.
enum SeedModalType {
  /// Centered dialog route.
  dialog,

  /// Bottom sheet route.
  bottomSheet,

  /// Sliding edge panel.
  sidePanel,
}

/// The official `useResponsiveDialogContext` and
/// `useResponsiveSidePanelContext`: how the enclosing [SeedModalTrigger]
/// is currently presenting its content.
///
/// Available to the trigger's `builder` and everything below it.
class SeedModalScope extends InheritedWidget {
  /// Describes a modal presented as [type] that was requested as
  /// [requestedType].
  const SeedModalScope({
    super.key,
    required this.type,
    required this.requestedType,
    required super.child,
  });

  /// The presentation in use now.
  final SeedModalType type;

  /// The presentation the trigger was created for.
  final SeedModalType requestedType;

  /// The official `shouldUseBottomSheet`: true while a responsive dialog or
  /// side panel is shown as a bottom sheet because the viewport is narrow.
  bool get shouldUseBottomSheet =>
      type == SeedModalType.bottomSheet &&
      requestedType != SeedModalType.bottomSheet;

  /// The nearest modal presentation, or null outside modal content.
  static SeedModalScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SeedModalScope>();

  /// The nearest modal presentation. Throws outside modal content, like the
  /// official hooks.
  static SeedModalScope of(BuildContext context) {
    final scope = maybeOf(context);
    assert(
      scope != null,
      'SeedModalScope.of() was called outside the content of a '
      'SeedModalTrigger.',
    );
    return scope!;
  }

  @override
  bool updateShouldNotify(SeedModalScope oldWidget) =>
      type != oldWidget.type || requestedType != oldWidget.requestedType;
}

/// Controlled modal lifecycle, shared by dialogs, sheets and panels.
///
/// `open` has precedence over [controller], followed by internal state
/// initialized by [defaultOpen]. [onOpenChange] reports user requests and
/// [SeedOverlayDismissReason]; controlled callers update `open` themselves.
/// Modal variants use a Flutter popup route. Non-modal sheets and side panels use a
/// persistent overlay and allow interaction with the background.
class SeedModalTrigger extends StatefulWidget {
  /// Creates a trigger whose [builder] supplies the modal content.
  ///
  /// [dismissible] controls default backdrop/Escape policies, independently
  /// overridable by [closeOnInteractOutside] and [closeOnEscape]. [canClose]
  /// may refuse an attempted dismissal. [responsive] uses a bottom sheet below
  /// 768 logical pixels by default. Sheet-only [snapPoints], [snapController],
  /// [initialSnapIndex], and [fadeFromIndex] control snapping. When [enableDrag]
  /// is true, [handleOnly] can restrict sheet drags to the handle.
  /// System back requests sheet dismissal independently of [dismissible].
  const SeedModalTrigger({
    super.key,
    required this.triggerBuilder,
    required this.builder,
    this.type = SeedModalType.dialog,
    this.controller,
    this.open,
    this.defaultOpen = false,
    this.lazyMount = true,
    this.unmountOnExit = true,
    SeedOverlayOpenChanged? onOpenChange,
    @Deprecated('Use onOpenChange instead.')
    SeedOverlayOpenChanged? onOpenChanged,
    this.canClose,
    this.dismissible = true,
    this.closeOnInteractOutside,
    this.onBackdropTap,
    this.closeOnEscape,
    this.responsive = false,
    this.dialogBreakpoint = SeedBreakpoint.md,
    this.sidePanelBreakpoint = SeedBreakpoint.md,
    this.sidePanelModal,
    this.onAnimationEnd,
    this.modal = true,
    this.useRootNavigator = true,
    this.fromRight = true,
    this.skipAnimation = false,
    this.snapPoints,
    this.initialSnapIndex = 0,
    this.snapController,
    this.onSnapChanged,
    this.onActiveSnapChange,
    this.onSnapChange,
    this.onPositionChange,
    this.flingEnabled = true,
    this.snapToSequentialPoint = false,
    this.resolveRelease,
    this.enableDrag = true,
    this.handleOnly = false,
    this.scrollLockTimeout = const Duration(milliseconds: 100),
    this.fixed = false,
    this.repositionInputs = true,
    this.autoFocus = true,
    this.onClose,
    this.closeThreshold = .25,
    this.onDrag,
    this.onRelease,
    this.fadeFromIndex,
  }) : onOpenChanged = onOpenChange ?? onOpenChanged,
       assert(closeThreshold >= 0 && closeThreshold <= 1),
       assert(dialogBreakpoint != SeedBreakpoint.base),
       assert(sidePanelBreakpoint != SeedBreakpoint.base),
       assert(onOpenChange == null || onOpenChanged == null);

  /// Builds the trigger from context, current open state, and toggle callback.
  final Widget Function(BuildContext, bool, VoidCallback) triggerBuilder;

  /// Builds the dialog, sheet or panel contents in the overlay context.
  ///
  /// Updating this trigger refreshes the builder in the open overlay.
  final WidgetBuilder builder;

  /// Requested modal presentation type.
  final SeedModalType type;

  /// Imperative open-state owner when [open] is absent.
  final SeedOverlayController? controller;

  /// Parent-controlled open state, taking precedence over [controller].
  final bool? open;

  /// Whether to defer building the content until it is first opened.
  ///
  /// Defaults to true. A prebuilt child is offstage, cannot take focus and
  /// does not push a route. Its builder must tolerate a null ModalRoute.
  final bool lazyMount;

  /// Whether to remove the content after the exit transition (default true).
  ///
  /// Set to false to keep the child state, including unsaved input, until
  /// this trigger is removed. The route itself is still popped on close.
  final bool unmountOnExit;

  /// Initial visibility and presentation/dismissal options.
  ///
  /// [defaultOpen] is initially false. [dismissible] defaults true;
  /// [responsive] defaults false; [modal] defaults true; [fromRight] defaults
  /// true; [skipAnimation] and [handleOnly] default false.
  final bool defaultOpen,
      dismissible,
      responsive,
      modal,
      fromRight,
      skipAnimation,
      handleOnly;

  /// Minimum viewport breakpoint for a responsive centered dialog.
  final SeedBreakpoint dialogBreakpoint;

  /// Minimum viewport breakpoint for a responsive side panel.
  final SeedBreakpoint sidePanelBreakpoint;

  /// Optional override for the wide panel only, evaluated on opening.
  /// Set false with modal true for a persistent panel and a modal sheet.
  final bool? sidePanelModal;

  /// Reports completed entry (true) and exit (false) transitions.
  final ValueChanged<bool>? onAnimationEnd;

  /// Deprecated compatibility spelling of [onOpenChange].
  @Deprecated('Use onOpenChange instead.')
  final SeedOverlayOpenChanged? onOpenChanged;

  /// Visibility request callback including the dismissal cause.
  SeedOverlayOpenChanged? get onOpenChange => onOpenChanged;

  /// Returns false to prevent dismissal for a particular reason.
  final bool Function(SeedOverlayDismissReason)? canClose;

  /// Independent overrides for outside-tap and Escape dismissal; null uses
  /// [dismissible].
  final bool? closeOnInteractOutside, closeOnEscape;

  /// Whether the next modal route covers the root Navigator (default true).
  ///
  /// Set to false to keep the modal within the nearest Navigator. Persistent
  /// panels and sheets use their nearest overlay instead.
  final bool useRootNavigator;

  /// Downward displacement fraction for ordinary sheet dismissal by distance.
  final double closeThreshold;

  /// Enables user drags on a sheet, including snap resizing. Defaults to true.
  /// Turning it off preserves scrolling, handle taps and controller requests.
  final bool enableDrag;

  /// Runs after a tap on a bottom or menu sheet backdrop, even when
  /// [closeOnInteractOutside] or [canClose] prevents dismissal. A permitted
  /// close request is sent first. A non-modal sheet has no backdrop.
  final VoidCallback? onBackdropTap;

  /// Reports the fraction dragged down, or faded out for a snapping sheet.
  final ValueChanged<double>? onDrag;

  /// Reports whether a drag settled open before owner approval. Snapping
  /// sheets report true even if the release requests dismissal.
  final ValueChanged<bool>? onRelease;

  /// Optional fractional or pixel snap stops for a bottom sheet.
  final List<SeedSheetSnapPoint>? snapPoints;

  /// Initial snap stop index, `0` by default.
  final int initialSnapIndex;

  /// Snap stop where the modal backdrop reaches full opacity.
  final int? fadeFromIndex;

  /// Programmatic snap controller, owned and disposed by its creator.
  final SeedSheetController? snapController;

  /// Notified when a bottom sheet selects a new snap index.
  final ValueChanged<int>? onSnapChanged;

  /// Reports the target index and height when a snap starts.
  final SeedSheetSnapCallback? onActiveSnapChange;

  /// Reports the index and height once a snap completes.
  final SeedSheetSnapCallback? onSnapChange;

  /// Receives the visible height of a snapping sheet in logical pixels.
  final ValueChanged<double>? onPositionChange;

  /// Whether release velocity affects snapping. Defaults to true.
  final bool flingEnabled;

  /// Suppresses the fast-swipe shortcut to the first or last snap stop.
  final bool snapToSequentialPoint;

  /// Web retry delay after a rejected drag at zero translation.
  /// Set to [Duration.zero] to disable it. The opening guard is independent.
  final Duration scrollLockTimeout;

  /// Keeps the top of a sheet in place as the keyboard appears when possible.
  final bool fixed;

  /// Reserves space under a bottom sheet for the keyboard. Defaults to true.
  final bool repositionInputs;

  /// Requests focus on the sheet surface when it opens. Child autofocus
  /// and modal focus containment are independent of this setting.
  final bool autoFocus;

  /// While presented as a bottom sheet, reports a drawer close request
  /// before [onOpenChange] for an outside
  /// press, Escape, drag, final handle tap or closing parent. Explicit close
  /// buttons and owner updates do not fire this callback. For the completed
  /// exit transition use [onAnimationEnd].
  final VoidCallback? onClose;

  /// Optional drag release policy for snapping sheets.
  final SeedSheetReleaseResolver? resolveRelease;
  @override
  State<SeedModalTrigger> createState() => _SeedModalTriggerState();
}

/// Trigger for a dialog, responsive to a bottom sheet below 768px by default.
class SeedDialogTrigger extends SeedModalTrigger {
  /// Creates a dialog trigger with `responsive: true` by default.
  ///
  /// For the centered dialog, [modal] controls background accessibility and
  /// focus containment without removing its backdrop. Changes apply while
  /// open. The responsive bottom sheet keeps its own modal presentation.
  const SeedDialogTrigger({
    super.key,
    required super.triggerBuilder,
    required super.builder,
    super.controller,
    super.open,
    super.defaultOpen,
    super.lazyMount,
    super.unmountOnExit,
    super.onOpenChange,
    @Deprecated('Use onOpenChange instead.') super.onOpenChanged,
    super.canClose,
    super.dismissible,
    super.closeOnInteractOutside,
    super.closeOnEscape,
    super.modal,
    super.responsive = true,
    super.dialogBreakpoint,
    super.useRootNavigator,
    super.skipAnimation,
  }) : super(type: SeedModalType.dialog);
}

/// Dialog trigger with an initially non-dismissible backdrop, suitable for alerts.
class SeedAlertDialogTrigger extends SeedModalTrigger {
  /// Creates an alert trigger (`dismissible: false`, `closeOnEscape: true`).
  ///
  /// Setting [modal] to false lets the underlying page receive focus while
  /// retaining the alert's backdrop, lifecycle and dismissal policies.
  const SeedAlertDialogTrigger({
    super.key,
    required super.triggerBuilder,
    required super.builder,
    super.controller,
    super.open,
    super.defaultOpen,
    super.lazyMount,
    super.unmountOnExit,
    super.onOpenChange,
    @Deprecated('Use onOpenChange instead.') super.onOpenChanged,
    super.canClose,
    super.dismissible = false,
    super.modal,
    super.closeOnInteractOutside,
    super.closeOnEscape = true,
    super.useRootNavigator,
    super.skipAnimation,
  }) : super(type: SeedModalType.dialog);
}

/// Trigger for a bottom-sheet route with optional snap stops.
class SeedBottomSheetTrigger extends SeedModalTrigger {
  /// Creates a sheet trigger; snap behavior is enabled by [SeedModalTrigger.snapPoints].
  ///
  /// Updating [modal] while open changes the backdrop and focus boundary
  /// without remounting the sheet or repeating its entrance.
  const SeedBottomSheetTrigger({
    super.key,
    required super.triggerBuilder,
    required super.builder,
    super.controller,
    super.open,
    super.defaultOpen,
    super.lazyMount,
    super.unmountOnExit,
    super.onOpenChange,
    @Deprecated('Use onOpenChange instead.') super.onOpenChanged,
    super.canClose,
    super.dismissible,
    super.closeOnInteractOutside,
    super.closeOnEscape,
    super.useRootNavigator,
    super.skipAnimation,
    super.modal,
    super.onAnimationEnd,
    super.snapPoints,
    super.initialSnapIndex,
    super.snapController,
    super.onSnapChanged,
    super.onActiveSnapChange,
    super.onSnapChange,
    super.onPositionChange,
    super.enableDrag,
    super.flingEnabled,
    super.snapToSequentialPoint,
    super.resolveRelease,
    super.handleOnly,
    super.scrollLockTimeout,
    super.fixed,
    super.repositionInputs,
    super.autoFocus,
    super.onClose,
    super.onBackdropTap,
    super.closeThreshold,
    super.onDrag,
    super.onRelease,
    super.fadeFromIndex,
  }) : super(type: SeedModalType.bottomSheet);
}

/// Trigger for a side panel that adapts to a bottom sheet on narrow screens.
class SeedSidePanelTrigger extends SeedModalTrigger {
  /// Creates a panel trigger with `responsive: true` by default.
  ///
  /// Set `modal: false` to use a persistent panel without a backdrop.
  /// Changes to `modal` take effect the next time the panel opens.
  /// `closeOnEscape` also applies to unhandled Escape in the current route's
  /// background while the persistent panel is the topmost overlay.
  const SeedSidePanelTrigger({
    super.key,
    required super.triggerBuilder,
    required super.builder,
    super.controller,
    super.open,
    super.defaultOpen,
    super.lazyMount,
    super.unmountOnExit,
    super.onOpenChange,
    @Deprecated('Use onOpenChange instead.') super.onOpenChanged,
    super.canClose,
    super.dismissible,
    super.closeOnInteractOutside,
    super.closeOnEscape,
    super.responsive = true,
    super.sidePanelBreakpoint,
    super.sidePanelModal,
    super.modal,
    super.onAnimationEnd,
    super.useRootNavigator,
    super.fromRight,
    super.skipAnimation,
  }) : super(type: SeedModalType.sidePanel);
}

/// Trigger for a menu-sheet surface using bottom-sheet presentation.
class SeedMenuSheetTrigger extends SeedModalTrigger {
  /// Creates a menu-sheet trigger with normal modal dismissal policies.
  const SeedMenuSheetTrigger({
    super.key,
    required super.triggerBuilder,
    required super.builder,
    super.controller,
    super.open,
    super.defaultOpen,
    super.lazyMount,
    super.unmountOnExit,
    super.onOpenChange,
    @Deprecated('Use onOpenChange instead.') super.onOpenChanged,
    super.canClose,
    super.dismissible,
    super.closeOnEscape,
    super.closeOnInteractOutside,
    super.onBackdropTap,
    super.enableDrag,
    super.useRootNavigator,
    super.skipAnimation,
    super.onAnimationEnd,
  }) : super(type: SeedModalType.bottomSheet);
}

class _SeedModalTriggerState extends State<SeedModalTrigger>
    with SingleTickerProviderStateMixin {
  bool _open = false;

  SeedModalType _typeFor(BuildContext context) =>
      widget.responsive &&
          SeedBreakpoint.of(context) <
              (widget.type == SeedModalType.sidePanel
                  ? widget.sidePanelBreakpoint
                  : widget.dialogBreakpoint)
      ? SeedModalType.bottomSheet
      : widget.type;

  final _children = <VoidCallback>{};
  Set<VoidCallback>? _siblings;
  final _persistentFocus = FocusNode(skipTraversal: true);
  final _sheetScope = FocusScopeNode();
  final _sheetFade = ValueNotifier(1.0);
  FocusNode? _returnFocus;
  SeedModalType _persistentType = SeedModalType.sidePanel;
  _SeedManagedRoute? _route;
  Timer? _sheetOpening;
  int _presentation = 0;
  final _persistentContentKey = GlobalKey();
  bool _wasEverOpen = false;
  bool _deferredOpen = false;
  final _mountKey = GlobalKey();
  final _bodyKey = GlobalKey();
  OverlayEntry? _standby;
  _SeedManagedRoute? _exiting;

  bool get _retain => _wasEverOpen ? !widget.unmountOnExit : !widget.lazyMount;

  // A separate overlay entry keeps a retained child out of the host route.
  // Its PopScopes must not veto Back on the page containing the trigger.
  void _syncStandby() {
    if (!mounted ||
        _open ||
        _route != null ||
        _exiting != null ||
        _persistent.isShowing) {
      return;
    }
    if (!_retain) {
      _removeStandby();
    } else if (_standby != null) {
      _standby!.markNeedsBuild();
    } else {
      final entry = OverlayEntry(maintainState: true, builder: _buildStandby);
      _standby = entry;
      // A nested Navigator is still inside the outer page's ModalRoute.
      // Use the root overlay only while hidden to isolate child PopScopes.
      Navigator.of(context, rootNavigator: true).overlay!.insert(entry);
    }
  }

  Widget _buildStandby(BuildContext overlayContext) {
    if (!mounted || _standby == null) return const SizedBox.shrink();
    return Positioned.fill(
      child: Visibility(
        visible: false,
        maintainState: true,
        child: InheritedTheme.captureAll(
          context,
          Material(
            type: MaterialType.transparency,
            child: Center(
              child: _content(
                overlayContext,
                _typeFor(overlayContext),
                mountKey: _mountKey,
                bodyKey: widget.responsive ? _bodyKey : null,
                hidden: true,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _removeStandby() {
    _standby?.remove();
    _standby?.dispose();
    _standby = null;
  }

  // Transfer the GlobalKey in the same frame the route leaves the overlay.
  // Waiting for Route.completed would already have disposed the child.
  void _afterPop(_SeedManagedRoute route) {
    final animation = route.animation;
    if (animation == null || animation.status != AnimationStatus.reverse) {
      _syncStandby();
      return;
    }
    _exiting = route;
    void onStatus(AnimationStatus status) {
      if (status != AnimationStatus.dismissed) return;
      animation.removeStatusListener(onStatus);
      if (!identical(_exiting, route)) return;
      _exiting = null;
      _syncStandby();
    }

    animation.addStatusListener(onStatus);
  }

  // PopScope notifies every subscriber on the route. Only the last sheet
  // handles back, including when its trigger lives in another managed modal.
  static final _sheetsByRoute = Expando<List<_SeedModalTriggerState>>();
  List<_SeedModalTriggerState>? _persistentSheets;

  void _unregisterSheet() {
    _persistentSheets?.remove(this);
    _persistentSheets = null;
    FocusManager.instance.removeListener(_containSheetFocus);
  }

  void _containSheetFocus() {
    if (!mounted ||
        !_open ||
        !widget.modal ||
        _sheetScope.hasFocus ||
        !_persistentEscapeLayer.isTop) {
      return;
    }
    final target = FocusManager.instance.primaryFocus?.context;
    if (target != null &&
        target.mounted &&
        ModalRoute.of(target) == ModalRoute.of(context)) {
      _sheetScope.requestFocus();
    }
  }

  void _setSheetFade(double value) {
    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _persistent.isShowing) _sheetFade.value = value;
      });
    } else {
      _sheetFade.value = value;
    }
  }

  EdgeInsets _sheetInsets(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return EdgeInsets.only(
      top: widget.fixed && !widget.repositionInputs ? inset : 0,
      bottom: widget.repositionInputs ? inset : 0,
    );
  }

  void _parentClosed() {
    if (!mounted || !_open) return;
    const reason = SeedOverlayDismissReason.parentClosed;
    if (_showingSheet) widget.onClose?.call();
    widget.onOpenChange?.call(false, reason);
    if (widget.open == null) widget.controller?.close(reason);
    _hide();
  }

  void _detachLayer() {
    _siblings?.remove(_parentClosed);
    _siblings = null;
    for (final close in _children.toList()) {
      close();
    }
  }

  final OverlayPortalController _persistent = OverlayPortalController();
  final _persistentEscapeLayer = SeedOverlayEscapeLayer();
  late final AnimationController _persistentAnimation = AnimationController(
    vsync: this,
    duration: SeedDuration.d6,
    reverseDuration: SeedDuration.d6,
  );
  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_controllerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          (widget.open ?? widget.controller?.isOpen ?? widget.defaultOpen)) {
        _show();
      } else {
        _syncStandby();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A prebuilt parent must not put nested dialogs on the Navigator.
    if (Visibility.of(context) && _deferredOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _deferredOpen) _show();
      });
    }
  }

  @override
  void didUpdateWidget(SeedModalTrigger oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_controllerChanged);
      widget.controller?.addListener(_controllerChanged);
    }
    final desired =
        widget.open ?? widget.controller?.isOpen ?? (_open || _deferredOpen);
    if (!desired) _deferredOpen = false;
    final route = _route;
    if (desired != _open) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final current = widget.open ?? widget.controller?.isOpen ?? _open;
        if (current != _open) current ? _show() : _hide();
      });
    } else if (!desired && (_standby != null || _retain)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncStandby());
    } else if (desired &&
        route == null &&
        _persistentType == SeedModalType.bottomSheet) {
      if (widget.modal && !oldWidget.modal) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _containSheetFocus(),
        );
      }
      if (widget.snapPoints == null &&
          (oldWidget.snapPoints != null ||
              widget.enableDrag != oldWidget.enableDrag ||
              widget.dismissible != oldWidget.dismissible ||
              widget.handleOnly != oldWidget.handleOnly)) {
        _setSheetFade(1);
      }
    } else if (desired && route != null) {
      // The Navigator overlay is outside the trigger's build subtree.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _open && identical(_route, route) && route.isActive) {
          if (widget.snapPoints == null &&
              (oldWidget.snapPoints != null ||
                  widget.enableDrag != oldWidget.enableDrag ||
                  widget.dismissible != oldWidget.dismissible ||
                  widget.handleOnly != oldWidget.handleOnly)) {
            route.setFade(1);
          }
          route.update(
            modal: widget.modal,
            fromRight: widget.fromRight,
            dismissible: widget.closeOnInteractOutside ?? widget.dismissible,
            onBackdropTap: widget.onBackdropTap,
          );
        }
      });
    }
  }

  void _controllerChanged() {
    if (!mounted || widget.open != null || widget.controller == null) return;
    // An owner can update or replace its controller while rebuilding.
    final binding = WidgetsBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) => _controllerChanged());
      return;
    }
    widget.controller!.isOpen ? _show() : _hide();
  }

  // Responsive dialogs and panels may change surface without reopening.
  bool get _showingSheet =>
      (_route?.type ?? _persistentType) == SeedModalType.bottomSheet;

  void _request(
    bool open,
    SeedOverlayDismissReason reason, {
    bool handleClose = false,
  }) {
    if (!open &&
        ((reason == SeedOverlayDismissReason.outside &&
                !(widget.closeOnInteractOutside ?? widget.dismissible)) ||
            (reason == SeedOverlayDismissReason.escapeKey &&
                !(widget.closeOnEscape ?? widget.dismissible)) ||
            (reason == SeedOverlayDismissReason.drag && !widget.dismissible))) {
      return;
    }
    if (!open && widget.canClose?.call(reason) == false) {
      return;
    }
    if (!open &&
        _showingSheet &&
        (handleClose ||
            reason == SeedOverlayDismissReason.outside ||
            reason == SeedOverlayDismissReason.escapeKey ||
            reason == SeedOverlayDismissReason.drag)) {
      widget.onClose?.call();
    }
    widget.onOpenChanged?.call(open, reason);
    if (widget.open != null) return;
    if (widget.controller != null) {
      open ? widget.controller!.open() : widget.controller!.close(reason);
    } else {
      open ? _show() : _hide();
    }
  }

  Widget _sheetDrag(
    Widget content,
    GlobalKey key, {
    ValueChanged<double>? onProgress,
  }) {
    // Preserve form and scroll state when adding or removing the recognizer.
    final child = KeyedSubtree(key: key, child: content);
    if (!widget.enableDrag ||
        !widget.dismissible ||
        widget.snapPoints != null) {
      return child;
    }
    return SeedSheetDragDismiss(
      key: ValueKey(widget.handleOnly),
      isOpening: () => _sheetOpening != null,
      handleOnly: widget.handleOnly,
      scrollLockTimeout: widget.scrollLockTimeout,
      closeThreshold: widget.closeThreshold,
      onDrag: widget.onDrag,
      onRelease: widget.onRelease,
      onProgress: onProgress,
      restoreAfterDismissRequest: true,
      onDismiss: () => _request(false, SeedOverlayDismissReason.drag),
      child: child,
    );
  }

  // The scope sits above the builder so that the builder's own context can
  // read the resolved presentation.
  Widget _content(
    BuildContext context,
    SeedModalType type, {
    required Key mountKey,
    bool hidden = false,
    GlobalKey? bodyKey,
    ValueChanged<double>? onFade,
    bool persistent = false,
  }) => SeedModalScope(
    key: mountKey,
    type: type,
    requestedType: widget.type,
    child: Builder(
      builder: (context) => _contentBody(
        context,
        type,
        bodyKey: bodyKey,
        onFade: onFade,
        hidden: hidden,
        persistent: persistent,
      ),
    ),
  );

  Widget _contentBody(
    BuildContext context,
    SeedModalType type, {
    GlobalKey? bodyKey,
    ValueChanged<double>? onFade,
    required bool persistent,
    required bool hidden,
  }) {
    Widget responsiveBody(Widget body) =>
        bodyKey == null ? body : KeyedSubtree(key: bodyKey, child: body);
    Widget child = widget.builder(context);
    String? responsiveSemanticsLabel;
    String? responsiveHint;
    Widget? responsiveContent;
    if (type == SeedModalType.bottomSheet &&
        widget.type == SeedModalType.dialog &&
        child is SeedDialog) {
      final source = seedDialogWithBody(
        child,
        responsiveBody(child.content),
        asSheet: true,
      );
      final description = source.description;
      if (kIsWeb && source.header == null && source.title == null) {
        responsiveHint = webSheetText(description);
      }
      final actions = [
        ?source.subAction,
        ?source.secondaryAction,
        ?source.primaryAction,
      ];
      child = SeedBottomSheet(
        title: source.title,
        description: description,
        header:
            source.header ??
            (source.title == null && description != null
                ? Padding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      24,
                      source.showCloseButton ? 56 : 16,
                      16,
                    ),
                    child: Text(
                      description,
                      style: context.seedTypography.t5Regular.copyWith(
                        color: context.seedColor.fg.neutralMuted,
                      ),
                    ),
                  )
                : null),
        content: source.content,
        showCloseButton: source.showCloseButton,
        maxHeight: source.maxHeight,
        contentPadding: source.bodyPadding,
        footer:
            source.footer ??
            (actions.isEmpty
                ? null
                : Wrap(spacing: 8, runSpacing: 8, children: actions)),
      );
    } else if (widget.responsive &&
        type == SeedModalType.dialog &&
        child is SeedDialog) {
      child = seedDialogWithBody(child, responsiveBody(child.content));
    }
    if (type == SeedModalType.bottomSheet && child is SeedSidePanel) {
      final source = child;
      if (!kIsWeb) {
        responsiveSemanticsLabel = source.semanticsLabel ?? source.title;
      } else {
        responsiveSemanticsLabel =
            webSheetText(source.semanticsLabel) ??
            (source.titleWidget == null ? webSheetText(source.title) : null);
        responsiveHint = source.descriptionWidget == null
            ? webSheetText(source.description)
            : null;
      }
      child = SeedBottomSheet(
        title: source.title.isEmpty ? null : source.title,
        description: source.description?.isEmpty == true
            ? null
            : source.description,
        header:
            source.titleWidget != null ||
                source.descriptionWidget != null ||
                (source.title.isEmpty &&
                    (source.description?.isNotEmpty ?? false))
            ? Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  24,
                  source.showCloseButton ? 56 : 16,
                  16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (source.titleWidget != null || source.title.isNotEmpty)
                      DefaultTextStyle(
                        style: context.seedTypography.t8Bold.copyWith(
                          color: context.seedColor.fg.neutral,
                        ),
                        child: source.titleWidget ?? Text(source.title),
                      ),
                    if (source.descriptionWidget != null ||
                        (source.description?.isNotEmpty ?? false)) ...[
                      if (source.titleWidget != null || source.title.isNotEmpty)
                        const SizedBox(height: 8),
                      DefaultTextStyle(
                        style: context.seedTypography.t5Regular.copyWith(
                          color: context.seedColor.fg.neutralMuted,
                        ),
                        child:
                            source.descriptionWidget ??
                            Text(source.description!),
                      ),
                    ],
                  ],
                ),
              )
            : null,
        content: responsiveBody(source.body),
        footer: source.footer,
        showCloseButton: source.showCloseButton,
        onClosePressed: source.onClose,
        contentPadding:
            source.bodyPadding ?? const EdgeInsets.symmetric(horizontal: 16),
      );
    }
    if (kIsWeb &&
        child is SeedBottomSheet &&
        (responsiveSemanticsLabel != null || responsiveHint != null)) {
      responsiveContent = child.content;
    }
    if (type == SeedModalType.bottomSheet && widget.snapPoints != null) {
      child = SeedSnappingBottomSheet(
        sheet: child is SeedBottomSheet
            ? child
            : SeedBottomSheet(content: child),
        snapPoints: widget.snapPoints!,
        contentHeightFraction: .9,
        initialSnapIndex: widget.initialSnapIndex,
        controller: widget.snapController,
        onSnapChanged: widget.onSnapChanged,
        onActiveSnapChange: widget.onActiveSnapChange,
        onSnapChange: widget.onSnapChange,
        onPositionChange: widget.onPositionChange,
        enableDrag: widget.enableDrag,
        flingEnabled: widget.flingEnabled,
        snapToSequentialPoint: widget.snapToSequentialPoint,
        scrollLockTimeout: widget.scrollLockTimeout,
        resolveRelease: widget.resolveRelease,
        handleOnly: widget.handleOnly,
        onDrag: widget.onDrag,
        onRelease: widget.onRelease,
        fadeFromIndex: widget.fadeFromIndex,
        onFadeChanged: onFade,
        dismissible: widget.dismissible,
      );
    }
    if (responsiveContent != null) {
      child = SeedSheetSemantics(
        content: responsiveContent,
        label: responsiveSemanticsLabel,
        hint: responsiveHint,
        child: child,
      );
    } else if (responsiveSemanticsLabel != null) {
      child = Semantics(
        container: true,
        explicitChildNodes: true,
        scopesRoute: true,
        namesRoute: true,
        label: responsiveSemanticsLabel,
        child: child,
      );
    }
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (SeedOverlayEscapeLayer.handleInRoute(context)) return;
          if (!persistent) {
            _request(false, SeedOverlayDismissReason.escapeKey);
          }
        },
      },
      child: Focus(
        skipTraversal: true,
        focusNode: persistent ? _persistentFocus : null,
        autofocus: !persistent && !hidden && widget.autoFocus,
        child: SeedModalParent(
          children: _children,
          isOpen: () => _open && !hidden,
          portalAnimation: persistent ? _persistentAnimation : null,
          fromRight: widget.fromRight,
          dismissible: widget.dismissible,
          fixed: widget.fixed,
          repositionInputs: widget.repositionInputs,
          onHandleClose: () {
            if (!hidden && _open && widget.dismissible) {
              _request(
                false,
                SeedOverlayDismissReason.action,
                handleClose: true,
              );
            }
          },
          panelBodyKey: bodyKey,
          child: SeedOverlayScope(
            isOpen: _open,
            side: widget.fromRight
                ? SeedOverlaySide.right
                : SeedOverlaySide.left,
            close: (reason) {
              if (!hidden && _open) _request(false, reason);
            },
            child: child,
          ),
        ),
      ),
    );
  }

  void _show() {
    if (_open) return;
    final parent = context.getInheritedWidgetOfExactType<SeedModalParent>();
    _deferredOpen = !Visibility.of(context) || parent?.isOpen?.call() == false;
    if (_deferredOpen) return;
    final presentation = ++_presentation;
    // An interrupted exit is still mounted, even with unmountOnExit.
    // Release its keys before installing the new route.
    (_route ?? _exiting)?.detachContent();
    _exiting = null;
    _removeStandby();
    _wasEverOpen = true;
    setState(() => _open = true);
    _siblings = parent?.children;
    _siblings?.add(_parentClosed);
    final type = _typeFor(context);
    // The web guard belongs to this opening, even if drag options replace
    // the recognizer or a breakpoint changes the presentation.
    _sheetOpening?.cancel();
    _sheetOpening =
        kIsWeb && (type == SeedModalType.bottomSheet || widget.responsive)
        ? Timer(const Duration(milliseconds: 500), () => _sheetOpening = null)
        : null;
    final persistentPanel =
        widget.type == SeedModalType.sidePanel &&
        !(type == SeedModalType.sidePanel
            ? widget.sidePanelModal ?? widget.modal
            : widget.modal);
    if (persistentPanel ||
        (!widget.modal && widget.type == SeedModalType.bottomSheet)) {
      _persistentType = widget.type;
      _unregisterSheet();
      final parent = ModalRoute.of(context);
      if (parent != null && _persistentType == SeedModalType.bottomSheet) {
        _persistentSheets = _sheetsByRoute[parent] ??= [];
        _persistentSheets!.add(this);
        _sheetFade.value = 1;
        FocusManager.instance.addListener(_containSheetFocus);
      }
      _returnFocus = FocusManager.instance.primaryFocus;
      // A route that was just popped may still be completing asynchronously.
      _route = null;
      _persistent.show();
      _persistentEscapeLayer.show(
        context,
        // A non-modal drawer can leave focus in an editor that consumes
        // Escape. React's DismissibleLayer handles it during capture.
        captureEscape: _persistentType == SeedModalType.bottomSheet,
        dismissPanel: () => _request(false, SeedOverlayDismissReason.escapeKey),
      );
      _persistentAnimation.duration =
          widget.skipAnimation || MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : SeedDuration.d6;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _open &&
            _route == null &&
            widget.autoFocus &&
            !_persistentFocus.hasFocus &&
            ModalRoute.of(context)?.isCurrent != false) {
          _persistentFocus.requestFocus();
        }
      });
      _persistentAnimation.forward().then((_) async {
        await WidgetsBinding.instance.endOfFrame;
        if (mounted &&
            _open &&
            _route == null &&
            presentation == _presentation &&
            _persistentAnimation.isCompleted) {
          widget.onAnimationEnd?.call(true);
        }
      });
      return;
    }
    if (_persistent.isShowing) {
      _persistent.hide();
      _unregisterSheet();
    }
    final mountKey = _mountKey;
    final bodyKey = widget.responsive ? _bodyKey : null;
    final navigator = Navigator.of(
      context,
      rootNavigator: widget.useRootNavigator,
    );
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    final returnFocus = FocusManager.instance.primaryFocus;
    final contentKey = GlobalKey();
    late final _SeedManagedRoute route;
    route = _SeedManagedRoute(
      type: type,
      modal: widget.modal,
      sheetRoot: widget.type == SeedModalType.bottomSheet,
      sheetInsets: _sheetInsets,
      onAnimationEnd: (open) {
        if (mounted && presentation == _presentation) {
          widget.onAnimationEnd?.call(open);
        }
      },
      resolveType: _typeFor,
      fromRight: widget.fromRight,
      barrierDismissible: widget.closeOnInteractOutside ?? widget.dismissible,
      onBackdropTap: widget.onBackdropTap,
      menuSheet: widget is SeedMenuSheetTrigger,
      reduceMotion:
          widget.skipAnimation || MediaQuery.disableAnimationsOf(context),
      color: context.seedColor.bg.overlay,
      barrierLabelText: MaterialLocalizations.of(context)
          .modalBarrierDismissLabel,
      onDismissRequest: (reason) => _request(false, reason),
      builder: (routeContext, currentType) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop &&
              (_sheetsByRoute[route]?.isEmpty ?? true) &&
              (widget.type == SeedModalType.bottomSheet ||
                  widget.dismissible)) {
            _request(false, SeedOverlayDismissReason.programmatic);
          }
        },
        child: themes.wrap(
          Builder(
            builder: (context) {
              final content = _content(
                context,
                currentType,
                mountKey: mountKey,
                bodyKey: bodyKey,
                onFade: route.setFade,
              );
              if (currentType == SeedModalType.sidePanel) {
                return seedSidePanelWithFade(content, route.setFade);
              }
              return currentType == SeedModalType.bottomSheet
                  ? _sheetDrag(content, contentKey, onProgress: route.setFade)
                  : content;
            },
          ),
        ),
      ),
    );
    _route = route;
    navigator.push(route).whenComplete(() {
      if (!mounted || !identical(_route, route)) return;
      _route = null;
      final notify = _open;
      if (notify) setState(() => _open = false);
      // A dismissal callback can synchronously reopen this trigger.
      _afterPop(route);
      if (notify) {
        const reason = SeedOverlayDismissReason.programmatic;
        _detachLayer();
        widget.onOpenChanged?.call(false, reason);
        if (mounted &&
            !_open &&
            widget.open == null &&
            (widget.controller?.isOpen ?? false)) {
          widget.controller!.close(reason);
        }
      }
      if (mounted && !_open && presentation == _presentation) {
        _restoreFocus(returnFocus);
      }
    });
  }

  void _restoreFocus(FocusNode? target) {
    final origin = target?.context;
    if (origin != null &&
        origin.mounted &&
        ModalRoute.isCurrentOf(origin) != false) {
      target?.requestFocus();
    }
  }

  Future<void> _hide() async {
    _deferredOpen = false;
    if (!_open) return;
    setState(() => _open = false);
    _detachLayer();
    final route = _route;
    if (route != null) {
      if (!route.isActive) return;
      final navigator = route.navigator;
      if (navigator == null) return;
      if (route.isCurrent) {
        navigator.pop();
      } else {
        navigator.removeRoute(route);
      }
    } else {
      final presentation = _presentation;
      _persistentEscapeLayer.hide();
      _unregisterSheet();
      if (_persistentFocus.hasFocus) {
        _persistentFocus.unfocus();
        _restoreFocus(_returnFocus);
      }
      _returnFocus = null;
      _persistentAnimation.reverseDuration =
          widget.skipAnimation || MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : _persistentType == SeedModalType.sidePanel
          ? SeedDuration.d6
          : SeedDuration.d4;
      try {
        await _persistentAnimation.reverse().orCancel;
      } on TickerCanceled {
        return;
      }
      // Reopening the portal cancels its reverse. Opening a route does not.
      if (mounted &&
          _persistentAnimation.isDismissed &&
          (!_open || _route != null)) {
        _persistent.hide();
        _syncStandby();
        if (presentation == _presentation) widget.onAnimationEnd?.call(false);
      }
    }
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_controllerChanged);
    _sheetOpening?.cancel();
    _removeStandby();
    _persistentEscapeLayer.hide();
    final route = _route;
    if (route != null && route.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
    _siblings?.remove(_parentClosed);
    _unregisterSheet();
    _sheetScope.dispose();
    _sheetFade.dispose();
    _persistentFocus.dispose();
    _persistentAnimation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _persistent,
    overlayChildBuilder: _buildPersistent,
    child: Semantics(
      expanded: _open,
      child: widget.triggerBuilder(
        context,
        _open,
        () => _request(!_open, SeedOverlayDismissReason.trigger),
      ),
    ),
  );

  Widget _buildPersistent(BuildContext context) {
    final panel = Align(
      alignment: _persistentType == SeedModalType.bottomSheet
          ? Alignment.bottomCenter
          : widget.fromRight
          ? Alignment.centerRight
          : Alignment.centerLeft,
      child: SlideTransition(
        position: _slide(
          _persistentAnimation,
          _persistentType,
          widget.fromRight,
        ),
        child: IgnorePointer(
          ignoring: !_open,
          child: ExcludeSemantics(
            excluding: !_open,
            child: ExcludeFocus(
              excluding: !_open,
              child: _persistentPanel(context),
            ),
          ),
        ),
      ),
    );
    if (_persistentType != SeedModalType.bottomSheet) {
      return Positioned.fill(child: panel);
    }
    _sheetScope.traversalEdgeBehavior = widget.modal
        ? TraversalEdgeBehavior.closedLoop
        : TraversalEdgeBehavior.parentScope;
    final dismissible = widget.closeOnInteractOutside ?? widget.dismissible;
    final scrim = context.seedColor.bg.overlay;
    return Positioned.fill(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.modal)
            ValueListenableBuilder(
              valueListenable: _sheetFade,
              builder: (context, fade, _) => AnimatedModalBarrier(
                color: _persistentAnimation
                    .drive(
                      _DrawerProgress(
                        _persistentAnimation,
                        SeedCurves.enter,
                        SeedCurves.exit,
                      ),
                    )
                    .drive(
                      ColorTween(
                        begin: Colors.transparent,
                        end: scrim.withValues(alpha: scrim.a * fade),
                      ),
                    ),
                dismissible: dismissible || widget.onBackdropTap != null,
                barrierSemanticsDismissible: dismissible,
                semanticsLabel: MaterialLocalizations.of(context)
                    .modalBarrierDismissLabel,
                onDismiss: () {
                  if (_open && _persistentEscapeLayer.isTop) {
                    final onTap = widget.onBackdropTap;
                    _request(false, SeedOverlayDismissReason.outside);
                    onTap?.call();
                  }
                },
              ),
            ),
          FocusScope(node: _sheetScope, child: panel),
        ],
      ),
    );
  }

  Widget _persistentPanel(BuildContext context) {
    // A resizing Scaffold consumes the IME inset. The portal can also keep
    // an old copy when its anchor doesn't rebuild after the keyboard hides.
    // Use the live view in both directions, preserving the other insets.
    final inherited = MediaQuery.of(context);
    return MediaQuery.fromView(
      view: View.of(context),
      child: Builder(
        builder: (context) {
          final viewInsets = MediaQuery.viewInsetsOf(context);
          return MediaQuery(
            data: inherited.copyWith(
              viewInsets: inherited.viewInsets.copyWith(
                bottom: viewInsets.bottom,
              ),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Builder(
                builder: (context) {
                  final content = _content(
                    context,
                    _persistentType,
                    mountKey: _mountKey,
                    bodyKey: widget.responsive ? _bodyKey : null,
                    persistent: true,
                    onFade: _setSheetFade,
                  );
                  if (_persistentType != SeedModalType.bottomSheet) {
                    return content;
                  }
                  return SafeArea(
                    top: false,
                    bottom: false,
                    child: Padding(
                      padding: _sheetInsets(context),
                      child: PopScope(
                        canPop: !_open,
                        onPopInvokedWithResult: (didPop, result) {
                          if (!didPop &&
                              _open &&
                              _route == null &&
                              _persistentSheets?.lastOrNull == this) {
                            _request(
                              false,
                              SeedOverlayDismissReason.programmatic,
                            );
                          }
                        },
                        child: _sheetDrag(
                          content,
                          _persistentContentKey,
                          onProgress: _setSheetFade,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

// Read direction when evaluated so reversing a route needs no status listener.
class _DrawerProgress extends Animatable<double> {
  _DrawerProgress(this.animation, this.enter, this.exit);
  final Animation<double> animation;
  final Curve enter, exit;

  @override
  double transform(double t) => animation.status == AnimationStatus.reverse
      ? 1 - exit.transform(1 - t)
      : enter.transform(t);
}

Animation<Offset> _slide(
  Animation<double> animation,
  SeedModalType type,
  bool fromRight,
) => animation
    .drive(
      _DrawerProgress(
        animation,
        SeedCurves.enterExpressive,
        type == SeedModalType.sidePanel
            ? SeedCurves.exitExpressive
            : SeedCurves.exit,
      ),
    )
    .drive(
      Tween(
        begin: type == SeedModalType.bottomSheet
            ? const Offset(0, 1)
            : Offset(fromRight ? 1 : -1, 0),
        end: Offset.zero,
      ),
    );

class _SeedManagedRoute extends PopupRoute<Object?> {
  _SeedManagedRoute({
    required this.type,
    required this.modal,
    required this.sheetRoot,
    required this.sheetInsets,
    required this.resolveType,
    required this.onAnimationEnd,
    required this.fromRight,
    required this.barrierDismissible,
    required this.onBackdropTap,
    required this.menuSheet,
    required this.reduceMotion,
    required this.color,
    required this.barrierLabelText,
    required this.onDismissRequest,
    required this.builder,
  }) : super(traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop);
  SeedModalType type;
  final SeedModalType Function(BuildContext) resolveType;
  bool fromRight, modal;
  final bool sheetRoot;
  final EdgeInsets Function(BuildContext) sheetInsets;
  final bool reduceMotion, menuSheet;
  final ValueChanged<bool> onAnimationEnd;

  @override
  TickerFuture didPush() {
    final entrance = super.didPush();
    _watchFocus(sheetRoot || type == SeedModalType.dialog);
    entrance.then((_) async {
      await WidgetsBinding.instance.endOfFrame;
      if (isActive && animation?.isCompleted == true) onAnimationEnd(true);
    });
    completed.then((_) => onAnimationEnd(false));
    return entrance;
  }

  final Color color;
  final String barrierLabelText;
  final ValueChanged<SeedOverlayDismissReason> onDismissRequest;
  final Widget Function(BuildContext, SeedModalType) builder;
  final _contentRevision = ValueNotifier(0);
  CurvedAnimation? _dialogBarrierAnimation;
  @override
  bool barrierDismissible;
  VoidCallback? onBackdropTap;
  double _fade = 1;
  bool _detached = false;

  void detachContent() {
    _detached = true;
    _contentRevision.value++;
  }

  void update({
    required bool modal,
    required bool dismissible,
    required VoidCallback? onBackdropTap,
    required bool fromRight,
  }) {
    this.fromRight = fromRight;
    _contentRevision.value++;
    final changed =
        barrierDismissible != dismissible ||
        (this.onBackdropTap == null) != (onBackdropTap == null) ||
        ((sheetRoot || type == SeedModalType.dialog) && this.modal != modal);
    barrierDismissible = dismissible;
    this.onBackdropTap = onBackdropTap;
    this.modal = modal;
    if (!changed) return;
    changedInternalState();
    _containFocus();
  }

  bool _watchingFocus = false;
  void _watchFocus(bool watch) {
    if (_watchingFocus == watch) return;
    _watchingFocus = watch;
    final manager = FocusManager.instance;
    if (watch) {
      manager.addListener(_containFocus);
      manager.addEarlyKeyEventHandler(_captureEscape);
    } else {
      manager.removeListener(_containFocus);
      manager.removeEarlyKeyEventHandler(_captureEscape);
    }
  }

  // Only a page covered by this route participates in its focus policy.
  // A separate OverlayEntry above the route has no enclosing page route.
  FocusScopeNode? get _unfocusedScope {
    if (!_watchingFocus ||
        !isCurrent ||
        animation?.isForwardOrCompleted != true) {
      return null;
    }
    final page = subtreeContext;
    if (page == null || !page.mounted) return null;
    final scope = FocusScope.of(page);
    if (scope.hasFocus) return null;
    var focused = FocusManager.instance.primaryFocus?.context;
    while (focused != null && focused.mounted) {
      final route = ModalRoute.of(focused);
      if (route == null || !route.isActive || route == this) return null;
      if (identical(route.navigator, navigator)) {
        return route.isCurrent ? null : scope;
      }
      focused = route.navigator?.context;
    }
    return null;
  }

  void _containFocus() {
    if (modal) _unfocusedScope?.requestFocus();
  }

  KeyEventResult _captureEscape(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        !isCurrent ||
        animation?.isForwardOrCompleted != true) {
      return KeyEventResult.ignored;
    }
    // A drag or backdrop press can leave focus on the route's own scope
    // rather than a widget under CallbackShortcuts. Capture Escape before
    // Navigator translates it to a generic pop request.
    final page = subtreeContext;
    final insideSheet =
        sheetRoot &&
        page != null &&
        page.mounted &&
        FocusScope.of(page).hasFocus;
    if (!insideSheet && (modal || _unfocusedScope == null)) {
      return KeyEventResult.ignored;
    }
    // A nested Navigator's dialog also gives this sheet's scope focus.
    // Let its own route handle Escape before the sheet's shortcuts.
    if (insideSheet) {
      final focused = FocusManager.instance.primaryFocus?.context;
      final route = focused == null ? null : ModalRoute.of(focused);
      if (route != null && route != this) return KeyEventResult.ignored;
    }
    if (!SeedOverlayEscapeLayer.handleAbove(this, event)) {
      onDismissRequest(SeedOverlayDismissReason.escapeKey);
    }
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    _watchFocus(false);
    _contentRevision.dispose();
    _dialogBarrierAnimation?.dispose();
    super.dispose();
  }

  void setFade(double value) {
    if (_fade == value) return;
    _fade = value;
    final binding = WidgetsBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) {
        if (isActive) changedInternalState();
      });
    } else if (isActive) {
      changedInternalState();
    }
  }

  @override
  Color get barrierColor => color.withValues(alpha: color.a * _fade);
  @override
  String get barrierLabel => barrierLabelText;
  @override
  Duration get transitionDuration => reduceMotion
      ? Duration.zero
      : type == SeedModalType.dialog
      ? SeedDuration.d4
      : SeedDuration.d6;
  @override
  Duration get reverseTransitionDuration => reduceMotion
      ? Duration.zero
      : type == SeedModalType.dialog
      ? SeedDuration.d2
      : type == SeedModalType.sidePanel
      ? SeedDuration.d6
      : SeedDuration.d4;
  @override
  Widget buildModalBarrier() {
    if (sheetRoot && !modal) return const SizedBox.shrink();
    final progress = type == SeedModalType.dialog
        ? _dialogBarrierAnimation ??= createSeedDialogBarrierAnimation(
            animation!,
          )
        : animation!.drive(
            _DrawerProgress(
              animation!,
              menuSheet
                  ? const Interval(0, 1 / 3, curve: SeedCurves.enter)
                  : SeedCurves.enter,
              menuSheet
                  ? const Interval(0, .5, curve: SeedCurves.exit)
                  : SeedCurves.exit,
            ),
          );
    final color = progress.drive(
      ColorTween(begin: Colors.transparent, end: barrierColor),
    );
    void dismiss() {
      if (isCurrent && !SeedOverlayEscapeLayer.hasPanelAbove(this)) {
        final onTap = type == SeedModalType.bottomSheet ? onBackdropTap : null;
        onDismissRequest(SeedOverlayDismissReason.outside);
        onTap?.call();
      }
    }

    if (type == SeedModalType.dialog && !modal) {
      // React Dialog retains its dim and outside press target. Flutter's
      // ModalBarrier always blocks semantics for everything behind it.
      final onDismiss = barrierDismissible ? dismiss : null;
      return Semantics(
        container: true,
        hitTestBehavior: SemanticsHitTestBehavior.opaque,
        label: barrierDismissible ? barrierLabel : null,
        onTap: onDismiss,
        onDismiss: onDismiss,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onDismiss,
          onSecondaryTap: onDismiss,
          child: AnimatedBuilder(
            animation: color,
            builder: (_, _) => ColoredBox(color: color.value!),
          ),
        ),
      );
    }
    return AnimatedModalBarrier(
      color: color,
      dismissible:
          barrierDismissible ||
          (type == SeedModalType.bottomSheet && onBackdropTap != null),
      barrierSemanticsDismissible: barrierDismissible,
      semanticsLabel: barrierLabel,
      onDismiss: dismiss,
    );
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => ListenableBuilder(
    listenable: _contentRevision,
    builder: (context, _) => _buildSurface(context, animation),
  );

  Widget _buildSurface(BuildContext context, Animation<double> animation) {
    if (_detached) return const SizedBox.shrink();
    // A trigger update can change the breakpoint or edge without resizing.
    final resolved = resolveType(context);
    if (type != resolved) {
      type = resolved;
      _watchFocus(sheetRoot || type == SeedModalType.dialog);
      // TransitionRoute caches this duration when its controller is created.
      controller?.reverseDuration = reverseTransitionDuration;
      _fade = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (isActive) changedInternalState();
      });
    }
    final content = builder(context, type);
    Widget child = content;
    if (type == SeedModalType.bottomSheet) {
      child = BottomSheet(
        animationController: controller,
        backgroundColor: Colors.transparent,
        elevation: 0,
        enableDrag: false,
        showDragHandle: false,
        onClosing: () => onDismissRequest(SeedOverlayDismissReason.drag),
        builder: (_) => Padding(padding: sheetInsets(context), child: content),
      );
    }
    if (type == SeedModalType.dialog) {
      child = AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) => FadeTransition(
          opacity: animation.drive(
            CurveTween(
              curve: animation.status == AnimationStatus.reverse
                  ? SeedCurves.exit.flipped
                  : SeedCurves.enterExpressive,
            ),
          ),
          child: ScaleTransition(
            scale: animation.status == AnimationStatus.reverse
                ? const AlwaysStoppedAnimation(1.0)
                : animation
                      .drive(CurveTween(curve: SeedCurves.enterExpressive))
                      .drive(Tween(begin: 1.3, end: 1.0)),
            child: child,
          ),
        ),
      );
    } else {
      child = SlideTransition(
        position: _slide(animation, type, fromRight),
        child: child,
      );
    }
    final positioned = Align(
      alignment: type == SeedModalType.bottomSheet
          ? Alignment.bottomCenter
          : type == SeedModalType.sidePanel
          ? (fromRight ? Alignment.centerRight : Alignment.centerLeft)
          : Alignment.center,
      child: child,
    );
    // SidePanel applies the safe insets inside its edge-to-edge surface.
    if (type == SeedModalType.sidePanel) return positioned;
    if (type == SeedModalType.dialog) {
      return SeedDialogSafeArea(child: positioned);
    }
    return SafeArea(top: false, bottom: false, child: positioned);
  }
}
