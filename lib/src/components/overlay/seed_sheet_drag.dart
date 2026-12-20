import 'dart:async' show FutureOr, Timer;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb, precisionErrorTolerance;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../foundations/motion/seed_motion.dart';
import '../../theme/seed_theme.dart';

/// Geometry of the modal positioner, before Material consumes its safe area.
class SeedSheetPositioner extends InheritedWidget {
  /// Provides the enclosing layer's [height] and top inset to sheet surfaces.
  const SeedSheetPositioner({
    super.key,
    required this.height,
    required this.safeTop,
    required this.consumedTop,
    required super.child,
  });

  /// Height before top safe area and keyboard padding.
  final double height;

  /// Top safe area inherited by the route.
  final double safeTop;

  /// Portion of [safeTop] reserved by the route itself.
  final double consumedTop;

  /// Default CSS height cap for an ordinary bottom or menu sheet.
  static double maxHeightOf(
    BuildContext context,
    BoxConstraints constraints, {
    double fraction = .9,
    double? pixels,
  }) {
    final media = MediaQuery.of(context);
    final route = context
        .dependOnInheritedWidgetOfExactType<SeedSheetPositioner>();
    final viewport = media.size.height - media.viewInsets.bottom;
    final layer = math.min(constraints.maxHeight, viewport);
    var full = layer;
    var safeTop = media.padding.top;
    if (route != null) {
      final visible = math.min(
        viewport,
        route.height - media.viewInsets.bottom,
      );
      // A tighter parent inside the route is its own positioner. Don't add
      // the route's safe area to a height that parent chose independently.
      if (layer >= visible - route.consumedTop - precisionErrorTolerance) {
        full = visible;
        safeTop = route.safeTop;
      }
    }
    return math.max(
      0,
      math.min(layer, math.min(pixels ?? full * fraction, full - safeTop)),
    );
  }

  @override
  bool updateShouldNotify(SeedSheetPositioner oldWidget) =>
      height != oldWidget.height ||
      safeTop != oldWidget.safeTop ||
      consumedTop != oldWidget.consumedTop;
}

/// Whether a downward drag should dismiss an ordinary sheet.
/// [distance] excludes travel to the minimum stop; [gestureDistance] is the
/// whole drag. Distances are logical pixels, and [releaseVelocity] is px/s.
bool shouldDismissSeedSheetDrag({
  required double distance,
  required double height,
  double closeThreshold = .25,
  required double gestureDistance,
  required Duration elapsed,
  required double releaseVelocity,
}) {
  final velocity = elapsed > Duration.zero
      ? gestureDistance * 1000 / elapsed.inMicroseconds
      : releaseVelocity / 1000;
  return height > 0 &&
      distance > 0 &&
      (distance >= height * closeThreshold || velocity > .4);
}

/// Web Drawer retry window, shared by the gesture targets of one sheet.
class SeedSheetScrollLock {
  Timer? _retry;

  /// The initial CSS transform is absent, distinct from an explicit zero.
  bool blocks(double? translation) =>
      kIsWeb && translation == 0 && _retry != null;

  /// Only rejected pointer attempts extend the window.
  void prevent(Duration timeout) {
    if (!kIsWeb || timeout <= Duration.zero) return;
    _retry?.cancel();
    _retry = Timer(timeout, () => _retry = null);
  }

  /// Clears the pending retry window.
  void dispose() {
    _retry?.cancel();
    _retry = null;
  }
}

