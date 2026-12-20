import 'dart:async';
import 'dart:ui' show SemanticsRole;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderProxyBox, ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'spa_types.dart';
import 'alert_dialog_step.dart';
import 'list_item_native_alert_stub.dart'
    if (dart.library.js_interop) 'list_item_native_alert_web.dart'
    as browser_alert;

/// Allows a widget test to observe the browser alert without opening a browser.
/// Production web calls window.alert directly; native Flutter keeps a modal.
@visibleForTesting
void Function(String)? debugListItemNativeAlert;

/// The navigation, tab, and list examples from stackflow-spa.
Widget? buildNavigationPage(
  String activity,
  BuildContext context, {
  required SpaNavigate navigate,
  required VoidCallback goBack,
  Object? arguments,
}) {
  if (activity == 'ActivityChipTabsSwipeDisabled') {
    return const _ChipTabsSwipeDemo();
  }
  const names = {
    'ActivityTabs',
    'ActivityAnimatedTabs',
    'ActivitySwipeableTabs',
    'ActivityTabsAutoHeightLazy',
    'ActivityChipTabsScrollFog',
    'ActivityPagination',
    'ActivitySideNavigation',
    'ActivityListItem',
    'ActivityListImageFrame',
    'ActivityListButtonItem',
    'ActivityListLinkItem',
    'ActivityListSwitchItem',
    'ActivityListCheckItem',
    'ActivityListRadioItem',
  };
  if (!names.contains(activity)) return null;
  return _NavigationPage(
    key: ValueKey(activity),
    activity: activity,
    navigate: navigate,
  );
}

class _ChipTabsSwipeDemo extends StatefulWidget {
  const _ChipTabsSwipeDemo();

  @override
  State<_ChipTabsSwipeDemo> createState() => _ChipTabsSwipeDemoState();
}

class _ChipTabsSwipeDemoState extends State<_ChipTabsSwipeDemo> {
  String _value = '1';
  bool _swipeable = false;
  bool _tall = false;
  int _count = 3;

