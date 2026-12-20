import 'package:flutter/scheduler.dart' show SchedulerPhase;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/seed_theme.dart';
import 'seed_divider.dart';
import 'seed_scroll_fog.dart';

/// Physical directions in which the viewport can still scroll.
typedef SeedScrollVisibility = ({bool top, bool bottom, bool left, bool right});

/// Scroll surface with reserved fog padding and a divider after leaving the top.
class SeedScrollArea extends StatefulWidget {
  /// Creates a scroll view with optional fog, a scrolled divider, and focus.
  const SeedScrollArea({
    super.key,
    required this.child,
    this.controller,
    this.direction = Axis.vertical,
    this.placements = const {SeedScrollFogPlacement.bottom},
    this.fogSize = 20,
    this.fogSizes,
    this.padding = EdgeInsets.zero,
    this.color,
    this.showScrolledDivider = false,
    this.hideScrollbar = true,
    this.showFog = true,
    this.fogOnlyWhenScrollable = false,
    this.focusableWhenScrollable = false,
    this.onVisibilityChange,
  });

  /// Content of the single-child scroll view.
  final Widget child;

  /// Optional external scroll controller; retained and disposed by its owner.
  final ScrollController? controller;

  /// Scroll axis; defaults to [Axis.vertical].
  final Axis direction;

  /// Edges showing fog, initially the bottom edge.
  final Set<SeedScrollFogPlacement> placements;

  /// Default edge fade depth in logical pixels (20).
  final double fogSize;

  /// Per-edge fade depth overrides to [fogSize].
  final Map<SeedScrollFogPlacement, double>? fogSizes;

  /// Content padding, added to the reserved fog edge insets.
  final EdgeInsetsGeometry padding;

  /// Fog surface color; null uses the themed floating layer color.
  final Color? color;

  /// [showScrolledDivider] draws a top divider after scrolling;
  /// [hideScrollbar] (default true) hides the native scrollbar; [showFog]
  /// (default true) toggles edge fog.
  final bool showScrolledDivider, hideScrollbar, showFog;

  /// Show the fade and reserve its padding only when content exceeds the viewport.
  final bool fogOnlyWhenScrollable;

  /// Makes an overflowing area a keyboard stop, as browsers do for scrollers.
  /// Tracks overflow even when [fogOnlyWhenScrollable] is false.
  final bool focusableWhenScrollable;

  /// Reports the initial scrollable directions and changes after layout.
  /// Independent of fog placement. The inactive axis always reports false.
  /// Replacing the callback alone does not repeat an unchanged value.
  final ValueChanged<SeedScrollVisibility>? onVisibilityChange;

  @override
  State<SeedScrollArea> createState() => _SeedScrollAreaState();
}

class _SeedScrollAreaState extends State<SeedScrollArea> {
  late ScrollController _controller = widget.controller ?? ScrollController();
  ScrollPosition? _position;
  bool _positionSyncScheduled = false;
  bool _scrolled = false;
  bool _overflow = false;
  final _focusNode = FocusNode(debugLabel: 'SeedScrollArea');
  bool _focused = false;
  SeedScrollVisibility? _visibility;

  bool get _observesPosition =>
      widget.showScrolledDivider || widget.onVisibilityChange != null;
  double _reservedFogExtent = 0;