/// Applies the React Drawer release rules to a modal sheet: it follows the
/// pointer and closes past 25% of its height or above 0.4 px/ms. Material's
/// BottomSheet has a fixed 50% threshold, so the routes disable its drag.
class SeedSheetDragDismiss extends StatefulWidget {
  /// Wraps [child] with a vertical dismissal gesture.
  ///
  /// [onDismiss] runs when dragging exceeds 25% of sheet height or the
  /// gesture's vertical speed exceeds 0.4 logical pixels per millisecond.
  /// [onProgress] may update the backdrop's remaining-opacity fraction.
  const SeedSheetDragDismiss({
    super.key,
    required this.onDismiss,
    required this.child,
    this.onProgress,
    this.onDrag,
    this.onRelease,
    this.handleOnly = false,
    this.isOpening,
    this.scrollLockTimeout = const Duration(milliseconds: 100),
    this.closeThreshold = .25,
    this.restoreAfterDismissRequest = false,
  });

  /// Optional opening guard owned by a longer-lived modal trigger.
  /// When omitted, the web guard starts when this widget mounts.
  final bool Function()? isOpening;

  /// Web retry delay after a rejected drag at an explicit zero translation.
  /// Zero disables this delay independently of the opening guard.
  final Duration scrollLockTimeout;

  /// Whether the gesture must begin on the handle.
  final bool handleOnly;

  /// Fraction of the height required to dismiss by distance.
  final double closeThreshold;

  /// Downward displacement as a fraction of the surface height.
  final ValueChanged<double>? onDrag;

  /// Whether the sheet remains open after release.
  final ValueChanged<bool>? onRelease;

  /// Lets a menu handle's short-swipe fallback follow the surface's lock.
  static bool isDragBlocked(BuildContext context, int pointer) =>
      context
          .getInheritedWidgetOfExactType<_SeedSheetDragScope>()
          ?.state
          ._isBlocked(pointer) ??
      false;

  /// Limits the ordinary sheet gesture to the visible handle when requested.
  static Widget handle(BuildContext context, Widget child) {
    final state = context
        .dependOnInheritedWidgetOfExactType<_SeedSheetDragScope>()
        ?.state;
    if (state == null || !state.widget.handleOnly) return child;
    return RawGestureDetector(
      excludeFromSemantics: true,
      gestures: state._dragGestures(context, canStart: (_) => true),
      child: child,
    );
  }

  /// Called after a completed downward drag crosses the dismiss threshold.
  final FutureOr<void> Function() onDismiss;

  /// Reports the remaining share of the sheet, for fading its backdrop.
  final ValueChanged<double>? onProgress;

  /// Animates back if the surrounding route stays open after the request.
  final bool restoreAfterDismissRequest;

  /// Rendered sheet content translated during the drag.
  final Widget child;

  /// Lets a sheet body offer downward drags at its top to the sheet.
  static Widget scrollBody({
    required Widget child,
    ScrollController? controller,
    bool? primary,
    EdgeInsetsGeometry? padding,
    bool enabled = true,
  }) => SingleChildScrollView(
    controller: controller,
    primary: primary,
    padding: enabled ? null : padding,
    child: enabled
        ? _SeedSheetScrollBody(
            child: padding == null
                ? child
                : Padding(padding: padding, child: child),
          )
        : child,
  );

  @override
  State<SeedSheetDragDismiss> createState() => _SeedSheetDragDismissState();
}