  Widget _action(String label, VoidCallback onPressed) => SeedButton(
    size: SeedButtonSize.small,
    variant: SeedButtonVariant.neutralWeak,
    label: label,
    onPressed: onPressed,
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final note = context.seedTypography.t4Regular.copyWith(
      color: colors.fg.neutralMuted,
    );
    const inset = EdgeInsets.all(SeedDimension.x4);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: inset,
            child: Column(
              spacing: SeedDimension.x3,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  spacing: SeedDimension.x1,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'With swipeable off, dragging the colored box sideways '
                      'never changes the tab, even after "Change height" or "Add tab".',
                      style: note,
                    ),
                    Text(
                      'With swipeable on, each drag moves one tab.',
                      style: note,
                    ),
                  ],
                ),
                Wrap(
                  spacing: SeedDimension.x2,
                  runSpacing: SeedDimension.x2,
                  children: [
                    _action(
                      'Swipeable: ${_swipeable ? "on" : "off"}',
                      () => setState(() => _swipeable = !_swipeable),
                    ),
                    _action(
                      'Change height',
                      () => setState(() => _tall = !_tall),
                    ),
                    _action('Add tab', () => setState(() => _count++)),
                  ],
                ),
                Text(
                  'Selected tab: $_value',
                  style: context.seedTypography.t5Bold,
                ),
              ],
            ),
          ),
          SeedTabsView(
            value: _value,
            onValueChange: (value) => setState(() => _value = value),
            variant: SeedTabsVariant.chipSolid,
            fill: false,
            carousel: true,
            dynamicHeight: true,
            swipeable: _swipeable,
            items: [
              for (var i = 1; i <= _count; i++)
                SeedTabItem(label: 'Tab $i', value: '$i'),
            ],
            children: [
              for (var i = 1; i <= _count; i++)
                Container(
                  // The React box adds its padding outside the content height.
                  height: (_tall ? 400 : 200) + inset.vertical,
                  padding: inset,
                  alignment: AlignmentDirectional.topStart,
                  color: i.isOdd
                      ? colors.bg.informativeSolid
                      : colors.bg.positiveSolid,
                  child: Text(
                    'Tab $i',
                    style: TextStyle(color: colors.fg.informativeContrast),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NavigationPage extends StatefulWidget {
  const _NavigationPage({
    super.key,
    required this.activity,
    required this.navigate,
  });
  final String activity;
  final SpaNavigate navigate;

  @override
  State<_NavigationPage> createState() => _NavigationPageState();
}

class _NavigationPageState extends State<_NavigationPage>
    with AlertDialogStep<_NavigationPage> {
  int _page = 5;
  SeedTablePaginationValue _table = const SeedTablePaginationValue(
    page: 3,
    pageSize: 25,
  );
  SeedTablePaginationValue _unknown = const SeedTablePaginationValue(
    page: 2,
    pageSize: 10,
  );
  String _navSelection = '홈';
  bool _collapsed = false;
  bool _changedCollapsed = false;
  SeedSideNavTone _navTone = SeedSideNavTone.neutral;
  String _density = 'medium';
  int _simpleTab = 0;
  bool _tabTwoLoaded = false;
  Timer? _tabTwoTimer;
  int _swipeTab = 0;
  final PageController _swipePages = PageController();
  final ScrollController _swipeScroll = ScrollController();
  final Map<int, double> _swipePanelHeights = {};

  final _firstFeed = GlobalKey();
  bool _holdingPull = false;

  // The screen owns vertical gestures, but only the first slide owns PTR.
  // Relay its scroll events into that slide so PTR can detect the top edge.
  bool _forwardScreenScroll(ScrollNotification event) {
    if (_swipeTab == 0 &&
        event.depth == 0 &&
        event.metrics.axis == Axis.vertical) {
      final feed = _firstFeed.currentContext;
      if (feed != null) event.dispatch(feed);
    }
    return false;
  }

  bool _onFeedScroll(ScrollNotification event) {
    final metrics = event.metrics;
    if (event.depth != 0 || metrics is! PageMetrics) return false;
    final index = metrics.page?.round();
    if (index == null || index == _swipeTab) return false;
    // Embla selects before settling. A held drag can still reverse, and
    // programmatic motion can still be closer to the previous tab.
    final approaching =
        event is ScrollUpdateNotification &&
        event.dragDetails == null &&
        (event.scrollDelta ?? 0) * (index - _swipeTab) > 0;
    if (approaching || event is ScrollEndNotification) {
      setState(() => _swipeTab = index);
    }
    return false;
  }

  String _radioSelection = 'prefix-title-unchecked-suffix-none';
  late final List<_ListCase> _radioEntries = _variants();
  final Map<String, FocusNode> _radioFocusNodes = {};
  final Map<String, bool> _checks = {};

  @override
  void initState() {
    super.initState();
    if (widget.activity == 'ActivitySideNavigation') _restoreCollapsed();
    if (widget.activity == 'ActivityTabs') {
      _tabTwoTimer = Timer(const Duration(seconds: 1), () {
        if (mounted) setState(() => _tabTwoLoaded = true);
      });
    }
  }

  Future<void> _restoreCollapsed() async {
    final collapsed =
        await SharedPreferencesAsync().getBool('sidebar-collapsed') ?? false;
    if (mounted && !_changedCollapsed) setState(() => _collapsed = collapsed);
  }

  void _setCollapsed(bool value) {
    _changedCollapsed = true;
    setState(() => _collapsed = value);
    unawaited(SharedPreferencesAsync().setBool('sidebar-collapsed', value));
  }

  @override
  void dispose() {
    _tabTwoTimer?.cancel();
    _swipePages.dispose();
    _swipeScroll.dispose();
    for (final node in _radioFocusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  KeyEventResult _onRadioArrow(FocusNode group, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final direction = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown || LogicalKeyboardKey.arrowRight => 1,
      LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.arrowLeft => -1,
      _ => 0,
    };
    if (direction == 0) return KeyEventResult.ignored;

    final enabled = _radioEntries.where((entry) => !entry.disabled).toList();
    final focused = enabled.indexWhere(
      (entry) => _radioFocusNodes[entry.key]?.hasPrimaryFocus ?? false,
    );
    final current = focused != -1
        ? focused
        : enabled.indexWhere((entry) => entry.key == _radioSelection);
    final next = enabled[(current + direction) % enabled.length].key;
    setState(() => _radioSelection = next);
    final node = _radioFocusNodes[next]!;
    node.requestFocus();
    node.context?.findRenderObject()?.showOnScreen();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.activity == 'ActivitySwipeableTabs') {
      bindAlertDialogStep(navigate: widget.navigate, keepOpenOnPush: true);
    } else if (widget.activity == 'ActivityListButtonItem') {
      bindAlertDialogStep();
    }
    switch (widget.activity) {
      case 'ActivityTabs':
        return _tabs();
      case 'ActivityAnimatedTabs':
      case 'ActivitySwipeableTabs':
      case 'ActivityTabsAutoHeightLazy':
      case 'ActivityChipTabsScrollFog':
        return _carouselTabs();
      case 'ActivityPagination':
        return _pagination();
      case 'ActivitySideNavigation':
        return _sideNavigation();
      case 'ActivityListImageFrame':
        return _imageCases();
      default:
        return _variantList();
    }
  }

  Widget _tabs() {
    const labels = [
      'Tab 1',
      'Tab 2',
      'Tab 3',
      'Tab 4',
      'Tab 1231235',
      'Tab 12312312361',
      'Tab 7123123123123',
    ];
    // The official tab list uses min-height: 40px. A pinned header needs to
    // grow when scaled text exceeds that minimum.
    final painter = TextPainter(
      text: TextSpan(
        text: labels.last,
        style: DefaultTextStyle.of(context).style
            .merge(context.seedTypography.t4Bold),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final measuredHeight = painter.height + SeedDimension.x2_5 * 2;
    painter.dispose();
    final pinnedHeight = measuredHeight > 40 ? measuredHeight : 40.0;
    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text('Sticky Tablist'),
          ),
        ),
        SliverPersistentHeader(
          pinned: true,
          delegate: _StickyTabsDelegate(
            height: pinnedHeight,
            background: context.seedColor.bg.layerDefault,
            child: SeedTabs(
              items: [
                for (var i = 0; i < labels.length; i++)
                  SeedTabItem(label: labels[i], value: '${i + 1}'),
              ],
              // ActivityTabs sets triggerLayout="hug".
              fill: false,
              selectedIndex: _simpleTab,
              onTabSelected: (index) => setState(() => _simpleTab = index),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Semantics(
            role: SemanticsRole.tabPanel,
            label: labels[_simpleTab],
            container: true,
            explicitChildNodes: true,
            child: _simpleTab == 1
                ? (_tabTwoLoaded
                      ? _outlinedTabsPanel('Tab 2 content')
                      : const Text('Loading...'))
                : _outlinedTabsPanel(
                    'Tab ${_simpleTab + 1} content',
                    contentHeight: _simpleTab == 0 ? 1000 : null,
                  ),
          ),
        ),
      ],
    );
  }

  Widget _carouselTabs() {
    final chip = widget.activity == 'ActivityChipTabsScrollFog';
    final swipe = widget.activity == 'ActivitySwipeableTabs';
    final animated = widget.activity == 'ActivityAnimatedTabs';
    if (swipe) {
      // The React TabsRoot defaults contentLayout="hug"; its carousel is
      // measured by its feed, while the AppScreen layer owns vertical scroll.
      // With autoHeight omitted, React's flex carousel camera stretches every
      // slide to its tallest sibling. Switching to the shorter feed must not
      // shrink the AppScreen's scroll range or clamp its current scrollTop.
      final measuredHeights = _swipePanelHeights.values;
      final carouselHeight = measuredHeights.isEmpty
          ? 300.0
          : measuredHeights.reduce(
              (max, height) => max > height ? max : height,
            );
      final behavior = ScrollConfiguration.of(context);
      final screen = SingleChildScrollView(
        physics: _SwipeScreenPhysics(() => _holdingPull),
        key: const PageStorageKey<String>('swipeable-tabs-screen-scroll'),
        controller: _swipeScroll,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SeedTabs(
              items: const [
                SeedTabItem(label: 'Tab 1', value: '1'),
                SeedTabItem(label: 'Disabled', value: 'x', enabled: false),
                SeedTabItem(
                  label: 'Tab 2',
                  value: '2',
                  showNotificationDot: true,
                ),
              ],
              selectedIndex: _swipeTab == 0 ? 0 : 2,
              fill: true,
              onTabSelected: (index) {
                if (index == 1) return;
                final target = index == 0 ? 0 : 1;
                setState(() => _swipeTab = target);
                _swipePages.animateToPage(
                  target,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                );
              },
            ),
            AnimatedContainer(
              duration: _swipePanelHeights.containsKey(_swipeTab)
                  ? const Duration(milliseconds: 250)
                  : Duration.zero,
              curve: Curves.easeOut,
              height: carouselHeight,
              child: NotificationListener<ScrollNotification>(
                onNotification: _onFeedScroll,
                child: PageView(
                  key: const PageStorageKey<String>('swipeable-tabs-carousel'),
                  controller: _swipePages,
                  allowImplicitScrolling: true,
                  scrollCacheExtent: ScrollCacheExtent.viewport(2),
                  children: [_swipeFeedPanel(0), _swipeFeedPanel(1)],
                ),
              ),
            ),
          ],
        ),
      );
      return ScrollConfiguration(
        behavior: behavior.copyWith(
          overscroll: false,
          dragDevices: {...behavior.dragDevices, PointerDeviceKind.mouse},
        ),
        child: NotificationListener<ScrollNotification>(
          onNotification: _forwardScreenScroll,
          child: screen,
        ),
      );
    }
    if (animated) {
      return SingleChildScrollView(
        child: SeedTabsView(
          items: const [
            SeedTabItem(label: 'Tab 1', value: '1'),
            SeedTabItem(label: 'Disabled', value: 'x', enabled: false),
            SeedTabItem(label: 'Tab 2', value: '2', showNotificationDot: true),
          ],
          defaultValue: '1',
          carousel: true,
          swipeable: false,
          dynamicHeight: true,
          lazyMount: true,
          children: [
            _outlinedTabsPanel('Tab 1 content', contentHeight: 1000),
            const SizedBox.shrink(),
            _animatedCompactPanel(),
          ],
        ),
      );
    }
    final items = chip
        ? <SeedTabItem>[
            const SeedTabItem(label: 'Immediate', value: '1'),
            const SeedTabItem(label: 'Async', value: '2'),
            const SeedTabItem(label: 'Immediate 2', value: '3'),
            const SeedTabItem(label: 'Suspense', value: '4'),
            const SeedTabItem(label: 'Immediate 3', value: '5'),
            for (var n = 6; n <= 10; n++)
              SeedTabItem(label: '라벨$n', value: '$n'),
          ]
        : const <SeedTabItem>[
            SeedTabItem(label: 'Immediate', value: '1'),
            SeedTabItem(label: 'Async', value: '2'),
            SeedTabItem(label: 'Immediate 2', value: '3'),
            SeedTabItem(label: 'Suspense', value: '4'),
            SeedTabItem(label: 'Immediate 3', value: '5'),
          ];
    final children = <Widget>[
      _panel(
        'Tab 1: Immediate (100px)',
        height: 132,
        color: context.seedColor.bg.informativeSolid,
        // Example only: React's fg.informativeContrast falls below 4.5:1
        // on this solid fill. Black keeps the label readable in both themes.
        foreground: SeedPalette.staticBlack,
      ),
      _DelayedPanel(
        key: const ValueKey('async-2'),
        delay: const Duration(seconds: 1),
        // CSS Box uses content-box: 500px content plus padding 16px x 2.
        height: 532,
        label: 'Tab 2: Async loaded (500px, 1s delay)',
      ),
      _panel(
        'Tab 3: Immediate (200px)',
        // React selected Tab3 has a 232px outer rect: 200px + p=x4 (32px).
        height: 232,
        color: context.seedColor.bg.positiveSolid,
        foreground: context.seedColor.fg.positiveContrast,
      ),
      _DelayedPanel(
        key: const ValueKey('lazy-4'),
        cacheKey: widget.activity,
        delay: const Duration(milliseconds: 1500),
        height: 432,
        label: 'Lazy loaded content (400px tall, 1500ms delay)',
        loadingLabel: 'Suspense loading...',
      ),
      _panel(
        'Tab 5: Immediate (150px)',
        height: 182,
        color: context.seedColor.bg.warningSolid,
        foreground: context.seedColor.fg.warningContrast,
      ),
      if (chip)
        for (var n = 6; n <= 10; n++)
          _panel(
            'Tab $n: Immediate (120px)',
            height: 152,
            // CSS 3.7.0 has no bg.neutral token, so the screen shows through.
            color: Colors.transparent,
            foreground: context.seedColor.fg.neutral,
          ),
    ];
    final explanation = chip
        ? 'Check 1 (DES-1532): tab 2/4 content loads after a delay and the carousel height follows. '
              'Check 2 (DES-1889): the chip strip scrolls horizontally on WKWebView/Safari.'
        : 'Bug: Tab 2/4 content loads after delay but carousel height stays fixed.';
    final tabs = SeedTabsView(
      items: items,
      defaultValue: '1',
      variant: chip ? SeedTabsVariant.chipSolid : SeedTabsVariant.line,
      showScrollFog: chip,
      chipListPadding: chip ? const EdgeInsets.symmetric(horizontal: 20) : null,
      fill: !chip,
      carousel: true,
      swipeable: true,
      dynamicHeight: true,
      lazyMount: true,
      children: children,
    );
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              explanation,
              style: TextStyle(color: context.seedColor.fg.neutralMuted),
            ),
          ),
          tabs,
        ],
      ),
    );
  }

  Widget _panel(
    String label, {
    required double height,
    required Color color,
    required Color foreground,
  }) => Container(
    height: height,
    alignment: Alignment.topLeft,
    padding: const EdgeInsets.all(SeedDimension.x4),
    color: color,
    child: Text(label, style: TextStyle(color: foreground)),
  );

  /// React Tabs' Box uses content-box sizing. Short panels size intrinsically
  /// with their text while the first panel has 1000px of content height.
  Widget _outlinedTabsPanel(String label, {double? contentHeight}) {
    final padding = EdgeInsets.symmetric(
      horizontal: SeedDimension.x2,
      vertical: contentHeight == null ? SeedDimension.x10 : SeedDimension.x2,
    );
    return Container(
      width: double.infinity,
      height: contentHeight == null
          ? null
          : contentHeight + padding.vertical + 2,
      alignment: Alignment.topLeft,
      padding: padding,
      decoration: BoxDecoration(
        border: Border.all(color: context.seedColor.stroke.neutralMuted),
      ),
      child: Text(label),
    );
  }

  /// ActivityAnimatedTabs.tsx renders its short panel with px="x2" and
  /// py="x10" instead of an arbitrary fixed 92px height. Retain intrinsic
  /// typography height so the carousel resizes with text scaling.
  Widget _animatedCompactPanel() => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(
      horizontal: SeedDimension.x2,
      vertical: SeedDimension.x10,
    ),
    decoration: BoxDecoration(
      border: Border.all(color: context.seedColor.stroke.neutralMuted),
    ),
    child: Text('Tab 2 content', style: context.seedTypography.t5Regular),
  );

  Widget _swipeFeedPanel(int index) => OverflowBox(
    minHeight: 0,
    maxHeight: double.infinity,
    alignment: Alignment.topCenter,
    child: _SwipePanelMeasure(
      onHeight: (height) {
        if (!mounted || !height.isFinite || height <= 0) return;
        if ((_swipePanelHeights[index] ?? -1) == height) return;
        setState(() => _swipePanelHeights[index] = height);
      },
      child: ExcludeSemantics(
        excluding: index != _swipeTab,
        child: ExcludeFocus(
          excluding: index != _swipeTab,
          child: Semantics(
            role: SemanticsRole.tabPanel,
            label: 'Tab ${index + 1}',
            container: true,
            explicitChildNodes: true,
            child: index == 0
                ? _refreshableFeed()
                : _feedList(withDialog: false),
          ),
        ),
      ),
    ),
  );

  Widget _refreshableFeed() => NotificationListener<ScrollNotification>(
    // Stop the relayed event before it bubbles through the carousel again.
    onNotification: (event) => event.metrics.axis == Axis.vertical,
    child: SeedPullToRefresh(
      enabled: _swipeTab == 0,
      onPullMove: (details) => _holdingPull = details.displacement > 0,
      onPullEnd: (_) => _holdingPull = false,
      onRefresh: () => Future<void>.delayed(const Duration(seconds: 1)),
      indicatorBuilder: (value) => SeedProgressCircle(
        size: SeedDimension.x6,
        tone: SeedProgressCircleTone.brand,
        value: value,
      ),
      child: KeyedSubtree(key: _firstFeed, child: _feedList(withDialog: true)),
    ),
  );

  Widget _feedList({required bool withDialog}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (withDialog) ...[
          SeedCarouselPreventDrag(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: 1000,
                child: Text(
                  'Scrolling Area',
                  // The React Box has no textStyle, so this inherits the
                  // browser's normal WantedSans 16px/18px line box. t5Regular
                  // forces 22px and adds 4px to both panel/scroll extents.
                  style: context.seedTypography.t5Regular.copyWith(
                    height: 18 / SeedFontSize.t5,
                  ),
                ),
              ),
            ),
          ),
          SeedListItem(
            titleText: 'AlertDialog (step)',
            onTap: openAlertDialogStep,
          ),
        ],
        for (var i = 0; i < 10; i++) _feedRow(),
      ],
    );
  }

  /// ActivitySwipeableTabs.tsx:143-169 renders each Feed as a button with
  /// 4px block padding, 16px horizontal gutter, and separate typography/gaps.
  /// A generic ListItem adds 12px vertical padding and different text tokens.
  Widget _feedRow() {
    final colors = context.seedColor;
    final typography = context.seedTypography;
    return SeedPressable(
      onTap: () {},
      enableScale: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: SeedSpacingX.globalGutter,
          vertical: SeedDimension.x1,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '독서 습관 만들기',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: typography.t5Medium.copyWith(color: colors.fg.neutral),
            ),
            const SizedBox(height: SeedDimension.x1),
            Text(
              '하루 10페이지부터 시작하자. 취침 전 20분 독서는 수면의 질도 높여주는 일석이조 습관이다.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: typography.t4Regular.copyWith(
                color: colors.fg.neutralMuted,
              ),
            ),
            const SizedBox(height: SeedDimension.x2),
            Text(
              '라이프스타일 ⸱ 서초2동',
              style: typography.t4Regular.copyWith(
                color: colors.fg.neutralSubtle,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pagination() => ListView(
    // Official ActivityPagination uses px=x4 (16) and py=x6 (24).
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    children: [
      Text('Pagination', style: context.seedTypography.t5Bold),
      const SizedBox(height: 12),
      Center(
        child: SeedPagination(
          totalPages: 10,
          visibleItemCount: MediaQuery.sizeOf(context).width >= 480 ? 9 : 7,
          page: _page,
          onPageChanged: (page) => setState(() => _page = page),
          semanticsLabel: '게시글 페이지',
        ),
      ),
      const SizedBox(height: 12),
      Text(
        '현재 페이지: $_page',
        style: context.seedTypography.t4Regular.copyWith(
          color: context.seedColor.fg.neutralMuted,
        ),
      ),
      const SizedBox(height: 32),
      Text('Table Pagination', style: context.seedTypography.t5Bold),
      const SizedBox(height: 12),
      _minWidthScroller(
        SeedTablePagination(
          totalItems: 237,
          value: _table,
          onValueChange: (next, _) => setState(() => _table = next),
          semanticsLabel: '상품 표 페이지',
        ),
      ),
      const SizedBox(height: 12),
      Text(
        '${_table.page}페이지 · 페이지당 ${_table.pageSize}개',
        style: context.seedTypography.t4Regular.copyWith(
          color: context.seedColor.fg.neutralMuted,
        ),
      ),
      const SizedBox(height: 32),
      Text('Unknown Total', style: context.seedTypography.t5Bold),
      const SizedBox(height: 12),
      _minWidthScroller(
        SeedTablePagination(
          value: _unknown,
          onValueChange: (next, _) => setState(() => _unknown = next),
          hasPreviousPage: _unknown.page > 1,
          hasNextPage: _unknown.page < 5,
          currentPageItemCount: _unknown.page == 5 ? 7 : _unknown.pageSize,
          semanticsLabel: '전체 개수를 알 수 없는 상품 표 페이지',
        ),
      ),
    ],
  );

  SeedSideNavItem _navItem(
    String label,
    IconData icon, {
    bool disabled = false,
    List<String>? children,
    bool defaultOpen = false,
  }) => SeedSideNavItem(
    id: label,
    label: label,
    icon: icon,
    disabled: disabled,
    defaultOpen: defaultOpen,
    onTap: () => setState(() => _navSelection = label),
    subItems: children
        ?.map(
          (sub) => SeedSideNavSubItem(
            id: sub,
            label: sub,
            enabled: sub != '전환 추적 관리',
            onTap: () => setState(() => _navSelection = sub),
          ),
        )
        .toList(),
  );

  // Preserve the recipe's equal columns and gap. When the inset is too
  // narrow, let users pan the grid instead of clipping words or radio marks.
  Widget _scrollableSelectGroup(SeedSelectBoxGroup group) => LayoutBuilder(
    builder: (context, bounds) {
      final columns = group.columns!;
      final style = DefaultTextStyle.of(context).style
          .merge(context.seedTypography.t5Medium);
      final painter = TextPainter(
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      );
      var widest = 0.0;
      for (final card in group.children.cast<SeedSelectBox>()) {
        painter.text = TextSpan(text: card.title, style: style);
        painter.layout();
        if (painter.width > widest) widest = painter.width;
      }
      painter.dispose();
      // Vertical SelectBox has 16px inline padding, a 6px gap and 20px mark.
      final cardWidth =
          widest.ceilToDouble() +
          2 * SeedDimension.x4 +
          SeedDimension.x1_5 +
          20;
      final minWidth = columns * cardWidth + (columns - 1) * SeedDimension.x3;
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: minWidth > bounds.maxWidth ? minWidth : bounds.maxWidth,
          child: group,
        ),
      );
    },
  );

  /// Lets the side navigation surface run up behind the status bar while its
  /// items start below it. The official recipe has no safe-area handling, so
  /// the example app owns this inset. The strip mirrors the default surface
  /// and right border that [SeedSideNavigation] paints for each tone.
  Widget _withStatusBarBleed(Widget navigation) {
    final top = MediaQuery.paddingOf(context).top;
    if (top == 0) return navigation;
    final colors = context.seedColor;
    final strip = _navTone == SeedSideNavTone.transparent
        ? null
        : BoxDecoration(
            color: colors.isDark
                ? SeedPalette.gray100Dark
                : SeedPalette.gray100Light,
            border: Border(
              right: BorderSide(color: colors.stroke.neutralMuted),
            ),
          );
    return IntrinsicWidth(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: strip ?? const BoxDecoration(),
            child: SizedBox(height: top),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: navigation,
            ),
          ),
        ],
      ),
    );
  }

  Widget _notificationButton(BuildContext context) {
    final nav = SeedSideNavigationProvider.of(context);
    final selected = _navSelection == '알림';
    final colors = context.seedColor;
    final button = SeedPressable(
      enableScale: false,
      selected: selected,
      semanticsLabel: '알림',
      focusRingInside: true,
      focusBorderRadius: SeedBorderRadius.r2_5,
      onTap: () => setState(() => _navSelection = '알림'),
      builder: (context, engaged) => Container(
        height: 44,
        alignment: nav.collapsed
            ? Alignment.center
            : AlignmentDirectional.centerStart,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          borderRadius: SeedBorderRadius.r2_5,
          color: selected
              ? (engaged
                    ? colors.bg.transparentSelectedPressed
                    : colors.bg.transparentSelected)
              : (engaged
                    ? colors.bg.transparentPressed
                    : colors.bg.transparent),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications,
              size: 20,
              color: selected
                  ? colors.fg.neutral
                  : colors.isDark
                  ? SeedPalette.gray600Dark
                  : SeedPalette.gray600Light,
            ),
            if (!nav.collapsed) ...[
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  '알림',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.seedTypography.t4Medium,
                ),
              ),
            ],
          ],
        ),
      ),
    );
    if (!nav.collapsed || nav.transitioning) return button;
    return SeedHelpBubbleTooltip(
      title: '알림',
      side: SeedOverlaySide.right,
      child: button,
    );
  }

  Widget _sideNavigation() {
    final groups = [
      SeedSideNavGroup(
        label: '광고',
        items: [
          _navItem('홈', Icons.home),
          _navItem(
            '광고 관리',
            Icons.campaign,
            defaultOpen: true,
            children: ['디스플레이 광고 관리', '검색 광고 관리'],
          ),
          _navItem('광고 만들기', Icons.add_circle),
          _navItem('보고서', Icons.description),
          _navItem(
            '광고 도구',
            Icons.handyman,
            defaultOpen: true,
            children: ['카탈로그 관리', '전환 추적 관리', '맞춤 타겟 관리', '리드폼 관리', '대량 관리'],
          ),
        ],
      ),
      SeedSideNavGroup(
        label: '결제',
        items: [
          _navItem('광고캐시', Icons.paid, children: ['광고캐시 관리', '세금계산서']),
          _navItem('변경내역', Icons.receipt_long, disabled: true),
        ],
      ),
      SeedSideNavGroup(
        label: '계정',
        items: [
          _navItem(
            '설정',
            Icons.settings,
            children: ['광고계정 관리', '심사서류 관리', '운영자 관리', '광고 대행사 관리', '내 알림 관리'],
          ),
        ],
      ),
      SeedSideNavGroup(
        label: '성과 분석',
        items: [
          _navItem('대시보드', Icons.bar_chart),
          _navItem(
            '성과 리포트',
            Icons.star,
            children: ['일간 리포트', '주간 리포트', '월간 리포트', '맞춤 기간 리포트'],
          ),
          _navItem('목표 관리', Icons.flag),
          _navItem('저장된 필터', Icons.bookmark),
        ],
      ),
      SeedSideNavGroup(
        label: '비즈니스',
        items: [
          _navItem('비즈프로필 관리', Icons.store),
          _navItem(
            '쿠폰',
            Icons.local_offer,
            children: ['쿠폰 만들기', '발급 내역', '사용 내역'],
          ),
          _navItem('프로모션', Icons.card_giftcard),
        ],
      ),
      SeedSideNavGroup(
        label: '고객 관리',
        items: [
          _navItem(
            '타겟 고객',
            Icons.person,
            children: ['고객 세그먼트', '리타겟팅 목록', '유사 타겟'],
          ),
          _navItem('고객 인사이트', Icons.people),
          _navItem('알림 발송', Icons.notifications),
        ],
      ),
      SeedSideNavGroup(
        label: '기타',
        items: [
          _navItem('활동 로그', Icons.history),
          _navItem('권한 관리', Icons.lock),
        ],
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          child: Row(
            children: [
              _withStatusBarBleed(
                SeedSideNavigation(
                  groups: groups,
                  selectedId: _navSelection,
                  collapsed: _collapsed,
                  onCollapsedChange: _setCollapsed,
                  showCollapseButton: true,
                  tone: _navTone,
                  width: 240,
                  footer: Builder(builder: _notificationButton),
                ),
              ),
              Expanded(
                child: SafeArea(
                  left: false,
                  bottom: false,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: _density == 'low'
                          ? 720
                          : _density == 'medium'
                          ? (constraints.maxWidth >= 1280 ? 1040 : 720)
                          : double.infinity,
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Text(
                              'Side Navigation Tone',
                              style: context.seedTypography.t5Medium,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _scrollableSelectGroup(
                            SeedSelectBoxGroup(
                              semanticsLabel: 'Side Navigation Tone',
                              columns: 2,
                              value: _navTone.name,
                              onValueChange: (value) {
                                if (value is String) {
                                  setState(
                                    () => _navTone = SeedSideNavTone.values
                                        .byName(value),
                                  );
                                }
                              },
                              children: [
                                for (final tone in SeedSideNavTone.values)
                                  SeedSelectBox(
                                    key: ValueKey(
                                      'side-nav-grid-card-${tone.name}',
                                    ),
                                    title: tone.name,
                                    value: tone.name,
                                    control: SeedSelectBoxControl.radiomark,
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Text(
                              'Layout Density',
                              style: context.seedTypography.t5Medium,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _scrollableSelectGroup(
                            SeedSelectBoxGroup(
                              semanticsLabel: 'Layout Density',
                              columns: 3,
                              value: _density,
                              onValueChange: (value) {
                                if (value is String) {
                                  setState(() => _density = value);
                                }
                              },
                              children: [
                                for (final density in ['low', 'medium', 'high'])
                                  SeedSelectBox(
                                    key: ValueKey(
                                      'side-nav-grid-card-$density',
                                    ),
                                    title: density,
                                    value: density,
                                    control: SeedSelectBoxControl.radiomark,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _imageCases() {
    const source = AssetImage('assets/peng.jpeg');
    const cases = <(String, double, double, double?)>[
      ('ratio=1, width=96', 96, 1, null),
      ('ratio=4/3, width=120', 120, 4 / 3, null),
      ('ratio=16/9, width=160', 160, 16 / 9, null),
      ('ratio=4/3, width=160, height=120', 160, 4 / 3, 120),
      ('ratio=1, width=120, height=80', 120, 1, 80),
      ('ratio=3/4, width=120', 120, 3 / 4, null),
    ];
    return SeedPullToRefresh(
      onRefresh: () => Future<void>.delayed(const Duration(seconds: 1)),
      child: ListView.builder(
        itemCount: cases.length,
        itemBuilder: (context, index) {
          final (title, width, ratio, height) = cases[index];
          return SeedListItem(
            titleText: title,
            detailText: 'Shared source: 800×600 px',
            showDivider: index < cases.length - 1,
            prefix: SizedBox(
              width: width,
              height: height ?? width / ratio,
              child: SeedImageFrame(
                customRatio: ratio,
                stroke: true,
                semanticLabel: title,
                imageProvider: source,
              ),
            ),
          );
        },
      ),
    );
  }

  List<_ListCase> _variants() {
    final activity = widget.activity;
    final choice =
        activity == 'ActivityListSwitchItem' ||
        activity == 'ActivityListCheckItem' ||
        activity == 'ActivityListRadioItem';
    final isSwitch = activity == 'ActivityListSwitchItem';
    final isRadio = activity == 'ActivityListRadioItem';
    final isButton = activity == 'ActivityListButtonItem';
    final contents = <String>[
      'title',
      'title-detail',
      if (!isSwitch) 'title-highlighted',
      if (!isSwitch) 'title-detail-highlighted',
      if (isButton) 'title-detail-disabled',
      if (isButton) 'title-detail-highlighted-disabled',
    ];
    final states = isSwitch
        ? <String>[
            'unchecked',
            'checked',
            'disabled',
            'disabled-checked',
            'neutral-unchecked',
            'neutral-checked',
            'neutral-disabled',
            'neutral-disabled-checked',
          ]
        : isRadio
        ? <String>['unchecked', 'disabled']
        : <String>[
            'unchecked',
            'checked',
            'disabled',
            'disabled-checked',
            'ghost-unchecked',
            'ghost-checked',
            'ghost-disabled',
            'ghost-disabled-checked',
          ];
    final result = <_ListCase>[];
    if (!choice) {
      for (final prefix in ['none', 'icon', 'avatar']) {
        for (final content in contents) {
          for (final suffix in [
            'none',
            'icon-info',
            'icon-chevron',
            'buttons',
          ]) {
            result.add(
              _ListCase(
                '$prefix-$content-$suffix',
                content,
                prefix: prefix,
                suffix: suffix,
                disabled: content.contains('disabled'),
              ),
            );
          }
        }
      }
    } else {
      for (final position in ['prefix', 'suffix']) {
        for (final content in contents) {
          for (final state in states) {
            final sideVariants = position == 'prefix'
                ? ['none', 'icon-info', 'icon-chevron']
                : ['none', 'icon', 'avatar'];
            for (final side in sideVariants) {
              result.add(
                _ListCase(
                  '$position-$content-$state-${position == 'prefix' ? 'suffix' : 'prefix'}-$side',
                  content,
                  prefix: position == 'suffix' ? side : 'none',
                  suffix: position == 'prefix' ? side : 'none',
                  position: position,
                  state: state,
                  disabled: state.contains('disabled'),
                ),
              );
            }
          }
        }
      }
    }
    return result;
  }

  Widget _variantList() {
    final isRadio = widget.activity == 'ActivityListRadioItem';
    final entries = isRadio ? _radioEntries : _variants();
    // Keep each finite gallery mounted. Tab must cross long stretches of
    // disabled rows and reach a selected radio even after scrolling away.
    final list = FocusTraversalGroup(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final entry in entries)
              _variantItem(entry, entry == entries.last),
          ],
        ),
      ),
    );
    return SeedPullToRefresh(
      onRefresh: () => Future<void>.delayed(const Duration(seconds: 1)),
      child: isRadio
          ? Semantics(
              container: true,
              explicitChildNodes: true,
              role: SemanticsRole.radioGroup,
              label: 'ListRadioItem 예시',
              child: Focus(
                skipTraversal: true,
                includeSemantics: false,
                onKeyEvent: _onRadioArrow,
                child: list,
              ),
            )
          : list,
    );
  }

  Widget _variantItem(_ListCase entry, bool isLast) {
    final activity = widget.activity;
    final check = activity == 'ActivityListCheckItem';
    final radio = activity == 'ActivityListRadioItem';
    final toggle = activity == 'ActivityListSwitchItem';
    final button = activity == 'ActivityListButtonItem';
    final link = activity == 'ActivityListLinkItem';
    final selectable = check || radio || toggle;
    final value = _checks.putIfAbsent(
      entry.key,
      () => entry.state == 'checked' || entry.state.endsWith('-checked'),
    );
    final marked = radio ? _radioSelection == entry.key : value;
    final tone = entry.state.startsWith('neutral')
        ? SeedControlTone.neutral
        : SeedControlTone.brand;
    final mark = radio
        ? _RadioListMark(checked: marked, enabled: !entry.disabled)
        : check
        ? Builder(
            builder: (context) => SeedCheckmark(
              value: value,
              pressed: !entry.disabled && _markEngaged(context),
              variant: entry.state.startsWith('ghost')
                  ? SeedCheckboxShape.ghost
                  : SeedCheckboxShape.square,
              size: SeedCheckboxSize.large,
              enabled: !entry.disabled,
            ),
          )
        : toggle
        ? Builder(
            builder: (context) {
              // The row owns the focus ring, including for prefix switches.
              final interaction = SeedInteractionState.maybeOf(context);
              return SeedInteractionState(
                pressed: interaction?.pressed ?? false,
                hovered: interaction?.hovered ?? false,
                focused: false,
                child: SeedSwitchMark(
                  checked: value,
                  tone: tone,
                  enabled: !entry.disabled,
                  interactive: false,
                ),
              );
            },
          )
        : null;
    final prefix = selectable && entry.position == 'prefix'
        ? mark
        : _prefix(entry.prefix);
    final suffix = selectable && entry.position == 'suffix'
        ? mark
        : _suffix(
            entry.suffix,
            onPressed: button || link ? () {} : _showSuffixAlert,
          );
    String? detail;
    if (entry.content.contains('detail')) {
      detail = selectable
          ? (radio ? '추가 설명이 포함된 라디오입니다' : '추가 설명이 포함된 체크박스입니다')
          : 'lorem ipsum dolor sit amet';
      if (entry.content == 'title-detail-highlighted') {
        detail = 'lorem ipsum dolor sit amet';
      }
    }
    final title = Text(
      entry.key,
      style: context.seedTypography.t5Regular.copyWith(
        color: entry.disabled
            ? context.seedColor.fg.disabled
            : context.seedColor.fg.neutral,
      ),
    );
    if (link) {
      final uri = Uri.parse('https://example.com');
      void openLink() => unawaited(_showLinkDestination());
      if (entry.suffix == 'buttons') {
        // Web turns a link node into an anchor. Keep the action buttons
        // outside it as in ListLinkItem, and extend pointer hits over the
        // row padding and prefix like the recipe's content::after.
        return _LinkWithButtons(
          key: ValueKey(entry.key),
          uri: uri,
          onTap: openLink,
          title: title,
          detail: detail,
          prefix: prefix,
          buttons: suffix!,
          highlighted: entry.content.contains('highlighted'),
          showDivider: !isLast,
        );
      }
      return SeedListLinkItem(
        key: ValueKey(entry.key),
        uri: uri,
        title: title,
        detailText: detail,
        prefix: prefix,
        suffix: suffix,
        highlighted: entry.content.contains('highlighted'),
        enabled: !entry.disabled,
        showDivider: !isLast,
        onTap: openLink,
      );
    }
    final row = SeedListItem(
      key: ValueKey(entry.key),
      title: title,
      detailText: detail,
      prefix: prefix,
      suffix: suffix,
      highlighted: entry.content.contains('highlighted'),
      enabled: !entry.disabled,
      checked: check ? marked : null,
      toggled: toggle ? marked : null,
      showDivider: !isLast,
      onTap: check || toggle
          ? () => setState(() => _checks[entry.key] = !value)
          : button
          ? openAlertDialogStep
          : null,
    );
    if (radio) {
      final node = _radioFocusNodes.putIfAbsent(
        entry.key,
        () => FocusNode(debugLabel: 'ListRadio ${entry.key}'),
      )..skipTraversal = !marked;
      void select() {
        node.requestFocus();
        setState(() => _radioSelection = entry.key);
      }

      final label = detail == null ? entry.key : '${entry.key}\n$detail';
      final pressable = SeedPressable(
        focusNode: node,
        enabled: !entry.disabled,
        semanticButton: false,
        activateOnEnter: false,
        unfocusOnDisabledTap: true,
        enableScale: false,
        focusRingInside: true,
        checked: marked,
        inMutuallyExclusiveGroup: true,
        semanticsLabel: kIsWeb && !marked ? null : label,
        onTap: select,
        child: row,
      );
      if (!kIsWeb) return pressable;
      // Web assigns tabindex=0 to every focusable semantics node even when
      // skipTraversal is set. Keep the Pressable mounted for arrow focus,
      // but only expose its focusable node for the selected radio.
      return Semantics(
        container: !marked,
        excludeSemantics: !marked,
        label: marked ? null : label,
        checked: marked ? null : false,
        enabled: marked ? null : !entry.disabled,
        inMutuallyExclusiveGroup: marked ? null : true,
        onTap: marked || entry.disabled ? null : select,
        child: pressable,
      );
    }
    // Static rows have no pressable boundary of their own. Keep their
    // labels separate when adjacent rows have no actions.
    return activity == 'ActivityListItem'
        ? Semantics(container: true, child: row)
        : row;
  }

  Widget? _prefix(String variant) => switch (variant) {
    'icon' => const Icon(Icons.account_circle_outlined),
    'avatar' => const ExcludeSemantics(
      child: SeedAvatar(
        image: NetworkImage(
          'https://avatars.githubusercontent.com/u/54893898?v=4',
        ),
        placeholder: SeedIdentityPlaceholder(),
        size: SeedAvatarSize.size48,
      ),
    ),
    _ => null,
  };

  Widget? _suffix(String variant, {required VoidCallback onPressed}) =>
      switch (variant) {
        'icon-info' => const Icon(Icons.info_outline),
        'icon-chevron' => const Icon(Icons.chevron_right),
        'buttons' => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SeedButton(
              size: SeedButtonSize.xsmall,
              label: '라벨',
              variant: SeedButtonVariant.neutralWeak,
              onPressed: onPressed,
            ),
            const SizedBox(width: SeedDimension.x1),
            SeedButton(
              size: SeedButtonSize.xsmall,
              label: '라벨',
              variant: SeedButtonVariant.neutralWeak,
              onPressed: onPressed,
            ),
          ],
        ),
        _ => null,
      };

  void _showSuffixAlert() {
    const message = 'Button clicked';
    final testAlert = debugListItemNativeAlert;
    if (testAlert != null) {
      testAlert(message);
      return;
    }
    // React ActivityListItem.tsx calls window.alert for this suffix,
    // which is a browser-native blocking alert, not an in-app dialog route.
    if (browser_alert.supportsNativeAlert) {
      browser_alert.showNativeAlert(message);
      return;
    }
    // The standalone native example has no browser alert API.
    showSeedAlertDialog(
      context: context,
      title: message,
      confirmText: '확인',
      cancelText: null,
    );
  }

  Future<void> _showLinkDestination() async {
    final opened = await launchUrl(
      Uri.parse('https://example.com'),
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
    if (!opened && mounted) _message('링크를 열지 못했습니다.');
  }

  void _message(String value) =>
      SeedSnackbarProvider.of(context)
          .show(child: SeedSnackbar(message: value));
}

class _LinkWithButtons extends StatefulWidget {
  const _LinkWithButtons({
    super.key,
    required this.uri,
    required this.onTap,
    required this.title,
    required this.detail,
    required this.prefix,
    required this.buttons,
    required this.highlighted,
    required this.showDivider,
  });

  final Uri uri;
  final VoidCallback onTap;
  final Widget title, buttons;
  final String? detail;
  final Widget? prefix;
  final bool highlighted, showDivider;

  @override
  State<_LinkWithButtons> createState() => _LinkWithButtonsState();
}

class _LinkWithButtonsState extends State<_LinkWithButtons> {
  final _focus = FocusNode();
  final _buttons = GlobalKey();
  bool _hovered = false;
  bool _overButtons = false;
  bool _paddingPressed = false;
  bool _linkPressed = false;
  bool _focusVisible = false;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Widget _content(BuildContext context, bool _) {
    final interaction = SeedInteractionState.maybeOf(context)!;
    // Only the title owns link semantics and keyboard activation. Mirror its
    // feedback to the row once the pressable has finished building.
    if (_linkPressed != interaction.pressed ||
        _focusVisible != interaction.focusVisible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _linkPressed = interaction.pressed;
          _focusVisible = interaction.focusVisible;
        });
      });
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        widget.title,
        if (widget.detail case final detail?) ...[
          const SizedBox(height: SeedDimension.x0_5),
          Text(
            detail,
            style: context.seedTypography.t3Regular.copyWith(
              color: context.seedColor.fg.neutralSubtle,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (event) {
          if (event.kind != PointerDeviceKind.touch &&
              event.kind != PointerDeviceKind.unknown) {
            setState(() => _hovered = true);
          }
        },
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: (event) {
            // A held button can also send tap-down to the enclosing detector
            // before the gesture arena has chosen a winner.
            final buttons =
                _buttons.currentContext!.findRenderObject()! as RenderBox;
            if (buttons.size.contains(
              buttons.globalToLocal(event.globalPosition),
            )) {
              return;
            }
            setState(() => _paddingPressed = true);
          },
          onTapCancel: () => setState(() => _paddingPressed = false),
          onTapUp: (event) {
            setState(() => _paddingPressed = false);
            if (event.kind == PointerDeviceKind.mouse ||
                event.kind == PointerDeviceKind.trackpad) {
              _focus.requestFocus();
            }
          },
          onTap: widget.onTap,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              border: _focusVisible
                  ? Border.all(
                      color: context.seedColor.stroke.focusRing,
                      width: 2,
                    )
                  : null,
            ),
            child: SeedInteractionState(
              pressed: _paddingPressed || _linkPressed,
              hovered: _hovered && !_overButtons,
              focused: _focus.hasFocus,
              focusVisible: _focusVisible,
              child: SeedListItem(
                prefix: widget.prefix,
                title: SeedPressable(
                  semanticButton: false,
                  semanticsLinkUrl: widget.uri,
                  focusNode: _focus,
                  onTap: widget.onTap,
                  enableScale: false,
                  paintFocusRing: false,
                  builder: _content,
                ),
                suffix: MouseRegion(
                  key: _buttons,
                  onEnter: (_) => setState(() => _overButtons = true),
                  onExit: (_) => setState(() => _overButtons = false),
                  child: widget.buttons,
                ),
                highlighted: widget.highlighted,
                showDivider: false,
              ),
            ),
          ),
        ),
      ),
      if (widget.showDivider) const SeedDivider(),
    ],
  );
}

class _ListCase {
  const _ListCase(
    this.key,
    this.content, {
    this.prefix = 'none',
    this.suffix = 'none',
    this.position = '',
    this.state = '',
    this.disabled = false,
  });
  final String key;
  final String content;
  final String prefix;
  final String suffix;
  final String position;
  final String state;
  final bool disabled;
}

bool _markEngaged(BuildContext context) {
  final state = SeedInteractionState.maybeOf(context);
  return state != null && (state.pressed || state.hovered);
}

/// The React ListRadioItem prefix is a 24px Radiomark. Its row supplies the
/// single focus target and radio semantics.
class _RadioListMark extends StatelessWidget {
  const _RadioListMark({required this.checked, required this.enabled});

  final bool checked;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final pressed = enabled && _markEngaged(context);
    final gray300 = colors.isDark
        ? SeedPalette.gray300Dark
        : SeedPalette.gray300Light;
    return ExcludeSemantics(
      child: Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: checked && enabled
              ? (pressed ? colors.bg.brandSolidPressed : colors.bg.brandSolid)
              : pressed
              ? colors.bg.transparentPressed
              : !enabled && !checked
              ? gray300
              : colors.bg.transparent,
          border: checked && enabled
              ? null
              : Border.all(
                  color: checked ? gray300 : colors.stroke.neutralWeak,
                ),
        ),
        child: checked
            ? Container(
                width: enabled ? 10 : 12,
                height: enabled ? 10 : 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: enabled ? colors.fg.onBrandSolid : gray300,
                ),
              )
            : null,
      ),
    );
  }
}

class _DelayedPanel extends StatefulWidget {
  const _DelayedPanel({
    super.key,
    required this.delay,
    required this.label,
    required this.height,
    this.loadingLabel = 'Loading...',
    this.cacheKey,
  });
  final String? cacheKey;
  final Duration delay;
  final String label;
  final String loadingLabel;
  final double height;

  @override
  State<_DelayedPanel> createState() => _DelayedPanelState();
}

class _DelayedPanelState extends State<_DelayedPanel> {
  // React.lazy shares both pending and completed loads across remounts.
  static final _loads = Expando<Map<String, Completer<void>>>();
  Timer? _timer;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    final key = widget.cacheKey;
    if (key == null) {
      // Tab 2 uses a component-local effect with cleanup.
      _timer = Timer(widget.delay, _finish);
      return;
    }
    final loads = _loads[Navigator.of(context)] ??= {};
    final load = loads.putIfAbsent(key, () {
      final result = Completer<void>();
      Timer(widget.delay, result.complete);
      return result;
    });
    _loaded = load.isCompleted;
    if (!_loaded) unawaited(load.future.then((_) => _finish()));
  }

  void _finish() {
    if (mounted) setState(() => _loaded = true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _loaded
      ? Container(
          height: widget.height,
          padding: const EdgeInsets.all(16),
          color: context.seedColor.bg.criticalSolid,
          child: Text(
            widget.label,
            style: TextStyle(color: context.seedColor.fg.criticalContrast),
          ),
        )
      : Padding(
          padding: const EdgeInsets.all(16),
          child: Text(widget.loadingLabel),
        );
}

class _StickyTabsDelegate extends SliverPersistentHeaderDelegate {
  const _StickyTabsDelegate({
    required this.child,
    required this.background,
    required this.height,
  });
  final Widget child;
  final Color background;
  final double height;
  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => ColoredBox(color: background, child: child);
  @override
  bool shouldRebuild(_StickyTabsDelegate oldDelegate) =>
      oldDelegate.height != height ||
      oldDelegate.background != background ||
      oldDelegate.child != child;
}

/// `<Box overflowX="auto"><Box minWidth="640px">` from ActivityPagination.
Widget _minWidthScroller(Widget child) => LayoutBuilder(
  builder: (context, constraints) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: SizedBox(
      width: constraints.maxWidth < 640 ? 640 : constraints.maxWidth,
      child: child,
    ),
  ),
);

// A retreat first closes the pull gap, then scrolls the screen normally.
class _SwipeScreenPhysics extends ClampingScrollPhysics {
  const _SwipeScreenPhysics(this.holding, {super.parent});

  final bool Function() holding;

  @override
  _SwipeScreenPhysics applyTo(ScrollPhysics? ancestor) =>
      _SwipeScreenPhysics(holding, parent: buildParent(ancestor));

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => true;

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) =>
      holding() ? 0 : super.applyPhysicsToUserOffset(position, offset);
}

/// Reports a carousel panel's laid-out, unbounded content height to its owner.
/// React Embla AutoHeight measures the slide itself, not the viewport.
class _SwipePanelMeasure extends SingleChildRenderObjectWidget {
  const _SwipePanelMeasure({required this.onHeight, required super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _SwipePanelMeasureRender(onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _SwipePanelMeasureRender renderObject,
  ) {
    renderObject.onHeight = onHeight;
  }
}

class _SwipePanelMeasureRender extends RenderProxyBox {
  _SwipePanelMeasureRender(this.onHeight);

  ValueChanged<double> onHeight;
  double? _height;

  @override
  void performLayout() {
    super.performLayout();
    if (_height == size.height) return;
    _height = size.height;
    final measured = size.height;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached) onHeight(measured);
    });
  }
}
