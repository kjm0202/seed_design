import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';

import '../../foundations/motion/seed_motion.dart';
import '../layout/seed_safe_area_x.dart';
import 'seed_tabs.dart';

/// Flutter controller for a [SeedTabsView] selected index.
///
/// This is a lightweight index notifier, distinct from Material's
/// [TabController] and React's string-valued controlled `TabsRoot`.
class SeedTabsController extends ChangeNotifier {
  /// Creates an index controller starting at [initialIndex] (default zero).
  SeedTabsController({int initialIndex = 0}) : _index = initialIndex;
  int _index;

  /// Current zero-based selected tab index.
  int get index => _index;

  /// Updates [index] and notifies listeners only if it changed.
  ///
  /// The name preserves the Flutter controller API; it does not itself run a
  /// page animation. A subscribed [SeedTabsView] animates its content.
  void animateTo(int index) {
    if (index != _index) {
      _index = index;
      notifyListeners();
    }
  }
}

/// Tab headers with content, optional swipe carousel and measured dynamic height.
///
/// When carousel selection changes with focus inside the exiting panel, focus
/// returns to the header's keyboard entry point.
class SeedTabsView extends StatefulWidget {
  /// Creates a combined SEED tab header and content view.
  ///
  /// [items] and [children] must be nonempty and have equal lengths, and
  /// every effective tab value must be unique. React-style [value] controls
  /// selection by string, [defaultValue] initializes an unmanaged view, and
  /// [onValueChange] reports the selected string. [selectedIndex] and
  /// [onTabSelected] are Flutter index APIs; [controller] is a Flutter index
  /// notifier, and [initialIndex] is the index fallback (zero by default).
  /// [variant], [size], [fill], [showScrollFog], and [chipListPadding] configure
  /// the header. [carousel] enables swipeable pages; [swipeable] gates drag;
  /// [dynamicHeight] measures page height, starting from [height] if given.
  /// [keepAlive], [lazyMount], and [unmountOnExit] control page lifetime;
  /// [duration] controls programmatic transitions and [onSwipeStart],
  /// [onSwipeEnd], and [onSettle] report carousel interactions.
  /// [scrollToTopOnChange] optionally resets the selected page's controller
  /// from [contentScrollControllers] after a user tab change.
  /// [extendSafeAreaX] bleeds the header and content under the horizontal
  /// safe-area insets. An optional `key` preserves Flutter widget identity.
  const SeedTabsView({
    super.key,
    required this.items,
    required this.children,
    this.selectedIndex,
    this.value,
    this.defaultValue,
    this.onValueChange,
    this.initialIndex = 0,
    this.onTabSelected,
    this.controller,
    this.variant = SeedTabsVariant.line,
    this.tone = SeedTabsTone.layer,
    this.size,
    this.fill = true,
    this.orientation = Axis.horizontal,
    this.showScrollFog = false,
    this.scrollAlign,
    this.chipListPadding,
    this.carousel = false,
    this.swipeable = true,
    this.dynamicHeight = false,
    this.height,
    bool? keepAlive,
    this.lazyMount = false,
    this.unmountOnExit = false,
    this.duration = SeedDuration.d4,
    this.onSwipeStart,
    this.onSwipeEnd,
    this.onSettle,
    this.scrollToTopOnChange = false,
    this.contentScrollControllers = const [],
    this.extendSafeAreaX = false,
  }) : keepAlive = (keepAlive ?? true) && !unmountOnExit,
       assert(value == null || selectedIndex == null);

  /// Header items; must align one to one with [children].
  final List<SeedTabItem> items;

  /// Page content in the same order as [items].
  final List<Widget> children;

  /// Flutter-controlled selected index; mutually exclusive with [value].
  final int? selectedIndex;

  /// [value] controls selection by React-style tab ID; [defaultValue] supplies
  /// the initial ID of an uncontrolled view. IDs come from [SeedTabItem.value]
  /// or the zero-based index formatted as a string.
  final String? value, defaultValue;

