import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../theme/seed_theme.dart';
import '../../foundations/feedback/seed_choice_group.dart';
import '../badge/seed_notification_badge.dart';
import '../layout/seed_safe_area_x.dart';
import '../layout/seed_scroll_fog.dart';

/// Style variants of [SeedTabs].
enum SeedTabsVariant {
  /// Tab labels with an underline indicating the active tab.
  line,

  /// Chip tabs with a filled selected surface.
  chipSolid,

  /// Chip tabs with an outlined selected surface.
  chipOutline,
}

/// Lynx horizontal alignment for the selected tab in a scrollable strip.
enum SeedTabsScrollAlign {
  /// Leave fully visible tabs in place and reveal clipped tabs at the nearer edge.
  nearest,

  /// Align with the list padding at the reading start.
  start,

  /// Center in the visible area between the safe-area insets.
  center,

  /// Align with the list padding at the reading end.
  end,
}

/// Background of the line tab strip in [SeedTabs].
enum SeedTabsTone {
  /// Fill the list with the default layer color.
  layer,

  /// Let the parent surface show through the list.
  transparent,
}

/// Sizing options for [SeedTabs].
enum SeedTabsSize {
  /// 40-pixel header, the default for line tabs.
  small,

  /// 44-pixel header, the default for chip tabs.
  medium,

  /// 44-pixel header using the large size variant.
  large;

  /// Height of the tab strip in logical pixels for this size.
  double get height {
    switch (this) {
      case SeedTabsSize.small:
        return 40.0;
      case SeedTabsSize.medium:
        return 44.0;
      case SeedTabsSize.large:
        return 44.0;
    }
  }
}

extension on SeedTabsSize {
  double get _chipMinHeight => switch (this) {
    SeedTabsSize.small => 32.0,
    SeedTabsSize.medium => 36.0,
    SeedTabsSize.large => 40.0,
  };
}

const _chipOutlineStrokeWidth = 1.0;
const _lineTabPadding = SeedDimension.x2_5;

TextStyle _lineTabLabelStyle(BuildContext context, SeedTabsSize size) {
  final typography = context.seedTypography;
  return size == SeedTabsSize.small ? typography.t4Bold : typography.t5Bold;
}

/// Natural line strip height and label widths for layout and preferred sizing.
({double height, List<Size> labels}) seedLineTabsMetrics(
  BuildContext context, {
  required List<SeedTabItem> items,
  required SeedTabsSize size,
}) {
  if (items.isEmpty) return (height: size.height, labels: const []);

  final defaults = DefaultTextStyle.of(context);
  final labelStyle = _lineTabLabelStyle(context, size);
  final inheritedStyle = labelStyle.inherit
      ? defaults.style.merge(labelStyle)
      : labelStyle;
  final style = inheritedStyle.merge(
    TextStyle(
      fontWeight: MediaQuery.boldTextOf(context) ? FontWeight.bold : null,
      height: MediaQuery.maybeLineHeightScaleFactorOverrideOf(context),
      letterSpacing: MediaQuery.maybeLetterSpacingOverrideOf(context),
      wordSpacing: MediaQuery.maybeWordSpacingOverrideOf(context),
    ),
  );
  final painter = TextPainter(
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
    maxLines: defaults.maxLines,
    textWidthBasis: defaults.textWidthBasis,
    textHeightBehavior:
        defaults.textHeightBehavior ??
        DefaultTextHeightBehavior.maybeOf(context),
  );
  var height = size.height;
  final labels = <Size>[];
  for (final item in items) {
    painter.text = TextSpan(text: item.label, style: style);
    painter.layout();
    labels.add(painter.size);
    height = math.max(height, painter.height + 2 * _lineTabPadding);
  }
  painter.dispose();
  return (height: height, labels: labels);
}

