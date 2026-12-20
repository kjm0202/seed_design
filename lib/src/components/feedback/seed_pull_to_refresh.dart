import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../foundations/dimensions/seed_dimension.dart';
import '../../theme/seed_theme.dart';
import 'seed_progress_circle.dart';

const _indicatorExtent = SeedDimension.x6 + 2 * SeedDimension.x8;

/// Position and displacement of a recognized pull-to-refresh gesture.
class SeedPullToRefreshDetails {
  const SeedPullToRefreshDetails._({
    this.originY,
    this.positionY,
    this.displacement = 0,
    this.displacementRatio = 0,
  });

  /// Global vertical origin in logical pixels. Retreating past it resets it.
  /// Null when the pull was cancelled.
  final double? originY;

  /// Last global vertical position in logical pixels, or null on cancellation.
  final double? positionY;

  /// Nonnegative pull distance after applying the displacement multiplier.
  /// Can exceed the refresh threshold and returns to zero on cancellation.
  final double displacement;

  /// Displacement relative to the refresh threshold, clamped between 0 and 1.
  final double displacementRatio;
}

/// Pulls content down with a determinate indicator, then refreshes on release.
///
/// Like SEED React, the pull becomes ready above [threshold], after applying
/// [displacementMultiplier] to the pointer movement. Releasing a ready pull
/// starts [onRefresh]. Releasing below the threshold or cancelling returns the
/// indicator to rest.
///
/// Press Enter or Space with keyboard focus on the refresh area, or use the
/// localized Refresh action in the accessibility menu, to refresh while idle.
class SeedPullToRefresh extends StatefulWidget {
  /// Wraps a scrollable [child] with a pull-to-refresh indicator and refresh action.
  ///
  /// [onRefresh] completes the loading state even when its future throws.
  /// [onReady] corresponds to React's `onPtrReady`; [onRefresh] corresponds
  /// to `onPtrRefresh`. [enabled] reverses React's `disabled` input.
  const SeedPullToRefresh({
    super.key,
    required this.child,
    this.onRefresh = _noRefresh,
    this.onReady,
    this.onPullStart,
    this.onPullMove,
    this.onPullEnd,
    this.indicatorBuilder,
    this.enabled = true,
    this.preventPull = false,
    this.threshold = 88,
    this.displacementMultiplier = 0.75,
    this.displacement = _indicatorExtent / 2,
    this.edgeOffset = 0,
    this.notificationPredicate,
  }) : assert(threshold > 0),
       assert(displacementMultiplier > 0);

  /// Scrollable content whose top-edge pull gesture can trigger refresh.
  final Widget child;

  static Future<void> _noRefresh() async {}

  /// Omit to observe pulls without loading or offering a refresh action.
  /// Invoked once when a ready pull is released or a refresh action is activated.
  final Future<void> Function() onRefresh;

  /// Called for each delivered move with a displacement above [threshold].
  final VoidCallback? onReady;

  /// Called when a downward drag starts a pull at the scrollable's top edge.
  final ValueChanged<SeedPullToRefreshDetails>? onPullStart;

  /// Called on subsequent pull moves, including retreats to zero.
  final ValueChanged<SeedPullToRefreshDetails>? onPullMove;

  /// Called when a recognized pull is released or cancelled, even below
  /// [threshold]. Release reports the last pull details before [onRefresh].
  /// Cancellation reports zero displacement and null coordinates.
  final ValueChanged<SeedPullToRefreshDetails>? onPullEnd;

  /// Builds the indicator with progress between 0 and 1, or null while loading.
  /// The component positions, fades, and ignores pointer input on the indicator.
  /// Defaults to a 24 dp [SeedProgressCircle].
  final Widget Function(double? value)? indicatorBuilder;

  /// [enabled] gates refresh; [preventPull] excludes the entire subtree.
  ///
  /// To exclude only a nested interactive region use
  /// [SeedPullToRefreshPreventPull].
  final bool enabled, preventPull;

  /// Distance in logical pixels required to become ready. React defaults to 88.
  final double threshold;

  /// Multiplier applied to pointer movement. React defaults to 0.75.
  final double displacementMultiplier;

  /// Fully revealed indicator center from the top inset.
  /// Defaults to 44 logical pixels.
  /// The indicator travels within a fixed 88 logical pixel extent.
  final double displacement;

  /// Top inset added to the indicator's center position. Defaults to zero.
  final double edgeOffset;