  /// Reports a requested React-style tab ID after header selection or swiping.
  final ValueChanged<String>? onValueChange;
  String _valueAt(int index) => items[index].value ?? '$index';

  /// Initial zero-based selection when no value/controller is supplied.
  final int initialIndex;

  /// Flutter callback for a requested zero-based tab index.
  final ValueChanged<int>? onTabSelected;

  /// Optional external index notifier, listened to but not disposed by the view.
  final SeedTabsController? controller;

  /// Tab header style, line by default.
  final SeedTabsVariant variant;

  /// Background of the line tab strip. Chip tabs keep their own styling.
  final SeedTabsTone tone;

  /// Optional tab header size; follows [variant] when null.
  final SeedTabsSize? size;

  /// Arrow-key navigation axis for the header, horizontal by default.
  /// [Axis.vertical] uses Up and Down while keeping the header and swipes horizontal.
  final Axis orientation;

  /// Whether to fade chip-tab scroll edges, false by default.
  final bool showScrollFog;

  /// Forwarded to [SeedTabs.scrollAlign]. Null keeps the 16dp reveal margin.
  final SeedTabsScrollAlign? scrollAlign;

  /// Optional inset for the chip tab strip. Null preserves [SeedTabs]' default
  /// inset; this value is forwarded directly to the tab header.
  final EdgeInsetsGeometry? chipListPadding;

  /// [fill] stretches tab labels across the header (default true).
  /// [carousel] enables page transitions (default false); [swipeable] enables
  /// drag gestures within that carousel. Flutter keeps the original default
  /// of true. Pass false for the React and Lynx default. [dynamicHeight]
  /// animates measured page heights (default false). [keepAlive] preserves
  /// inactive page state (default true unless [unmountOnExit] is true).
  /// Retained inactive non-carousel pages take no layout space and have their
  /// tickers muted.
  /// [lazyMount] defers unvisited content creation (default false) and
  /// [unmountOnExit] removes content after leaving a tab (default false).
  final bool fill,
      carousel,
      swipeable,
      dynamicHeight,
      keepAlive,
      lazyMount,
      unmountOnExit;

  /// Fixed carousel height, or its initial height when [dynamicHeight] is true.
  final double? height;

  /// Duration of programmatic page animations; defaults to [SeedDuration.d4].
  /// A zero or negative duration moves directly to the target page.
  final Duration duration;

  /// [onSwipeStart] runs when the carousel recognizes a page drag.
  /// [onSwipeEnd] runs on release or cancellation of that drag, before any
  /// remaining scroll motion settles.
  final VoidCallback? onSwipeStart, onSwipeEnd;

  /// Reports the zero-based page index when a swipe settles.
  final ValueChanged<int>? onSettle;

  /// Scrolls the destination content to offset zero after a user selection.
  /// In controlled mode, this waits for the parent to accept the selection.
  final bool scrollToTopOnChange;

  /// Per-page scroll controllers used by [scrollToTopOnChange]; entries may
  /// be null and the list may be shorter than [items].
  final List<ScrollController?> contentScrollControllers;

  /// Extends the view edge to edge under the horizontal safe-area insets,
  /// like React `Tabs`/`ChipTabs` `extendSafeAreaX` (React 3.1.0+). Defaults
  /// to false, which keeps the existing layout.
  ///
  /// The header behaves as [SeedTabs.extendSafeAreaX]. The content area also
  /// widens by the physical left and right insets, so a [carousel] swipes
  /// across the full width, and each page is padded by the same insets so
  /// its content stays inside the safe area, as React pads `TabsContent`.
  final bool extendSafeAreaX;
  @override
  /// Creates the tab-header and page-transition state.
  State<SeedTabsView> createState() => _SeedTabsViewState();
}

