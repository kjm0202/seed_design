import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../foundations/motion/seed_motion.dart';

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
  static double maxHeightOf(BuildContext context, BoxConstraints constraints) {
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
    return math.max(0, math.min(layer, math.min(full * .9, full - safeTop)));
  }

  @override
  bool updateShouldNotify(SeedSheetPositioner oldWidget) =>
      height != oldWidget.height ||
      safeTop != oldWidget.safeTop ||
      consumedTop != oldWidget.consumedTop;
}

/// Whether a downward drag should dismiss an ordinary or snapping sheet.
/// [distance] excludes travel to the minimum stop; [gestureDistance] is the
/// whole drag. Distances are logical pixels, and [releaseVelocity] is px/s.
bool shouldDismissSeedSheetDrag({
  required double distance,
  required double height,
  required double gestureDistance,
  required Duration elapsed,
  required double releaseVelocity,
}) {
  final velocity = elapsed > Duration.zero
      ? gestureDistance * 1000 / elapsed.inMicroseconds
      : releaseVelocity / 1000;
  return height > 0 &&
      distance > 0 &&
      (distance >= height * .25 || velocity > .4);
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
    this.restoreAfterDismissRequest = false,
  });

  /// Called after a completed downward drag crosses the dismiss threshold.
  final VoidCallback onDismiss;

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

  // Animation ticks can run while the sheet is dirty for layout. Keep the
  // latest completed measurement instead of reading context.size in a tick.
  double _height = 0;

  void _reportProgress() {
    final height = _height;
    if (height <= 0) return;
    widget.onProgress?.call((1 - _offset.value / height).clamp(0.0, 1.0));
  }

  void _handleStart(DragStartDetails _) => _offset.stop();

  void _handleUpdate(DragUpdateDetails details) {
    _offset.value += details.primaryDelta!;
  }

  void _handleEnd(DragEndDetails details, Duration? elapsed) {
    if (shouldDismissSeedSheetDrag(
      distance: _offset.value,
      height: _height,
      gestureDistance: _offset.value,
      elapsed: elapsed ?? Duration.zero,
      releaseVelocity: details.primaryVelocity ?? 0,
    )) {
      widget.onDismiss();
      if (!mounted || !widget.restoreAfterDismissRequest) return;
    }
    _restore();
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
    _offset.dispose();
    super.dispose();
  }

  bool _canStartOnSurface(PointerEvent event) {
    final startsInBody = event.pointer == _bodyPointer;
    _bodyPointer = null;
    return !startsInBody;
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
            ..canStart = canStart
            ..dragStartBehavior = downwardOnly
                ? DragStartBehavior.down
                : DragStartBehavior.start
            ..onlyAcceptDragOnThreshold = downwardOnly
            ..onStart = _handleStart
            ..onUpdate = _handleUpdate
            ..onCancel = _restore
            ..onEnd = (details) => _handleEnd(details, recognizer.elapsed),
        ),
  };

  @override
  Widget build(BuildContext context) => RawGestureDetector(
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
          return Transform.translate(
            offset: Offset(0, translation),
            child: child,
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
    if (sheet == null) return child;
    final position = Scrollable.of(context, axis: Axis.vertical).position;
    bool scrolls() =>
        position.hasContentDimensions &&
        position.minScrollExtent < position.maxScrollExtent;
    void markBodyPointer(PointerEvent event) {
      if (scrolls()) sheet._bodyPointer = event.pointer;
    }

    // Inside the viewport, this recognizer sees the move before Scrollable.
    // A drag that starts away from the top stays with Scrollable even if it
    // later reaches the top. Upward drags never enter the sheet's drag state.
    return Listener(
      onPointerDown: markBodyPointer,
      onPointerPanZoomStart: markBodyPointer,
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        gestures: sheet._dragGestures(
          context,
          downwardOnly: true,
          canStart: (_) =>
              scrolls() &&
              position.pixels <=
                  position.minScrollExtent + precisionErrorTolerance,
        ),
        child: child,
      ),
    );
  }
}

class _SeedSheetVerticalDragRecognizer extends VerticalDragGestureRecognizer {
  late bool Function(PointerEvent) canStart;
  late bool downwardOnly;
  Duration? _downTime;
  Duration? _upTime;

  Duration? get elapsed =>
      _downTime == null || _upTime == null ? null : _upTime! - _downTime!;

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerDownEvent || event is PointerPanZoomStartEvent) {
      _downTime ??= event.timeStamp;
    }
    // onEnd runs synchronously while processing the release event.
    if (event is PointerUpEvent || event is PointerPanZoomEndEvent) {
      _upTime = event.timeStamp;
    }
    super.handleEvent(event);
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
      (!downwardOnly || globalDistanceMoved > 0) &&
      super.hasSufficientGlobalDistanceToAccept(
        pointerDeviceKind,
        deviceTouchSlop,
      );
}

class _SeedSheetMeasurer extends SingleChildRenderObjectWidget {
  const _SeedSheetMeasurer({required this.onHeight, required super.child});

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
