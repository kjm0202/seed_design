import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../foundations/motion/seed_motion.dart';

import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../localization/seed_localizations.dart';
import '../../theme/seed_theme.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';

/// Visual emphasis of a snackbar message.
enum SeedSnackbarVariant {
  /// Informational message, without a default leading icon.
  neutral,

  /// Success message, with a check icon by default.
  positive,

  /// Error message, with an error icon by default.
  critical,
}

/// Standalone Snackbar content styled according to SEED Design.
///
/// Wrap with [SeedSnackbarProvider] for queued/controlled presentation, or
/// use [showSeedSnackbar] for Flutter's [ScaffoldMessenger] presentation.
class SeedSnackbar extends StatelessWidget {
  /// Text shown in the snackbar.
  final String message;

  /// Action text. A nonempty label alone dismisses a provider-managed entry.
  final String? actionLabel;

  /// Called when the action is pressed. A provider-managed entry runs it once
  /// and then dismisses.
  final VoidCallback? onAction;

  /// Optional leading widget; overrides the variant's built-in icon.
  final Widget? prefixIcon;

  /// Determines the default icon and message emphasis.
  final SeedSnackbarVariant variant;

  /// Creates snackbar content; the default [variant] is neutral.
  const SeedSnackbar({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.prefixIcon,
    this.variant = SeedSnackbarVariant.neutral,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final activate = _SeedSnackbarEntryScope.maybeOf(context);
    final prefixIcon =
        this.prefixIcon ??
        switch (variant) {
          SeedSnackbarVariant.neutral => null,
          SeedSnackbarVariant.positive => Icon(
            Icons.check_circle_rounded,
            color: colors.fg.positive,
          ),
          SeedSnackbarVariant.critical => Icon(
            Icons.error_rounded,
            color: colors.fg.critical,
          ),
        };

    final hasAction =
        actionLabel != null &&
        actionLabel!.isNotEmpty &&
        (onAction != null || activate != null);
    return Container(
      // Let the action's 8dp hit padding occupy part of the right gutter.
      padding: EdgeInsetsDirectional.only(
        start: SeedDimension.x2_5,
        end: hasAction ? SeedDimension.x2 : SeedDimension.x2_5,
      ),
      constraints: const BoxConstraints(minHeight: 44, maxWidth: 464),
      decoration: BoxDecoration(
        color: colors.bg.neutralSolid,
        borderRadius: SeedBorderRadius.r2,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            if (prefixIcon != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: IconTheme(
                  data: IconThemeData(
                    size: 24,
                    color: colors.fg.onNeutralSolid,
                  ),
                  child: prefixIcon,
                ),
              ),
              const SizedBox(width: 2),
            ],
            Expanded(
              child: Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  6,
                  10,
                  hasAction ? 2 : 6,
                  10,
                ),
                child: Text(
                  message,
                  style: typography.t4Regular.copyWith(
                    color: colors.fg.onNeutralSolid,
                  ),
                ),
              ),
            ),
            if (hasAction)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * .5,
                ),
                child: SeedPressable(
                  semanticsLabel: actionLabel,
                  focusRingInside: true,
                  onTap: () {
                    if (activate == null) {
                      onAction!();
                    } else {
                      activate(onAction);
                    }
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: Text(
                        actionLabel!,
                        textAlign: TextAlign.center,
                        style: typography.t4Bold.copyWith(
                          color: colors.fg.brand,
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

/// Shows a SEED snackbar through the nearest [ScaffoldMessenger].
///
/// [context] supplies the messenger; [message] is required. An action is
/// interactive only when both [actionLabel] and [onAction] are present.
/// The [duration] defaults to four seconds. [persist] defaults to true
/// when an action is available, following Flutter's snackbar behavior.
/// [onVisible] runs when the scaffold reveals the snackbar, [prefixIcon]
/// overrides the [variant]'s icon, and [variant] defaults to neutral.
///
/// Returns Flutter's feature controller for dismissal and closed-state
/// observation. This helper uses [ScaffoldMessenger], independently of
/// [SeedSnackbarController] and [SeedSnackbarProvider].
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showSeedSnackbar({
  required BuildContext context,
  required String message,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 4),
  bool? persist,
  VoidCallback? onVisible,
  Widget? prefixIcon,
  SeedSnackbarVariant variant = SeedSnackbarVariant.neutral,
}) {
  final scaffoldMessenger = ScaffoldMessenger.of(context);
  var actionInvoked = false;

  return scaffoldMessenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      elevation: 0.0,
      backgroundColor: Colors.transparent,
      margin: const EdgeInsets.all(SeedDimension.x2),
      padding: EdgeInsets.zero,
      duration: duration,
      persist: persist ?? (actionLabel != null && onAction != null),
      onVisible: onVisible,
      content: SeedSnackbar(
        message: message,
        actionLabel: actionLabel,
        prefixIcon: prefixIcon,
        variant: variant,
        onAction: onAction != null
            ? () {
                if (actionInvoked) return;
                actionInvoked = true;
                scaffoldMessenger.hideCurrentSnackBar(
                  reason: SnackBarClosedReason.action,
                );
                onAction();
              }
            : null,
      ),
    ),
  );
}

/// How an incoming snackbar relates to an already displayed entry.
enum SeedSnackbarStrategy {
  /// Show the next entry after the current one is removed.
  queued,

  /// Dismiss the current entry and display the incoming entry next.
  immediate,
}

class _SeedSnackbarEntry {
  _SeedSnackbarEntry(
    this.child,
    this.duration,
    this.removeDelay,
    this.onClose,
    this.onDiscard,
  );
  final Widget child;
  final Duration duration, removeDelay;
  final VoidCallback? onClose;
  final VoidCallback? onDiscard;
  bool presented = false;
  bool actionInvoked = false;
}

/// Manages snackbar entries and their timers without [ScaffoldMessenger].
///
/// Attach it to a [SeedSnackbarProvider]. The provider may create and own a
/// controller if none is provided; externally created controllers must be
/// disposed by their owner after use. Multiple providers can share an external
/// controller. They share one queue and timeout, which stays active until the
/// last provider detaches, subject to interaction pausing.
class SeedSnackbarController extends ChangeNotifier {
  /// Creates a controller with immediate replacement and interaction pausing.
  ///
  /// [strategy] defaults to [SeedSnackbarStrategy.immediate], matching the
  /// React snackbar adapter. [pauseOnInteraction] defaults to true.
  SeedSnackbarController({
    this.strategy = SeedSnackbarStrategy.immediate,
    this._pauseOnInteraction = true,
  });

  /// Default strategy for new entries; individual [show] calls may override it.
  SeedSnackbarStrategy strategy;

  /// Whether hover, press or focus suspends the current entry's timeout.
  ///
  /// Resuming from interaction or disabling a current pause starts a fresh
  /// full-duration timeout.
  bool get pauseOnInteraction => _pauseOnInteraction;
  set pauseOnInteraction(bool value) {
    final wasPaused = _paused;
    _pauseOnInteraction = value;
    _updatePause(wasPaused);
  }

  bool _pauseOnInteraction;
  bool _disposed = false;
  static const _idleInteraction = (engaged: false, pressed: false);
  final _interactions = <Object, ({bool engaged, bool pressed})>{};
  final List<_SeedSnackbarEntry> _queue = [];
  final Set<Rect? Function()> _avoidanceBounds = {};
  Timer? _timer, _removeTimer;
  // The current entry is exiting: hidden, but not yet removed from the queue.
  bool _dismissing = false;
  final Stopwatch _elapsed = Stopwatch();
  Duration _remaining = Duration.zero;
  bool get _paused =>
      pauseOnInteraction &&
      _interactions.values.any((value) => value.engaged || value.pressed);
  _SeedSnackbarEntry? get _current => _dismissing ? null : _queue.firstOrNull;

  /// Whether the current entry is visible, including while paused.
  bool get visible => _current != null;

  /// Current content, retained through its exit delay.
  Widget? get currentSnackbar => _queue.firstOrNull?.child;

  /// Read-only snapshot of waiting content, excluding the current entry.
  List<Widget> get queue =>
      List.unmodifiable(_queue.skip(1).map((entry) => entry.child));

  /// Returns a dismiss callback for this entry, including when it is queued.
  ///
  /// [removeDelay] keeps a dismissed snackbar alive for its exit transition.
  /// [onClose] runs once it has been removed, as in React.
  /// An immediate replacement submitted in [onClose] bypasses the exit delay
  /// of entries that are still waiting to be shown.
  /// [child] is the displayed content, [duration] defaults to four seconds,
  /// and [strategy] overrides this controller's strategy for this entry.
  /// The callback also dismisses queued entries and becomes a no-op after
  /// the entry is removed or the controller is disposed.
  /// [onDiscard] additionally reports an entry removed before it was shown;
  /// [onClose] still runs for such entries for compatibility.
  VoidCallback show({
    required Widget child,
    Duration duration = const Duration(seconds: 4),
    Duration removeDelay = const Duration(milliseconds: 200),
    SeedSnackbarStrategy? strategy,
    VoidCallback? onClose,
    VoidCallback? onDiscard,
  }) {
    assert(ChangeNotifier.debugAssertNotDisposed(this));
    final entry = _SeedSnackbarEntry(
      child,
      duration,
      removeDelay,
      onClose,
      onDiscard,
    );
    if ((strategy ?? this.strategy) == SeedSnackbarStrategy.immediate &&
        _queue.isNotEmpty) {
      // React's immediate PUSH sets `queue: [option]`: everything waiting,
      // including an earlier immediate entry, is replaced. The current
      // snackbar exits first; this one enters when it is removed.
      final current = _queue.first;
      final replaced = _queue.sublist(1);
      _queue
        ..removeRange(1, _queue.length)
        ..add(entry);
      for (final dropped in replaced) {
        dropped.onDiscard?.call();
        dropped.onClose?.call();
      }
      if (_dismissing && replaced.length != 1) {
        _queueLengthChanged();
      } else {
        _dismiss(current);
      }
    } else {
      _queue.add(entry);
      _queueLengthChanged();
    }
    if (!_disposed) notifyListeners();
    return () => _dismiss(entry);
  }

  /// Begins dismissal of the currently visible snackbar, if any.
  void close() {
    if (_current != null) _dismiss(_current!);
  }

  void _dismiss(_SeedSnackbarEntry entry) {
    if (_disposed) return;
    final index = _queue.indexOf(entry);
    if (index < 0) return;
    if (index > 0) {
      _queue.removeAt(index);
      _queueLengthChanged();
      entry.onDiscard?.call();
      entry.onClose?.call();
      if (!_disposed) notifyListeners();
      return;
    }
    if (_dismissing) return;
    _timer?.cancel();
    _elapsed.stop();
    _interactions.updateAll((_, _) => _idleInteraction);
    _dismissing = true;
    _scheduleRemoval(entry);
    notifyListeners();
  }

  // React's timer effect depends on queue.length in both timed phases.
  void _queueLengthChanged() {
    if (_disposed) return;
    if (!_dismissing) {
      _start();
    } else if (_removeTimer != null) {
      _scheduleRemoval(_queue.first);
    }
  }

  void _scheduleRemoval(_SeedSnackbarEntry entry) {
    _removeTimer?.cancel();
    _removeTimer = Timer(entry.removeDelay, () {
      // Reentrant pushes during onClose must not schedule a second removal.
      _removeTimer = null;
      // Keep the queue in its exit phase until callbacks finish. An immediate
      // show from onClose replaces the pending entries before one is promoted.
      try {
        if (!entry.presented) entry.onDiscard?.call();
        entry.onClose?.call();
      } finally {
        if (!_disposed) {
          _queue.removeAt(0);
          _dismissing = false;
          _start();
          notifyListeners();
        }
      }
    });
  }

  void _activateAction(
    Object provider,
    _SeedSnackbarEntry entry,
    VoidCallback? action,
  ) {
    if (_disposed ||
        !_interactions.containsKey(provider) ||
        _current != entry ||
        entry.actionInvoked) {
      return;
    }
    entry.actionInvoked = true;
    try {
      action?.call();
    } finally {
      _dismiss(entry);
    }
  }

  void _start() {
    _timer?.cancel();
    _elapsed
      ..reset()
      ..stop();
    _remaining = _current?.duration ?? Duration.zero;
    _resume();
  }

  void _resume() {
    if (_interactions.isEmpty || _disposed || _current == null || _paused) {
      return;
    }
    _elapsed
      ..reset()
      ..start();
    _timer = Timer(_remaining, close);
  }

  void _attach(Object provider) {
    final first = _interactions.isEmpty;
    _interactions[provider] = _idleInteraction;
    if (first) _resume();
  }

  void _detach(Object provider) {
    final wasPaused = _paused;
    _interactions.remove(provider);
    if (_interactions.isNotEmpty) {
      _updatePause(wasPaused);
      return;
    }
    _timer?.cancel();
    if (_elapsed.isRunning) {
      _elapsed.stop();
      _remaining -= _elapsed.elapsed;
    }
  }

  void _interaction(
    Object provider,
    _SeedSnackbarEntry entry, {
    bool? engaged,
    bool? pressed,
  }) {
    final previous = _interactions[provider];
    if (_disposed || previous == null || _current != entry) return;
    final wasPaused = _paused;
    _interactions[provider] = (
      // Pointer leave and blur both resume the same React pause state.
      // Keep an active touch and any other provider independent.
      engaged: engaged ?? previous.engaged,
      pressed: pressed ?? previous.pressed,
    );
    _updatePause(wasPaused);
  }

  void _updatePause(bool wasPaused) {
    if (wasPaused == _paused) return;
    if (_paused) {
      _timer?.cancel();
      _elapsed.stop();
      // React useSnackbar.ts:98–101,119–137 changes active -> persist on
      // pointer/focus pause, then persist -> active on resume. The active
      // effect schedules a NEW visibleDuration timeout; it does not continue
      // the original timer's remainder. Keep detach/reattach accounting
      // independent from this interaction-driven restart.
      _remaining = _current?.duration ?? Duration.zero;
    } else {
      _resume();
    }
  }

  /// Cancels outstanding timers and releases notifier listeners.
  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _removeTimer?.cancel();
    _queue.clear();
    _interactions.clear();
    _avoidanceBounds.clear();
    super.dispose();
  }
}

class _SeedSnackbarScope extends InheritedWidget {
  const _SeedSnackbarScope({required this.controller, required super.child});
  final SeedSnackbarController controller;
  @override
  bool updateShouldNotify(_SeedSnackbarScope oldWidget) =>
      controller != oldWidget.controller;
}

class _SeedSnackbarEntryScope extends InheritedWidget {
  const _SeedSnackbarEntryScope({required this.activate, required super.child});
  final ValueChanged<VoidCallback?> activate;
  static ValueChanged<VoidCallback?>? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_SeedSnackbarEntryScope>()
      ?.activate;
  @override
  bool updateShouldNotify(_SeedSnackbarEntryScope oldWidget) =>
      activate != oldWidget.activate;
}

/// Places a [SeedSnackbarController] in the widget tree and renders its entries.
///
/// Descendants retrieve the controller through [of] or [maybeOf].
/// If no [controller] is supplied, the provider owns and disposes one.
class SeedSnackbarProvider extends StatefulWidget {
  /// Wraps [child] with snackbar presentation and a controller scope.
  ///
  /// [strategy] and [pauseOnInteraction] configure the internally created
  /// controller; a supplied [controller] retains its own configuration.
  const SeedSnackbarProvider({
    super.key,
    required this.child,
    this.controller,
    this.strategy = SeedSnackbarStrategy.immediate,
    this.pauseOnInteraction = true,
  });

