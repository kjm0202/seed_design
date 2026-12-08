import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart' show Theme, TargetPlatform;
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
                : dim,
          ),
        ),
        child,
      ],
    );
  }
}

/// Stackflow's fadeFromBottomAndroid and fadeIn use the same durations on
/// every platform, including when a page explicitly requests either style.
class SpaFadeRoute<T> extends PageRouteBuilder<T> {
  SpaFadeRoute({
    required super.settings,
    required super.pageBuilder,
    required this.fromBottom,
  }) : super(
         transitionDuration: const Duration(milliseconds: 300),
         reverseTransitionDuration: const Duration(milliseconds: 150),
       );

  final bool fromBottom;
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
    final layer = FadeTransition(opacity: _progress, child: child);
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
class SpaCupertinoRoute<T> extends CupertinoPageRoute<T> {
  SpaCupertinoRoute({
    required super.builder,
    super.settings,
    this.animateEntrance = true,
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

  bool preventSwipeBack = false;
  final ValueNotifier<String> swipeEvent = ValueNotifier('');
  bool swiping = false;

  @override
  bool get popGestureEnabled => !preventSwipeBack && super.popGestureEnabled;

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
    // Reuse the edge recognizer provided by CupertinoPageTransition.child.
    final nativeTransition = super.buildTransitions(
      context,
      kAlwaysCompleteAnimation,
      kAlwaysDismissedAnimation,
      child,
    ) as CupertinoPageTransition;
    return _slideBehind(
      context,
      secondaryAnimation,
      SpaActivityDim(
        animation: animation,
        child: SlideTransition(
          position: animation.drive(_enteringPosition),
          textDirection: Directionality.of(context),
          child: nativeTransition.child,
        ),
      ),
    );
  }

  @override
  void dispose() {
    swipeEvent.dispose();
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

  // Cupertino writes the drag position directly, then calls animateTo or
  // animateBack to settle. Use Stackflow's full duration for that last segment.
  @override
  TickerFuture animateTo(
    double target, {
    Duration? duration,
    Curve curve = Curves.linear,
  }) => super.animateTo(
    target,
    duration: _iosSlideDuration,
    curve: _iosSlideCurve,
  );

  @override
  TickerFuture animateBack(
    double target, {
    Duration? duration,
    Curve curve = Curves.linear,
  }) => super.animateBack(
    target,
    duration: _iosSlideDuration,
    curve: _iosSlideCurve,
  );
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
    final index = _routes.indexOf(oldRoute!);
    if (index >= 0 && newRoute != null) _routes[index] = newRoute;
  }

  SpaCupertinoRoute<dynamic>? _swiping;
  @override
  void didStartUserGesture(
    Route<dynamic> route,
    Route<dynamic>? previousRoute,
  ) {
    if (route is SpaCupertinoRoute) {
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