class _SeedSheetDragDismissState extends State<SeedSheetDragDismiss>
    with SingleTickerProviderStateMixin {
  late final AnimationController _offset = AnimationController.unbounded(
    vsync: this,
  )..addListener(_reportProgress);
  int? _bodyPointer;
  Timer? _opening;
  final _scrollLock = SeedSheetScrollLock();
  final _pending =
      <int, ({double start, ScrollPosition? body, bool rejected})>{};
  bool _hasTransform = false;

  double? get _translation => _hasTransform ? _offset.value : null;

  void _observePress(PointerEvent event, ScrollPosition? body) {
    if (!kIsWeb ||
        event is! PointerDownEvent ||
        event.buttons != kPrimaryButton ||
        widget.scrollLockTimeout <= Duration.zero ||
        !_hasTransform) {
      return;
    }
    if (body == null && !_scrollLock.blocks(_translation)) return;
    _pending[event.pointer] = (
      start: event.position.dy,
      body: body,
      rejected: false,
    );
  }

  // Scrollable can win the arena or be the only recognizer away from the
  // top. Observe those moves without taking ownership of the scroll.
  void _observeAttempt(PointerEvent event) {
    final press = _pending[event.pointer];
    if (press == null) return;
    if (event is PointerUpEvent) {
      _pending.remove(event.pointer);
      // Drawer rechecks a rejected drag on release. A tap is not a drag.
      if (!press.rejected) return;
    }
    if (_isOpening() || event.synthesized) return;
    if (_translation != 0) {
      // A pull during a positive return translation is already admitted.
      _pending.remove(event.pointer);
      return;
    }
    final body = press.body;
    final scrolled =
        body != null &&
        body.hasContentDimensions &&
        body.pixels > body.minScrollExtent + precisionErrorTolerance;
    final upward = event is PointerMoveEvent && event.position.dy < press.start;
    if (_scrollLock.blocks(_translation) || upward || scrolled) {
      _scrollLock.prevent(widget.scrollLockTimeout);
      if (event is PointerMoveEvent && !press.rejected) {
        _pending[event.pointer] = (
          start: press.start,
          body: body,
          rejected: true,
        );
      }
    } else if (event.position.dy > press.start) {
      // Once admitted, the same drag may reverse without another check.
      _pending.remove(event.pointer);
    }
  }

  @override
  void initState() {
    super.initState();
    // React's DOM drawer rejects accidental pulls during its opening window.
    // Native touch sheets follow Lynx, which accepts drags immediately.
    if (kIsWeb && widget.isOpening == null) {
      _opening = Timer(
        const Duration(milliseconds: 500),
        () => _opening = null,
      );
    }
  }

  @override
  void didUpdateWidget(SeedSheetDragDismiss oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scrollLockTimeout != oldWidget.scrollLockTimeout) {
      _scrollLock.dispose();
      _pending.clear();
    }
  }

  // Animation ticks can run while the sheet is dirty for layout. Keep the
  // latest completed measurement instead of reading context.size in a tick.
  double _height = 0;

  void _reportProgress() {
    final height = _height;
    if (height <= 0) return;
    widget.onProgress?.call((1 - _offset.value / height).clamp(0.0, 1.0));
  }

  int _gesture = 0;

  void _handleStart(DragStartDetails _) {
    _gesture++;
    _offset.stop();
  }

  void _handleUpdate(DragUpdateDetails details) {
    _hasTransform = true;
    _offset.value += details.primaryDelta!;
    if (_height > 0) {
      widget.onDrag?.call((_offset.value / _height).clamp(0.0, 1.0));
    }
  }

  void _handleEnd(DragEndDetails details, Duration? elapsed) async {
    final dismiss = shouldDismissSeedSheetDrag(
      closeThreshold: widget.closeThreshold,
      distance: _offset.value,
      height: _height,
      gestureDistance: _offset.value,
      elapsed: elapsed ?? Duration.zero,
      releaseVelocity: details.primaryVelocity ?? 0,
    );
    if (dismiss && !widget.restoreAfterDismissRequest) {
      // A helper route can consume maybePop without leaving the navigator.
      final route = ModalRoute.of(context);
      final gesture = _gesture;
      final release = widget.onRelease;
      await widget.onDismiss();
      final refused =
          route != null &&
          route.isActive &&
          route.animation?.status != AnimationStatus.reverse;
      release?.call(refused);
      if (!mounted || gesture != _gesture || !refused) return;
    } else {
      final release = widget.onRelease;
      if (dismiss) widget.onDismiss();
      release?.call(!dismiss);
    }
    if (mounted) _restore();
  }

  void _restore() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _offset.value = 0;
    } else {
      _offset.animateTo(
        0,
        duration: SeedDuration.d4,
        curve: SeedCurves.enterExpressive,
      );
    }
  }

  @override
  void dispose() {
    _opening?.cancel();
    _scrollLock.dispose();
    _offset.dispose();
    super.dispose();
  }

  bool _isOpening() => widget.isOpening?.call() ?? (_opening != null);

  bool _isBlocked(int pointer) =>
      _isOpening() ||
      (_pending.containsKey(pointer) && _scrollLock.blocks(_translation));

  bool _canStartOnSurface(PointerEvent event) {
    final startsInBody = event.pointer == _bodyPointer;
    _bodyPointer = null;
    return !widget.handleOnly && !startsInBody;
  }

  Map<Type, GestureRecognizerFactory> _dragGestures(
    BuildContext context, {
    required bool Function(PointerEvent) canStart,
    bool downwardOnly = false,
  }) => {
    _SeedSheetVerticalDragRecognizer:
        GestureRecognizerFactoryWithHandlers<_SeedSheetVerticalDragRecognizer>(
          _SeedSheetVerticalDragRecognizer.new,
          (recognizer) => recognizer
            ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
            ..downwardOnly = downwardOnly
            ..canStart = (event) {
              if (!canStart(event)) return false;
              if (!downwardOnly) _observePress(event, null);
              return true;
            }
            ..isBlocked = _isBlocked
            ..onStart = _handleStart
            ..onUpdate = _handleUpdate
            ..onCancel = () {
              if (_offset.value != 0) _restore();
            }
            ..onEnd = (details) {
              // Flutter sends onEnd even for an accepted drag's pointer cancel.
              if (recognizer.canceled) {
                widget.onRelease?.call(true);
                _restore();
              } else {
                _handleEnd(details, recognizer.elapsed);
              }
            },
        ),
  };

  @override
  Widget build(BuildContext context) {
    final surface = _buildSurface(context);
    if (!kIsWeb) return surface;
    return Listener(
      onPointerMove: _observeAttempt,
      onPointerUp: _observeAttempt,
      onPointerCancel: (event) => _pending.remove(event.pointer),
      child: surface,
    );
  }

  Widget _buildSurface(BuildContext context) => RawGestureDetector(
    excludeFromSemantics: true,
    gestures: _dragGestures(context, canStart: _canStartOnSurface),
    child: _SeedSheetMeasurer(
      onHeight: (height) => _height = height,
      child: AnimatedBuilder(
        animation: _offset,
        builder: (context, child) {
          final dy = _offset.value;
          // React drawer's dampenValue applies to upward, non-snap drags only.
          final translation = dy < 0
              ? -math.max(0.0, 8 * (math.log(1 - dy) - 2))
              : dy;
          return Stack(
            fit: StackFit.passthrough,
            clipBehavior: Clip.none,
            children: [
              Transform.translate(offset: Offset(0, translation), child: child),
              // Continue the standard surface below a damped upward pull,
              // matching the drawer recipe's background extension.
              if (translation < 0)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: -translation + 1,
                  child: IgnorePointer(
                    child: SafeArea(
                      top: false,
                      bottom: false,
                      child: Center(
                        child: SizedBox(
                          width: 480,
                          height: double.infinity,
                          child: ColoredBox(
                            color: context.seedColor.bg.layerFloating,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
        child: _SeedSheetDragScope(state: this, child: widget.child),
      ),
    ),
  );
}

class _SeedSheetDragScope extends InheritedWidget {
  const _SeedSheetDragScope({required this.state, required super.child});

  final _SeedSheetDragDismissState state;

  @override
  bool updateShouldNotify(_SeedSheetDragScope oldWidget) =>
      state != oldWidget.state;
}

class _SeedSheetScrollBody extends StatelessWidget {
  const _SeedSheetScrollBody({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sheet = context
        .dependOnInheritedWidgetOfExactType<_SeedSheetDragScope>()
        ?.state;
    // Keep the editor and scroll subtree mounted when a managed sheet
    // changes its dismissal policy or becomes handle-only.
    final active = sheet != null && !sheet.widget.handleOnly;
    final position = Scrollable.of(context, axis: Axis.vertical).position;
    void markBodyPointer(PointerEvent event) {
      sheet?._bodyPointer = event.pointer;
      sheet?._observePress(event, position);
    }

    // Inside the viewport, this recognizer sees the move before Scrollable.
    // A drag that starts away from the top stays with Scrollable even if it
    // later reaches the top. Upward drags never enter the sheet's drag state.
    return Listener(
      onPointerDown: active ? markBodyPointer : null,
      onPointerPanZoomStart: active ? markBodyPointer : null,
      child: RawGestureDetector(
        behavior: active
            ? HitTestBehavior.opaque
            : HitTestBehavior.deferToChild,
        excludeFromSemantics: true,
        gestures: active
            ? sheet._dragGestures(
                context,
                downwardOnly: true,
                canStart: (_) =>
                    position.hasContentDimensions &&
                    position.pixels <=
                        position.minScrollExtent + precisionErrorTolerance,
              )
            : const {},
        child: child,
      ),
    );
  }
}

class _SeedSheetVerticalDragRecognizer extends VerticalDragGestureRecognizer {
  late bool Function(PointerEvent) canStart;
  late bool downwardOnly;
  late bool Function(int) isBlocked;
  int? _pointer;
  Duration? _downTime;
  Duration? _upTime;
  bool canceled = false;

  Duration? get elapsed =>
      _downTime == null || _upTime == null ? null : _upTime! - _downTime!;

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerDownEvent || event is PointerPanZoomStartEvent) {
      if (_downTime == null) {
        _downTime = event.timeStamp;
        _pointer = event.pointer;
        // A lone recognizer can win the arena at down. For a protected
        // press, wait for an eligible move and retain the original position.
        onlyAcceptDragOnThreshold = downwardOnly || isBlocked(event.pointer);
        dragStartBehavior = onlyAcceptDragOnThreshold
            ? DragStartBehavior.down
            : DragStartBehavior.start;
      }
    }
    // onEnd runs synchronously while processing the release event.
    if (event is PointerUpEvent || event is PointerPanZoomEndEvent) {
      _upTime = event.timeStamp;
    }
    canceled = event is PointerCancelEvent;
    super.handleEvent(event);
    canceled = false;
    _upTime = null;
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    super.didStopTrackingLastPointer(pointer);
    _downTime = null;
  }

  @override
  bool isPointerAllowed(PointerEvent event) =>
      canStart(event) && super.isPointerAllowed(event);

  @override
  bool isPointerPanZoomAllowed(PointerPanZoomStartEvent event) =>
      !downwardOnly && canStart(event) && super.isPointerPanZoomAllowed(event);

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      !isBlocked(_pointer!) &&
      (!downwardOnly || globalDistanceMoved > 0) &&
      super.hasSufficientGlobalDistanceToAccept(
        pointerDeviceKind,
        deviceTouchSlop,
      );
}

/// Internal layout observer shared by sheet gestures and fit snap points.
Widget measureSeedSheetHeight({
  required ValueChanged<double> onHeight,
  required Widget child,
  Key? key,
}) => _SeedSheetMeasurer(key: key, onHeight: onHeight, child: child);

class _SeedSheetMeasurer extends SingleChildRenderObjectWidget {
  const _SeedSheetMeasurer({
    super.key,
    required this.onHeight,
    required super.child,
  });

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSeedSheetMeasurer(onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSeedSheetMeasurer renderObject,
  ) {
    renderObject.onHeight = onHeight;
  }
}

class _RenderSeedSheetMeasurer extends RenderProxyBox {
  _RenderSeedSheetMeasurer(this.onHeight);

  ValueChanged<double> onHeight;

  @override
  void performLayout() {
    super.performLayout();
    // This callback only caches the measurement; it must not rebuild widgets.
    onHeight(size.height);
  }
}
