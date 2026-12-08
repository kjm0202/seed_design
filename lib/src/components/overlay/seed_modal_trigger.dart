import 'seed_sheet_drag.dart';
import 'seed_side_panel.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../theme/seed_theme.dart';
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
/// Modal variants use a Flutter popup route. Non-modal side panels use a
/// persistent overlay and allow interaction with the background.
class SeedModalTrigger extends StatefulWidget {
  /// Creates a trigger whose [builder] supplies the modal content.
  ///
  /// [dismissible] controls default backdrop/Escape policies, independently
  /// overridable by [closeOnInteractOutside] and [closeOnEscape]. [canClose]
  /// may refuse an attempted dismissal. [responsive] uses a bottom sheet below
  /// 768 logical pixels. Sheet-only [snapPoints], [snapController],
  /// [initialSnapIndex], [fadeFromIndex], and [handleOnly] control snapping.
  const SeedModalTrigger({
    super.key,
    required this.triggerBuilder,
    required this.builder,
    this.type = SeedModalType.dialog,
    this.controller,
    this.open,
    this.defaultOpen = false,
    SeedOverlayOpenChanged? onOpenChange,
    @Deprecated('Use onOpenChange instead.')
    SeedOverlayOpenChanged? onOpenChanged,
    this.canClose,
    this.dismissible = true,
    this.closeOnInteractOutside,
    this.closeOnEscape,
    this.responsive = false,
    this.modal = true,
    this.useRootNavigator = true,
    this.fromRight = true,
    this.skipAnimation = false,
    this.snapPoints,
    this.initialSnapIndex = 0,
    this.snapController,
    this.onSnapChanged,
    this.handleOnly = false,
    this.fadeFromIndex,
  }) : onOpenChanged = onOpenChange ?? onOpenChanged,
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
  /// side panels use their nearest overlay instead.
  final bool useRootNavigator;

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
  @override
  State<SeedModalTrigger> createState() => _SeedModalTriggerState();
}

/// Trigger for a dialog, responsive to a bottom sheet below 768px by default.
class SeedDialogTrigger extends SeedModalTrigger {
  /// Creates a dialog trigger with `responsive: true` by default.
  const SeedDialogTrigger({
    super.key,
    required super.triggerBuilder,
    required super.builder,
    super.controller,
    super.open,
    super.defaultOpen,
    super.onOpenChange,
    @Deprecated('Use onOpenChange instead.') super.onOpenChanged,
    super.canClose,
    super.dismissible,
    super.closeOnInteractOutside,
    super.closeOnEscape,
    super.responsive = true,
    super.useRootNavigator,
    super.skipAnimation,
  }) : super(type: SeedModalType.dialog);
}

/// Dialog trigger with an initially non-dismissible backdrop, suitable for alerts.
class SeedAlertDialogTrigger extends SeedModalTrigger {
  /// Creates an alert trigger (`dismissible: false`, `closeOnEscape: true`).
  const SeedAlertDialogTrigger({
    super.key,
    required super.triggerBuilder,
    required super.builder,
    super.controller,
    super.open,
    super.defaultOpen,
    super.onOpenChange,
    @Deprecated('Use onOpenChange instead.') super.onOpenChanged,
    super.canClose,
    super.dismissible = false,
    super.closeOnInteractOutside,
    super.closeOnEscape = true,
    super.useRootNavigator,
    super.skipAnimation,
  }) : super(type: SeedModalType.dialog);
}

/// Trigger for a bottom-sheet route with optional snap stops.
class SeedBottomSheetTrigger extends SeedModalTrigger {
  /// Creates a sheet trigger; snap behavior is enabled by [SeedModalTrigger.snapPoints].
  const SeedBottomSheetTrigger({
    super.key,
    required super.triggerBuilder,
    required super.builder,
    super.controller,
    super.open,
    super.defaultOpen,
    super.onOpenChange,
    @Deprecated('Use onOpenChange instead.') super.onOpenChanged,
    super.canClose,
    super.dismissible,
    super.closeOnInteractOutside,
    super.closeOnEscape,
    super.useRootNavigator,
    super.skipAnimation,
    super.snapPoints,
    super.initialSnapIndex,
    super.snapController,
    super.onSnapChanged,
    super.handleOnly,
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
    super.onOpenChange,
    @Deprecated('Use onOpenChange instead.') super.onOpenChanged,
    super.canClose,
    super.dismissible,
    super.closeOnInteractOutside,
    super.closeOnEscape,
    super.responsive = true,
    super.modal,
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
    super.onOpenChange,
    @Deprecated('Use onOpenChange instead.') super.onOpenChanged,
    super.canClose,
    super.dismissible,
    super.useRootNavigator,
    super.skipAnimation,
  }) : super(type: SeedModalType.bottomSheet);
}