/// Convenience chip variant of [SeedTabsView].
///
/// Defaults to solid chip headers and non-filling layout, while retaining all
/// index/string selection, carousel, lifecycle, and callback options.
class SeedChipTabsView extends SeedTabsView {
  /// Creates a chip tab view with [variant] defaulting to chip-solid.
  ///
  /// Inherits [SeedTabsView] parameters including React-style `value`,
  /// `defaultValue`, `onValueChange`, Flutter controller/index options,
  /// carousel behavior, dynamic height, scroll state, and mount policy.
  /// [fill] defaults to false, unlike [SeedTabsView]. The optional `key`
  /// preserves Flutter widget identity.
  const SeedChipTabsView({
    super.key,
    required super.items,
    required super.children,
    super.selectedIndex,
    super.value,
    super.defaultValue,
    super.onValueChange,
    super.initialIndex,
    super.onTabSelected,
    super.controller,
    super.variant = SeedTabsVariant.chipSolid,
    super.size,
    super.fill = false,
    super.orientation,
    super.scrollAlign,
    super.chipListPadding,
    super.carousel,
    super.swipeable,
    super.dynamicHeight,
    super.height,
    super.keepAlive,
    super.lazyMount,
    super.unmountOnExit,
    super.duration,
    super.onSwipeStart,
    super.onSwipeEnd,
    super.onSettle,
    super.scrollToTopOnChange,
    super.contentScrollControllers,
    super.extendSafeAreaX,
  });
}

class _SeedTabsViewState extends State<SeedTabsView> {
  late List<String> _itemValues;
  late Map<String, int> _itemIndices;

  int _indexOf(String value) =>
      _itemIndices[value] ??
      (throw ArgumentError.value(value, 'value', 'Unknown tab value'));

  int? get _controlledIndex =>
      widget.value == null ? widget.selectedIndex : _indexOf(widget.value!);

  late int _index =
      (_controlledIndex ??
              widget.controller?.index ??
              (widget.defaultValue == null
                  ? widget.initialIndex
                  : _indexOf(widget.defaultValue!)))
          .clamp(0, widget.items.length - 1);
  // The selected panel remains visible even when its trigger is disabled.
  // Other disabled panels stay out of the swipe sequence.
  List<int> _carouselIndices() => [
    for (var i = 0; i < widget.items.length; i++)
      if (i == _index || widget.items[i].enabled) i,
  ];
  late List<int> _pageItems = _carouselIndices();
  late Map<String, int> _pageIndices = _indexPages(_pageItems);

  Map<String, int> _indexPages(List<int> items) => {
    for (var page = 0; page < items.length; page++)
      _itemValues[items[page]]: page,
  };

  late final PageController _pages = PageController(
    initialPage: _pageIndices[_itemValues[_index]]!,
    keepPage:
        false, // The selected tab, not a saved page offset, owns position.
  );
  final Set<String> _visited = {};
  final Map<String, double> _heights = {};
  final FocusNode _headerFocus = FocusNode();
  final FocusNode _carouselFocus = FocusNode();
  double? _lastViewportHeight;
  bool _heightAnimationReady = false;
  bool _heightInitializationScheduled = false;
  bool _focusTransferScheduled = false;
  bool _swiping = false, _syncingController = false;
  bool _animating = false;
  int _animationId = 0;
  final Set<int> _swipePointers = {};
  bool _swipeGestureActive = false;
  String? _reportedSwipeValue;
  bool _swipeSelectionOverridden = false;
  String? _requestedScrollValue;
  String? _scrollResetValue;
  ({int from, int to, double t})? _swipeProgress() {
    if (!_swiping || _animating || !_pages.hasClients || _pageItems.isEmpty) {
      return null;
    }
    final page = _pages.page!.clamp(0.0, (_pageItems.length - 1).toDouble());
    return (
      from: _pageItems[page.floor()],
      to: _pageItems[page.ceil()],
      t: page - page.floor(),
    );
  }

  @override
  void initState() {
    super.initState();
    _indexItems();
    _visited.add(_itemValues[_index]);
    widget.controller?.addListener(_controllerChanged);
  }

