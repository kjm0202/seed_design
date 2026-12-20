import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart'
    show Scaffold, Theme, TargetPlatform;
import 'package:seed_design/seed_design.dart';

/// The official AppScreen dim: the whole page for the iOS slide, a 160px top
/// gradient for the Android fade. Like `seed-app-screen__dim`, it belongs to
/// the entering Activity and sits under its layer, so it only shows while that
/// layer animates in. Modal Activities have no AppScreen and therefore no dim.
class SpaActivityDim extends StatelessWidget {
  const SpaActivityDim({
    super.key,
    required this.animation,
    required this.child,
    this.gradient = false,
  });
  final Animation<double> animation;
  final bool gradient;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    final overlay = context.seedColor.bg.overlay;
    final dim = FadeTransition(
      opacity: animation,
      child: DecoratedBox(
        decoration: gradient
            ? BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [overlay, overlay.withValues(alpha: 0)],
                ),
              )
            : BoxDecoration(color: overlay),
      ),
    );
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: gradient
                ? SlideTransition(
                    // The offset is relative to the viewport, not the 160px strip.
                    position: animation.drive(
                      Tween(begin: const Offset(0, -0.08), end: Offset.zero),
                    ),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: double.infinity,
                        height: 160,
                        child: dim,
                      ),
                    ),
                  )
                : route is SpaCupertinoRoute
                ? ListenableBuilder(
                    listenable: animation,
                    child: dim,
                    builder: (context, child) => Padding(
                      padding: EdgeInsets.only(
                        top: !route._paired
                            ? 0
                            : MediaQuery.paddingOf(context).top +
                                  route._barHeight!,
                      ),
                      child: child,
                    ),
                  )
                : dim,
          ),
        ),
        child,
      ],
    );
  }
}

// A fade route can sit behind an iOS slide. Keep the pairing local to
// adjacent routes, including the outgoing route during its reverse animation.
mixin _SpaBarRoute<T> on PageRoute<T> {
  double? _barHeight;
  SpaCupertinoRoute<dynamic>? _slideAbove;
}

