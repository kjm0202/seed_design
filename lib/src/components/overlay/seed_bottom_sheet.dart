import '../../localization/seed_localizations.dart';
import 'seed_anchored_overlay.dart';
import 'seed_overlay_escape_layer.dart';
import 'seed_sheet_drag.dart';
import 'seed_sheet_semantics.dart';
import 'seed_sheet_exit_scope.dart';
import 'seed_sheet_viewport.dart';

import 'dart:async' show Timer;
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, listEquals, ValueListenable;
import 'package:flutter/gestures.dart'
    show DragStartBehavior, GestureBinding, PointerDeviceKind, VelocityTracker;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerPhase, TickerFuture;
import 'package:material_ui/material_ui.dart';

import '../../foundations/colors/seed_palette.dart';
import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../theme/seed_theme.dart';
import '../layout/seed_scroll_fog.dart';

const _defaultSnapPoints = [
  SeedSheetSnapPoint.fraction(.1),
  SeedSheetSnapPoint.fraction(.5),
  SeedSheetSnapPoint.fraction(.9),
];

List<SeedSheetSnapPoint> _snapPointsOrDefault(
  List<SeedSheetSnapPoint> points,
) => points.isEmpty ? _defaultSnapPoints : points;

/// Shows a standard SEED Bottom Sheet.
///
/// By default the sheet moves above the on-screen keyboard. When [fixed]
/// is false and all stops are fractions or pixels, snap distances stay
/// relative to the viewport with the keyboard closed. The lifted surface
/// can exceed the selected stop. A stop chosen by dragging the handle takes
/// effect visually when the keyboard closes. Set [repositionInputs] to false
/// to opt out of the lift.
///
/// Supply exactly one of [child] or [builder]. [useRootNavigator] defaults to
/// false; [routeSettings], [requestFocus], [anchorPoint], [constraints],
/// [useSafeArea], [barrierLabel] and [barrierColor] configure the Flutter route.
/// [modal] shows a scrim and keeps Tab traversal inside the sheet by default.
/// [modalListenable] updates both while the route is open. [isDismissible]
/// controls backdrop dismissal.
/// [onBackdropTap] observes taps after any dismissal request, even when
/// [isDismissible] is false. Non-modal sheets have no backdrop.
/// [enableDrag] defaults to true. Setting it to false disables sheet resizing
/// and dismissal by drag, while preserving body scrolling and handle taps.
/// With dragging enabled, [dragDismissible] controls drag dismissal alone.
/// It defaults to [isDismissible] for snapping sheets and true otherwise.
/// [snapPoints] enables fractional/pixel snapping, [initialSnapIndex] chooses
/// the initial stop, [fadeFromIndex] controls scrim fade, and [snapController]
/// drives indices programmatically; [onSnapChanged] observes index changes.
/// [onActiveSnapChange] reports the requested stop and [onSnapChange] its
/// arrival. [onPositionChange] observes the visible height of a snapping sheet.
/// [snapToSequentialPoint] disables jumping to an endpoint on a fast swipe.
/// [flingEnabled] and [resolveRelease] control drag release on snapping sheets.
/// An empty [snapPoints] list uses the default snapping stops.
/// [isScrollControlled] defaults true, [handleOnly] limits sheet dragging to
/// the handle, and [skipAnimation] disables the entrance/exit transition.
/// For ordinary sheets [closeThreshold] is the dragged fraction required
/// for distance dismissal. [onDrag] reports the fraction pulled down (the
/// fraction faded out for snapping sheets). [onRelease] reports the ordinary
/// gesture's open decision, or true for snap releases as in React Drawer.
/// [onAnimationEnd] reports `true` after the entrance frame is displayed and
/// `false` after this route's overlay is removed. An interrupted entrance
/// does not report `true`. The returned Future completes with the pop result.
Future<T?> showSeedBottomSheet<T>({
  required BuildContext context,
  Widget? child,
  WidgetBuilder? builder,
  bool useRootNavigator = false,
  RouteSettings? routeSettings,
  bool? requestFocus,
  Offset? anchorPoint,
  BoxConstraints? constraints = const BoxConstraints(maxWidth: 480),
  bool useSafeArea = true,
  String? barrierLabel,
  Color? barrierColor,
  bool modal = true,
  ValueListenable<bool>? modalListenable,
  bool isDismissible = true,
  VoidCallback? onBackdropTap,
  bool enableDrag = true,
  bool? dragDismissible,
  bool isScrollControlled = true,
  List<SeedSheetSnapPoint>? snapPoints,
  int initialSnapIndex = 0,
  int? fadeFromIndex,

  /// The maximum React content height as a fraction of the viewport. Its
  /// snap transforms still use the full viewport height.
  double snapContentHeightFraction = .9,

  /// Constrain the usable height when the keyboard is open. With
  /// [repositionInputs] enabled, the sheet is anchored above the keyboard.
  bool fixed = false,

  /// Allow input focus to move the sheet above the on-screen keyboard.
  bool repositionInputs = true,

  /// Web retry delay after a rejected drag at zero translation.
  Duration scrollLockTimeout = const Duration(milliseconds: 100),
  bool handleOnly = false,
  double closeThreshold = .25,
  ValueChanged<double>? onDrag,
  ValueChanged<bool>? onRelease,
  SeedSheetController? snapController,
  ValueChanged<int>? onSnapChanged,
  SeedSheetSnapCallback? onActiveSnapChange,
  SeedSheetSnapCallback? onSnapChange,
  ValueChanged<double>? onPositionChange,
  bool flingEnabled = true,
  bool snapToSequentialPoint = false,
  SeedSheetReleaseResolver? resolveRelease,
  bool skipAnimation = false,
  ValueChanged<bool>? onAnimationEnd,
}) {
  assert(
    (child == null) != (builder == null),
    'Provide exactly one of child or builder.',
  );
  assert(closeThreshold >= 0 && closeThreshold <= 1);
  assert(snapContentHeightFraction > 0 && snapContentHeightFraction <= 1);
  int? resolveFadeIndex() => snapPoints == null
      ? null
      : fadeFromIndex ?? _snapPointsOrDefault(snapPoints).length - 1;
  final initialFadeIndex = resolveFadeIndex();
  final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
  final localizations = MaterialLocalizations.of(context);
  final reduceMotion = skipAnimation || MediaQuery.disableAnimationsOf(context);
  late final _SeedBottomSheetRoute<T> route;
  route = _SeedBottomSheetRoute<T>(
    capturedThemes: InheritedTheme.capture(
      from: context,
      to: navigator.context,
    ),
    settings: routeSettings,
    requestFocus: requestFocus,
    anchorPoint: anchorPoint,
    onAnimationEnd: onAnimationEnd,
    modal: modal,
    fixed: fixed,
    repositionInputs: repositionInputs,
    modalListenable: modalListenable,
    onBackdropTap: onBackdropTap,
    initialSnapFade:
        initialFadeIndex == null || initialSnapIndex >= initialFadeIndex
        ? 1
        : 0,
    isDismissible: isDismissible,
    enableDrag: false,
    isScrollControlled: isScrollControlled,
    backgroundColor: Colors.transparent,
    elevation: 0,
    constraints: constraints,
    showDragHandle: false,
    useSafeArea: useSafeArea,
    modalBarrierColor: barrierColor ?? context.seedColor.bg.overlay,
    barrierLabel: barrierLabel ?? localizations.scrimLabel,
    barrierOnTapHint: localizations.scrimOnTapHint(
      localizations.bottomSheetLabel,
    ),
    sheetAnimationStyle: AnimationStyle(
      duration: reduceMotion ? Duration.zero : SeedDuration.d6,
      reverseDuration: reduceMotion ? Duration.zero : SeedDuration.d4,
      curve: SeedCurves.enterExpressive,
      reverseCurve: SeedCurves.exit.flipped,
    ),
    builder: (context) {
      final content = builder?.call(context) ?? child!;
      final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
      final liftSnaps =
          snapPoints != null &&
          !fixed &&
          repositionInputs &&
          !snapPoints.any((point) => point.isFit);
      final sheet = snapPoints == null
          ? (enableDrag && (dragDismissible ?? true)
                ? SeedSheetDragDismiss(
                    handleOnly: handleOnly,
                    scrollLockTimeout: scrollLockTimeout,
                    closeThreshold: closeThreshold,
                    onDrag: onDrag,
                    onRelease: onRelease,
                    onProgress: route.setSnapFade,
                    onDismiss: () =>
                        _dismissSheet(context, SeedOverlayDismissReason.drag),
                    child: content,
                  )
                : content)
          : SeedSnappingBottomSheet(
              sheet: content is SeedBottomSheet
                  ? content
                  : SeedBottomSheet(content: content, showHandle: true),
              snapPoints: snapPoints,
              initialSnapIndex: initialSnapIndex,
              controller: snapController,
              onSnapChanged: onSnapChanged,
              onActiveSnapChange: onActiveSnapChange,
              onSnapChange: onSnapChange,
              onPositionChange: onPositionChange,
              onDrag: onDrag,
              onRelease: onRelease,
              flingEnabled: flingEnabled,
              snapToSequentialPoint: snapToSequentialPoint,
              scrollLockTimeout: scrollLockTimeout,
              resolveRelease: resolveRelease,
              enableDrag: enableDrag,
              handleOnly: handleOnly,
              fadeFromIndex: resolveFadeIndex(),
              contentHeightFraction: snapContentHeightFraction,
              onFadeChanged: route.setSnapFade,
              dismissible: dragDismissible ?? isDismissible,
            );
      final body = liftSnaps ? _SnapKeyboardScope(child: sheet) : sheet;
      final observer = repositionInputs ? sheetViewportObserver : null;
      if (observer != null) {
        return _ViewportPadding(
          observe: observer,
          inset: keyboardInset,
          child: body,
        );
      }
      return Padding(
        padding: EdgeInsets.only(
          top: fixed && !repositionInputs ? keyboardInset : 0,
          bottom: repositionInputs ? keyboardInset : 0,
        ),
        child: body,
      );
    },
  );
  final result = navigator.push(route);
  SeedSheetExitScope.track(context, route);
  return result;
}

// Keep this wrapper mounted across keyboard transitions to preserve focus.
class _ViewportPadding extends StatefulWidget {
  const _ViewportPadding({
    required this.observe,
    required this.inset,
    required this.child,
  });

  final SheetViewportObserver observe;
  final double inset;
  final Widget child;