  void _indexItems() {
    assert(
      widget.items.isNotEmpty && widget.items.length == widget.children.length,
    );
    _itemValues = List.generate(widget.items.length, widget._valueAt);
    _itemIndices = {
      for (var i = 0; i < _itemValues.length; i++) _itemValues[i]: i,
    };
    assert(
      _itemIndices.length == _itemValues.length,
      'Tab values must be unique',
    );
  }

  @override
  void didUpdateWidget(SeedTabsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_controllerChanged);
      widget.controller?.addListener(_controllerChanged);
    }
    final oldValues = _itemValues;
    final oldValue = oldValues[_index];
    _indexItems();
    _visited.removeWhere((value) => !_itemIndices.containsKey(value));
    _heights.removeWhere((value, _) => !_itemIndices.containsKey(value));
    final next =
        (_controlledIndex ??
                widget.controller?.index ??
                _itemIndices[oldValue] ??
                _index)
            .clamp(0, widget.items.length - 1);
    final nextValue = _itemValues[next];
    final selectionChanged = next != _index;
    final releasedControl =
        _controlledIndex == null &&
        (oldWidget.value != null || oldWidget.selectedIndex != null);
    _select(next, oldValue: oldValue);
    if (nextValue != oldValue || releasedControl) {
      if (nextValue == _requestedScrollValue && !releasedControl) {
        _scheduleScrollReset(nextValue);
      }
      _requestedScrollValue = null;
      if (_swiping && (releasedControl || nextValue != _reportedSwipeValue)) {
        // A parent update takes precedence over the rest of this swipe.
        _swipeSelectionOverridden = true;
      }
    }
    if (!widget.carousel) {
      _swiping = false;
      _swipeSelectionOverridden = false;
    }
    final remapped = _updatePageItems(
      orderChanged:
          !listEquals(oldValues, _itemValues) ||
          oldWidget.carousel != widget.carousel,
    );
    if (!remapped && selectionChanged && !_swiping) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && next == _index) _animate(next);
      });
    }
  }

  bool _updatePageItems({bool orderChanged = false}) {
    final pageItems = _carouselIndices();
    if (!orderChanged && listEquals(_pageItems, pageItems)) return false;
    _pageItems = pageItems;
    _pageIndices = _indexPages(pageItems);
    final id = ++_animationId;
    _animating = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || id != _animationId) return;
      if (_pages.hasClients) {
        _pages.jumpToPage(_pageIndices[_itemValues[_index]]!);
      }
      _animating = false;
    });
    return true;
  }

  void _controllerChanged() {
    if (_syncingController || !mounted || _controlledIndex != null) {
      return;
    }
    final next = widget.controller!.index.clamp(0, widget.items.length - 1);
    if (next != _index) {
      setState(() => _select(next));
      if (!_updatePageItems()) _animate(next);
    }
  }

  void _recordHeight(String value, double height) {
    if (!mounted ||
        !widget.dynamicHeight ||
        !_itemIndices.containsKey(value) ||
        _heights[value] == height) {
      return;
    }
    setState(() => _heights[value] = height);
    if (value == _itemValues[_index] &&
        !_heightAnimationReady &&
        !_heightInitializationScheduled) {
      _heightInitializationScheduled = true;
      // Lay out the first real height without animating from the fallback.
      // Enable transitions only after that layout has reached the screen.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _heightAnimationReady = true);
      });
    }
  }

  Future<void> _animate(int index) async {
    if (!mounted ||
        !_pages.hasClients ||
        index < 0 ||
        index >= _itemValues.length) {
      return;
    }
    final page = _pageIndices[_itemValues[index]];
    final currentPage = _pages.page;
    if (page == null ||
        (!_animating &&
            currentPage != null &&
            (currentPage - page).abs() < .001)) {
      return;
    }
    final animationId = ++_animationId;
    _animating = true;
    final reduce = MediaQuery.disableAnimationsOf(context);
    try {
      if (widget.duration <= Duration.zero) {
        _pages.jumpToPage(page);
        return;
      }
      await _pages.animateToPage(
        page,
        duration: reduce ? const Duration(milliseconds: 1) : widget.duration,
        curve: SeedCurves.easing,
      );
    } finally {
      if (animationId == _animationId) _animating = false;
    }
  }

  void _select(int index, {String? oldValue}) {
    final previous = oldValue ?? _itemValues[_index];
    _index = index;
    final value = _itemValues[index];
    _visited.add(value);
    if (value != previous) _scrollResetValue = null;
    if (!widget.carousel ||
        value == previous ||
        !_carouselFocus.hasFocus ||
        _focusTransferScheduled) {
      return;
    }
    _focusTransferScheduled = true;
    final panelFocus = FocusManager.instance.primaryFocus;
    final panelScope = panelFocus?.enclosingScope;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusTransferScheduled = false;
      if (!widget.carousel || _itemValues[_index] == previous) return;
      // Exclusion can return focus to a scope. Removing the panel can detach
      // its primary node before the focus manager assigns a replacement.
      final focused = FocusManager.instance.primaryFocus;
      if (focused == null ||
          focused == panelFocus ||
          focused == panelScope ||
          focused == _carouselFocus.enclosingScope) {
        // SeedTabs's roving traversal exposes the selected enabled header,
        // or the first enabled header when the selection is disabled.
        _headerFocus.traversalDescendants.firstOrNull?.requestFocus();
      }
    });
  }

  void _changed(int index, {bool fromPage = false}) {
    if (index == _index || !widget.items[index].enabled) return;
    final value = _itemValues[index];
    final controlled = _controlledIndex != null;
    if (controlled && widget.scrollToTopOnChange) _requestedScrollValue = value;
    widget.onTabSelected?.call(index);
    widget.onValueChange?.call(value);
    if (controlled) {
      if (fromPage && !_swiping) _reconcileSwipePage();
      return;
    }
    setState(() => _select(index));
    _syncingController = true;
    widget.controller?.animateTo(index);
    _syncingController = false;
    if (!_updatePageItems() && !fromPage) _animate(index);
    if (widget.scrollToTopOnChange) _scheduleScrollReset(value);
  }

  void _scheduleScrollReset(String value) {
    _scrollResetValue = value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _scrollResetValue != value) return;
      if (!widget.scrollToTopOnChange ||
          _itemValues[_index] != value ||
          _index >= widget.contentScrollControllers.length) {
        _scrollResetValue = null;
        return;
      }
      final scroll = widget.contentScrollControllers[_index];
      if (scroll == null || scroll.hasClients) {
        _scrollResetValue = null;
        scroll?.jumpTo(0);
      }
    });
  }

  void _reconcileSwipePage() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // The parent may accept a proposal, change selection, or release
      // control before this runs. The resolved selection owns the page.
      if (mounted && !_animating && !_swiping) _animate(_index);
    });
  }

  void _addSwipePointer(PointerEvent event) =>
      _swipePointers.add(event.pointer);

  void _removeSwipePointer(PointerEvent event) {
    if (_swipePointers.remove(event.pointer) &&
        _swipePointers.isEmpty &&
        _swipeGestureActive &&
        mounted) {
      _swipeGestureActive = false;
      widget.onSwipeEnd?.call();
    }
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_controllerChanged);
    _headerFocus.dispose();
    _carouselFocus.dispose();
    _pages.dispose();
    super.dispose();
  }

  // unmountOnExit only removes a panel once it has been selected.
  bool _mountPanel(int index) {
    if (index == _index) return true;
    return _visited.contains(_itemValues[index])
        ? !widget.unmountOnExit
        : !widget.lazyMount;
  }

  bool get _eagerPages =>
      !widget.lazyMount && (widget.keepAlive || widget.unmountOnExit);

  // React pads each TabsContent by the insets the extended root bleeds into.
  // The Padding is always present, at zero insets when extendSafeAreaX is
  // false, so neither rotating the device nor toggling the flag changes the
  // tree and resets page state (React's flag is only a CSS variant).
  Widget _pad(Widget child, SeedSafeAreaX insets) =>
      Padding(padding: insets.padding, child: child);

  @override
  Widget build(BuildContext context) {
    final insets = SeedSafeAreaX.resolve(context, widget.extendSafeAreaX);
    Widget body;
    if (!widget.carousel) {
      body = widget.keepAlive || widget.unmountOnExit
          ? Stack(
              children: [
                for (var i = 0; i < widget.children.length; i++)
                  if (_mountPanel(i))
                    KeyedSubtree(
                      key: ValueKey<String>(_itemValues[i]),
                      // Portaled content also reads the panel's visibility.
                      child: Visibility(
                        visible: i == _index,
                        maintainState: true,
                        child: _pad(widget.children[i], insets),
                      ),
                    )
                  else
                    SizedBox.shrink(key: ValueKey<String>(_itemValues[i])),
              ],
            )
          : KeyedSubtree(
              key: ValueKey<String>(_itemValues[_index]),
              child: _pad(widget.children[_index], insets),
            );
    } else {
      body = LayoutBuilder(
        builder: (context, constraints) {
          final selectedValue = _itemValues[_index];
          final pageIndices = _pageIndices;
          final height = widget.dynamicHeight
              ? (_heights[selectedValue] ??
                    _lastViewportHeight ??
                    widget.height ??
                    300)
              : widget.height ??
                    (constraints.hasBoundedHeight
                        ? constraints.maxHeight
                        : 300);
          _lastViewportHeight = height;
          return AnimatedContainer(
            duration:
                MediaQuery.disableAnimationsOf(context) ||
                    widget.duration <= Duration.zero ||
                    (widget.dynamicHeight && !_heightAnimationReady)
                ? Duration.zero
                : widget.duration,
            alignment: Alignment.topCenter,
            height: height,
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification.depth != 0 ||
                    notification.metrics.axis != Axis.horizontal) {
                  return false;
                }
                final userScroll =
                    (notification is ScrollStartNotification &&
                        notification.dragDetails != null) ||
                    (notification is UserScrollNotification &&
                        notification.direction != ScrollDirection.idle);
                if (userScroll && !_swiping && _swipePointers.isNotEmpty) {
                  // A user drag takes over from an unfinished tab animation.
                  _animationId++;
                  _animating = false;
                  _swiping = true;
                  _reportedSwipeValue = null;
                  _swipeSelectionOverridden = false;
                  if (!_swipeGestureActive) {
                    _swipeGestureActive = true;
                    widget.onSwipeStart?.call();
                  }
                }
                if (notification is ScrollEndNotification) {
                  if (_swiping) {
                    final page = _pages.page!.round();
                    if (_reportedSwipeValue == null &&
                        !_swipeSelectionOverridden &&
                        !_animating &&
                        page >= 0 &&
                        page < _pageItems.length) {
                      _changed(_pageItems[page], fromPage: true);
                    }
                    _swiping = false;
                    _swipeSelectionOverridden = false;
                    _reconcileSwipePage();
                  }
                  final selectedValue = _itemValues[_index];
                  final selectedPage = _pageIndices[selectedValue]!;
                  if ((_pages.page! - selectedPage).abs() < .001) {
                    if (_scrollResetValue == selectedValue) {
                      _scheduleScrollReset(selectedValue);
                    }
                    widget.onSettle?.call(_index);
                  }
                }
                return false;
              },
              child: PageView.builder(
                controller: _pages,
                // Embla accepts both MouseEvent and TouchEvent drags. Flutter
                // ScrollBehavior excludes desktop mouse by default; enable it
                // for this carousel without changing global scroll behavior.
                scrollBehavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: {
                    ...ScrollConfiguration.of(context).dragDevices,
                    PointerDeviceKind.mouse,
                  },
                ),
                // React eagerly mounts every non-lazy panel. PageView's
                // default zero cache otherwise defers offscreen children.
                allowImplicitScrolling: _eagerPages,
                scrollCacheExtent: ScrollCacheExtent.viewport(
                  _eagerPages ? _pageItems.length.toDouble() : 0,
                ),
                physics: widget.swipeable
                    ? const PageScrollPhysics()
                    : const NeverScrollableScrollPhysics(),
                itemCount: _pageItems.length,
                findChildIndexCallback: (key) =>
                    key is ValueKey<String> ? pageIndices[key.value] : null,
                onPageChanged: (page) {
                  // Passing intermediate pages is not a new tab selection.
                  if (!_animating &&
                      !_swipeSelectionOverridden &&
                      page >= 0 &&
                      page < _pageItems.length) {
                    if (_swiping) {
                      _reportedSwipeValue = _itemValues[_pageItems[page]];
                    }
                    _changed(_pageItems[page], fromPage: true);
                  }
                },
                itemBuilder: (context, page) {
                  final index = _pageItems[page];
                  final value = _itemValues[index];
                  final selected = index == _index;
                  Widget child = widget.children[index];
                  final mounted = _mountPanel(index);
                  if (!mounted) {
                    child = const SizedBox.shrink();
                  } else {
                    child = _pad(child, insets);
                  }
                  final measureHeight = widget.dynamicHeight && mounted;
                  child = OverflowBox(
                    minHeight: measureHeight ? 0 : null,
                    maxHeight: measureHeight ? double.infinity : null,
                    alignment: Alignment.topCenter,
                    child: _SeedPageMeasurer(
                      onHeight: measureHeight
                          ? (height) => _recordHeight(value, height)
                          : null,
                      child: child,
                    ),
                  );
                  return _SeedKeptAliveTabPage(
                    key: ValueKey<String>(value),
                    keepAlive: widget.keepAlive,
                    child: ExcludeFocus(
                      excluding: !selected,
                      child: ExcludeSemantics(
                        excluding: !selected,
                        child: child,
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      );
      body = Focus(
        focusNode: _carouselFocus,
        canRequestFocus: false,
        includeSemantics: false,
        child: Listener(
          onPointerDown: _addSwipePointer,
          onPointerPanZoomStart: _addSwipePointer,
          onPointerUp: _removeSwipePointer,
          onPointerCancel: _removeSwipePointer,
          onPointerPanZoomEnd: _removeSwipePointer,
          child: body,
        ),
      );
    }
    body = Semantics(
      role: SemanticsRole.tabPanel,
      label: widget.items[_index].label,
      explicitChildNodes: true,
      container: true,
      child: body,
    );
    // The header bleeds itself; the content bleeds here, so together they
    // match React's single root bleed. The bleed stays at zero insets when
    // the flag is false, so toggling it keeps the PageView, its page and the
    // pages' state mounted.
    body = SeedSafeAreaXBleed(insets: insets, child: body);
    final header = SeedTabs(
      items: widget.items,
      selectedIndex: _index,
      onTabSelected: _changed,
      variant: widget.variant,
      size: widget.size,
      tone: widget.tone,
      fill: widget.fill,
      orientation: widget.orientation,
      showScrollFog: widget.showScrollFog,
      scrollAlign: widget.scrollAlign,
      chipListPadding: widget.chipListPadding,
      extendSafeAreaX: widget.extendSafeAreaX,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Focus(
          focusNode: _headerFocus,
          canRequestFocus: false,
          includeSemantics: false,
          child: TabSwipeScope(
            ticks: _pages,
            progress: _swipeProgress,
            // Short chip lists shrink to their contents. Keep the strip at
            // inline-start without stretching the panel or an unbounded view.
            child: widget.variant == SeedTabsVariant.line
                ? header
                : Align(
                    alignment: AlignmentDirectional.centerStart,
                    heightFactor: 1,
                    child: header,
                  ),
          ),
        ),
        if (widget.carousel)
          Flexible(
            // Keep the same viewport subtree when the height policy changes.
            flex: !widget.dynamicHeight && widget.height == null ? 1 : 0,
            child: body,
          )
        else
          body,
      ],
    );
  }
}

class _SeedKeptAliveTabPage extends StatefulWidget {
  const _SeedKeptAliveTabPage({
    super.key,
    required this.keepAlive,
    required this.child,
  });
  final bool keepAlive;
  final Widget child;
  @override
  State<_SeedKeptAliveTabPage> createState() => _SeedKeptAliveTabPageState();
}

class _SeedKeptAliveTabPageState extends State<_SeedKeptAliveTabPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => widget.keepAlive;
  @override
  void didUpdateWidget(_SeedKeptAliveTabPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.keepAlive != widget.keepAlive) updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

/// Stops a carousel's horizontal recognizer while allowing nested scrollables to win.
class SeedCarouselPreventDrag extends StatelessWidget {
  /// Wraps [child] to claim horizontal drags before the outer carousel.
  ///
  /// Useful around nested interactive surfaces such as horizontal carousels.
  /// The wrapper retains the child's vertical and other gesture interactions.
  /// An optional `key` preserves Flutter widget identity.
  const SeedCarouselPreventDrag({super.key, required this.child});

  /// Interactive content whose horizontal drags must not switch tabs.
  final Widget child;
  @override
  /// Wraps [child] in a horizontal-drag gesture recognizer.
  Widget build(BuildContext context) => GestureDetector(
    onHorizontalDragStart: (_) {},
    onHorizontalDragUpdate: (_) {},
    onHorizontalDragEnd: (_) {},
    child: child,
  );
}

class _SeedPageMeasurer extends SingleChildRenderObjectWidget {
  const _SeedPageMeasurer({required this.onHeight, required super.child});
  final ValueChanged<double>? onHeight;
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _SeedPageMeasureRender(onHeight);
  @override
  void updateRenderObject(
    BuildContext context,
    _SeedPageMeasureRender renderObject,
  ) {
    renderObject.onHeight = onHeight;
  }
}

class _SeedPageMeasureRender extends RenderProxyBox {
  _SeedPageMeasureRender(this._onHeight);
  ValueChanged<double>? _onHeight;
  set onHeight(ValueChanged<double>? callback) {
    if ((_onHeight == null) != (callback == null)) {
      _height = null;
      markNeedsLayout();
    }
    _onHeight = callback;
  }

  double? _height;
  @override
  void performLayout() {
    super.performLayout();
    if (_onHeight != null && _height != size.height) {
      _height = size.height;
      final value = size.height;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (attached && _height == value) _onHeight?.call(value);
      });
    }
  }
}