  /// Optional Flutter notification filter for the scrollable being observed.
  final ScrollNotificationPredicate? notificationPredicate;

  /// Creates the state that tracks pointer, scroll and refresh lifecycle.
  @override
  State<SeedPullToRefresh> createState() => _SeedPullToRefreshState();
}

enum _PullState { idle, pulling, ready, loading }

const _cancelledPull = SeedPullToRefreshDetails._();

class _SeedPullToRefreshState extends State<SeedPullToRefresh> {
  final FocusNode _refreshFocus = FocusNode(debugLabel: 'SeedPullToRefresh');
  late ScrollBehavior _scrollBehavior;
  late CustomSemanticsAction _refreshAction;
  bool _showRefreshFocus = false;
  _PullState _state = _PullState.idle;
  int? _pointer;
  final Set<int> _downPointers = {};
  bool _multiTouchBlocked = false;
  final Set<int> _preventedPointers = {};
  double _pointerY = 0;
  double _pointerDownY = 0;
  PointerDeviceKind _pointerDeviceKind = PointerDeviceKind.touch;
  double? _originY;
  double _offset = 0;
  double _pullRatio = 0;
  double _scrollOvershoot = 0;
  bool _dragAccepted = false;
  ScrollableState? _scrollOwner;
  bool _rearmAfterDisable = false;
  bool _rearmAfterLoading = false;

  bool get _scrollAtTop {
    // A keyed list can disappear during loading without a final scroll
    // notification. Only reuse the edge of a live scrollable.
    final owner = _scrollOwner;
    if (owner == null || !owner.mounted) return false;
    final position = owner.position;
    return position.hasPixels &&
        position.hasContentDimensions &&
        position.extentBefore == 0;
  }

  bool get _canPull => widget.enabled && !widget.preventPull;
  bool get _refreshEnabled =>
      _canPull && widget.onRefresh != SeedPullToRefresh._noRefresh;
  bool get _dragging =>
      _state == _PullState.pulling || _state == _PullState.ready;
  bool get _canActivateRefresh =>
      _refreshEnabled && _state == _PullState.idle && _originY == null;
  // The ratio belongs to the last delivered pull, even if the host changes
  // the threshold between moves or while a refresh is pending.
  double get _displacementRatio => switch (_state) {
    _PullState.loading => 1.0,
    _PullState.idle => 0.0,
    _PullState.pulling || _PullState.ready => _pullRatio,
  };

  SeedPullToRefreshDetails get _pullDetails => SeedPullToRefreshDetails._(
    originY: _originY,
    positionY: _pointerY,
    displacement: _offset,
    displacementRatio: _displacementRatio,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final localizations = Localizations.of<MaterialLocalizations>(
      context,
      MaterialLocalizations,
    );
    _refreshAction = CustomSemanticsAction(
      label: localizations?.refreshIndicatorSemanticLabel ?? 'Refresh',
    );
    final behavior = ScrollConfiguration.of(context);
    _scrollBehavior = behavior.copyWith(
      overscroll: false,
      dragDevices: {...behavior.dragDevices, PointerDeviceKind.mouse},
      physics: _PullScrollPhysics(
        hold: () => _offset > 0 && _dragging,
        isRoot: _isPullRoot,
        parent: const ClampingScrollPhysics(),
      ),
    );
  }