  @override
  State<_ViewportPadding> createState() => _ViewportPaddingState();
}

class _SheetTapOutsideAction extends Action<EditableTextTapOutsideIntent> {
  _SheetTapOutsideAction(this.defer);

  final ValueChanged<EditableTextTapOutsideIntent> defer;

  @override
  Object? invoke(EditableTextTapOutsideIntent intent) {
    if (intent.pointerDownEvent.kind != PointerDeviceKind.touch) {
      return callingAction?.invoke(intent);
    }
    defer(intent);
    return null;
  }
}

class _ViewportPaddingState extends State<_ViewportPadding> {
  VoidCallback? _stop;
  double _offset = 0;
  late final _tapOutside = _SheetTapOutsideAction(_deferUnfocus);
  final _pending = <int, FocusNode>{};

  // Blurring on down resets Safari's pan, moving the pointer in page
  // coordinates before up and cancelling the button's tap.
  void _deferUnfocus(EditableTextTapOutsideIntent intent) {
    final pointer = intent.pointerDownEvent.pointer;
    if (!_pending.containsKey(pointer)) {
      GestureBinding.instance.pointerRouter.addRoute(pointer, _finishTouch);
    }
    _pending[pointer] = intent.focusNode;
  }

  void _finishTouch(PointerEvent event) {
    if (event is! PointerUpEvent && event is! PointerCancelEvent) return;
    GestureBinding.instance.pointerRouter.removeRoute(
      event.pointer,
      _finishTouch,
    );
    final node = _pending.remove(event.pointer)!;
    // Let the tap handler's focus request settle first.
    Future<void>(() {
      if (mounted && widget.inset > 0 && node.hasPrimaryFocus) node.unfocus();
    });
  }

  void _clearTouches() {
    for (final pointer in _pending.keys) {
      GestureBinding.instance.pointerRouter.removeRoute(pointer, _finishTouch);
    }
    _pending.clear();
  }

  @override
  void initState() {
    super.initState();
    _syncObserver();
  }

  @override
  void didUpdateWidget(_ViewportPadding oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncObserver();
  }

  void _syncObserver() {
    if (widget.inset > 0) {
      _stop ??= widget.observe((offset) {
        if (offset != _offset) setState(() => _offset = offset);
      });
    } else {
      _clearTouches();
      _stop?.call();
      _stop = null;
      _offset = 0;
    }
  }

  @override
  void dispose() {
    _clearTouches();
    _stop?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Safari already moves the sheet up by offsetTop. Preserve the full
    // keyboard constraint so the sheet and its snap points keep their size.
    final inset = math.max(0.0, widget.inset);
    final pan = _offset.clamp(0.0, inset);
    return Padding(
      padding: EdgeInsets.only(top: pan, bottom: inset - pan),
      child: Actions(
        actions: {
          if (pan > 0 &&
              Actions.maybeFind<EditableTextTapOutsideIntent>(context) == null)
            EditableTextTapOutsideIntent: _tapOutside,
        },
        child: widget.child,
      ),
    );
  }
}

class _SnapKeyboardScope extends InheritedWidget {
  const _SnapKeyboardScope({required super.child});

  @override
  bool updateShouldNotify(_SnapKeyboardScope oldWidget) => false;
}

class _SeedBottomSheetRoute<T> extends ModalBottomSheetRoute<T> {
  _SeedBottomSheetRoute({
    super.settings,
    super.requestFocus,
    super.anchorPoint,
    required this.modal,
    required this.fixed,
    required this.repositionInputs,
    required double initialSnapFade,
    this.modalListenable,
    this.onBackdropTap,
    this.onAnimationEnd,
    required super.builder,
    required super.isScrollControlled,
    super.capturedThemes,
    super.isDismissible,
    super.enableDrag,
    super.backgroundColor,
    super.elevation,
    super.constraints,
    super.showDragHandle,
    super.useSafeArea,
    super.modalBarrierColor,
    super.barrierLabel,
    super.barrierOnTapHint,
    super.sheetAnimationStyle,
  }) : _snapFade = initialSnapFade {
    modalListenable?.addListener(_modalChanged);
  }

  final bool modal;
  final bool fixed;
  final bool repositionInputs;
  final ValueListenable<bool>? modalListenable;
  final VoidCallback? onBackdropTap;
  final ValueChanged<bool>? onAnimationEnd;
  bool get _modal => modalListenable?.value ?? modal;

  @override
  TraversalEdgeBehavior? get traversalEdgeBehavior =>
      _modal ? TraversalEdgeBehavior.closedLoop : super.traversalEdgeBehavior;

  void _modalChanged() {
    // A barrier change keeps the existing route and its focus scope.
    final context = subtreeContext;
    final host = navigator;
    if (context != null && context.mounted && host != null) {
      FocusScope.of(context, createDependency: false).traversalEdgeBehavior =
          traversalEdgeBehavior ?? host.widget.routeTraversalEdgeBehavior;
    }
    changedInternalState();
  }

  @override
  TickerFuture didPush() {
    final entrance = super.didPush();
    final notify = onAnimationEnd;
    if (notify != null) {
      entrance.whenCompleteOrCancel(() async {
        if (animation?.isCompleted != true) return;
        // With zero duration the ticker can finish before the overlay builds.
        await WidgetsBinding.instance.endOfFrame;
        if (isActive && animation?.isCompleted == true) notify(true);
      });
      completed.then((_) => notify(false));
    }
    return entrance;
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final page = super.buildPage(context, animation, secondaryAnimation);
    final safeTop = MediaQuery.paddingOf(context).top;
    return LayoutBuilder(
      builder: (_, constraints) => SeedSheetPositioner(
        height: constraints.maxHeight,
        safeTop: safeTop,
        consumedTop: useSafeArea ? safeTop : 0,
        child: page,
      ),
    );
  }

  @override
  Widget buildModalBarrier() {
    if (!_modal) return const SizedBox.shrink();
    final barrier = super.buildModalBarrier();
    final callback = onBackdropTap;
    if (callback == null) return barrier;

    // Retain Material's animated scrim and accessibility clipping, including
    // the clear barrier at the lowest stop. Only advertise an actual dismissal.
    final (color, clip) = switch (barrier) {
      AnimatedModalBarrier() => (barrier.color, barrier.clipDetailsNotifier),
      ModalBarrier() => (
        AlwaysStoppedAnimation<Color?>(barrier.color),
        barrier.clipDetailsNotifier,
      ),
      _ => (null, null),
    };
    if (color == null) return barrier;
    return AnimatedModalBarrier(
      color: color,
      dismissible: true,
      barrierSemanticsDismissible: isDismissible && semanticsDismissible,
      semanticsLabel: isDismissible ? barrierLabel : null,
      semanticsOnTapHint: isDismissible ? barrierOnTapHint : null,
      clipDetailsNotifier: clip,
      onDismiss: () {
        if (!isCurrent) return;
        if (isDismissible) navigator?.maybePop();
        callback();
      },
    );
  }

  @override
  void dispose() {
    modalListenable?.removeListener(_modalChanged);
    super.dispose();
  }

  // A non-modal sibling can leave this sheet exposed underneath it. A
  // blind pop would dismiss the sibling instead of the requested sheet.
  void dismiss() {
    if (!isActive || animation?.status == AnimationStatus.reverse) return;
    if (isCurrent) {
      navigator?.pop();
    } else {
      navigator?.removeRoute(this);
    }
  }

  double _snapFade;
  void setSnapFade(double value) {
    if (value == _snapFade) return;
    _snapFade = value;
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
  Color get barrierColor =>
      super.barrierColor.withValues(alpha: super.barrierColor.a * _snapFade);
  @override
  Curve get barrierCurve => _SeedBarrierCurve(animation!);
}

Future<void> _dismissSheet(
  BuildContext context,
  SeedOverlayDismissReason reason,
) async {
  final scope = SeedOverlayScope.maybeOf(context);
  if (scope != null) {
    scope.close(reason);
    return;
  }
  final route = ModalRoute.of(context);
  if (route is _SeedBottomSheetRoute && !route.isCurrent) {
    route.dismiss();
  } else if (reason == SeedOverlayDismissReason.closeButton) {
    Navigator.of(context).pop();
  } else {
    await Navigator.of(context).maybePop();
  }
}

class _SeedBarrierCurve extends Curve {
  const _SeedBarrierCurve(this.animation);

  final Animation<double> animation;

  @override
  double transformInternal(double t) =>
      (animation.status == AnimationStatus.reverse
              ? SeedCurves.exit.flipped
              : SeedCurves.enter)
          .transform(t);
}

/// Alignment of the standard bottom-sheet header: `left` or `center`.
enum SeedBottomSheetHeaderAlign {
  /// Align title and description to the left.
  left,

  /// Center title and description.
  center,
}

/// Header placement for the Figma variants: `top` before body, or `bottom`
/// after body.
enum SeedBottomSheetHeaderPosition {
  /// Place the header before the body.
  top,

  /// Place the header after the body.
  bottom,
}

/// Bottom Sheet container component of SEED Design System.
///
/// The standard header defaults to left alignment. A custom [header] replaces
/// its title/description layout; the handle and close button remain independent.
/// Only the body scrolls; the header and footer stay in place.
/// Use SeedSnappingBottomSheet or showSeedBottomSheet(snapPoints:) for resizing.
///
/// This is a composable content surface: wrap it in [showSeedBottomSheet] or a
/// modal trigger for a route, Escape behavior, and backdrop dismissal.
class SeedBottomSheet extends StatefulWidget {
  /// Optional title above the main [content].
  final String? title;

  /// Accessible name overriding the default title, including for custom headers.
  final String? semanticsLabel;

  /// Show a fading edge when more body content is available below.
  final bool showScrollFog;

  /// Optional description in the standard header.
  final String? description;

  /// Title/description alignment, left by default.
  final SeedBottomSheetHeaderAlign headerAlign;

  /// Header order relative to body, top by default.
  final SeedBottomSheetHeaderPosition headerPosition;

  /// Custom header replacing automatic title/description composition.
  final Widget? header;

  /// Required scrollable body content.
  final Widget content;

  /// Optional fixed footer below content.
  final Widget? footer;

  /// Whether to display the top drag-handle indicator (false by default).
  final bool showHandle;

  /// Whether to display the close button (true by default).
  final bool showCloseButton;