/// AppScreen's theme controls the swipe edge independently of the
/// transition style. Both fade and slide activities can have Cupertino edges.
mixin SpaSwipeRoute<T> on PageRoute<T> {
  bool get swipeBackEnabled;

  // GlobalInteraction only scrubs the iOS slide. Fade pages still recognize
  // the edge but remain stationary until the pop actually commits.
  bool get _tracksDisplacement => true;

  bool preventSwipeBack = false;
  final ValueNotifier<String> swipeEvent = ValueNotifier('');
  bool swiping = false;

  @override
  bool get popGestureEnabled =>
      swipeBackEnabled && !preventSwipeBack && super.popGestureEnabled;

  // Keep Flutter's gesture arena for taps and vertical scrolling, but track
  // from pointer down, including the movement needed to win the arena.
  late final _edgeDrag = HorizontalDragGestureRecognizer()
    ..dragStartBehavior = DragStartBehavior.down
    ..onlyAcceptDragOnThreshold = true
    ..onStart = (_) {
      if (!_canStartDrag) return;
      _tracking = true;
      navigator!.didStartUserGesture();
    }
    ..onUpdate = _updateDrag
    ..onCancel = () {
      if (_tracking) {
        _shouldPop = false;
        _endDrag();
      } else if (_down != null) {
        _down = null;
        swipeEvent.value = 'Swiped: false';
      }
    }
    ..onEnd = (_) => _endDrag();

  PointerDownEvent? _down;
  late double _width;
  late bool _rtl;
  bool _tracking = false;
  bool _shouldPop = false;

  double? _releaseRatio;
  bool _completing = false;

  bool get _canStartDrag =>
      isCurrent &&
      popGestureEnabled &&
      secondaryAnimation!.isDismissed &&
      !navigator!.userGestureInProgress;

  void _beginDrag(BuildContext context, PointerDownEvent event) {
    if (event.buttons != kPrimaryButton || _down != null || !_canStartDrag) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    _down = event;
    // Stackflow reports edge contact even when the touch never wins a drag.
    swipeEvent.value = 'Started swiping';
    _width = context.size!.width;
    _rtl = Directionality.of(context) == TextDirection.rtl;
    _edgeDrag.addPointer(event);
  }

  void _updateDrag(DragUpdateDetails details) {
    if (!_tracking || !isCurrent) return;
    final down = _down!;
    final dx = details.globalPosition.dx - down.position.dx;
    final displacement = _rtl ? -dx : dx;
    final ratio = displacement / _width;
    final elapsed =
        (details.sourceTimeStamp ?? down.timeStamp) - down.timeStamp;
    // Stackflow useGlobalInteraction measures average px/ms at the last move.
    final milliseconds =
        elapsed.inMicroseconds / Duration.microsecondsPerMillisecond;
    final velocity = milliseconds > 0 ? displacement / milliseconds : 0.0;
    _shouldPop = ratio > 0.4 || velocity > 1;
    if (_tracksDisplacement) controller!.value = 1 - ratio.clamp(0.0, 1.0);
  }

  void _endDrag() {
    _down = null;
    if (!_tracking) return;
    final pop =
        _shouldPop &&
        isCurrent &&
        !isFirst &&
        !preventSwipeBack &&
        !willHandlePopInternally &&
        popDisposition == RoutePopDisposition.pop;
    _shouldPop = false;
    final slide = controller!;
    _releaseRatio = 1 - slide.value;
    _completing = pop;
    if (pop) {
      navigator!.pop();
      if (_tracksDisplacement && slide.isAnimating) {
        slide.animateBack(
          0,
          duration: reverseTransitionDuration,
          curve: _iosSlideCurve,
        );
      }
    } else if (_tracksDisplacement && isActive) {
      // A new route may have covered this one during the drag.
      slide.animateTo(
        1,
        duration: reverseTransitionDuration,
        curve: _iosSlideCurve,
      );
    }
    if (slide.isAnimating) {
      slide.addStatusListener(_onSettled);
    } else {
      _stopGesture();
    }
  }

  void _onSettled(AnimationStatus status) {
    if (!status.isAnimating) _stopGesture();
  }

  void _stopGesture() {
    if (!_tracking) return;
    _tracking = false;
    _releaseRatio = null;
    controller!.removeStatusListener(_onSettled);
    navigator!.didStopUserGesture();
  }

  Widget withSwipeEdge(BuildContext context, Widget child) {
    if (!swipeBackEnabled) return child;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        PositionedDirectional(
          start: 0,
          width: 20,
          top: 0,
          bottom: 0,
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (event) => _beginDrag(context, event),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _stopGesture();
    _edgeDrag.dispose();
    swipeEvent.dispose();
    super.dispose();
  }
}

/// Stackflow's fadeFromBottomAndroid and fadeIn use the same durations on
/// every platform, including when a page explicitly requests either style.
class SpaFadeRoute<T> extends PageRouteBuilder<T>
    with _SpaBarRoute<T>, SpaSwipeRoute<T> {
  SpaFadeRoute({
    required super.settings,
    required super.pageBuilder,
    required this.fromBottom,
    this.swipeBackEnabled = false,
  }) : super(
         transitionDuration: const Duration(milliseconds: 300),
         reverseTransitionDuration: const Duration(milliseconds: 150),
       );

  final bool fromBottom;
  @override
  bool get _tracksDisplacement => false;
  @override
  final bool swipeBackEnabled;
  late final CurvedAnimation _progress;

  @override
  void install() {
    super.install();
    _progress = CurvedAnimation(
      parent: animation!,
      curve: fromBottom ? const Cubic(0.23, 0.1, 0.32, 1) : Curves.easeOut,
      // The route controller runs backwards on pop. Flip the CSS exit curve.
      reverseCurve: fromBottom ? Curves.linear : Curves.easeIn.flipped,
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final layer = FadeTransition(
      opacity: _progress,
      child: withSwipeEdge(context, child),
    );
    if (!fromBottom) return layer;
    return SpaActivityDim(
      animation: _progress,
      gradient: true,
      child: SlideTransition(
        position: _progress.drive(
          Tween(begin: const Offset(0, 0.08), end: Offset.zero),
        ),
        child: layer,
      ),
    );
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }
}

/// React's android AppBar keeps an empty left slot when a directly entered
/// Activity has no Back button, which moves its title 14px.
/// Whether the page's own route is the stack root. Unlike
/// `Navigator.canPop()`, this stays false for the root page while another
/// Activity or overlay is pushed above it (e.g. during a push transition).
bool spaIsRootRoute(BuildContext context) =>
    !(ModalRoute.of(context)?.canPop ?? Navigator.of(context).canPop());

bool spaHasEmptyAppBarLeft(BuildContext context) =>
    spaIsRootRoute(context) && Theme.of(context).platform != TargetPlatform.iOS;

Widget spaRootTitle(BuildContext context, String title, {Color? color}) =>
    Padding(
      padding: const EdgeInsets.only(left: 14),
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.seedTypography.t6Bold.copyWith(
          color: color ?? context.seedColor.fg.neutral,
        ),
      ),
    );

/// Route controls act on Flutter's real interactive back transition.
class SpaCupertinoRoute<T> extends CupertinoPageRoute<T>
    with _SpaBarRoute<T>, SpaSwipeRoute<T> {
  SpaCupertinoRoute({
    required super.builder,
    super.settings,
    this.animateEntrance = true,
    this.swipeBackEnabled = true,
  });

  static final _enteringPosition = Tween<Offset>(
    begin: const Offset(1, 0),
    end: Offset.zero,
  );
  static final _behindPosition = Tween<Offset>(
    begin: Offset.zero,
    end: const Offset(-0.3, 0),
  );

  final bool animateEntrance;
  @override
  final bool swipeBackEnabled;

  @override
  Duration get transitionDuration =>
      animateEntrance ? _iosSlideDuration : Duration.zero;

  @override
  Duration get reverseTransitionDuration => _iosSlideDuration;

  void skipExitAnimation() => controller?.reverseDuration = Duration.zero;

  @override
  AnimationController createAnimationController() => _SpaIosSlideController(
    vsync: navigator!,
    duration: transitionDuration,
    reverseDuration: reverseTransitionDuration,
    debugLabel: debugLabel,
  );

  @override
  Color? get barrierColor => null;

  _SpaBarRoute<dynamic>? _behind;

  bool get _paired =>
      _barHeight != null &&
      _behind?._barHeight != null &&
      _behind?._slideAbove == this;

  void _unlink() {
    if (_behind?._slideAbove == this) _behind?._slideAbove = null;
    _behind = null;
  }

  @override
  void didChangePrevious(Route<dynamic>? previousRoute) {
    _unlink();
    if (previousRoute is _SpaBarRoute) {
      _behind = previousRoute;
      previousRoute._slideAbove = this;
    }
    super.didChangePrevious(previousRoute);
  }

  (double, double) _barPose(double ratio) {
    // GlobalInteraction/animation.ts uses the full 25% title offset
    // for ordinary pushes and pops. Only a drag scrubs at 15%.
    var shift = .25 * ratio;
    var fade = 1 - ratio;
    if (_tracking) {
      final start = _releaseRatio ?? ratio;
      final end = _completing ? 1.0 : 0.0;
      final t = start == end
          ? 0.0
          : ((ratio - start) / (end - start)).clamp(0.0, 1.0);
      shift = .15 * start * (1 - t) + .25 * end * t;
      fade = math.max(0.0, 1 - 3 * start) * (1 - t) + (1 - end) * t;
    }
    return (shift, fade);
  }

  // An entering iOS route supplies the parallax even when the Activity
  // underneath uses a different route transition.
  @override
  DelegatedTransitionBuilder get delegatedTransition => _delegateBehindSlide;

  static Widget _delegateBehindSlide(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    bool allowSnapshotting,
    Widget? child,
  ) => _slideBehind(context, secondaryAnimation, child);

  static Widget _slideBehind(
    BuildContext context,
    Animation<double> animation,
    Widget? child,
  ) => SlideTransition(
    position: animation.drive(_behindPosition),
    textDirection: Directionality.of(context),
    transformHitTests: false,
    child: child,
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return _slideBehind(
      context,
      secondaryAnimation,
      SpaActivityDim(
        animation: animation,
        child: SlideTransition(
          position: animation.drive(_enteringPosition),
          textDirection: Directionality.of(context),
          child: withSwipeEdge(context, child),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _unlink();
    super.dispose();
  }
}

const _iosSlideDuration = Duration(milliseconds: 350);
const _iosSlideCurve = Cubic(0.2, 0.1, 0.21, 0.99);

// Stackflow 3.5.0 applies the same easing from the current position to the
// destination. Driving the controller with that curve keeps the route's
// animation usable as visual progress for both Activities and the dim.
class _SpaIosSlideController extends AnimationController {
  _SpaIosSlideController({
    required super.vsync,
    required Duration super.duration,
    required Duration super.reverseDuration,
    super.debugLabel,
  });

  @override
  TickerFuture forward({double? from}) {
    if (from != null) value = from;
    return super.animateTo(upperBound, curve: _iosSlideCurve);
  }

  @override
  TickerFuture reverse({double? from}) {
    if (from != null) value = from;
    return super.animateBack(lowerBound, curve: _iosSlideCurve);
  }
}

class SpaGestureObserver extends NavigatorObserver {
  final List<Route<dynamic>> _routes = [];
  int get activityIndex => _routes.whereType<PageRoute<dynamic>>().length - 1;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _routes.add(route);
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _routes.remove(route);
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute == null) return;
    final index = _routes.indexOf(oldRoute);
    if (index < 0) return;
    if (newRoute == null) {
      _routes.removeAt(index);
    } else {
      _routes[index] = newRoute;
    }
  }

  SpaSwipeRoute<dynamic>? _swiping;
  @override
  void didStartUserGesture(
    Route<dynamic> route,
    Route<dynamic>? previousRoute,
  ) {
    if (route is SpaSwipeRoute) {
      _swiping = route;
      route.swiping = true;
      route.swipeEvent.value = 'Started swiping';
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    if (route == _swiping) {
      _swiping!.swipeEvent.value = 'Swiped: true';
    }
  }

  @override
  void didStopUserGesture() {
    final route = _swiping;
    if (route != null) {
      if (route.swipeEvent.value != 'Swiped: true') {
        route.swipeEvent.value = 'Swiped: false';
      }
      route.swiping = false;
    }
    _swiping = null;
  }
}

// Only the example's shared 56px Cupertino bars opt in. The plugin's 44px
// toolbar, custom AppScreens and screens without a bar retain their own paint.
Widget spaSwipeBar(BuildContext context, SeedTopNavigation bar) {
  final route = ModalRoute.of(context);
  if (route is! _SpaBarRoute) return bar;
  final title = bar.titleText;
  if (title == null && bar.slot == null) return bar;
  route._barHeight = bar.preferredSize.height;
  final primary = route.animation!;
  final secondary = route.secondaryAnimation!;
  // SlideTransition measures its own route, which can be narrower than
  // the window when this navigator is nested.
  return LayoutBuilder(
    builder: (context, constraints) => ListenableBuilder(
      listenable: Listenable.merge([primary, secondary]),
      builder: (context, _) {
        final behind = !secondary.isDismissed;
        final top = behind ? route._slideAbove : route;
        if (top is! SpaCupertinoRoute ||
            !top._paired ||
            (!behind && primary.isCompleted && !top._tracking)) {
          return bar;
        }
        final width = constraints.maxWidth;
        final direction = Directionality.of(context) == TextDirection.rtl
            ? -1.0
            : 1.0;
        final colors = context.seedColor;
        final ratio = 1 - (behind ? secondary : primary).value;
        final (shift, fade) = top._barPose(ratio);
        // Undo the body's parallax or slide. Behind icons stay fixed.
        final offset = behind ? .30 * (1 - ratio) : shift - ratio;
        return Transform.translate(
          offset: Offset(direction * width * offset, 0),
          child: ColoredBox(
            color: behind
                ? bar.backgroundColor ?? colors.bg.layerDefault
                : colors.bg.transparent,
            child: Opacity(
              opacity: behind ? ratio : fade,
              child: SeedTopNavigation(
                backgroundColor: colors.bg.transparent,
                actions: bar.actions,
                leading: bar.leading,
                automaticallyImplyLeading: bar.automaticallyImplyLeading,
                centerTitle: bar.centerTitle,
                slot: bar.slot,
                title: title == null
                    ? null
                    : Transform.translate(
                        offset: Offset(
                          behind ? direction * width * (shift - .25) : 0,
                          0,
                        ),
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          textScaler: MediaQuery.textScalerOf(context)
                              .clamp(minScaleFactor: 1, maxScaleFactor: 1.2),
                          style: context.seedTypography.t6Bold.copyWith(
                            color: colors.fg.neutral,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// A transparent app-bar area lets the previous bar remain visible while
/// the two Activities exchange their titles and actions.
Widget spaCupertinoScaffold(
  BuildContext context, {
  required SeedTopNavigation bar,
  required Widget body,
  required Color background,
}) {
  final cupertino = Theme.of(context).platform == TargetPlatform.iOS;
  final page = Scaffold(
    backgroundColor: cupertino ? const Color(0x00000000) : background,
    appBar: cupertino
        ? PreferredSize(
            preferredSize: bar.preferredSize,
            child: spaSwipeBar(context, bar),
          )
        : bar,
    body: body,
  );
  if (!cupertino) return page;
  return Stack(
    fit: StackFit.expand,
    children: [
      Positioned.fill(
        top: MediaQuery.paddingOf(context).top + bar.preferredSize.height,
        child: ColoredBox(color: background),
      ),
      page,
    ],
  );
}