  bool get _tracksOverflow =>
      widget.fogOnlyWhenScrollable || widget.focusableWhenScrollable;

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    final position = _position;
    if (!node.hasPrimaryFocus ||
        event is KeyUpEvent ||
        position == null ||
        !position.haveDimensions) {
      return KeyEventResult.ignored;
    }
    final (forward, backward) = switch (position.axisDirection) {
      AxisDirection.down => (
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowUp,
      ),
      AxisDirection.up => (
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.arrowDown,
      ),
      AxisDirection.right => (
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowLeft,
      ),
      AxisDirection.left => (
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowRight,
      ),
    };
    final offset = position.pixels;
    final page = position.viewportDimension;
    final target = switch (event.logicalKey) {
      final key when key == forward => offset + 40,
      final key when key == backward => offset - 40,
      LogicalKeyboardKey.home => position.minScrollExtent,
      LogicalKeyboardKey.end => position.maxScrollExtent,
      LogicalKeyboardKey.pageDown => offset + page,
      LogicalKeyboardKey.pageUp => offset - page,
      LogicalKeyboardKey.space =>
        HardwareKeyboard.instance.isShiftPressed
            ? offset - page
            : offset + page,
      _ => null,
    };
    if (target == null) return KeyEventResult.ignored;
    final clampedTarget = target.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (clampedTarget == offset) return KeyEventResult.ignored;
    position.jumpTo(clampedTarget);
    return KeyEventResult.handled;
  }

  Set<SeedScrollFogPlacement> get _fog =>
      widget.showFog && (!widget.fogOnlyWhenScrollable || _overflow)
      ? widget.placements
      : const <SeedScrollFogPlacement>{};

  double _sizeFor(SeedScrollFogPlacement placement) =>
      widget.fogSizes?[placement] ?? widget.fogSize;

  bool _metricsChanged(ScrollMetricsNotification notification) {
    if (notification.depth == 0 &&
        notification.metrics.axis == widget.direction) {
      _updateOverflow(notification.metrics);
      _updateDivider();
      // Flutter dispatches metrics after layout in a microtask. A resize
      // without a change in pixels may never schedule another frame.
      _notifyVisibility(notification.metrics);
    }
    return false;
  }

  void _updateOverflow(ScrollMetrics metrics) {
    if (!_tracksOverflow) return;
    final overflow =
        metrics.maxScrollExtent - metrics.minScrollExtent >
        (widget.fogOnlyWhenScrollable ? _reservedFogExtent + .01 : 0);
    if (_overflow != overflow) setState(() => _overflow = overflow);
  }

  void _handleScroll() {
    if (widget.onVisibilityChange != null) _schedulePositionSync();
    _updateDivider();
  }

  void _notifyVisibility(ScrollMetrics metrics) {
    final notify = widget.onVisibilityChange;
    if (notify == null) return;
    final scrollable = metrics.maxScrollExtent > metrics.minScrollExtent;
    final before = scrollable && metrics.extentBefore > 0;
    final after = scrollable && metrics.extentAfter >= 1;
    final direction = metrics.axisDirection;
    final next = (
      top: direction == AxisDirection.down && before,
      bottom: direction == AxisDirection.down && after,
      left:
          direction == AxisDirection.right && before ||
          direction == AxisDirection.left && after,
      right:
          direction == AxisDirection.right && after ||
          direction == AxisDirection.left && before,
    );
    if (_visibility == next) return;
    _visibility = next;
    notify(next);
  }

  void _updateDivider() {
    final position = _position;
    if (!widget.showScrolledDivider ||
        position == null ||
        !position.hasPixels) {
      return;
    }
    final scrolled = position.pixels > 0;
    if (_scrolled == scrolled) return;
    // An external onAttach callback can scroll while Scrollable is building.
    if (WidgetsBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      _schedulePositionSync();
      return;
    }
    setState(() => _scrolled = scrolled);
  }

  Widget _observePosition(BuildContext context) {
    final position = Scrollable.of(context).position;
    if (_position != position) {
      if (_observesPosition) {
        _position?.removeListener(_handleScroll);
        position.addListener(_handleScroll);
      }
      _position = position;
      _schedulePositionSync();
    }
    return widget.child;
  }

  void _schedulePositionSync() {
    if (_positionSyncScheduled || (!_tracksOverflow && !_observesPosition)) {
      return;
    }
    _positionSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _positionSyncScheduled = false;
      final position = _position;
      if (!mounted || position == null) return;
      if (position.haveDimensions) {
        _updateOverflow(position);
        _notifyVisibility(position);
      }
      _updateDivider();
    });
  }

  @override
  void didUpdateWidget(SeedScrollArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      final old = _controller;
      _controller = widget.controller ?? ScrollController();
      if (oldWidget.controller == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
    }
    final observed =
        oldWidget.showScrolledDivider || oldWidget.onVisibilityChange != null;
    if (observed != _observesPosition) {
      if (_observesPosition) {
        _position?.addListener(_handleScroll);
      } else {
        _position?.removeListener(_handleScroll);
      }
    }
    if (!widget.showScrolledDivider) _scrolled = false;
    if (widget.onVisibilityChange == null) _visibility = null;
    // Reattaching an existing position can change pixels without a notification.
    if (oldWidget.controller != widget.controller ||
        oldWidget.showScrolledDivider != widget.showScrolledDivider ||
        oldWidget.onVisibilityChange != widget.onVisibilityChange ||
        oldWidget.focusableWhenScrollable != widget.focusableWhenScrollable ||
        oldWidget.fogOnlyWhenScrollable != widget.fogOnlyWhenScrollable) {
      _schedulePositionSync();
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    if (_observesPosition) _position?.removeListener(_handleScroll);
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fog = _fog;
    final fogPadding = EdgeInsets.fromLTRB(
      fog.contains(SeedScrollFogPlacement.left)
          ? _sizeFor(SeedScrollFogPlacement.left)
          : 0,
      fog.contains(SeedScrollFogPlacement.top)
          ? _sizeFor(SeedScrollFogPlacement.top)
          : 0,
      fog.contains(SeedScrollFogPlacement.right)
          ? _sizeFor(SeedScrollFogPlacement.right)
          : 0,
      fog.contains(SeedScrollFogPlacement.bottom)
          ? _sizeFor(SeedScrollFogPlacement.bottom)
          : 0,
    );
    // Use the band in this layout even if overflow has scheduled another build.
    final reservedFogExtent = widget.direction == Axis.vertical
        ? fogPadding.vertical
        : fogPadding.horizontal;
    if (_reservedFogExtent != reservedFogExtent) {
      _reservedFogExtent = reservedFogExtent;
      if (widget.fogOnlyWhenScrollable) _schedulePositionSync();
    }
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: _metricsChanged,
      child: Stack(
        // The viewport must cover the allocated area, even for narrow content.
        // Otherwise dragging the blank part reaches the enclosing scrollable.
        fit: StackFit.passthrough,
        children: [
          ScrollConfiguration(
            behavior: ScrollConfiguration.of(context)
                .copyWith(scrollbars: !widget.hideScrollbar),
            child: Focus(
              focusNode: _focusNode,
              canRequestFocus: widget.focusableWhenScrollable && _overflow,
              skipTraversal: !(widget.focusableWhenScrollable && _overflow),
              onFocusChange: (_) {
                if (_focused != _focusNode.hasPrimaryFocus) {
                  setState(() => _focused = _focusNode.hasPrimaryFocus);
                }
              },
              onKeyEvent: _handleKey,
              child: SingleChildScrollView(
                controller: _controller,
                primary: false,
                scrollDirection: widget.direction,
                padding:
                    widget.padding.resolve(Directionality.of(context)) +
                    fogPadding,
                child: Builder(builder: _observePosition),
              ),
            ),
          ),
          if (_focused &&
              FocusManager.instance.highlightMode ==
                  FocusHighlightMode.traditional)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: context.seedColor.stroke.focusRing,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ),
          if (_scrolled && widget.showScrolledDivider)
            const Positioned(top: 0, left: 0, right: 0, child: SeedDivider()),
          for (final placement in fog)
            Positioned(
              top: placement == SeedScrollFogPlacement.bottom ? null : 0,
              bottom: placement == SeedScrollFogPlacement.top ? null : 0,
              left: placement == SeedScrollFogPlacement.right ? null : 0,
              right: placement == SeedScrollFogPlacement.left ? null : 0,
              height:
                  placement == SeedScrollFogPlacement.top ||
                      placement == SeedScrollFogPlacement.bottom
                  ? _sizeFor(placement)
                  : null,
              width:
                  placement == SeedScrollFogPlacement.left ||
                      placement == SeedScrollFogPlacement.right
                  ? _sizeFor(placement)
                  : null,
              child: SeedScrollFog(
                linear: placement == SeedScrollFogPlacement.bottom,
                placement: placement,
                size: _sizeFor(placement),
                color: widget.color ?? context.seedColor.bg.layerFloating,
              ),
            ),
        ],
      ),
    );
  }
}