/// Natural height of a chip strip for a preferred-size parent.
double seedChipTabsHeight(
  BuildContext context, {
  required List<SeedTabItem> items,
  required SeedTabsSize size,
  required SeedTabsVariant variant,
  required EdgeInsetsGeometry? padding,
}) {
  if (items.isEmpty) return size._chipMinHeight;

  final typography = context.seedTypography;
  final direction = Directionality.of(context);
  final defaults = DefaultTextStyle.of(context);
  final scaler = MediaQuery.textScalerOf(context);
  final overrides = TextStyle(
    fontWeight: MediaQuery.boldTextOf(context) ? FontWeight.bold : null,
    height: MediaQuery.maybeLineHeightScaleFactorOverrideOf(context),
    letterSpacing: MediaQuery.maybeLetterSpacingOverrideOf(context),
    wordSpacing: MediaQuery.maybeWordSpacingOverrideOf(context),
  );
  TextStyle effectiveStyle(TextStyle style) =>
      (style.inherit ? defaults.style.merge(style) : style).merge(overrides);

  final painter = TextPainter(
    textDirection: direction,
    locale: Localizations.maybeLocaleOf(context),
    textHeightBehavior:
        defaults.textHeightBehavior ??
        DefaultTextHeightBehavior.maybeOf(context),
  );
  double measure(String text, TextStyle style) {
    painter.text = TextSpan(text: text, style: style);
    painter.layout();
    return painter.height;
  }

  final labelStyle = effectiveStyle(typography.t4Medium);
  painter
    ..textScaler = scaler
    ..maxLines = defaults.maxLines;
  var contentHeight = 0.0;
  for (final item in items) {
    contentHeight = math.max(contentHeight, measure(item.label, labelStyle));
  }

  // Positive counts use the unscaled, single-line notification badge.
  final countStyle = effectiveStyle(
    typography.t1Bold.copyWith(height: 15 / 11),
  );
  painter
    ..textScaler = TextScaler.noScaling
    ..maxLines = 1;
  for (final item in items) {
    final count = item.notificationCount;
    if (count != null && count > 0) {
      final countHeight = measure(count > 99 ? '99+' : '$count', countStyle);
      contentHeight = math.max(contentHeight, math.max(18.0, countHeight));
    }
  }
  painter.dispose();

  final outline = variant == SeedTabsVariant.chipOutline
      ? 2 * _chipOutlineStrokeWidth
      : 0.0;
  return math.max(size._chipMinHeight, contentHeight + outline) +
      (padding?.resolve(direction).vertical ?? 0);
}

/// Represents an item in [SeedTabs].
class SeedTabItem {
  /// Visible tab label, also used as its accessible name.
  final String label;

  /// React tab value. A stable value keeps header focus with a reordered tab.
  /// When omitted, the tab view uses the index as a string.
  final String? value;

  /// Count displayed in a notification badge when supplied.
  final int? notificationCount;

  /// Displays a notification dot when the count is absent or zero.
  final bool showNotificationDot;

  /// Allows selecting and keyboard-focusing this tab; defaults to true.
  final bool enabled;

  /// Called before selection when this trigger is activated, even on reselection.
  /// Swipes, arrow navigation and controller updates do not activate it.
  final VoidCallback? onTap;

  /// Describes one tab header, its identity, badge, and enabled state.
  ///
  /// [value] corresponds to React `TabsTrigger.value`; [SeedTabsView] uses
  /// the index converted to a string when it is absent. [notificationCount]
  /// and [showNotificationDot] add badges. [enabled] defaults to true.
  const SeedTabItem({
    required this.label,
    this.value,
    this.notificationCount,
    this.showNotificationDot = false,
    this.enabled = true,
    this.onTap,
  });
}

/// Tabs component of SEED Design System.
///
/// Supports Line type (with Fill and Hug layouts) and Chip type (Solid & Outline),
/// with built-in notification badges and physical scale interactions.
class SeedTabs extends StatefulWidget {
  /// Tab header definitions in display order.
  final List<SeedTabItem> items;

  /// Parent-controlled zero-based selected index.
  final int selectedIndex;

  /// Reports the activated tab index; the parent updates [selectedIndex].
  final ValueChanged<int> onTabSelected;

  /// Line or chip appearance; defaults to [SeedTabsVariant.line].
  final SeedTabsVariant variant;

  /// Background of the line tab strip. Chip tabs keep their own styling.
  final SeedTabsTone tone;

  /// Tab height, chosen by [variant] when the constructor omits it.
  final SeedTabsSize size;

  /// Stretches headers to fill the strip; defaults to true.
  final bool fill;

  /// Adds fading edges to the chip header for [SeedTabsVariant.chipSolid] and
  /// [SeedTabsVariant.chipOutline]. Defaults to false.
  final bool showScrollFog;

  /// How to scroll the selected tab into view. Null uses React's 16dp margin.
  /// To match Lynx defaults, pass [SeedTabsScrollAlign.start] for line tabs
  /// or [SeedTabsScrollAlign.nearest] for chips.
  final SeedTabsScrollAlign? scrollAlign;

  /// Keyboard traversal axis; defaults to [Axis.horizontal].
  final Axis orientation;

  /// Optional list inset for chip variants. The default remains 16px on both
  /// sides; this corresponds to ChipTabsList's customizable CSS padding.
  final EdgeInsetsGeometry? chipListPadding;

