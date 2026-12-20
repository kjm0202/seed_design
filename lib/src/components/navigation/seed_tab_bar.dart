// The SDK AppBar is still used by apps migrating to material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter show AppBar;
import 'package:material_ui/material_ui.dart';

import 'seed_tabs.dart';

/// SEED tab headers connected to a Material TabController and TabBarView.
///
/// Uses [DefaultTabController] when [controller] is omitted. Both header taps
/// and content swipes update the same controller. Use `SeedTabsView` when the
/// content should be managed by SEED instead.
class SeedTabBar extends StatefulWidget implements PreferredSizeWidget {
  /// Adapts [items] to a Material [TabController] and a sibling TabBarView.
  ///
  /// Uses the ambient [DefaultTabController] if [controller] is null; its
  /// length must match [items]. [onTabSelected] reports tapped indices.
  /// [variant], [size], [fill], [showScrollFog], and [chipListPadding] configure
  /// the SEED tab strip without taking ownership of the controller.
  /// [extendSafeAreaX] is forwarded to [SeedTabs.extendSafeAreaX].
  /// An optional `key` preserves Flutter widget identity.
  const SeedTabBar({
    super.key,
    required this.items,
    this.controller,
    this.onTabSelected,
    this.variant = SeedTabsVariant.line,
    this.tone = SeedTabsTone.layer,
    this.size,
    this.fill = true,
    this.showScrollFog = false,
    this.scrollAlign,
    this.chipListPadding,
    this.extendSafeAreaX = false,
  });

  /// Tab labels, values, enabled states, and badges.
  final List<SeedTabItem> items;

  /// Material tab selection owner; otherwise uses [DefaultTabController].
  final TabController? controller;

  /// Called with the zero-based index after a header tap.
  final ValueChanged<int>? onTabSelected;

  /// Header appearance; defaults to [SeedTabsVariant.line].
  final SeedTabsVariant variant;

  /// Background of the line tab strip. Chip tabs keep their own styling.
  final SeedTabsTone tone;

  /// Header height; defaults to small for line and medium for chip tabs.
  final SeedTabsSize? size;

  /// Whether headers fill the available extent; defaults to true.
  final bool fill;

  /// Adds fading edges to the chip header for [SeedTabsVariant.chipSolid] and
  /// [SeedTabsVariant.chipOutline]. Defaults to false.
  final bool showScrollFog;

  /// Forwarded to [SeedTabs.scrollAlign]. Null keeps the 16dp reveal margin.
  final SeedTabsScrollAlign? scrollAlign;

  /// Optional chip-strip inset; otherwise uses the standard 16-pixel inset.
  final EdgeInsetsGeometry? chipListPadding;

  /// Bleeds the strip under the horizontal safe-area insets; see
  /// [SeedTabs.extendSafeAreaX]. Defaults to false. The sibling TabBarView
  /// belongs to the caller, so pad its pages for the insets separately.
  final bool extendSafeAreaX;

  @override
  /// Base height for the selected SEED tab size.
  ///
  /// Use [withPreferredSize] to include inherited text scaling and typography
  /// when reserving space for a tab strip in an app bar. When a line tab bar is
  /// passed directly to Material's [AppBar.bottom], it fits within this height.
  Size get preferredSize => Size.fromHeight(_effectiveSize.height);

  SeedTabsSize get _effectiveSize =>
      size ??
      (variant == SeedTabsVariant.line
          ? SeedTabsSize.small
          : SeedTabsSize.medium);

  /// Resolves the preferred size before an app bar lays out its bottom widget.
  ///
  /// Call this while building the app bar with its inherited theme and text
  /// scaling. Line tabs can grow beyond [preferredSize] to fit their labels.
  /// Chip tabs also account for inline badges and [chipListPadding].
  /// Pass the result to the app bar's `bottom`.
  PreferredSizeWidget withPreferredSize(BuildContext context) {
    final naturalHeight = variant == SeedTabsVariant.line
        ? seedLineTabsMetrics(
            context,
            items: items,
            size: _effectiveSize,
          ).height
        : seedChipTabsHeight(
            context,
            items: items,
            size: _effectiveSize,
            variant: variant,
            padding: chipListPadding,
          );
    final base = preferredSize;
    return PreferredSize(
      preferredSize: naturalHeight > base.height
          ? Size.fromHeight(naturalHeight)
          : base,
      child: this,
    );
  }

  @override
  /// Creates state that subscribes to the effective [TabController].
  State<SeedTabBar> createState() => _SeedTabBarState();
}

class _SeedTabBarState extends State<SeedTabBar> {
  TabController? _controller;
  void _changed() {
    if (mounted) setState(() {});
  }

  void _attach() {
    final next = widget.controller ?? DefaultTabController.maybeOf(context);
    if (next == null) {
      throw FlutterError(
        'SeedTabBar requires a controller or a DefaultTabController ancestor.',
      );
    }
    if (next.length != widget.items.length) {
      throw FlutterError(
        'SeedTabBar items and TabController.length must match.',
      );
    }
    if (next == _controller) return;
    _controller?.removeListener(_changed);
    _controller = next..addListener(_changed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attach();
  }

  @override
  void didUpdateWidget(SeedTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _attach();
  }

  @override
  void dispose() {
    _controller?.removeListener(_changed);
    super.dispose();
  }

  ({int from, int to, double t})? _swipeProgress() {
    final controller = _controller!;
    final page = controller.animation!.value;
    if (controller.indexIsChanging || page == controller.index) return null;
    return (from: page.floor(), to: page.ceil(), t: page - page.floor());
  }

  @override
  Widget build(BuildContext context) {
    final tabs = TabSwipeScope(
      ticks: _controller!.animation!,
      progress: _swipeProgress,
      child: SeedTabs(
        items: widget.items,
        selectedIndex: _controller!.index,
        onTabSelected: (index) {
          _controller!.animateTo(index);
          widget.onTabSelected?.call(index);
        },
        variant: widget.variant,
        size: widget.size,
        tone: widget.tone,
        fill: widget.fill,
        showScrollFog: widget.showScrollFog,
        scrollAlign: widget.scrollAlign,
        chipListPadding: widget.chipListPadding,
        extendSafeAreaX: widget.extendSafeAreaX,
      ),
    );
    if (widget.variant != SeedTabsVariant.line) return tabs;

    // AppBar reserves the bottom's preferred height before layout, but lays out
    // the bottom at its natural height and gives the remainder to the toolbar.
    final appBar = context.findAncestorWidgetOfExactType<AppBar>();
    final sdkAppBar = context.findAncestorWidgetOfExactType<flutter.AppBar>();
    if (!identical(appBar?.bottom, widget) &&
        !identical(sdkAppBar?.bottom, widget)) {
      return tabs;
    }
    return ClipRect(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: widget.preferredSize.height),
        child: tabs,
      ),
    );
  }
}