  @override
  void didUpdateWidget(covariant SeedPullToRefresh oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_canPull && _state != _PullState.loading) {
      // React disableEvent aborts the visible pull without clearing
      // originRef. The held contact is released only by end/cancel, so it may
      // start another pull if re-enabled before the finger is lifted.
      if (_originY != null) {
        _rearmAfterDisable = _pointer != null && _dragAccepted;
        final notify = widget.onPullEnd;
        if (notify != null) {
          // The observer may update its host. didUpdateWidget runs during build.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) notify(_cancelledPull);
          });
        }
      }
      _originY = null;
      _offset = 0;
      _state = _PullState.idle;
    }
  }

  @override
  void dispose() {
    _refreshFocus.dispose();
    super.dispose();
  }

  void _reset() {
    _pointer = null;
    _originY = null;
    _dragAccepted = false;
    _scrollOwner = null;
    _rearmAfterDisable = false;
    _rearmAfterLoading = false;
    _offset = 0;
    _state = _PullState.idle;
  }

  void _abortPull() {
    final hadPull = _originY != null;
    setState(_reset);
    if (hadPull) widget.onPullEnd?.call(_cancelledPull);
  }

  void _notifyPullStart(double origin) {
    widget.onPullStart?.call(
      SeedPullToRefreshDetails._(originY: origin, positionY: origin),
    );
  }

  void _down(PointerDownEvent event) {
    _downPointers.add(event.pointer);
    if (_downPointers.length > 1) {
      // A second physical finger invalidates this gesture until all contacts
      // have ended. It must not settle an already-running refresh.
      _multiTouchBlocked = true;
      if (_state == _PullState.loading) {
        _pointer = null;
        _originY = null;
        _dragAccepted = false;
        _rearmAfterLoading = false;
      } else {
        _abortPull();
      }
      return;
    }
    if (_multiTouchBlocked) return;
    if (_preventedPointers.contains(event.pointer) ||
        event.buttons != kPrimaryButton) {
      return;
    }
    // React records the contact even while disabled. If enabled becomes true
    // before touchend, later moves of that same contact may start a pull.
    _pointer = event.pointer;
    _pointerY = event.position.dy;
    _pointerDownY = event.position.dy;
    _pointerDeviceKind = event.kind;
    // The translated content can lose its ScrollStart while the first
    // refresh's loading indicator is shown. Retain the owner so a contact
    // that begins during loading can check its current position.
    if (_state != _PullState.loading) _scrollOwner = null;
  }

  void _move(PointerMoveEvent event) {
    // Flutter retains the down-event hit test even if this subtree is removed.
    if (!mounted || event.pointer != _pointer) return;
    if (event.buttons != kPrimaryButton) {
      // Only the pending Future can settle a refresh already in progress.
      if (_state != _PullState.loading) _abortPull();
      return;
    }
    _pointerY = event.position.dy;

    if (_originY != null && _dragAccepted) {
      _updatePull();
    } else if (_canPull &&
        (_rearmAfterLoading || (_rearmAfterDisable && _dragAccepted)) &&
        _scrollAtTop &&
        _state == _PullState.idle &&
        _pointerY > _pointerDownY) {
      // React checks the original contact, even on a partial retreat after
      // disabled→enabled or a pending refresh settling mid-contact.
      setState(() {
        _rearmAfterDisable = false;
        // During loading Flutter's translated content may not receive a new
        // ScrollStart. A retained top-of-scroll owner can still resume on its
        // next move, as React's root touch handler does.
        if (_rearmAfterLoading) _dragAccepted = true;
        _rearmAfterLoading = false;
        _originY = _pointerY;
        _offset = 0;
        _pullRatio = 0;
        _state = _PullState.pulling;
      });
      _notifyPullStart(_pointerY);
    }
  }

  void _updatePull() {
    final origin = _originY;
    if (!_canPull || origin == null) return;
    final distance = (_pointerY - origin) * widget.displacementMultiplier;
    final ready = distance > widget.threshold;
    // Keep the contact and follow the finger when it retreats past the origin.
    if (distance <= 0) _originY = _pointerY;
    final offset = math.max(0.0, distance);
    final state = ready ? _PullState.ready : _PullState.pulling;
    final ratio = (offset / widget.threshold).clamp(0.0, 1.0);
    if (offset != _offset || state != _state || ratio != _pullRatio) {
      setState(() {
        _pullRatio = ratio;
        _offset = offset;
        _state = state;
      });
    }
    widget.onPullMove?.call(_pullDetails);
    // React usePullToRefresh invokes onPtrReady for *every* delivered move
    // above the threshold, including moves while already in the ready state.
    if (ready) widget.onReady?.call();
  }

  // Whether [position] is the outermost vertical scrollable of this widget.
  bool _isPullRoot(ScrollMetrics position) {
    if (position is! ScrollPosition || position.axis != Axis.vertical) {
      return false;
    }
    final scrollable = position.context;
    if (scrollable is! ScrollableState || !scrollable.mounted) return false;
    var root = false;
    scrollable.context.visitAncestorElements((element) {
      if (element is! StatefulElement) return true;
      final state = element.state;
      if (identical(state, this)) {
        root = true;
        return false;
      }
      return !(state is ScrollableState && state.widget.axis == Axis.vertical);
    });
    return root;
  }

  bool _scrollNotification(ScrollNotification notification) {
    if (!mounted ||
        !(widget.notificationPredicate?.call(notification) ??
            notification.depth == 0) ||
        notification.metrics.axisDirection != AxisDirection.down) {
      return false;
    }
    final metrics = notification.metrics;
    final overshoot = math.min(0.0, metrics.pixels - metrics.minScrollExtent);
    // The translation only uses overshoot while the indicator is visible.
    if (_scrollOvershoot != overshoot && _offset > 0) {
      setState(() => _scrollOvershoot = overshoot);
    } else {
      _scrollOvershoot = overshoot;
    }
    if (_pointer == null) {
      return false;
    }

    // A descendant scrollable must win the gesture arena first. This keeps
    // horizontal tabs, selectable text and local prevent-pull areas independent.
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _dragAccepted = true;
      _scrollOwner = notification.context
          ?.findAncestorStateOfType<ScrollableState>();
    }
    if (!_canPull) return false;
    if (_state == _PullState.loading) {
      // A fresh touch may begin during an unresolved refresh. Remember its
      // scroll arena ownership, but never pull or refresh until it settles.
      return false;
    }
    final details = switch (notification) {
      ScrollUpdateNotification(:final dragDetails) => dragDetails,
      OverscrollNotification(:final dragDetails) => dragDetails,
      _ => null,
    };
    if (_dragAccepted &&
        details != null &&
        _originY == null &&
        !_rearmAfterLoading &&
        !_rearmAfterDisable &&
        metrics.extentBefore == 0 &&
        // A scrollable can win the arena before touch slop is reached.
        // Ignore those early moves, but keep the boundary sample as the
        // origin, like React's first delivered touchmove.
        (_pointerDeviceKind != PointerDeviceKind.touch ||
            details.globalPosition.dy - _pointerDownY >= kTouchSlop) &&
        details.delta.dy > 0) {
      final origin = details.globalPosition.dy;
      // The Listener already received this pointer sample. Start here and
      // report every subsequent move, including an immediate retreat.
      setState(() {
        _originY = origin;
        _pullRatio = 0;
        _state = _PullState.pulling;
      });
      _notifyPullStart(origin);
    }
    // ScrollEnd and ballistic updates are deliberately not release events.
    // In particular, bouncing scroll physics can emit them while still held.
    return false;
  }

  void _end(PointerEvent event, {bool cancelled = false}) {
    // A still-held pointer can be released after a parent switches tabs and
    // disposes this subtree. Ignore that late event; the old PTR no longer
    // owns a mounted state or a refresh callback.
    if (!mounted) return;
    _downPointers.remove(event.pointer);
    if (_downPointers.isEmpty) _multiTouchBlocked = false;
    _preventedPointers.remove(event.pointer);
    if (event.pointer != _pointer) return;
    if (_state == _PullState.loading) {
      // React clears the contact origin on end/cancel while an older refresh
      // stays loading. The outstanding Future must still control settlement.
      _pointer = null;
      _originY = null;
      _dragAccepted = false;
      _rearmAfterLoading = false;
      return;
    }
    final refresh = !cancelled && _refreshEnabled && _state == _PullState.ready;
    final notify = _originY == null ? null : widget.onPullEnd;
    final details = notify == null || cancelled ? _cancelledPull : _pullDetails;
    _pointer = null;
    _originY = null;
    _dragAccepted = false;
    _rearmAfterDisable = false;
    _rearmAfterLoading = false;
    if (refresh) {
      try {
        notify?.call(details);
      } finally {
        _startRefresh();
      }
    } else {
      _scrollOwner = null;
      if (_state != _PullState.idle) {
        setState(() {
          _state = _PullState.idle;
          _offset = 0;
        });
      }
      notify?.call(details);
    }
  }

  void _activateRefresh() {
    if (mounted && _canActivateRefresh) _startRefresh();
  }

  KeyEventResult _handleRefreshKey(FocusNode node, KeyEvent event) {
    if (!mounted || !node.hasPrimaryFocus || !_refreshEnabled) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isAltPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key != LogicalKeyboardKey.enter &&
        key != LogicalKeyboardKey.numpadEnter &&
        key != LogicalKeyboardKey.space) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) _activateRefresh();
    return KeyEventResult.handled;
  }

  void _startRefresh() {
    setState(() {
      _originY = null;
      _state = _PullState.loading;
      _offset = widget.threshold;
    });
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      await widget.onRefresh();
    } catch (_) {
      // React also settles rejected refreshes back to idle.
    } finally {
      if (mounted) {
        setState(() {
          if (_pointer == null) {
            _reset();
          } else {
            // React startEvent retains a new origin even during loading;
            // after settle, the still-held contact may begin a new pull on
            // its next downward move, using that move as the new y0.
            _offset = 0;
            _originY = null;
            _state = _PullState.idle;
            _rearmAfterLoading = true;
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _refreshFocus,
      canRequestFocus: _refreshEnabled,
      includeSemantics: false,
      onKeyEvent: _handleRefreshKey,
      onFocusChange: (_) {
        final focused = _refreshFocus.hasPrimaryFocus;
        if (mounted && focused != _showRefreshFocus) {
          setState(() => _showRefreshFocus = focused);
        }
      },
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        focusable: _refreshEnabled,
        focused: _refreshEnabled && _showRefreshFocus,
        label: _refreshEnabled ? _refreshAction.label : null,
        customSemanticsActions: _canActivateRefresh
            ? {_refreshAction: _activateRefresh}
            : null,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: _refreshEnabled && _showRefreshFocus
                ? Border.all(
                    color: context.seedColor.stroke.focusRing,
                    width: 2,
                  )
                : null,
          ),
          child: _buildPullSurface(),
        ),
      ),
    );
  }

  Widget _buildPullSurface() {
    final ratio = _displacementRatio;
    final indicatorValue = _state == _PullState.loading ? null : ratio;
    final duration = _dragging
        ? Duration.zero
        : const Duration(milliseconds: 300);
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _end,
      onPointerCancel: (event) => _end(event, cancelled: true),
      child: ClipRect(
        child: Stack(
          children: [
            AnimatedContainer(
              duration: duration,
              curve: Curves.ease,
              // Compensate an explicitly bouncing child: content must move only
              // by our pull displacement, not by both it and native overscroll.
              transform: Matrix4.translationValues(
                0,
                _offset + (_offset > 0 ? _scrollOvershoot : 0),
                0,
              ),
              child: ScrollConfiguration(
                behavior: _scrollBehavior,
                child: NotificationListener<ScrollNotification>(
                  onNotification: _scrollNotification,
                  child: widget.child,
                ),
              ),
            ),
            AnimatedPositioned(
              duration: duration,
              curve: Curves.ease,
              top:
                  widget.edgeOffset +
                  widget.displacement -
                  math.max(_indicatorExtent - _offset, 0),
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Opacity(
                  opacity: ratio,
                  child: FractionalTranslation(
                    translation: const Offset(0, -.5),
                    child: Center(
                      child:
                          widget.indicatorBuilder?.call(indicatorValue) ??
                          MediaQuery(
                            // Determinate progress follows the finger directly.
                            // Keep the system motion setting for the spinner.
                            data: MediaQuery.of(context).copyWith(
                              disableAnimations:
                                  indicatorValue != null ||
                                  MediaQuery.disableAnimationsOf(context),
                            ),
                            child: SeedProgressCircle(
                              size: SeedDimension.x6,
                              value: indicatorValue,
                            ),
                          ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Keep native scrolling from consuming the retreat of a pull. Once the pull
/// reaches zero, the same drag can scroll the content normally again.
class _PullScrollPhysics extends ScrollPhysics {
  const _PullScrollPhysics({
    required this.hold,
    required this.isRoot,
    super.parent,
  });

  final bool Function() hold;
  final bool Function(ScrollMetrics position) isRoot;

  @override
  _PullScrollPhysics applyTo(ScrollPhysics? ancestor) => _PullScrollPhysics(
    hold: hold,
    isRoot: isRoot,
    parent: buildParent(ancestor),
  );

  // React starts a pull from the root's touch events whatever the content
  // length. The pulled scrollable must accept a drag even when its content
  // fits, as a primary scroll view does by default. Nested scrollables keep
  // their own behavior so they never take drags from the outer list.
  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) =>
      isRoot(position) || super.shouldAcceptUserOffset(position);

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) =>
      hold() ? 0 : super.applyPhysicsToUserOffset(position, offset);
}

/// Excludes gestures starting in this subtree from pull-to-refresh while leaving
/// scrolling and text selection available, like React's prevent-pull marker.
class SeedPullToRefreshPreventPull extends StatelessWidget {
  /// Marks [child] as a region whose pointer-down cannot start a refresh.
  const SeedPullToRefreshPreventPull({super.key, required this.child});

  /// Interactive subtree, which retains ordinary scrolling and selection.
  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (event) => context
        .findAncestorStateOfType<_SeedPullToRefreshState>()
        ?._preventedPointers
        .add(event.pointer),
    child: child,
  );
}