  /// Overrides the close button action. When null, uses the standard overlay
  /// or Navigator dismissal behavior.
  final VoidCallback? onClosePressed;

  /// Padding around the body; 16px horizontally by default.
  final EdgeInsetsGeometry contentPadding;

  /// Optional externally-owned body scroll controller.
  final ScrollController? scrollController;

  /// Fills available height when true; otherwise shrink-wraps up to 90vh.
  final bool expand;

  /// Optional explicit height cap in logical pixels.
  final double? maxHeight;

  /// Fractional height cap relative to the available layer above the keyboard.
  /// Like React's percentage maxHeight, this replaces the default 90% cap
  /// while preserving the top safe area. Mutually exclusive with [maxHeight].
  final double? maxHeightFraction;

  /// Receives vertical handle drag deltas, in logical pixels.
  final ValueChanged<double>? onHandleDrag;

  /// Called when a handle drag gesture finishes.
  final VoidCallback? onHandleDragEnd;

  /// Called when the handle is tapped.
  final VoidCallback? onHandleTap;

  /// Creates sheet contents with independent header, body, footer and handle.
  ///
  /// [expand] defaults false; [maxHeight] can override the intrinsic height
  /// limit. [scrollController] remains owned by the caller when supplied.
  const SeedBottomSheet({
    super.key,
    this.title,
    this.semanticsLabel,
    this.showScrollFog = false,
    this.description,
    this.headerAlign = SeedBottomSheetHeaderAlign.left,
    this.headerPosition = SeedBottomSheetHeaderPosition.top,
    this.header,
    required this.content,
    this.footer,
    this.showHandle = false,
    this.showCloseButton = true,
    this.onClosePressed,
    this.scrollController,
    this.expand = false,
    this.maxHeight,
    this.maxHeightFraction,
    this.onHandleDrag,
    this.onHandleDragEnd,
    this.onHandleTap,
    this.contentPadding = const EdgeInsets.symmetric(
      horizontal: SeedDimension.x4,
    ),
  }) : assert(maxHeight == null || maxHeightFraction == null),
       assert(
         maxHeightFraction == null ||
             (maxHeightFraction > 0 && maxHeightFraction <= 1),
       );

  bool get _hasTitle => title?.isNotEmpty ?? false;
  bool get _hasDescription => description?.isNotEmpty ?? false;
  bool get _hasHeader => header != null || _hasTitle || _hasDescription;