  /// Application subtree that may display snackbars.
  final Widget child;

  /// Optional externally owned snackbar controller.
  final SeedSnackbarController? controller;

  /// Default entry strategy when the provider creates its controller.
  final SeedSnackbarStrategy strategy;

  /// Whether interaction pauses timeouts on a provider-owned controller.
  final bool pauseOnInteraction;

  /// Looks up the nearest provider; requires one above [context].
  static SeedSnackbarController of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_SeedSnackbarScope>()!
      .controller;

  /// Returns the nearest controller, or null outside a provider.
  static SeedSnackbarController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_SeedSnackbarScope>()
      ?.controller;

  /// Creates state that attaches and detaches the snackbar controller.
  @override
  State<SeedSnackbarProvider> createState() => _SeedSnackbarProviderState();
}

class _SeedSnackbarProviderState extends State<SeedSnackbarProvider> {
  final _stackKey = GlobalKey();
  final _regionKey = GlobalKey();
  double _bottomInset = 0;
  double _overlapOffset = 0;
  bool _measurementPending = false;

  void _scheduleMeasurement() {
    if (_measurementPending) return;
    _measurementPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measurementPending = false;
      if (!mounted) return;
      final region = _regionKey.currentContext?.findRenderObject();
      final height = region is RenderBox && region.hasSize
          ? region.size.height
          : 0.0;
      final offset = height > 0 ? _measureOffset(height) : 0.0;
      if (_overlapOffset != offset) setState(() => _overlapOffset = offset);
      if (_controller._queue.isNotEmpty || height > 0) {
        // Ancestor transforms can move an obstacle without rebuilding it.
        // Register for the next rendered frame without requesting one.
        _scheduleMeasurement();
      }
    });
  }

  double _measureOffset(double height) {
    if (_controller._avoidanceBounds.isEmpty) return 0;
    final stack = _stackKey.currentContext?.findRenderObject();
    if (stack is! RenderBox || !stack.hasSize) return 0;
    final bounds = stack.localToGlobal(Offset.zero) & stack.size;
    // Compare the full region, including both 8dp margins, to each gap.
    final bottom = bounds.bottom - _bottomInset + 8;
    final regionHeight = height + 16;
    var availableBottom = bottom;
    final rects = [
      for (final measure in _controller._avoidanceBounds)
        if (measure() case final Rect rect when rect.overlaps(bounds)) rect,
    ]..sort((a, b) => b.bottom.compareTo(a.bottom));
    for (final rect in rects) {
      if (rect.top >= availableBottom) continue;
      if (availableBottom - rect.bottom > regionHeight) break;
      availableBottom = rect.top;
    }
    return availableBottom - regionHeight > bounds.top
        ? bottom - availableBottom
        : 0;
  }

  late SeedSnackbarController _controller =
      widget.controller ??
      SeedSnackbarController(
        strategy: widget.strategy,
        pauseOnInteraction: widget.pauseOnInteraction,
      );
  @override
  void initState() {
    super.initState();
    _controller._attach(this);
  }

  @override
  void didUpdateWidget(SeedSnackbarProvider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _controller._detach(this);
      if (oldWidget.controller == null) _controller.dispose();
      _controller =
          widget.controller ??
          SeedSnackbarController(
            strategy: widget.strategy,
            pauseOnInteraction: widget.pauseOnInteraction,
          );
      _controller._attach(this);
    }
    if (widget.controller == null) {
      _controller.strategy = widget.strategy;
      _controller.pauseOnInteraction = widget.pauseOnInteraction;
    }
  }

  @override
  void dispose() {
    _controller._detach(this);
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  static Widget _layoutEntries(Widget? current, List<Widget> previous) => Stack(
    alignment: Alignment.center,
    children: [
      for (final child in [...previous, ?current])
        ExcludeFocus(
          key: child.key,
          excluding: child != current,
          child: ExcludeSemantics(
            excluding: child != current,
            child: IgnorePointer(ignoring: child != current, child: child),
          ),
        ),
    ],
  );

  Widget _buildEntry(
    BuildContext context,
    SeedSnackbarController controller,
    _SeedSnackbarEntry entry,
  ) {
    void dismiss() {
      if (mounted &&
          _controller == controller &&
          controller._current == entry) {
        controller._dismiss(entry);
      }
    }

    final closeButton = Semantics(
      container: true,
      button: true,
      label: SeedLocalizations.label(context, SeedLabel.close),
      onTap: dismiss,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.enter): dismiss,
          const SingleActivator(LogicalKeyboardKey.numpadEnter): dismiss,
          const SingleActivator(LogicalKeyboardKey.space): dismiss,
        },
        child: const Focus(
          debugLabel: 'Snackbar close',
          child: SizedBox.square(dimension: 1),
        ),
      ),
    );

    return Center(
      key: ObjectKey(entry),
      // Keep the live region and its focus action off the page's root node.
      child: Semantics(
        container: true,
        child: _SnackbarFocus(
          onFocusChange: (value) =>
              controller._interaction(this, entry, engaged: value),
          child: MouseRegion(
            onEnter: (_) => controller._interaction(this, entry, engaged: true),
            onExit: (_) => controller._interaction(this, entry, engaged: false),
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) =>
                  controller._interaction(this, entry, pressed: true),
              onPointerUp: (_) =>
                  controller._interaction(this, entry, pressed: false),
              onPointerCancel: (_) =>
                  controller._interaction(this, entry, pressed: false),
              child: Semantics(
                liveRegion: true,
                onDismiss: dismiss,
                child: _SeedSnackbarEntryScope(
                  activate: (action) =>
                      controller._activateAction(this, entry, action),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Builder(
                      builder: (context) => DecoratedBox(
                        position: DecorationPosition.foreground,
                        decoration: BoxDecoration(
                          borderRadius: SeedBorderRadius.r2,
                          border: Focus.of(context).hasPrimaryFocus
                              ? Border.all(
                                  color: context.seedColor.stroke.focusRing,
                                  width: 2,
                                  strokeAlign: 3,
                                )
                              : null,
                        ),
                        child: Stack(
                          fit: StackFit.passthrough,
                          children: [
                            entry.child,
                            // Give the hidden control focus and semantics bounds
                            // without painting or affecting the card's layout.
                            PositionedDirectional(
                              end: 0,
                              bottom: 0,
                              child: closeButton,
                            ),
                          ],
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
  }

  @override
  Widget build(BuildContext context) => _SeedSnackbarScope(
    controller: _controller,
    child: ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final controller = _controller;
        final entry = controller._current;
        if (entry != null && !entry.presented) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted &&
                identical(_controller, controller) &&
                identical(controller._current, entry)) {
              entry.presented = true;
            }
          });
        }
        final reduce = MediaQuery.disableAnimationsOf(context);
        final padding = MediaQuery.paddingOf(context);
        _bottomInset =
            math.max(MediaQuery.viewInsetsOf(context).bottom, padding.bottom) +
            8;
        if (controller._queue.isNotEmpty) _scheduleMeasurement();
        return Stack(
          key: _stackKey,
          fit: StackFit.passthrough,
          children: [
            widget.child,
            AnimatedPositioned(
              duration: reduce ? Duration.zero : SeedDuration.d4,
              curve: SeedCurves.easing,
              left: padding.left + 8,
              right: padding.right + 8,
              bottom: _bottomInset + _overlapOffset,
              child: AnimatedSwitcher(
                key: _regionKey,
                duration: reduce ? Duration.zero : SeedDuration.d3,
                reverseDuration: reduce ? Duration.zero : SeedDuration.d2,
                switchInCurve: SeedCurves.enter,
                switchOutCurve: SeedCurves.exit,
                layoutBuilder: _layoutEntries,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.8, end: 1).animate(animation),
                    child: child,
                  ),
                ),
                child: entry == null
                    ? const SizedBox.shrink()
                    : _buildEntry(context, controller, entry),
              ),
            ),
          ],
        );
      },
    ),
  );
}