class _SeedModalTriggerState extends State<SeedModalTrigger>
    with SingleTickerProviderStateMixin {
  bool _open = false;

  SeedModalType _typeFor(BuildContext context) =>
      widget.responsive && MediaQuery.sizeOf(context).width < 768
      ? SeedModalType.bottomSheet
      : widget.type;

  _SeedManagedRoute? _route;
  final OverlayPortalController _persistent = OverlayPortalController();
  final _persistentEscapeLayer = SeedOverlayEscapeLayer();
  late final AnimationController _persistentAnimation = AnimationController(
    vsync: this,
    duration: SeedDuration.d6,
    reverseDuration: SeedDuration.d4,
  );
  late final Animation<double> _persistentProgress = _persistentAnimation.drive(
    CurveTween(curve: SeedCurves.easing),
  );
  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_controllerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          (widget.open ?? widget.controller?.isOpen ?? widget.defaultOpen)) {
        _show();
      }
    });
  }

  @override
  void didUpdateWidget(SeedModalTrigger oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_controllerChanged);
      widget.controller?.addListener(_controllerChanged);
    }
    final desired = widget.open ?? widget.controller?.isOpen ?? _open;
    final route = _route;
    if (desired != _open) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) desired ? _show() : _hide();
      });
    } else if (desired && route != null) {
      // The Navigator overlay is outside the trigger's build subtree.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _open && identical(_route, route) && route.isActive) {
          route.update(
            dismissible: widget.closeOnInteractOutside ?? widget.dismissible,
          );
        }
      });
    }
  }

  void _controllerChanged() {
    if (mounted && widget.open == null) {
      widget.controller!.isOpen ? _show() : _hide();
    }
  }

  void _request(bool open, SeedOverlayDismissReason reason) {
    if (!open &&
        ((reason == SeedOverlayDismissReason.outside &&
                !(widget.closeOnInteractOutside ?? widget.dismissible)) ||
            (reason == SeedOverlayDismissReason.escapeKey &&
                !(widget.closeOnEscape ?? widget.dismissible)) ||
            (reason == SeedOverlayDismissReason.drag && !widget.dismissible))) {
      return;
    }
    if (!open && widget.canClose?.call(reason) == false) {
      _route?.restore();
      return;
    }
    widget.onOpenChanged?.call(open, reason);
    if (widget.open != null) {
      if (!open) _route?.restore();
      return;
    }
    if (widget.controller != null) {
      open ? widget.controller!.open() : widget.controller!.close(reason);
    } else {
      open ? _show() : _hide();
    }
  }

  // The scope sits above the builder so that the builder's own context can
  // read the resolved presentation.
  Widget _content(
    BuildContext context,
    SeedModalType type, {
    GlobalKey? bodyKey,
    bool persistent = false,
  }) => SeedModalScope(
    type: type,
    requestedType: widget.type,
    child: Builder(
      builder: (context) =>
          _contentBody(context, type, bodyKey: bodyKey, persistent: persistent),
    ),
  );

  Widget _contentBody(
    BuildContext context,
    SeedModalType type, {
    GlobalKey? bodyKey,
    required bool persistent,
  }) {
    Widget responsiveBody(Widget body) =>
        bodyKey == null ? body : KeyedSubtree(key: bodyKey, child: body);
    Widget child = widget.builder(context);
    String? responsiveSemanticsLabel;
    if (type == SeedModalType.bottomSheet &&
        widget.type == SeedModalType.dialog &&
        child is SeedDialog) {
      final source = child;
      final description = source.description;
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
        content: responsiveBody(source.content),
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
        widget.modal &&
        type == SeedModalType.dialog &&
        child is SeedDialog) {
      child = seedDialogWithBody(child, responsiveBody(child.content));
    }
    if (type == SeedModalType.bottomSheet && child is SeedSidePanel) {
      final source = child;
      responsiveSemanticsLabel = source.semanticsLabel ?? source.title;
      child = SeedBottomSheet(
        title: source.title,
        description: source.description,
        header: source.titleWidget != null || source.descriptionWidget != null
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
                    DefaultTextStyle(
                      style: context.seedTypography.t8Bold.copyWith(
                        color: context.seedColor.fg.neutral,
                      ),
                      child: source.titleWidget ?? Text(source.title),
                    ),
                    if (source.descriptionWidget != null ||
                        source.description != null) ...[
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
    } else if (bodyKey != null &&
        type == SeedModalType.sidePanel &&
        child is SeedSidePanel) {
      child = SeedSidePanel(
        key: child.key,
        title: child.title,
        semanticsLabel: child.semanticsLabel,
        titleWidget: child.titleWidget,
        description: child.description,
        descriptionWidget: child.descriptionWidget,
        body: responsiveBody(child.body),
        bodyPadding: child.bodyPadding,
        footer: child.footer,
        onClose: child.onClose,
        size: child.size,
        width: child.width,
        maxWidth: child.maxWidth,
        fromRight: child.fromRight,
        showCloseButton: child.showCloseButton,
      );
    }
    if (type == SeedModalType.bottomSheet && widget.snapPoints != null) {
      child = SeedSnappingBottomSheet(
        sheet: child is SeedBottomSheet
            ? child
            : SeedBottomSheet(content: child),
        snapPoints: widget.snapPoints!,
        initialSnapIndex: widget.initialSnapIndex,
        controller: widget.snapController,
        onSnapChanged: widget.onSnapChanged,
        handleOnly: widget.handleOnly,
        fadeFromIndex: widget.fadeFromIndex,
        onFadeChanged: (value) => _route?.setFade(value),
        dismissible: widget.dismissible,
      );
    }
    if (responsiveSemanticsLabel != null) {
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
        autofocus:
            !persistent &&
            (widget.type == SeedModalType.sidePanel || widget.modal),
        child: SeedOverlayScope(
          side: widget.fromRight ? SeedOverlaySide.right : SeedOverlaySide.left,
          close: (reason) => _request(false, reason),
          child: child,
        ),
      ),
    );
  }

  void _show() {
    if (_open) return;
    setState(() => _open = true);
    if (!widget.modal && widget.type == SeedModalType.sidePanel) {
      // A route that was just popped may still be completing asynchronously.
      _route = null;
      _persistent.show();
      _persistentEscapeLayer.show(
        context,
        dismissPanel: () => _request(false, SeedOverlayDismissReason.escapeKey),
      );
      _persistentAnimation.duration =
          widget.skipAnimation || MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : SeedDuration.d6;
      _persistentAnimation.forward();
      return;
    }
    final type = _typeFor(context);
    final bodyKey = widget.responsive ? GlobalKey() : null;
    final navigator = Navigator.of(
      context,
      rootNavigator: widget.useRootNavigator,
    );
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    final returnFocus = FocusManager.instance.primaryFocus;
    final route = _SeedManagedRoute(
      type: type,
      resolveType: _typeFor,
      fromRight: widget.fromRight,
      barrierDismissible: widget.closeOnInteractOutside ?? widget.dismissible,
      enableDrag: widget.dismissible && widget.snapPoints == null,
      reduceMotion:
          widget.skipAnimation || MediaQuery.disableAnimationsOf(context),
      color: context.seedColor.bg.overlay,
      barrierLabelText: MaterialLocalizations.of(context)
          .modalBarrierDismissLabel,
      onDismissRequest: (reason) => _request(false, reason),
      builder: (routeContext, currentType) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && widget.dismissible) {
            _request(false, SeedOverlayDismissReason.programmatic);
          }
        },
        child: themes.wrap(
          Builder(
            builder: (context) =>
                _content(context, currentType, bodyKey: bodyKey),
          ),
        ),
      ),
    );
    _route = route;
    navigator.push(route).whenComplete(() {
      if (!mounted || !identical(_route, route)) return;
      _route = null;
      if (_open) {
        const reason = SeedOverlayDismissReason.programmatic;
        setState(() => _open = false);
        widget.onOpenChanged?.call(false, reason);
        if (mounted && !_open && (widget.controller?.isOpen ?? false)) {
          widget.controller!.close(reason);
        }
      }
      if (mounted && !_open && returnFocus?.context != null) {
        returnFocus!.requestFocus();
      }
    });
  }

  Future<void> _hide() async {
    if (!_open) return;
    setState(() => _open = false);
    final route = _route;
    if (route != null) {
      final navigator = route.navigator;
      if (navigator == null) return;
      if (route.isCurrent) {
        navigator.pop();
      } else {
        navigator.removeRoute(route);
      }
    } else {
      _persistentEscapeLayer.hide();
      _persistentAnimation.reverseDuration =
          widget.skipAnimation || MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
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
      }
    }
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_controllerChanged);
    _persistentEscapeLayer.hide();
    final route = _route;
    if (route?.navigator != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route!.navigator != null) route.navigator!.removeRoute(route);
      });
    }
    _persistentAnimation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _persistent,
    overlayChildBuilder: (context) => Positioned.fill(
      child: Align(
        alignment: widget.fromRight
            ? Alignment.centerRight
            : Alignment.centerLeft,
        child: SlideTransition(
          position: _persistentProgress.drive(
            Tween(
              begin: Offset(widget.fromRight ? 1 : -1, 0),
              end: Offset.zero,
            ),
          ),
          child: _persistentPanel(context),
        ),
      ),
    ),
    child: Semantics(
      expanded: _open,
      child: widget.triggerBuilder(
        context,
        _open,
        () => _request(!_open, SeedOverlayDismissReason.trigger),
      ),
    ),
  );

  Widget _persistentPanel(BuildContext context) {
    // A resizing Scaffold removes the inset from its body MediaQuery, but
    // this portal is laid out in the Navigator overlay above that Scaffold.
    final inherited = MediaQuery.of(context);
    return MediaQuery.fromView(
      view: View.of(context),
      child: Builder(
        builder: (context) {
          final viewInsets = MediaQuery.viewInsetsOf(context);
          return MediaQuery(
            data: inherited.copyWith(
              viewInsets: viewInsets.bottom > inherited.viewInsets.bottom
                  ? inherited.viewInsets.copyWith(bottom: viewInsets.bottom)
                  : inherited.viewInsets,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: _content(
                context,
                SeedModalType.sidePanel,
                persistent: true,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SeedManagedRoute extends PopupRoute<Object?> {
  _SeedManagedRoute({
    required this.type,
    required this.resolveType,
    required this.fromRight,
    required this.barrierDismissible,
    required this.enableDrag,
    required this.reduceMotion,
    required this.color,
    required this.barrierLabelText,
    required this.onDismissRequest,
    required this.builder,
  });
  final SeedModalType type;
  final SeedModalType Function(BuildContext) resolveType;
  final bool fromRight, reduceMotion, enableDrag;
  final Color color;
  final String barrierLabelText;
  final ValueChanged<SeedOverlayDismissReason> onDismissRequest;
  final Widget Function(BuildContext, SeedModalType) builder;
  final _contentRevision = ValueNotifier(0);
  late final _dialogBarrierAnimation = type == SeedModalType.dialog
      ? createSeedDialogBarrierAnimation(animation!)
      : null;
  @override
  bool barrierDismissible;
  double _fade = 1;

  void update({required bool dismissible}) {
    _contentRevision.value++;
    if (barrierDismissible == dismissible) return;
    barrierDismissible = dismissible;
    changedInternalState();
  }

  @override
  void dispose() {
    _contentRevision.dispose();
    _dialogBarrierAnimation?.dispose();
    super.dispose();
  }

  void setFade(double value) {
    if (_fade == value) return;
    _fade = value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isActive) changedInternalState();
    });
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
      : SeedDuration.d4;
  void restore() => controller?.forward();
  @override
  Widget buildModalBarrier() => AnimatedModalBarrier(
    color: (_dialogBarrierAnimation ?? animation!).drive(
      ColorTween(begin: Colors.transparent, end: barrierColor),
    ),
    dismissible: barrierDismissible,
    barrierSemanticsDismissible: barrierDismissible,
    semanticsLabel: barrierLabel,
    onDismiss: () => onDismissRequest(SeedOverlayDismissReason.outside),
  );
  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final type = resolveType(context);
    final content = ListenableBuilder(
      listenable: _contentRevision,
      builder: (context, _) => builder(context, type),
    );
    Widget child = content;
    if (type == SeedModalType.bottomSheet) {
      child = SlideTransition(
        position: Tween(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(animation),
        child: BottomSheet(
          animationController: controller,
          backgroundColor: Colors.transparent,
          elevation: 0,
          enableDrag: false,
          showDragHandle: false,
          onClosing: () => onDismissRequest(SeedOverlayDismissReason.drag),
          builder: (_) => Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: enableDrag
                ? SeedSheetDragDismiss(
                    restoreAfterDismissRequest: true,
                    onDismiss: () =>
                        onDismissRequest(SeedOverlayDismissReason.drag),
                    child: content,
                  )
                : content,
          ),
        ),
      );
    } else if (type == SeedModalType.dialog) {
      child = AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) => FadeTransition(
          opacity: animation,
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
        position: Tween(
          begin: Offset(fromRight ? 1 : -1, 0),
          end: Offset.zero,
        ).animate(animation.drive(CurveTween(curve: SeedCurves.easing))),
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