/// A pinned tab list for CustomScrollView/NestedScrollView's sliver headers.
class SeedStickyTabsHeader extends StatelessWidget {
  /// Creates a sliver header containing [child] at a fixed [height].
  ///
  /// [height] defaults to 44 logical pixels. [floating] defaults to false,
  /// and [pinned] defaults to true so the header stays visible on scroll.
  /// An optional `key` preserves Flutter widget identity.
  const SeedStickyTabsHeader({
    super.key,
    required this.child,
    this.height = 44,
    this.floating = false,
    this.pinned = true,
  });

  /// Tab strip or other widget displayed in the sliver header.
  final Widget child;

  /// Fixed minimum and maximum header extent; defaults to 44.
  final double height;

  /// [floating] lets the header reappear as scrolling reverses (default false);
  /// [pinned] keeps it attached to the viewport top (default true).
  final bool floating, pinned;
  @override
  /// Builds a [SliverPersistentHeader] with the configured scroll behavior.
  Widget build(BuildContext context) => SliverPersistentHeader(
    floating: floating,
    pinned: pinned,
    delegate: _SeedTabHeaderDelegate(child, height),
  );
}

class _SeedTabHeaderDelegate extends SliverPersistentHeaderDelegate {
  _SeedTabHeaderDelegate(this.child, this.height);
  final Widget child;
  final double height;
  @override
  double get maxExtent => height;
  @override
  double get minExtent => height;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => SizedBox.expand(child: child);
  @override
  bool shouldRebuild(_SeedTabHeaderDelegate oldDelegate) =>
      height != oldDelegate.height || child != oldDelegate.child;
}