  @override
  State<SeedBottomSheet> createState() => _SeedBottomSheetState();
}

class _SeedBottomSheetState extends State<SeedBottomSheet> {
  late ScrollController _scrollController =
      widget.scrollController ?? ScrollController();
  bool _showBottomFog = false;
  double? _naturalHeight;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateFog);
  }

  void _updateFog() {
    if (!mounted || !_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (!position.hasContentDimensions) return;
    final show = widget.showScrollFog && position.extentAfter > 0.5;
    if (show != _showBottomFog) setState(() => _showBottomFog = show);
  }

  @override
  void didUpdateWidget(SeedBottomSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showScrollFog != oldWidget.showScrollFog) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _updateFog());
    }
    if (oldWidget.scrollController != widget.scrollController) {
      final old = _scrollController;
      old.removeListener(_updateFog);
      _scrollController = widget.scrollController ?? ScrollController();
      _scrollController.addListener(_updateFog);
      if (oldWidget.scrollController == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_updateFog);
    if (widget.scrollController == null) _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final mediaQuery = MediaQuery.of(context);
    final responsive = kIsWeb
        ? SeedSheetSemantics.of(context, widget.content)
        : null;
    final title = widget.header == null ? webSheetText(widget.title) : null;
    final label = widget.semanticsLabel ?? responsive?.label ?? title;
    final hint =
        responsive?.hint ??
        (widget.header == null && widget._hasTitle
            ? webSheetText(widget.description)
            : null);
    final centered = widget.headerAlign == SeedBottomSheetHeaderAlign.center;
    final textAlign = centered ? TextAlign.center : TextAlign.start;
    final titleLeft = centered && widget.showCloseButton ? 56.0 : 16.0;
    final titleRight = widget.showCloseButton ? 56.0 : 16.0;

    final fit = widget.expand
        ? context.dependOnInheritedWidgetOfExactType<_SheetFitScope>()
        : null;
    Widget measure(_SheetSection section, Widget child) => fit == null
        ? child
        : measureSeedSheetHeight(
            onHeight: (height) => fit.record(section, height),
            child: child,
          );

    Widget? buildHeader(bool compact) =>
        widget.header ??
        (!widget._hasHeader
            ? null
            : Padding(
                padding: compact
                    ? const EdgeInsets.only(top: 14)
                    : const EdgeInsets.only(top: 24, bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget._hasTitle)
                      Padding(
                        padding: EdgeInsets.only(
                          left: titleLeft,
                          right: titleRight,
                        ),
                        child: Text(
                          widget.title!,
                          semanticsLabel: title != null && label == title
                              ? ''
                              : null,
                          textAlign: textAlign,
                          style: typography.t8Bold.copyWith(
                            color: colors.fg.neutral,
                          ),
                        ),
                      ),
                    if (widget._hasDescription) ...[
                      if (widget._hasTitle) const SizedBox(height: 8),
                      Padding(
                        padding: EdgeInsets.only(
                          left: widget._hasTitle ? 16 : titleLeft,
                          right: widget._hasTitle ? 16 : titleRight,
                        ),
                        child: Text(
                          widget.description!,
                          textAlign: textAlign,
                          style: typography.t5Regular.copyWith(
                            color: colors.fg.neutralMuted,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ));

    final route = ModalRoute.of(context);
    final parent = identical(SeedOverlayScope.maybeOf(context)?.child, widget)
        ? context.dependOnInheritedWidgetOfExactType<SeedModalParent>()
        : null;
    final lift =
        !widget.expand &&
        (parent?.repositionInputs ??
            (route is _SeedBottomSheetRoute && route.repositionInputs));
    final fixed =
        parent?.fixed ?? (route is _SeedBottomSheetRoute && route.fixed);
    final surface = Align(
      alignment: Alignment.bottomCenter,
      widthFactor: 1,
      heightFactor: 1,
      child: SafeArea(
        top: false,
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            var maxHeight =
                widget.expand &&
                    widget.maxHeightFraction == null &&
                    widget.maxHeight == null
                ? math.max(
                    0.0,
                    math.min(
                      constraints.maxHeight,
                      mediaQuery.size.height -
                          mediaQuery.viewInsets.bottom -
                          mediaQuery.padding.top,
                    ),
                  )
                : SeedSheetPositioner.maxHeightOf(
                    context,
                    constraints,
                    fraction: widget.maxHeightFraction ?? .9,
                    pixels: widget.maxHeight,
                  );
            // Use the last closed-keyboard layout, never a previous inset frame.
            if (lift &&
                mediaQuery.viewInsets.bottom > 0 &&
                _naturalHeight != null) {
              final inset = mediaQuery.viewInsets.bottom;
              final layer = context
                  .dependOnInheritedWidgetOfExactType<SeedSheetPositioner>();
              // Managed triggers already removed the IME from their constraints.
              final visible =
                  (layer == null
                      ? math.min(
                          constraints.maxHeight,
                          mediaQuery.size.height - inset,
                        )
                      : layer.height - inset) -
                  math.max(26.0, layer?.safeTop ?? mediaQuery.padding.top);
              final target = fixed
                  ? _naturalHeight! - inset
                  : math.min(_naturalHeight!, visible);
              // A short sheet must keep a usable editor when the keyboard
              // would otherwise consume its entire height.
              final explicit =
                  widget.maxHeightFraction != null || widget.maxHeight != null;
              maxHeight = math.min(
                explicit ? maxHeight : constraints.maxHeight,
                math.max(math.min(44.0, maxHeight), target),
              );
            }
            // Only lifted snaps can lose most of their viewport to the IME.
            // Keep the body as the editor's scroll owner so Flutter's caret
            // reveal sees the actual visible bounds, even in landscape.
            final compact =
                widget.expand &&
                maxHeight < 240 &&
                mediaQuery.viewInsets.bottom > 0 &&
                context
                        .dependOnInheritedWidgetOfExactType<
                          _SnapKeyboardScope
                        >() !=
                    null;
            final sheetHeader = buildHeader(compact);
            final lineHeight = mediaQuery.textScaler.scale(
              (typography.t5Regular.fontSize ?? 16) *
                  (typography.t5Regular.height ?? 1),
            );
            // The header and body share the same minimum. In a compact
            // sheet reserve up to a 44px row for each, keeping at least a
            // line for the scrollable footer if three lines fit.
            final footerLine = math.min(lineHeight, maxHeight / 3);
            final minBodyHeight = compact
                ? math.min(44.0, (maxHeight - footerLine) / 2)
                : lineHeight;
            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.max(0, maxHeight),
                maxWidth: 480,
              ),
              child: SizedBox(
                width: double.infinity,
                height: widget.expand ? math.max(0, maxHeight) : null,
                // Paint the surface on Material so child ink effects remain visible.
                child: Material(
                  color: colors.bg.layerFloating,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(SeedRadius.r6),
                    topRight: Radius.circular(SeedRadius.r6),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: mediaQuery.padding.bottom,
                        ),
                        child: _SeedSheetSections(
                          minBodyHeight: minBodyHeight,
                          hasHeader: sheetHeader != null,
                          headerAfterBody:
                              widget.headerPosition ==
                              SeedBottomSheetHeaderPosition.bottom,
                          header: sheetHeader == null
                              ? const SizedBox.shrink()
                              : CustomScrollView(
                                  shrinkWrap: true,
                                  primary: false,
                                  slivers: [
                                    SliverToBoxAdapter(
                                      child: measure(
                                        _SheetSection.header,
                                        sheetHeader,
                                      ),
                                    ),
                                  ],
                                ),
                          body: Stack(
                            fit: StackFit.passthrough,
                            children: [
                              NotificationListener<ScrollMetricsNotification>(
                                onNotification: (_) {
                                  WidgetsBinding.instance.addPostFrameCallback(
                                    (_) => _updateFog(),
                                  );
                                  return false;
                                },
                                child: SeedSheetDragDismiss.scrollBody(
                                  controller: _scrollController,
                                  primary: false,
                                  padding: widget.contentPadding,
                                  child: measure(
                                    _SheetSection.body,
                                    widget.content,
                                  ),
                                ),
                              ),
                              if (widget.showScrollFog && _showBottomFog)
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: SeedScrollFog(
                                    placement: SeedScrollFogPlacement.bottom,
                                    color: colors.bg.layerFloating,
                                  ),
                                ),
                            ],
                          ),
                          footer: widget.footer == null
                              ? const SizedBox.shrink()
                              : CustomScrollView(
                                  shrinkWrap: true,
                                  primary: false,
                                  slivers: [
                                    SliverToBoxAdapter(
                                      child: Padding(
                                        padding: compact
                                            ? const EdgeInsets.symmetric(
                                                horizontal: 16,
                                                vertical: 4,
                                              )
                                            : const EdgeInsets.fromLTRB(
                                                16,
                                                12,
                                                16,
                                                16,
                                              ),
                                        child: measure(
                                          _SheetSection.footer,
                                          widget.footer!,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                      if (widget.showHandle)
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: SeedSheetDragDismiss.handle(
                              context,
                              GestureDetector(
                                dragStartBehavior: DragStartBehavior.down,
                                behavior: HitTestBehavior.opaque,
                                // The official handle is presentational; the
                                // sheet's own close action stays accessible.
                                excludeFromSemantics: true,
                                onTap: widget.onHandleTap,
                                // A long press must not cycle the snap points.
                                onLongPress: widget.onHandleTap == null
                                    ? null
                                    : () {},
                                onVerticalDragUpdate:
                                    widget.onHandleDrag == null
                                    ? null
                                    : (details) => widget.onHandleDrag!(
                                        details.delta.dy,
                                      ),
                                onVerticalDragEnd:
                                    widget.onHandleDragEnd == null
                                    ? null
                                    : (_) => widget.onHandleDragEnd!(),
                                // A resize starts with a pointer down. Keep it
                                // inside the field group so desktop and web do
                                // not dismiss the keyboard before the drag.
                                child: TextFieldTapRegion(
                                  enabled: widget.onHandleDrag != null,
                                  child: const _SeedBottomSheetHandle(),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (widget.showCloseButton)
                        Positioned(
                          // The 44px touch target surrounds the 28px visual button.
                          top: compact ? 0 : 16,
                          right: 8,
                          child: _SeedBottomSheetCloseButton(
                            onPressed: widget.onClosePressed,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.dialog,
      namesRoute: label != null,
      label: label,
      hint: hint,
      child: measureSeedSheetHeight(
        onHeight: (height) {
          if (lift && mediaQuery.viewInsets.bottom == 0) {
            _naturalHeight = height;
          }
        },
        child: surface,
      ),
    );
  }
}

/// Measures the non-flexing footer first, then the header, and gives the body
/// the exact remaining space. The ordinary Column measures both fixed regions
/// without a height budget, so large text can overflow a 90vh sheet before
/// Flexible(body) is laid out. This uses no arbitrary fixed-height percentage.
///
/// Headers/footers smaller than their budget retain their intrinsic height.
/// Only when one is oversized does its containing shrink-wrap viewport scroll.
class _SeedSheetSections extends MultiChildRenderObjectWidget {
  _SeedSheetSections({
    required Widget header,
    required Widget body,
    required Widget footer,
    required this.hasHeader,
    required this.headerAfterBody,
    required this.minBodyHeight,
  }) : super(children: [header, body, footer]);

  final bool hasHeader;
  final bool headerAfterBody;
  final double minBodyHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSeedSheetSections(
        hasHeader: hasHeader,
        headerAfterBody: headerAfterBody,
        minBodyHeight: minBodyHeight,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSeedSheetSections renderObject,
  ) {
    renderObject
      ..hasHeader = hasHeader
      ..headerAfterBody = headerAfterBody
      ..minBodyHeight = minBodyHeight;
  }
}

class _SeedSheetParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderSeedSheetSections extends RenderBox
    with
        ContainerRenderObjectMixin<
          RenderBox,
          ContainerBoxParentData<RenderBox>
        >,
        RenderBoxContainerDefaultsMixin<
          RenderBox,
          ContainerBoxParentData<RenderBox>
        > {
  _RenderSeedSheetSections({
    required this._hasHeader,
    required this._headerAfterBody,
    required this._minBodyHeight,
  });

  bool _hasHeader;
  bool get hasHeader => _hasHeader;
  set hasHeader(bool value) {
    if (_hasHeader == value) return;
    _hasHeader = value;
    markNeedsLayout();
  }

  bool _headerAfterBody;
  bool get headerAfterBody => _headerAfterBody;
  set headerAfterBody(bool value) {
    if (_headerAfterBody == value) return;
    _headerAfterBody = value;
    markNeedsLayout();
  }

  double _minBodyHeight;
  double get minBodyHeight => _minBodyHeight;
  set minBodyHeight(double value) {
    if (_minBodyHeight == value) return;
    _minBodyHeight = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SeedSheetParentData) {
      child.parentData = _SeedSheetParentData();
    }
  }

  @override
  void performLayout() {
    final header = firstChild!;
    final body = childAfter(header)!;
    final footer = childAfter(body)!;
    final width = constraints.maxWidth;
    final height = constraints.maxHeight;
    assert(width.isFinite && height.isFinite);

    final line = math.min(height, math.max(0, minBodyHeight));
    // Keep a readable body line even when both header and footer contain
    // multi-line text. A present header also needs a line when the footer
    // itself must scroll. Both reserves come from the current SEED type token.
    final headerReserve = hasHeader ? math.min(line, height - line) : 0.0;
    final footerLimit = math.max(0.0, height - line - headerReserve);
    void layoutSection(RenderBox child, double maxHeight) => child.layout(
      BoxConstraints(minWidth: width, maxWidth: width, maxHeight: maxHeight),
      parentUsesSize: true,
    );

    layoutSection(footer, footerLimit);
    layoutSection(header, math.max(0.0, height - footer.size.height - line));
    final bodyLimit = math.max(
      0.0,
      height - footer.size.height - header.size.height,
    );
    layoutSection(body, bodyLimit);
    final bodyHeight = body.size.height;
    // Expanded (snapping) sheets still fill their viewport, but like the
    // official recipe the body is not flex-grow: the footer follows the
    // content and any spare height stays below it.
    size = constraints.constrain(
      Size(width, header.size.height + bodyHeight + footer.size.height),
    );

    var top = 0.0;
    void place(RenderBox child) {
      (child.parentData! as ContainerBoxParentData<RenderBox>).offset = Offset(
        0,
        top,
      );
      top += child.size.height;
    }

    if (!headerAfterBody) place(header);
    place(body);
    if (headerAfterBody) place(header);
    place(footer);
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

class _SeedBottomSheetHandle extends StatefulWidget {
  const _SeedBottomSheetHandle();

  @override
  State<_SeedBottomSheetHandle> createState() => _SeedBottomSheetHandleState();
}

class _SeedBottomSheetHandleState extends State<_SeedBottomSheetHandle> {
  bool _pressed = false;
  bool _hovered = false;

  void _setPressed(bool pressed) {
    if (!mounted || pressed == _pressed) return;
    setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.seedIsDark;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => _setPressed(true),
        onPointerUp: (_) => _setPressed(false),
        onPointerCancel: (_) => _setPressed(false),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: AnimatedContainer(
                width: 36,
                height: 4,
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : SeedDuration.colorTransition,
                curve: SeedCurves.easing,
                decoration: BoxDecoration(
                  color: _pressed || _hovered
                      ? (dark
                            ? SeedPalette.gray500Dark
                            : SeedPalette.gray500Light)
                      : (dark
                            ? SeedPalette.gray400Dark
                            : SeedPalette.gray400Light),
                  borderRadius: SeedBorderRadius.full,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SeedBottomSheetCloseButton extends StatelessWidget {
  const _SeedBottomSheetCloseButton({this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    return SeedPressable(
      semanticsLabel: SeedLocalizations.label(context, SeedLabel.close),
      enableScale: false,
      focusRingInside: true,
      onTap: () {
        if (onPressed != null) {
          onPressed!();
          return;
        }
        _dismissSheet(context, SeedOverlayDismissReason.closeButton);
      },
      builder: (context, highlighted) => SizedBox.square(
        dimension: 44,
        child: Center(
          child: AnimatedScale(
            scale:
                SeedInteractionState.maybeOf(context)!.pressed &&
                    !MediaQuery.disableAnimationsOf(context)
                ? 26 / 28
                : 1,
            duration: SeedDuration.pressedScale,
            curve: SeedCurves.pressedScale,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: highlighted
                    ? colors.bg.neutralWeakPressed
                    : colors.bg.neutralWeak,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.close_rounded,
                size: 14,
                color: colors.fg.neutral,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _SheetSection { header, body, footer }

class _SheetFitScope extends InheritedWidget {
  const _SheetFitScope({required this.record, required super.child});

  final void Function(_SheetSection, double) record;

  @override
  bool updateShouldNotify(_SheetFitScope oldWidget) =>
      record != oldWidget.record;
}

/// Reports the snap index in the caller's order and height in logical pixels.
typedef SeedSheetSnapCallback = void Function(int index, double height);

/// Measurements at drag release. Opening movement and velocity are positive.
/// Heights and distances use logical pixels. Velocity is in pixels per second.
typedef SeedSheetReleaseInfo = ({
  int index,
  double offset,
  double delta,
  double velocity,
  bool canceled,
});

/// Returns a custom stop or dismissal, or null for the normal release rules.
typedef SeedSheetReleaseResolver = SeedSheetReleaseDecision? Function(
  SeedSheetReleaseInfo info,
);

/// A destination for a released sheet drag.
class SeedSheetReleaseDecision {
  /// Requests the stop at [index] in the provided snap list.
  const SeedSheetReleaseDecision.snap(int index) : snap = index;

  /// Requests dismissal, subject to the sheet's drag dismissal policy.
  const SeedSheetReleaseDecision.close() : snap = null;

  /// Target index, or null for dismissal.
  final int? snap;
}

/// Prevents vertical drags on [child] from resizing or dismissing a sheet.
/// Descendant scroll views and taps remain interactive.
class SeedBottomSheetNoDrag extends StatelessWidget {
  /// Excludes drags originating in this subtree from the enclosing sheet.
  const SeedBottomSheetNoDrag({super.key, required this.child});

  /// Content that owns its vertical gestures.
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    excludeFromSemantics: true,
    behavior: HitTestBehavior.translucent,
    onVerticalDragStart: (_) {},
    child: child,
  );
}

/// A sheet stop in viewport fractions, pixels, or measured content height.
///
/// Fraction values must be greater than zero and at most one; pixel values
/// must be positive. [resolve] converts a stop into a clamped viewport fraction.
class SeedSheetSnapPoint {
  /// Creates a stop at [value] of the viewport height (`0 < value <= 1`).
  const SeedSheetSnapPoint.fraction(double value)
    : assert(value > 0 && value <= 1),
      fraction = value,
      pixels = null,
      min = null,
      max = null;

  /// Creates a stop at positive [value] logical pixels from the bottom.
  const SeedSheetSnapPoint.pixels(double value)
    : assert(value > 0),
      pixels = value,
      fraction = null,
      min = null,
      max = null;

  /// Fits the measured header, body, footer and bottom inset.
  /// [min] and [max] are pixel or fractional stops. If they cross, [min] wins.
  const SeedSheetSnapPoint.fit({this.min, this.max})
    : fraction = null,
      pixels = null;

  /// Optional bounds for a content-sized stop.
  final SeedSheetSnapPoint? min, max;

  /// Whether this stop uses the sheet's measured content.
  bool get isFit => fraction == null && pixels == null;

  /// The specified fixed fraction or pixel height, both null for a fit stop.
  final double? fraction, pixels;

  /// Resolves the point against viewport [height] to a fraction in `[.01, 1]`.
  /// A fit stop uses the viewport until the sheet measures its content.
  double resolve(double height) {
    if (height <= 0) return .01;
    if (isFit) return _resolveFit(height, null);
    return (fraction ?? pixels! / height).clamp(.01, 1);
  }

  double _resolveFit(double height, double? contentHeight) {
    if (height <= 0) return .01;
    if (min?.isFit == true || max?.isFit == true) {
      throw ArgumentError('Fit bounds must use pixels or fractions.');
    }
    final lower = min?.resolve(height) ?? .01;
    final upper = math.max(lower, max?.resolve(height) ?? 1);
    return ((contentHeight ?? height) / height).clamp(lower, upper);
  }
}

/// Imperative controller for a snapping sheet's selected stop.
///
/// The caller owns disposal. When connected to [SeedSnappingBottomSheet], the
/// controller stays synchronized with user-selected snap positions.
class SeedSheetController extends ChangeNotifier {
  /// Creates a controller starting at [initialIndex] (zero by default).
  SeedSheetController({int initialIndex = 0, this.onSnapRequest})
    : _index = initialIndex;

  /// When supplied, user gestures propose an index instead of committing it.
  /// Call [snapTo] to accept a proposal. Omitting the callback keeps automatic
  /// selection and the existing controller synchronization behavior.
  final ValueChanged<int>? onSnapRequest;

  int _index;

  /// Current selected snap stop index.
  int get index => _index;

  /// Requests a snap to [index] and notifies listeners.
  void snapTo(int index) {
    _index = index;
    notifyListeners();
  }

  void _synchronize(int index) {
    if (_index == index) return;
    _index = index;
    notifyListeners();
  }
}

/// Fraction/pixel snap points, scroll-to-expand, and handle-only resizing.
///
/// [snapPoints] defaults to 10%, 50%, and 90% of viewport height; the sheet
/// starts at [initialSnapIndex] unless [controller] selects a different stop.
/// [handleOnly] restricts resize gestures; [dismissible] controls dragging
/// below the smallest stop. [onSnapChanged] reports selected indices, while
/// [onFadeChanged] reports scrim opacity based on [fadeFromIndex].
class SeedSnappingBottomSheet extends StatefulWidget {
  /// Wraps a [sheet] in a draggable multi-stop bottom sheet.
  ///
  /// [contentHeightFraction] defaults to `1`; route helpers can use `.9`
  /// to preserve React's viewport-based snap offsets under a 90vh limit.
  const SeedSnappingBottomSheet({
    super.key,
    required this.sheet,
    this.snapPoints = _defaultSnapPoints,
    this.initialSnapIndex = 0,
    this.controller,
    this.onSnapChanged,
    this.onActiveSnapChange,
    this.onSnapChange,
    this.onPositionChange,
    this.onDrag,
    this.onRelease,
    this.flingEnabled = true,
    this.snapToSequentialPoint = false,
    this.scrollLockTimeout = const Duration(milliseconds: 100),
    this.resolveRelease,
    this.enableDrag = true,
    this.handleOnly = false,
    this.fadeFromIndex,
    this.contentHeightFraction = 1,
    this.onFadeChanged,
    this.dismissible = true,
  });

  /// Composed sheet surface to resize.
  final SeedBottomSheet sheet;

  /// Ordered snap stops (fractions or positive pixel heights).
  /// An empty list uses the default 10%, 50%, and 90% stops.
  final List<SeedSheetSnapPoint> snapPoints;

  /// Initially selected stop, index zero by default.
  final int initialSnapIndex;

  /// Optional externally-owned snap controller.
  final SeedSheetController? controller;

  /// Notified when the resolved snap stop changes.
  /// A controller replacement that changes the index reports after layout.
  final ValueChanged<int>? onSnapChanged;

  /// Reports the initial target and each new snap target before settling.
  final SeedSheetSnapCallback? onActiveSnapChange;

  /// Reports the initial stop and completed transitions, excluding interrupted ones.
  final SeedSheetSnapCallback? onSnapChange;

  /// Reports the rendered height of the sheet in logical pixels after layout.
  final ValueChanged<double>? onPositionChange;

  /// Fraction faded out (0 to 1) while dragging across the backdrop interval.
  final ValueChanged<double>? onDrag;

  /// React reports true for snap releases, even if a close is requested.
  /// Use [resolveRelease] for the gesture's position, velocity and cancellation.
  final ValueChanged<bool>? onRelease;

  /// Enables snap selection by average swipe speed. Disabling this keeps
  /// distance-based snapping and native pull-to-close behavior.
  final bool flingEnabled;

  /// Skips the fast-swipe shortcut to an endpoint or dismissal.
  /// Short swipes still advance one stop or dismiss from the lowest stop.
  /// Drags covering at least 40% of the viewport can cross multiple stops.
  final bool snapToSequentialPoint;

  /// Retry delay for web drags rejected at the fully expanded stop.
  final Duration scrollLockTimeout;

  /// Optionally overrides the normal snap or dismissal at drag release.
  final SeedSheetReleaseResolver? resolveRelease;

  /// Whether drags can resize or dismiss the sheet. Defaults to true.
  ///
  /// When false, body scrolling, handle taps and [controller] remain available.
  final bool enableDrag;

  /// Whether only the handle can resize the sheet when [enableDrag] is true.
  final bool handleOnly;

  /// Whether dragging below the minimum stop can close the sheet.
  final bool dismissible;

  /// Index where backdrop fade reaches full strength; nullable to disable it.
  final int? fadeFromIndex;

  /// Offsets fraction snap positions for content capped below viewport height.
  /// A .9-height surface translated by React's viewport snap points reveals
  /// (fraction - .1) of the viewport.
  final double contentHeightFraction;

  /// Receives the initial fade fraction from 0 to 1 and subsequent changes.
  final ValueChanged<double>? onFadeChanged;
  @override
  State<SeedSnappingBottomSheet> createState() =>
      _SeedSnappingBottomSheetState();
}

class _SeedSnappingBottomSheetState extends State<SeedSnappingBottomSheet> {
  final DraggableScrollableController _drag = DraggableScrollableController();
  final ScrollController _body = ScrollController();
  late int _index = widget.controller?.index ?? widget.initialSnapIndex;
  double? _fraction;
  List<double> _points = [];
  List<double> _sortedPoints = [];
  PointerDownEvent? _press;
  VelocityTracker? _velocity;
  double _travelToMin = 0;
  double _scrollBefore = 0;
  Timer? _handleTapTimer;
  Timer? _webDragLock;
  final _scrollLock = SeedSheetScrollLock();
  bool _atZeroTranslation = false;
  bool get _dragBlocked =>
      _webDragLock != null || (_atZeroTranslation && _scrollLock.blocks(0));
  double _protectedDelta = 0;
  bool _heldBodyResize = false;
  bool _lastMoveProtected = false;
  double _overshoot = 0;
  double _visiblePull = 0;
  bool _managed = false;
  bool get _bodyCanResize => widget.enableDrag && !widget.handleOnly;
  bool _bodyDragging = false;
  bool _draggingHandle = false;
  bool _syncingController = false;
  int? _indexBeforeControllerReplacement;
  final _measurements = <_SheetSection, double>{};
  double? _fitHeight;
  double? _layoutFitHeight;
  double _fitInsets = 0;
  bool _fitScheduled = false;
  double _available = 0;
  double _viewport = 0;
  double? _renderedHeight;
  double? _logicalHeight;
  final _surfaceKey = GlobalKey();
  Animation<double>? _routeAnimation;
  int? _activeIndex;
  int? _settledIndex;
  double? _lastReportedPosition;
  bool _visible = true;
  bool _reportScheduled = false;
  double _startOffset = 0;
  int _startIndex = 0;
  bool _fadeReportScheduled = false;
  double? _lastReportedFade;
  int? _snappingTo;
  int _snapGeneration = 0;

  void _recordSection(_SheetSection section, double height) {
    if (_measurements[section] == height) return;
    _measurements[section] = height;
    _scheduleFit();
  }

  void _scheduleFit() {
    if (_fitScheduled) return;
    _fitScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fitScheduled = false;
      if (!mounted) return;
      final sheet = widget.sheet;
      final height =
          _fitInsets +
          (_measurements[_SheetSection.body] ?? 0) +
          (!sheet._hasHeader ? 0 : _measurements[_SheetSection.header] ?? 0) +
          (sheet.footer == null
              ? 0
              : 28 + (_measurements[_SheetSection.footer] ?? 0));
      if (_fitHeight != height) setState(() => _fitHeight = height);
    });
  }

  void _scheduleReport() {
    if (_reportScheduled) return;
    _reportScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reportScheduled = false;
      if (!mounted || _points.isEmpty) return;
      if (!_visible) {
        // A retained sheet is laid out offstage. It has no visible stop
        // until the next presentation, even if its controller changes.
        _activeIndex = _settledIndex = null;
        _lastReportedFade = null;
        final previous = _lastReportedPosition;
        _lastReportedPosition = null;
        if (previous != null && previous > 0) widget.onPositionChange?.call(0);
        return;
      }
      if (_available <= 0) {
        if (_lastReportedPosition != 0) {
          _lastReportedPosition = 0;
          widget.onPositionChange?.call(0);
        }
        return;
      }
      final height = _renderedHeight;
      if (height == null) return;
      _reportFade();
      final index = _index;
      final target = _points[index] * _available;
      final stop = _snapPointsOrDefault(widget.snapPoints)[index];
      if (stop.isFit &&
          (_fitHeight == null || _layoutFitHeight != _fitHeight)) {
        return;
      }
      final animation = _routeAnimation;
      var visible = math.max(0.0, height - _visiblePull);
      if (animation?.isDismissed == true) {
        visible = 0;
      } else if (animation != null && !animation.isCompleted) {
        // Read the actual translated surface. The route and trigger use
        // different curves and may also move the keyboard inset.
        final surface =
            _surfaceKey.currentContext?.findRenderObject() as RenderBox?;
        final overlay =
            Overlay.of(context).context.findRenderObject() as RenderBox?;
        if (surface != null &&
            overlay != null &&
            surface.hasSize &&
            overlay.hasSize) {
          final top = surface.localToGlobal(Offset.zero, ancestor: overlay).dy;
          visible = (overlay.size.height - top).clamp(0.0, height);
        }
      }
      if (_activeIndex != index) {
        _activeIndex = index;
        _settledIndex = null;
        widget.onActiveSnapChange?.call(index, target);
      }
      if (visible != _lastReportedPosition) {
        _lastReportedPosition = visible;
        widget.onPositionChange?.call(visible);
      }
      if ((animation == null || animation.isCompleted) &&
          _settledIndex != index &&
          _index == index &&
          !_draggingHandle &&
          _visiblePull == 0 &&
          _press == null &&
          ((_logicalHeight ?? height) - target).abs() < .01) {
        _settledIndex = index;
        widget.onSnapChange?.call(index, target);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    assert(
      widget.contentHeightFraction > 0 && widget.contentHeightFraction <= 1,
    );
    widget.controller?.addListener(_controllerChanged);
    _protectWebDrawer();
  }

  // React resets openTime when selecting the last stop. Check updates,
  // not pointer down, so a held gesture can continue after the lock.
  void _protectWebDrawer() {
    if (!kIsWeb) return;
    _webDragLock?.cancel();
    _webDragLock = Timer(
      const Duration(milliseconds: 500),
      () => _webDragLock = null,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = Visibility.of(context);
    if (visible && !_visible) _protectWebDrawer();
    if (!visible && _visible) {
      // The trigger can retain this State after accepting a drag dismissal.
      // Preserve the selected stop and editor, but discard the outgoing pull.
      _scrollLock.dispose();
      _resetDrag();
      if (_bodyCanResize && _fraction != null) _restoreExtent(_fraction!);
    }
    _visible = visible;
    final managed = identical(SeedOverlayScope.maybeOf(context)?.child, widget);
    final parent = managed
        ? context.dependOnInheritedWidgetOfExactType<SeedModalParent>()
        : null;
    if (!visible || parent?.isOpen?.call() == false) _handleTapTimer?.cancel();
    final route = ModalRoute.of(context);
    // A portal may itself live inside an unrelated popup route. Only its
    // own transition moves this surface into and out of the viewport.
    final animation =
        parent?.portalAnimation ??
        (route is PopupRoute ? route.animation : null);
    if (identical(animation, _routeAnimation)) return;
    _routeAnimation?.removeListener(_routeTick);
    _routeAnimation = animation?..addListener(_routeTick);
  }

  void _routeTick() {
    if (_routeAnimation?.status == AnimationStatus.reverse ||
        _routeAnimation?.isDismissed == true) {
      _handleTapTimer?.cancel();
    }
    // On the last reverse tick the route can unmount before post-frame
    // callbacks run. Its surface has fully left the viewport at that point.
    if (_routeAnimation?.isDismissed == true && _lastReportedPosition != null) {
      if (_lastReportedPosition != 0) {
        _lastReportedPosition = 0;
        widget.onPositionChange?.call(0);
      }
      return;
    }
    _scheduleReport();
  }

  void _controllerChanged() {
    if (mounted &&
        !_syncingController &&
        _indexBeforeControllerReplacement == null) {
      _snap(widget.controller!.index);
    }
  }

  void _synchronizeController() {
    _syncingController = true;
    try {
      widget.controller?._synchronize(_index);
    } finally {
      _syncingController = false;
    }
  }

  void _setIndex(int index, {int? previousIndex}) {
    final changed = (previousIndex ?? _index) != index;
    _index = index;
    _synchronizeController();
    if (changed) {
      if (index == _points.length - 1) _protectWebDrawer();
      _scheduleReport();
      if (_visible) widget.onSnapChanged?.call(index);
    }
  }

  void _settled() {
    if (_snappingTo != null ||
        _draggingHandle ||
        _press != null ||
        _fraction == null) {
      return;
    }
    if ((_points[_index] - _fraction!).abs() < .001) return;
    final index = _points.indexWhere(
      (point) => (point - _fraction!).abs() < .001,
    );
    if (index >= 0) {
      if (widget.controller?.onSnapRequest == null) {
        _setIndex(index);
      } else {
        _requestSnap(index);
      }
    }
  }

  void _requestSnap(int index) {
    // Returning to the last stop after a drag is still a snap in Drawer.
    // Keep this separate from restoring a blocked drag or syncing a rebuild.
    if (index == _index && index == _points.length - 1) _protectWebDrawer();
    final request = widget.controller?.onSnapRequest;
    if (request == null) {
      _snap(index);
      return;
    }
    // A drag may already have moved the surface. Restore the selected
    // position unless the owner synchronously commits a new stop.
    final generation = _snapGeneration;
    if (index != _index) request(index);
    if (mounted && generation == _snapGeneration) _snap(_index);
  }

  void _cycleHandle() {
    if (!mounted ||
        !_visible ||
        _press != null ||
        _routeAnimation?.status == AnimationStatus.reverse) {
      return;
    }
    final parent = _managed
        ? context.getInheritedWidgetOfExactType<SeedModalParent>()
        : null;
    if (parent?.isOpen?.call() == false) return;
    if (_index + 1 < _points.length) {
      _requestSnap(_index + 1);
    } else if (widget.dismissible) {
      final close = parent?.onHandleClose;
      if (close != null) {
        close();
      } else {
        _dismissSheet(context, SeedOverlayDismissReason.action);
      }
    }
  }

  void _interruptSnap() {
    _handleTapTimer?.cancel();
    _snapGeneration++;
    _snappingTo = null;
  }

  void _resetDrag() {
    _interruptSnap();
    _press = null;
    _velocity = null;
    _bodyDragging = false;
    _draggingHandle = false;
    _overshoot = 0;
    if (_points.isNotEmpty) _fraction = _points[_index];
  }

  void _restoreExtent(double fraction) {
    final generation = _snapGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          generation == _snapGeneration &&
          _drag.isAttached &&
          !_draggingHandle &&
          _drag.size != fraction) {
        _drag.jumpTo(fraction);
      }
    });
  }

  void _snap(int index, {int? previousIndex}) async {
    if (_points.isEmpty) return;
    _handleTapTimer?.cancel();
    final target = index.clamp(0, _points.length - 1);
    final generation = ++_snapGeneration;
    _snappingTo = target;
    setState(() {
      _draggingHandle = false;
      _overshoot = 0;
      _fraction = _points[target];
    });
    _setIndex(target, previousIndex: previousIndex);
    _reportFade();
    if (_bodyCanResize && _drag.isAttached) {
      await _drag.animateTo(
        _fraction!,
        duration: MediaQuery.disableAnimationsOf(context)
            ? const Duration(milliseconds: 1)
            : SeedDuration.d6,
        curve: SeedCurves.enterExpressive,
      );
    }
    if (!mounted || generation != _snapGeneration) return;
    _snappingTo = null;
    if (_bodyCanResize && _drag.isAttached) _fraction = _drag.size;
    _reportFade();
  }

  void _reportFade() {
    if (!_visible) return;
    final index =
        widget.fadeFromIndex ?? (_managed ? _points.length - 1 : null);
    final onFadeChanged = widget.onFadeChanged;
    if (index == null || onFadeChanged == null) {
      _lastReportedFade = null;
      return;
    }
    if (_points.isEmpty || _fraction == null) return;
    final height = _logicalHeight ?? _renderedHeight;
    final current = height == null || _available <= 0
        ? _fraction!
        : (height - _visiblePull) / _available;
    final fraction = _opacityAt(index, current);
    if (fraction == _lastReportedFade) return;
    final binding = WidgetsBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      if (_fadeReportScheduled) return;
      _fadeReportScheduled = true;
      binding.addPostFrameCallback((_) {
        _fadeReportScheduled = false;
        if (mounted) _reportFade();
      });
      return;
    }
    _lastReportedFade = fraction;
    onFadeChanged(fraction);
  }

  double _opacityAt(int index, double extent) {
    final target = _points[index.clamp(0, _points.length - 1)];
    // A duplicate stop has no fade interval. Use the next distinct height below.
    final lower = _sortedPoints.lastWhere(
      (point) => point < target,
      orElse: () => 0,
    );
    return ((extent - lower) / (target - lower)).clamp(0.0, 1.0);
  }

  void _reportDrag(double extent) {
    if (widget.onDrag == null || _available <= 0) return;
    final index = widget.fadeFromIndex ?? _points.length - 1;
    if (_startIndex == index || _startIndex == index - 1) {
      widget.onDrag!(1 - _opacityAt(index, extent - _overshoot / _available));
    }
  }

  void _resize(double delta) {
    if (_available <= 0 || _press == null) return;
    if (_dragBlocked) {
      _protectedDelta += delta;
      return;
    }
    delta += _protectedDelta;
    _protectedDelta = 0;
    _interruptSnap();
    final current = _drag.isAttached ? _drag.size : _fraction!;
    final requested = _draggingHandle
        ? current - (delta + _overshoot) / _available
        : (_startOffset - delta) / _available;
    final next = requested.clamp(_sortedPoints.first, _sortedPoints.last);
    setState(() {
      _draggingHandle = true;
      _overshoot = widget.dismissible
          ? math.max(0.0, (next - requested) * _available)
          : 0;
      _fraction = next;
    });
    if (_drag.isAttached) _drag.jumpTo(next);
    _reportDrag(next);
    _reportFade();
  }

  // Listen on the surface without competing with its scrollable for the drag.
  // Only a vertical drag won by the handle, body, or uncovered surface may
  // dismiss; scrolling back to the top and shrinking to min consume travel first.
  Widget _observeDrag(Widget child, double available) {
    if (!widget.enableDrag) return child;
    double extent() => _drag.isAttached ? _drag.size : _fraction!;
    return Listener(
      onPointerDown: (event) {
        if (_press != null) return;
        _interruptSnap();
        _press = event;
        _protectedDelta = 0;
        _heldBodyResize = false;
        _lastMoveProtected = false;
        _velocity = VelocityTracker.withKind(event.kind)
          ..addPosition(event.timeStamp, event.position);
        _startIndex = _index;
        // A handle-only AnimatedContainer may still be traveling to its
        // target. Start at the painted stop, including a returning pull.
        final height = widget.handleOnly
            ? _logicalHeight ?? _renderedHeight
            : null;
        _startOffset = (height ?? extent() * available) - _visiblePull;
        // A final stop below 100% still has a positive transform, even if
        // the sheet's own maximum height is smaller than the viewport.
        final stop = _snapPointsOrDefault(widget.snapPoints)[_index];
        _atZeroTranslation =
            kIsWeb &&
            widget.scrollLockTimeout > Duration.zero &&
            (stop.fraction == 1 || stop.pixels == _viewport) &&
            (_startOffset - _points[_index] * available).abs() < .01;
        _travelToMin = _startOffset - _sortedPoints.first * available;
        _bodyDragging = false;
        _scrollBefore = 0;
      },
      onPointerMove: (event) {
        if (event.pointer == _press?.pointer) {
          _velocity?.addPosition(event.timeStamp, event.position);
          if (_atZeroTranslation &&
              _webDragLock == null &&
              !event.synthesized) {
            if (_scrollLock.blocks(0) ||
                event.position.dy < _press!.position.dy ||
                _scrollBefore > 0) {
              _scrollLock.prevent(widget.scrollLockTimeout);
            } else if (event.position.dy > _press!.position.dy) {
              // Do not recheck the direction once the drawer owns the drag.
              _atZeroTranslation = false;
            }
          }
          _lastMoveProtected = _dragBlocked;
          if (_lastMoveProtected) return;
          if (_heldBodyResize) {
            _resize(
              _draggingHandle
                  ? event.delta.dy
                  : event.position.dy - _press!.position.dy - _scrollBefore,
            );
            return;
          }
          if (_bodyDragging && !_draggingHandle && widget.dismissible) {
            final remaining =
                event.position.dy -
                _press!.position.dy -
                _scrollBefore -
                _travelToMin;
            final pull = math.max(0.0, remaining);
            if (pull != _overshoot) {
              setState(() => _overshoot = pull);
              _reportDrag(extent());
            }
          }
        }
      },
      onPointerUp: (event) => _release(event, extent(), canceled: false),
      onPointerCancel: (event) => _release(event, extent(), canceled: true),
      child: widget.handleOnly
          ? child
          : NotificationListener<ScrollStartNotification>(
              onNotification: (event) {
                if (event.depth == 0 &&
                    event.metrics.axis == Axis.vertical &&
                    event.dragDetails != null) {
                  _bodyDragging = true;
                  _scrollBefore = event.metrics.extentBefore;
                }
                return false;
              },
              child: GestureDetector(
                excludeFromSemantics: true,
                dragStartBehavior: DragStartBehavior.down,
                onVerticalDragUpdate: (details) => _resize(details.delta.dy),
                child: child,
              ),
            ),
    );
  }

  void _release(PointerEvent event, double extent, {required bool canceled}) {
    final press = _press;
    if (press == null || event.pointer != press.pointer) return;
    final velocity = -_velocity!.getVelocity().pixelsPerSecond.dy;
    _press = null;
    _velocity = null;
    _scheduleReport();
    final handle = _draggingHandle;
    if (!handle && !_bodyDragging) return;
    _bodyDragging = false;
    if (_dragBlocked || _lastMoveProtected) {
      if (!canceled &&
          _lastMoveProtected &&
          _atZeroTranslation &&
          _scrollLock.blocks(0)) {
        _scrollLock.prevent(widget.scrollLockTimeout);
      }
      if ((extent - _points[_index]).abs() > .000001 || _overshoot > 0) {
        _snap(_index);
      }
      return;
    }
    final distance = event.position.dy - press.position.dy;
    final remaining = distance - _travelToMin - (handle ? 0 : _scrollBefore);
    final atMin = extent <= _sortedPoints.first + .000001;
    // A single move can win Scrollable's gesture arena after Listener has
    // processed that move. Include its underflow in the release measurement.
    // PointerCancelEvent may carry no final position. Keep the last pull.
    final pull = !canceled && !handle && atMin && widget.dismissible
        ? math.max(0.0, remaining)
        : _overshoot;
    final offset = extent * _available - pull;
    final delta = offset - _startOffset;
    // Scrollable can consume the only move to recognize the gesture. Still
    // resolve a swipe that started at scroll offset zero and could resize
    // the sheet. Leave gestures within the scrollable to its own physics.
    if (!handle && delta.abs() < .01 && !(atMin && remaining > 0)) {
      final canResize = distance < 0
          ? extent < _sortedPoints.last
          : distance > 0 && !atMin;
      if (canceled || _scrollBefore > 0 || !canResize) return;
    }
    _settledIndex = null;
    final decision = widget.resolveRelease?.call((
      index: _startIndex,
      offset: offset,
      delta: delta,
      velocity: velocity,
      canceled: canceled,
    ));
    final int? destination;
    if (decision != null) {
      destination = decision.snap;
    } else if (canceled) {
      destination = _index;
    } else {
      destination = _releaseTarget(
        distance: distance,
        elapsed: event.timeStamp - press.timeStamp,
        velocity: velocity,
        pull: atMin ? pull : 0,
        offset: !handle && _scrollBefore > 0 ? offset : _startOffset - distance,
      );
    }
    if (destination == null && !canceled && widget.dismissible) {
      _draggingHandle = false;
      // Ignore a body's ScrollEndNotification while the owner decides.
      _snappingTo = _index;
      final route = ModalRoute.of(context);
      final generation = _snapGeneration;
      final release = widget.onRelease;
      _dismissSheet(context, SeedOverlayDismissReason.drag).then((_) {
        // maybePop can return true even when PopScope refused the request.
        if (!mounted || generation != _snapGeneration || _press != null) return;
        if (route != null &&
            (!route.isActive ||
                route.animation?.status == AnimationStatus.reverse)) {
          return;
        }
        _snap(_index);
      });
      release?.call(true);
      return;
    }
    widget.onRelease?.call(true);
    final target = destination ?? _index;
    if (handle) {
      _requestSnap(target);
    } else if (decision == null &&
        !canceled &&
        extent >= _sortedPoints.last &&
        _points[target] == _sortedPoints.last &&
        velocity >= 0) {
      // Let the body continue a fling once the sheet is fully expanded.
      _settled();
    } else {
      // Ignore intermediate ScrollEnd notifications until Scrollable has
      // started its ballistic activity and we can apply the explicit target.
      _snappingTo = target;
      final generation = _snapGeneration;
      Future.microtask(() {
        if (!mounted || generation != _snapGeneration || _press != null) return;
        _requestSnap(target);
      });
    }
  }

  // Drawer measures average speed over the whole gesture. The end velocity
  // remains available to custom resolvers and events without elapsed time.
  // A null target requests dismissal.
  int? _releaseTarget({
    required double distance,
    required Duration elapsed,
    required double velocity,
    required double pull,
    required double offset,
  }) {
    final speed = elapsed > Duration.zero
        ? distance.abs() * 1000 / elapsed.inMicroseconds
        : velocity.abs() / 1000;
    final swipe = widget.flingEnabled && distance != 0;
    final up = distance < 0;
    final start = _startIndex.clamp(0, _points.length - 1);
    // Traverse distinct physical stops, returning the caller's original index.
    int indexOf(double point) =>
        point == _points[start] ? start : _points.indexOf(point);
    if (swipe && !widget.snapToSequentialPoint && speed > 2) {
      if (!up && widget.dismissible) return null;
      return indexOf(up ? _sortedPoints.last : _sortedPoints.first);
    }
    if (swipe && speed > .4 && distance.abs() < _viewport * .4) {
      final current = _sortedPoints.indexOf(_points[start]);
      if (!up && current == 0 && widget.dismissible) return null;
      final next = (current + (up ? 1 : -1)).clamp(0, _sortedPoints.length - 1);
      return indexOf(_sortedPoints[next]);
    }
    // Keep the Lynx pull-to-close line for native sheets and drags without
    // usable timing. This fallback never overrides a directional snap.
    if ((!kIsWeb || elapsed <= Duration.zero || !widget.flingEnabled) &&
        widget.dismissible &&
        distance > 0 &&
        pull > 0 &&
        pull >= math.min(_sortedPoints.first * _available, .15 * _viewport)) {
      return null;
    }
    return _nearestStop(offset);
  }

  int _nearestStop(double offset) {
    var nearest = 0;
    for (var i = 1; i < _points.length; i++) {
      if ((_points[i] * _available - offset).abs() <
          (_points[nearest] * _available - offset).abs()) {
        nearest = i;
      }
    }
    return _points[nearest] == _points[_index] ? _index : nearest;
  }

  @override
  void didUpdateWidget(SeedSnappingBottomSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enableDrag && !widget.enableDrag) {
      // The outgoing gesture may never deliver its release to this sheet.
      _resetDrag();
    }
    if (oldWidget.scrollLockTimeout != widget.scrollLockTimeout) {
      _scrollLock.dispose();
    }
    final controller = widget.controller;
    if (!identical(oldWidget.controller, controller)) {
      oldWidget.controller?.removeListener(_controllerChanged);
      _indexBeforeControllerReplacement = controller == null ? null : _index;
      if (controller != null) {
        controller.addListener(_controllerChanged);
        // Resolve against the updated stops and let consumers update their
        // own state once this frame's build and layout have finished.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && identical(widget.controller, controller)) {
            final previousIndex = _indexBeforeControllerReplacement;
            _indexBeforeControllerReplacement = null;
            _snap(controller.index, previousIndex: previousIndex);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _handleTapTimer?.cancel();
    _webDragLock?.cancel();
    _scrollLock.dispose();
    widget.controller?.removeListener(_controllerChanged);
    _routeAnimation?.removeListener(_routeTick);
    _drag.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scope = context
          .dependOnInheritedWidgetOfExactType<_SnapKeyboardScope>();
      _managed = identical(SeedOverlayScope.maybeOf(context)?.child, widget);
      final parent = _managed
          ? context.dependOnInheritedWidgetOfExactType<SeedModalParent>()
          : null;
      final liftSnaps =
          identical(scope?.child, widget) ||
          (_managed &&
              !(parent?.fixed ?? false) &&
              (parent?.repositionInputs ?? true) &&
              !widget.snapPoints.any((point) => point.isFit));
      final inset = liftSnaps ? MediaQuery.viewInsetsOf(context).bottom : 0.0;
      final layer = constraints.hasBoundedHeight
          ? constraints.maxHeight
          : MediaQuery.sizeOf(context).height;
      // Route padding consumes the IME. Keep snap offsets and drag distances
      // in closed-viewport pixels even during a sequence of inset frames.
      final route = context
          .dependOnInheritedWidgetOfExactType<SeedSheetPositioner>();
      // Padding cannot consume more than the entire layer. Preserve its
      // closed geometry even if the IME reaches into the top safe area.
      final available = inset > 0 && layer == 0 && _available > 0
          ? _available
          : layer + inset;
      final safeTop = route?.safeTop ?? MediaQuery.paddingOf(context).top;
      final viewport =
          route != null &&
              (available + route.consumedTop - route.height).abs() < .01
          ? route.height
          : available;
      // Public indices follow the caller's order. Only the physical snap sizes
      // passed to DraggableScrollableSheet must be sorted and unique.
      _available = available;
      _viewport = viewport;
      _layoutFitHeight = _fitHeight;
      final stops = _snapPointsOrDefault(widget.snapPoints);
      final fit = stops.any((point) => point.isFit);
      if (fit) {
        _fitInsets =
            MediaQuery.paddingOf(context).bottom +
            widget.sheet.contentPadding
                .resolve(Directionality.of(context))
                .vertical;
        _scheduleFit();
      }
      final fraction =
          widget.sheet.maxHeightFraction ??
          (_managed ? .9 : widget.contentHeightFraction);
      final maximum = math.min(
        widget.sheet.maxHeight ?? viewport * fraction,
        math.max(0.0, viewport - safeTop),
      );
      final cap = available > 0
          ? (maximum / available).clamp(.000001, 1.0)
          : fraction;
      double? liftedHeight;
      if (inset > 0) {
        // React useDrawer pays back the entire snap translation.
        // Android can cancel handle drags below the safe area. All three
        // clearances start at the viewport top, so reserve only the largest.
        final gestureTop =
            widget.sheet.showHandle &&
                !kIsWeb &&
                defaultTargetPlatform == TargetPlatform.android
            ? MediaQuery.systemGestureInsetsOf(context).top
            : 0.0;
        final top = math.max(26.0, math.max(safeTop, gestureTop));
        liftedHeight = math.max(
          0.0,
          math.min(
            math.min(available * cap, viewport - inset - top),
            layer * (widget.sheet.maxHeightFraction ?? 1),
          ),
        );
      }
      final floor = math.min(.01, cap);
      final points = [
        for (final point in stops)
          (point.isFit
                  ? point._resolveFit(available, _fitHeight)
                  : available <= 0
                  ? point.resolve(available)
                  : viewport == available
                  ? point.resolve(viewport) - (1 - cap)
                  : cap - (1 - point.resolve(viewport)) * viewport / available)
              .clamp(floor, cap),
      ];
      // DraggableScrollableSheet treats a new snapSizes list as a configuration
      // change and starts a ballistic snap. Keep it stable during our own snaps.
      if (!listEquals(_points, points)) {
        final previousSnap = _points.isNotEmpty && _index < _points.length
            ? _points[_index]
            : null;
        final wasAtSnap =
            previousSnap != null &&
            _fraction != null &&
            (_fraction! - previousSnap).abs() < .001;
        _points = points;
        final sortedPoints = points.toSet().toList()..sort();
        if (!listEquals(_sortedPoints, sortedPoints)) {
          _sortedPoints = sortedPoints;
        }
        // React resolves pixel points against the current viewport on resize.
        // A settled sheet must follow its logical snap index, not retain the
        // fractional extent calculated for the previous viewport height.
        if (!_draggingHandle && (wasAtSnap || _snappingTo != null)) {
          _interruptSnap();
          final next = _points[_index.clamp(0, _points.length - 1)];
          _fraction = next;
          if (_bodyCanResize && _drag.isAttached) {
            _restoreExtent(next);
          }
        } else if (_fraction case final fraction?) {
          _fraction = fraction.clamp(_sortedPoints.first, _sortedPoints.last);
        }
      }
      _index = _index.clamp(0, _points.length - 1);
      _fraction ??= _points[_index];
      final controller = widget.controller;
      if (controller != null &&
          _indexBeforeControllerReplacement == null &&
          controller.index != _index) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && identical(widget.controller, controller)) {
            _synchronizeController();
          }
        });
      }
      _scheduleReport();
      Widget sheet(ScrollController controller) {
        final source = widget.sheet;
        final surface = SeedBottomSheet(
          key: source.key,
          title: source.title,
          semanticsLabel: source.semanticsLabel,
          showScrollFog: source.showScrollFog,
          description: source.description,
          headerAlign: source.headerAlign,
          headerPosition: source.headerPosition,
          header: source.header,
          content: source.content,
          footer: source.footer,
          showHandle: source.showHandle,
          showCloseButton: source.showCloseButton,
          onClosePressed: source.onClosePressed,
          contentPadding: source.contentPadding,
          expand: true,
          scrollController: controller,
          onHandleDrag: !widget.enableDrag
              ? null
              : (delta) {
                  if (!_dragBlocked) source.onHandleDrag?.call(delta);
                  if (!mounted) return;
                  _resize(delta);
                },
          onHandleDragEnd: !widget.enableDrag
              ? null
              : () {
                  // The pointer-up listener may already have started the next
                  // snap lock. Eligibility belongs to the drag that just ended.
                  if (_lastMoveProtected) return;
                  source.onHandleDragEnd?.call();
                  if (mounted && _press == null && _draggingHandle) {
                    _requestSnap(_nearestStop(_fraction! * _available));
                  }
                },
          onHandleTap: () {
            source.onHandleTap?.call();
            if (!mounted) return;
            _handleTapTimer?.cancel();
            _handleTapTimer = Timer(
              const Duration(milliseconds: 120),
              _cycleHandle,
            );
          },
        );
        return TweenAnimationBuilder<double>(
          tween: Tween(end: _overshoot),
          duration:
              !_visible ||
                  _press != null ||
                  MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : SeedDuration.d6,
          curve: SeedCurves.enterExpressive,
          builder: (_, pull, child) {
            _visiblePull = pull;
            _scheduleReport();
            return Transform.translate(offset: Offset(0, pull), child: child);
          },
          child: _observeDrag(
            // Keep the keyed surface below the optional gesture detectors.
            // Toggling drag support must not recreate an editor or its draft.
            measureSeedSheetHeight(
              key: _surfaceKey,
              onHeight: (height) {
                _renderedHeight = height;
                _scheduleReport();
              },
              child: fit
                  ? _SheetFitScope(record: _recordSection, child: surface)
                  : surface,
            ),
            available,
          ),
        );
      }

      Widget layout(
        Widget Function(Widget Function(ScrollController)) buildExtent,
      ) {
        if (!liftSnaps) return buildExtent(sheet);
        late ScrollController body;
        // Measure the logical extent against the closed viewport. Normally
        // it sizes the stack. During IME animation only the outer box resizes,
        // so the entire lifted surface remains scrollable and hit-testable.
        return Stack(
          children: [
            SizedBox(
              height: liftedHeight,
              child: OverflowBox(
                fit: OverflowBoxFit.deferToChild,
                minHeight: 0,
                maxHeight: available,
                alignment: Alignment.bottomCenter,
                child: buildExtent((controller) {
                  body = controller;
                  return measureSeedSheetHeight(
                    onHeight: (height) {
                      _logicalHeight = height;
                      _scheduleReport();
                    },
                    child: const SizedBox(width: double.infinity),
                  );
                }),
              ),
            ),
            // The extent supplies its scroll controller during build.
            Positioned.fill(
              child: LayoutBuilder(builder: (_, _) => sheet(body)),
            ),
          ],
        );
      }

      // Keep scrolling independent of DraggableScrollableSheet's resizing.
      if (!_bodyCanResize) {
        return Align(
          alignment: Alignment.bottomCenter,
          child: layout(
            (build) => AnimatedContainer(
              duration:
                  !_visible ||
                      _draggingHandle ||
                      MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : SeedDuration.d6,
              curve: SeedCurves.enterExpressive,
              height: available * _fraction!,
              child: build(_body),
            ),
          ),
        );
      }
      return NotificationListener<DraggableScrollableNotification>(
        onNotification: (notification) {
          // DraggableScrollableSheet resizes independently of our handle.
          // Undo the first protected resize before paint. jumpTo ends its
          // drag, so the pointer listener resumes it after the lock expires.
          if (_dragBlocked &&
              notification.depth == 0 &&
              _snappingTo == null &&
              _bodyDragging &&
              !_heldBodyResize &&
              _press != null &&
              _drag.isAttached) {
            _heldBodyResize = true;
            _drag.jumpTo(_fraction!);
            return true;
          }
          _fraction = notification.extent;
          if (_bodyDragging &&
              !_draggingHandle &&
              _press != null &&
              !_dragBlocked) {
            _reportDrag(notification.extent);
          }
          _reportFade();
          return false;
        },
        child: NotificationListener<ScrollEndNotification>(
          onNotification: (notification) {
            _settled();
            return false;
          },
          child: layout(
            (build) => DraggableScrollableSheet(
              controller: _drag,
              initialChildSize: _points[_index],
              minChildSize: _sortedPoints.first,
              maxChildSize: _sortedPoints.last,
              snap: true,
              snapSizes: _sortedPoints,
              shouldCloseOnMinExtent: false,
              expand: false,
              builder: (context, controller) => build(controller),
            ),
          ),
        ),
      );
    },
  );
}