  /// Extends the strip edge to edge under the horizontal safe-area insets,
  /// like React `Tabs`/`ChipTabs` `extendSafeAreaX` (React 3.1.0+). Defaults
  /// to false, which keeps the existing layout.
  ///
  /// Place the tabs inside the safe area as usual (for example below a
  /// [SafeArea]). When true, the strip widens by the physical left and right
  /// insets into the area outside it, so its background and bottom stroke
  /// reach the screen edges and the list scrolls across the full width. The
  /// list padding grows by the same insets, so the tabs start inside the safe
  /// area. With [scrollAlign] omitted, revealing a tab keeps its 16px scroll
  /// margin plus the inset from each edge. Unless overridden by [safeAreaLeft]
  /// or [safeAreaRight], each inset is the largest of the view padding and
  /// the ambient [MediaQuery] padding and view padding, also when an ancestor
  /// [SafeArea] has consumed them, as CSS `env(safe-area-inset-*)` does.
  ///
  /// Pointer input that starts in the inset strips reaches the tabs only
  /// when the ancestors also cover those strips; Flutter hit testing stops at
  /// each ancestor's bounds, unlike the browser's overflow hit testing.
  final bool extendSafeAreaX;

  /// Physical left inset in logical pixels when [extendSafeAreaX] is enabled.
  /// Null uses the device inset. Zero prevents extension on this side.
  final double? safeAreaLeft;

  /// Physical right inset in logical pixels when [extendSafeAreaX] is enabled.
  /// Null uses the device inset. Zero prevents extension on this side.
  final double? safeAreaRight;

  /// Creates a controlled SEED tab strip with [items] and [selectedIndex].
  ///
  /// [onTabSelected] reports user interaction. [variant] chooses line, solid
  /// chip, or outlined chip styling; [size] defaults to small for line and
  /// medium for chips. [fill] controls fill versus content-hugging headers,
  /// [showScrollFog] fades scroll edges for chips, [orientation] determines
  /// directional keyboard traversal, and [chipListPadding] overrides chip
  /// list insets. [extendSafeAreaX] bleeds the strip under the horizontal
  /// safe-area insets. Use `SeedTabsView` to manage corresponding content
  /// pages. An optional `key` preserves Flutter widget identity.
  const SeedTabs({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onTabSelected,
    this.variant = SeedTabsVariant.line,
    this.tone = SeedTabsTone.layer,
    SeedTabsSize? size,
    this.fill = true,
    this.showScrollFog = false,
    this.scrollAlign,
    this.orientation = Axis.horizontal,
    this.chipListPadding,
    this.extendSafeAreaX = false,
    this.safeAreaLeft,
    this.safeAreaRight,
  }) : assert(
         safeAreaLeft == null ||
             (safeAreaLeft >= 0 && safeAreaLeft < double.infinity),
       ),
       assert(
         safeAreaRight == null ||
             (safeAreaRight >= 0 && safeAreaRight < double.infinity),
       ),
       size =
           size ??
           (variant == SeedTabsVariant.line
               ? SeedTabsSize.small
               : SeedTabsSize.medium);

  @override
  /// Creates the state that draws, measures, and reveals the selected tab.
  State<SeedTabs> createState() => _SeedTabsState();
}

/// Internal bridge from either carousel to the line indicator only.
class TabSwipeScope extends InheritedWidget {
  /// Supplies visual progress without owning or proposing selection.
  const TabSwipeScope({
    super.key,
    required this.ticks,
    required this.progress,
    required super.child,
  });

  /// Notifies the indicator when the page offset changes.
  final Listenable ticks;

  /// The two public tab indices and the fraction between them, or null at rest.
  final ({int from, int to, double t})? Function() progress;

  @override
  bool updateShouldNotify(TabSwipeScope oldWidget) =>
      ticks != oldWidget.ticks || progress != oldWidget.progress;
}

class _SeedTabsState extends State<SeedTabs> {
  final GlobalKey _hugRowKey = GlobalKey();
  List<Object> _itemIds = [];
  Map<Object, GlobalKey> _itemKeysById = {};
  List<GlobalKey> _itemKeys = [];
  Rect? _hugIndicator;
  bool _measureScheduled = false;
  bool _revealScheduled = false;
  bool _revealRequested = true;
  bool _lineMeasured = false;
  (double, double)? _selectedBounds;
  ({
    ScrollPosition position,
    Future<void> animation,
    GlobalKey key,
    double viewport,
    double origin,
  })?
  _activeReveal;
  (double, double, AxisDirection)? _alignedMetrics;

  @override
  void initState() {
    super.initState();
    _syncItemKeys();
  }

  void _syncItemKeys() {
    final occurrences = <String, int>{};
    _itemIds = [
      for (var i = 0; i < widget.items.length; i++)
        if (widget.items[i].value case final String value)
          (
            value,
            occurrences.update(value, (count) => count + 1, ifAbsent: () => 0),
          )
        else
          i,
    ];
    _itemKeysById = {
      for (final id in _itemIds) id: _itemKeysById[id] ?? GlobalKey(),
    };
    _itemKeys = _itemKeysById.values.toList();
  }