// React's focus event bubbles for every newly focused descendant. The
// enclosing Focus alone cannot detect Tab moving from the action to close.
class _SnackbarFocus extends StatefulWidget {
  const _SnackbarFocus({required this.onFocusChange, required this.child});

  final ValueChanged<bool> onFocusChange;
  final Widget child;

  @override
  State<_SnackbarFocus> createState() => _SnackbarFocusState();
}

class _SnackbarFocusState extends State<_SnackbarFocus> {
  final _node = FocusNode(debugLabel: 'Snackbar card');
  FocusNode? _last;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_focusChanged);
  }

  void _focusChanged() {
    final current = _node.hasFocus ? FocusManager.instance.primaryFocus : null;
    if (_last == current) return;
    _last = current;
    widget.onFocusChange(current != null);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_focusChanged);
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Focus(focusNode: _node, child: widget.child);
}

/// Registers a floating region that the snackbar should avoid.
///
/// Must be inside [SeedSnackbarProvider], which tracks the child's bounds
/// while a snackbar is on screen so it can avoid covering [child]. Hidden
/// regions, such as an inactive tab, do not affect the position.
class SeedSnackbarAvoidOverlap extends StatefulWidget {
  /// Watches the bounds of the floating [child].
  const SeedSnackbarAvoidOverlap({super.key, required this.child});

  /// Floating region that the provider should avoid.
  final Widget child;

  /// Creates state that registers and unregisters the measured bounds.
  @override
  State<SeedSnackbarAvoidOverlap> createState() =>
      _SeedSnackbarAvoidOverlapState();
}

class _SeedSnackbarAvoidOverlapState extends State<SeedSnackbarAvoidOverlap> {
  SeedSnackbarController? _controller;
  bool _visible = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = Visibility.of(context);
    final next = SeedSnackbarProvider.of(context);
    if (identical(_controller, next)) return;
    _controller?._avoidanceBounds.remove(_bounds);
    _controller = next;
    next._avoidanceBounds.add(_bounds);
  }

  Rect? _bounds() {
    if (!_visible) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    // Explicit Offstage and other render-level hiding can keep a sized box.
    RenderObject child = box;
    for (var parent = child.parent; parent != null; parent = child.parent) {
      if (!parent.paintsChild(child)) return null;
      child = parent;
    }
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  void dispose() {
    _controller?._avoidanceBounds.remove(_bounds);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