  @override
  void didUpdateWidget(SeedTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldIds = _itemIds;
    _syncItemKeys();
    final orderChanged = !listEquals(oldIds, _itemIds);
    if (oldWidget.variant != widget.variant ||
        oldWidget.fill != widget.fill ||
        oldIds.length != _itemIds.length) {
      _lineMeasured = false;
      _hugIndicator = null;
    }
    if (widget.variant == SeedTabsVariant.line && !widget.fill) {
      _measureHugIndicatorSync();
    }
    final alignmentChanged =
        oldWidget.scrollAlign != widget.scrollAlign ||
        (widget.scrollAlign != null &&
            (oldWidget.chipListPadding != widget.chipListPadding ||
                oldWidget.extendSafeAreaX != widget.extendSafeAreaX ||
                oldWidget.safeAreaLeft != widget.safeAreaLeft ||
                oldWidget.safeAreaRight != widget.safeAreaRight ||
                oldWidget.size != widget.size));
    if (alignmentChanged ||
        oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.variant != widget.variant ||
        (widget.variant == SeedTabsVariant.line &&
            oldWidget.fill != widget.fill) ||
        orderChanged) {
      _revealRequested = true;
    }
  }

  void _scheduleReveal() {
    if (!_revealRequested && widget.scrollAlign == null) return;
    if (widget.items.isEmpty || _revealScheduled) return;
    _revealScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealScheduled = false;
      if (!mounted) return;
      final onlyIfMoved = !_revealRequested;
      _revealRequested = false;
      final index = widget.selectedIndex;
      if (index < 0 || index >= _itemKeys.length) return;
      if (widget.variant == SeedTabsVariant.line && !_lineMeasured) {
        setState(() => _lineMeasured = true);
      }
      _revealTab(
        _itemKeys[index],
        widget.scrollAlign,
        onlyIfMoved: onlyIfMoved,
      );
    });
  }

  // React's arrow keys call trigger.focus() after proposing the selection,
  // and the browser scrolls the focused trigger into view. When a controlled
  // parent rejects or delays the proposal, the selection reveal never runs,
  // so reveal the focused tab instead.
  void _revealFocusedTab(int index) {
    final itemKey = _itemKeys[index];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final currentIndex = _itemKeys.indexOf(itemKey);
      if (currentIndex >= 0 && widget.selectedIndex != currentIndex) {
        // A rejected proposal only needs visibility, not selection alignment.
        _revealTab(
          itemKey,
          widget.scrollAlign == null ? null : SeedTabsScrollAlign.nearest,
        );
      }
    });
  }

  SeedSafeAreaX _safeArea(BuildContext context) {
    if (!widget.extendSafeAreaX) return SeedSafeAreaX.zero;
    final device = SeedSafeAreaX.of(context);
    return SeedSafeAreaX(
      left: widget.safeAreaLeft ?? device.left,
      right: widget.safeAreaRight ?? device.right,
    );
  }

  // List padding before the optional safe-area extension.
  EdgeInsetsGeometry get _listPadding {
    if (widget.variant == SeedTabsVariant.line) {
      return widget.fill
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: SeedSpacingX.globalGutter);
    }
    return widget.chipListPadding ??
        const EdgeInsets.symmetric(horizontal: SeedDimension.x4);
  }

  (double, double, AxisDirection) _geometry(ScrollMetrics metrics) => (
    metrics.viewportDimension,
    metrics.maxScrollExtent,
    metrics.axisDirection,
  );

  // Resizing can move the visible center even when selection is unchanged.
  // Ignore changes to pixels alone so a manual scroll stays where it stops.
  bool _onMetricsChanged(ScrollMetricsNotification notification) {
    final index = widget.selectedIndex;
    if (notification.depth != 0 || index < 0 || index >= _itemKeys.length) {
      return false;
    }
    final active = _activeReveal;
    if (widget.scrollAlign != null) {
      if (_geometry(notification.metrics) != _alignedMetrics) {
        _revealTab(_itemKeys[index], widget.scrollAlign);
      }
    } else if (active != null &&
        !_revealRequested &&
        active.key == _itemKeys[index] &&
        active.viewport != notification.metrics.viewportDimension &&
        active.position.isScrollingNotifier.value &&
        active.position.userScrollDirection == ScrollDirection.idle) {
      // The mobile browser can resize its viewport while a reveal is
      // running. Recompute from its original offset, before the animation
      // moved the strip. A drag or a completed reveal clears the request.
      _revealTab(active.key, null, fromPixels: active.origin);
    }
    return false;
  }

  void _revealTab(
    GlobalKey itemKey,
    SeedTabsScrollAlign? align, {
    bool onlyIfMoved = false,
    double? fromPixels,
  }) {
    final itemContext = itemKey.currentContext;
    final itemBox = itemContext?.findRenderObject();
    final scrollable = itemContext == null
        ? null
        : Scrollable.maybeOf(itemContext);
    if (itemBox is! RenderBox || scrollable == null) return;

    final position = scrollable.position;
    if (fromPixels != null && position != _activeReveal?.position) return;
    if (!position.hasPixels || !position.hasContentDimensions) return;
    final viewport = RenderAbstractViewport.of(itemBox);
    final leading = viewport.getOffsetToReveal(itemBox, 0).offset;
    if (widget.selectedIndex >= 0 &&
        widget.selectedIndex < _itemKeys.length &&
        itemKey == _itemKeys[widget.selectedIndex]) {
      // Content coordinates stay fixed during a drag, even in RTL. A label
      // swap can change these bounds without changing the scroll extent.
      final bounds = (leading, itemBox.size.width);
      if (onlyIfMoved && bounds == _selectedBounds) return;
      _selectedBounds = bounds;
    }
    final trailing = viewport.getOffsetToReveal(itemBox, 1).offset;

    // getOffsetToReveal already uses logical coordinates, including in RTL.
    final insets = _safeArea(context);
    final direction = Directionality.of(context);
    final safeStart = insets.start(direction);
    final safeEnd = insets.end(direction);
    final firstAlignment = align != null && _alignedMetrics == null;
    final origin = fromPixels ?? position.pixels;
    var target = origin;
    if (align == null) {
      // React includes the trigger's margin even in the visibility check.
      final start = leading - safeStart - SeedDimension.x4;
      final end = trailing + safeEnd + SeedDimension.x4;
      if (target > start) {
        target = start;
      } else if (target < end) {
        target = end;
      }
    } else {
      _alignedMetrics = _geometry(position);
      target = target.clamp(position.minScrollExtent, position.maxScrollExtent);
      // Lynx tests visibility against safe insets alone, then aligns to the
      // actual list padding (which includes those insets).
      final padding = _listPadding.resolve(direction);
      final rtl = direction == TextDirection.rtl;
      final start = leading - safeStart - (rtl ? padding.right : padding.left);
      final end = trailing + safeEnd + (rtl ? padding.left : padding.right);
      target = switch (align) {
        SeedTabsScrollAlign.start => start,
        SeedTabsScrollAlign.end => end,
        SeedTabsScrollAlign.center =>
          (leading + trailing - safeStart + safeEnd) / 2,
        SeedTabsScrollAlign.nearest when target > leading - safeStart => start,
        SeedTabsScrollAlign.nearest when target < trailing + safeEnd => end,
        SeedTabsScrollAlign.nearest => target,
      };
    }
    target = target.clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((target - position.pixels).abs() > 0.5) {
      // Lynx skips animation until the first measured selection is in place.
      if (firstAlignment) {
        position.jumpTo(target);
        return;
      }
      final animation = position.animateTo(
        target,
        duration: SeedDuration.d4,
        curve: SeedCurves.easing,
      );
      _activeReveal = (
        position: position,
        animation: animation,
        key: itemKey,
        viewport: position.viewportDimension,
        origin: origin,
      );
      animation.whenComplete(() {
        if (_activeReveal?.animation == animation) _activeReveal = null;
      });
    } else if (_activeReveal?.position == position) {
      // A new selection may already be visible while the previous reveal
      // is still driving the strip away from it.
      position.jumpTo(position.pixels);
    }
  }

  void _measureHugIndicatorSync() {
    if (widget.items.isEmpty ||
        widget.selectedIndex < 0 ||
        widget.selectedIndex >= _itemKeys.length) {
      return;
    }
    _hugIndicator = _hugBounds(widget.selectedIndex) ?? _hugIndicator;
  }

  void _scheduleHugMeasure() {
    if (widget.variant != SeedTabsVariant.line ||
        widget.fill ||
        widget.items.isEmpty) {
      return;
    }
    if (_measureScheduled) return;
    _measureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _measureScheduled = false;
      if (!mounted ||
          widget.variant != SeedTabsVariant.line ||
          widget.fill ||
          widget.items.isEmpty ||
          widget.selectedIndex < 0 ||
          widget.selectedIndex >= _itemKeys.length) {
        return;
      }
      final next = _hugBounds(widget.selectedIndex);
      if (next != null && next != _hugIndicator) {
        setState(() => _hugIndicator = next);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    _scheduleReveal();
    // Always bled, at zero insets when extendSafeAreaX is false, so toggling
    // the flag keeps the strip's scroll offset and focus.
    return SeedSafeAreaXBleed(
      insets: _safeArea(context),
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: _onMetricsChanged,
        child: _buildTabs(context),
      ),
    );
  }

  Widget _buildTabs(BuildContext context) {
    return SeedChoiceGroup(
      selectedIndex: widget.selectedIndex,
      enabled: widget.items.map((item) => item.enabled).toList(),
      itemIds: _itemIds,
      axis: widget.orientation,
      keepCrossAxisFocus: true,
      onSelected: widget.onTabSelected,
      // The strip handles selection and focus reveals with its own insets.
      revealOnMove: false,
      onFocusMoved: _revealFocusedTab,
      builder: (context, nodes) => widget.variant == SeedTabsVariant.line
          ? _buildLineTabs(context, nodes)
          : Stack(
              fit: StackFit.passthrough,
              children: [
                _buildChipTabs(context, nodes),
                if (widget.showScrollFog) ...[
                  const Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: SeedScrollFog(
                      placement: SeedScrollFogPlacement.left,
                    ),
                  ),
                  const Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    child: SeedScrollFog(
                      placement: SeedScrollFogPlacement.right,
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _buildLineTabs(BuildContext context, List<FocusNode> nodes) {
    final colors = context.seedColor;
    final items = widget.items;
    final background = widget.tone == SeedTabsTone.layer
        ? colors.bg.layerDefault
        : Colors.transparent;

    if (items.isEmpty) {
      return Container(
        height: widget.size.height,
        decoration: BoxDecoration(
          color: background,
          border: Border(
            bottom: BorderSide(color: colors.stroke.neutralMuted, width: 1.0),
          ),
        ),
      );
    }

    // This builder also runs when inherited direction or text metrics change.
    // Read the row after it has laid out with those new values.
    _scheduleHugMeasure();
    final int clampedIndex = widget.selectedIndex.clamp(0, items.length - 1);
    final hugIndicator = _hugIndicator;
    final metrics = seedLineTabsMetrics(
      context,
      items: items,
      size: widget.size,
    );
    final safeArea = _safeArea(context);

    // React draws the bottom stroke as an inset shadow beneath the indicator.
    return Container(
      height: metrics.height,
      color: background,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 1,
            child: ColoredBox(color: colors.stroke.neutralMuted),
          ),
          Positioned.fill(
            child: widget.fill
                ? LayoutBuilder(
                    builder: (context, constraints) {
                      final widths = _fillWidths(
                        constraints.maxWidth - safeArea.left - safeArea.right,
                        metrics.labels,
                      );
                      final starts = List<double>.filled(widths.length, 0);
                      var totalWidth = 0.0;
                      for (var index = 0; index < widths.length; index++) {
                        starts[index] = totalWidth;
                        totalWidth += widths[index];
                      }
                      final rtl =
                          Directionality.of(context) == TextDirection.rtl;
                      Rect bounds(int index) {
                        final start = starts[index];
                        final width = widths[index];
                        return Rect.fromLTWH(
                          rtl ? totalWidth - start - width : start,
                          0,
                          width,
                          2,
                        );
                      }

                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        // Fill lists have no padding of their own (paddingX 0),
                        // so extendSafeAreaX pads them by the insets alone.
                        // Zero insets keep the Padding so the tree is stable.
                        padding: safeArea.padding,
                        child: SizedBox(
                          width: totalWidth,
                          child: Stack(
                            children: [
                              Semantics(
                                role: SemanticsRole.tabBar,
                                explicitChildNodes: true,
                                child: Row(
                                  children: List.generate(items.length, (
                                    index,
                                  ) {
                                    return KeyedSubtree(
                                      key: _itemKeys[index],
                                      child: SizedBox(
                                        width: widths[index],
                                        child: _buildLineTabItem(
                                          context,
                                          index,
                                          nodes[index],
                                          showBottomIndicator: false,
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                              ),
                              _lineIndicator(
                                context,
                                selected: bounds(clampedIndex),
                                bounds: bounds,
                                child: Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: SeedSpacingX.globalGutter,
                                  ),
                                  color: colors.fg.neutral,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: widget.extendSafeAreaX
                        ? _listPadding.resolve(Directionality.of(context)) +
                              safeArea.padding
                        : _listPadding,
                    child: Stack(
                      children: [
                        Semantics(
                          role: SemanticsRole.tabBar,
                          explicitChildNodes: true,
                          child: Row(
                            key: _hugRowKey,
                            children: List.generate(items.length, (index) {
                              return KeyedSubtree(
                                key: _itemKeys[index],
                                child: _buildLineTabItem(
                                  context,
                                  index,
                                  nodes[index],
                                  showBottomIndicator: hugIndicator == null,
                                ),
                              );
                            }),
                          ),
                        ),
                        if (hugIndicator != null)
                          _lineIndicator(
                            context,
                            selected: hugIndicator,
                            bounds: _hugBounds,
                            child: IgnorePointer(
                              child: ColoredBox(color: colors.fg.neutral),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Rect? _hugBounds(int index) {
    final row = _hugRowKey.currentContext?.findRenderObject();
    final item = _itemKeys[index].currentContext?.findRenderObject();
    if (row is! RenderBox ||
        !row.hasSize ||
        item is! RenderBox ||
        !item.hasSize) {
      return null;
    }
    return Rect.fromLTWH(
      item.localToGlobal(Offset.zero, ancestor: row).dx,
      0,
      item.size.width,
      2,
    );
  }

  Widget _lineIndicator(
    BuildContext context, {
    required Rect selected,
    required Rect? Function(int) bounds,
    required Widget child,
  }) {
    Widget positioned(Rect rect) => Positioned(
      left: rect.left,
      width: rect.width,
      bottom: 0,
      height: 2,
      child: child,
    );
    if (MediaQuery.disableAnimationsOf(context) || !_lineMeasured) {
      return positioned(selected);
    }
    final scope = context.dependOnInheritedWidgetOfExactType<TabSwipeScope>();
    Widget indicator() {
      final progress = scope?.progress();
      if (progress != null &&
          progress.from >= 0 &&
          progress.to < widget.items.length) {
        final from = bounds(progress.from);
        final to = bounds(progress.to);
        if (from != null && to != null) {
          return positioned(Rect.lerp(from, to, progress.t)!);
        }
      }
      return AnimatedPositioned(
        duration: SeedDuration.d4,
        curve: SeedCurves.easing,
        left: selected.left,
        width: selected.width,
        bottom: 0,
        height: 2,
        child: child,
      );
    }

    if (scope == null) return indicator();
    return ListenableBuilder(
      listenable: scope.ticks,
      builder: (_, _) => indicator(),
    );
  }

  // CSS flex items keep their min-content width. Distribute the remaining
  // space equally, and scroll when the labels together exceed the viewport.
  List<double> _fillWidths(double available, List<Size> labels) {
    final minimums = [
      for (final label in labels) label.width + 2 * _lineTabPadding,
    ];
    var minimumTotal = 0.0;
    var largestMinimum = 0.0;
    for (final minimum in minimums) {
      minimumTotal += minimum;
      largestMinimum = math.max(largestMinimum, minimum);
    }
    if (minimumTotal >= available) return minimums;
    final equalShare = available / minimums.length;
    if (largestMinimum <= equalShare) {
      return List<double>.filled(minimums.length, equalShare);
    }

    final sorted = [...minimums]..sort();
    var remaining = available;
    // Reserve wider labels first. Once the largest remaining minimum fits,
    // every remaining tab can use the same share.
    var count = sorted.length;
    while (count > 1 && sorted[count - 1] > remaining / count) {
      remaining -= sorted[count - 1];
      count--;
    }
    final share = remaining / count;
    return [for (final minimum in minimums) math.max(minimum, share)];
  }

  void _activate(int index) {
    final item = widget.items[index];
    item.onTap?.call();
    widget.onTabSelected(index);
  }

  Widget _buildLineTabItem(
    BuildContext context,
    int index,
    FocusNode node, {
    bool showBottomIndicator = true,
  }) {
    final colors = context.seedColor;
    final item = widget.items[index];
    final bool isSelected = index == widget.selectedIndex;

    final textStyle = _lineTabLabelStyle(context, widget.size).copyWith(
      color: !item.enabled
          ? colors.fg.disabled
          : (isSelected ? colors.fg.neutral : colors.fg.neutralSubtle),
    );

    return SeedPressable(
      enabled: item.enabled,
      selected: isSelected,
      semanticsRole: SemanticsRole.tab,
      semanticButton: false,
      focusNode: node,
      focusRingInside: true,
      onTap: () => _activate(index),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            // The strip height budgets the vertical padding. Centering keeps
            // the label's space first when an AppBar fixes the strip height.
            padding: const EdgeInsets.symmetric(horizontal: _lineTabPadding),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SeedNotificationBadgePositioner(
                  attach: SeedNotificationBadgeAttach.text,
                  badge: SeedNotificationBadge(
                    count: item.notificationCount,
                    showDot: item.showNotificationDot,
                  ),
                  child:
                      !_lineMeasured || MediaQuery.disableAnimationsOf(context)
                      ? Text(item.label, style: textStyle)
                      : TweenAnimationBuilder<Color?>(
                          tween: ColorTween(
                            begin: textStyle.color,
                            end: textStyle.color,
                          ),
                          duration: SeedDuration.d4,
                          curve: SeedCurves.easing,
                          builder: (_, color, _) => Text(
                            item.label,
                            style: textStyle.copyWith(color: color),
                          ),
                        ),
                ),
              ],
            ),
          ),
          if (showBottomIndicator && isSelected)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 2,
              child: ColoredBox(color: colors.fg.neutral),
            ),
        ],
      ),
    );
  }

  Widget _buildChipTabs(BuildContext context, List<FocusNode> nodes) {
    final items = widget.items;
    if (items.isEmpty) {
      return SizedBox(height: widget.size._chipMinHeight);
    }
    final listPadding = _listPadding;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: widget.extendSafeAreaX
          ? listPadding.resolve(Directionality.of(context)) +
                _safeArea(context).padding
          : listPadding,
      child: Semantics(
        role: SemanticsRole.tabBar,
        explicitChildNodes: true,
        child: Row(
          children: List.generate(items.length, (index) {
            final item = items[index];
            final bool isLast = index == items.length - 1;
            // The key stays inside the gap padding so the reveal box is the
            // chip itself, as in React where the gap is not part of the tab.
            return Padding(
              key: ValueKey(_itemIds[index]),
              padding: EdgeInsetsDirectional.only(
                end: isLast ? 0 : SeedDimension.x2,
              ),
              child: KeyedSubtree(
                key: _itemKeys[index],
                child: _buildChipTabItem(
                  context,
                  index,
                  item,
                  index == widget.selectedIndex,
                  nodes[index],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _buildChipTabItem(
    BuildContext context,
    int index,
    SeedTabItem item,
    bool isSelected,
    FocusNode node,
  ) {
    final colors = context.seedColor;
    final typography = context.seedTypography;

    final count = item.notificationCount ?? 0;
    final showDot = item.showNotificationDot && count == 0;
    return Opacity(
      opacity: item.enabled ? 1.0 : 0.5,
      child: SeedPressable(
        enabled: item.enabled,
        selected: isSelected,
        semanticsRole: SemanticsRole.tab,
        semanticButton: false,
        focusNode: node,
        focusBorderRadius: SeedBorderRadius.full,
        onTap: () => _activate(index),
        builder: (context, isPressed) {
          final bool activePress = item.enabled && isPressed;
          Color bgColor;
          Color fgColor;
          Color? strokeColor;

          if (widget.variant == SeedTabsVariant.chipSolid) {
            if (isSelected) {
              bgColor = activePress
                  ? colors.bg.neutralSolidPressed
                  : colors.bg.neutralSolid;
              fgColor = colors.fg.onNeutralSolid;
            } else {
              bgColor = activePress
                  ? colors.bg.neutralWeakAlphaPressed
                  : colors.bg.neutralWeakAlpha;
              fgColor = colors.fg.neutral;
            }
          } else {
            // chipOutline (neutralOutline in official spec)
            if (isSelected) {
              bgColor = activePress
                  ? colors.bg.neutralSolidPressed
                  : colors.bg.neutralSolid;
              fgColor = colors.fg.onNeutralSolid;
              strokeColor = Colors.transparent;
            } else {
              bgColor = activePress
                  ? colors.bg.transparentPressed
                  : colors.bg.transparent;
              fgColor = colors.fg.neutral;
              strokeColor = colors.stroke.neutralWeak;
            }
          }

          final TextStyle textStyle = typography.t4Medium.copyWith(
            color: fgColor,
          );

          return AnimatedContainer(
            duration: SeedDuration.colorTransition,
            curve: SeedCurves.easing,
            constraints: BoxConstraints(
              minHeight: widget.size._chipMinHeight,
              minWidth: switch (widget.size) {
                SeedTabsSize.small => 44.0,
                SeedTabsSize.medium => 48.0,
                SeedTabsSize.large => 52.0,
              },
            ),
            padding: EdgeInsets.symmetric(
              horizontal: widget.size == SeedTabsSize.large ? 16.0 : 14.0,
            ),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: SeedBorderRadius.full,
              border: strokeColor != null
                  ? Border.all(
                      color: strokeColor,
                      width: _chipOutlineStrokeWidth,
                    )
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(item.label, style: textStyle),
                if (count > 0 || showDot) ...[
                  SizedBox(
                    width: showDot ? SeedDimension.x1_5 : SeedDimension.x1,
                  ),
                  SeedNotificationBadge(
                    count: item.notificationCount,
                    showDot: item.showNotificationDot,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
