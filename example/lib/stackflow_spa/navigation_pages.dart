import 'package:flutter/gestures.dart' show PointerDeviceKind;

import 'dart:async';
import 'dart:ui' show SemanticsRole;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart'
    show
        OverflowBoxFit,
        RenderAbstractViewport,
        RenderProxyBox,
        ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:seed_design/seed_design.dart';

import 'spa_types.dart';
import 'spa_history.dart';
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

class _NavigationPageState extends State<_NavigationPage> {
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
  SeedSideNavTone _navTone = SeedSideNavTone.neutral;
  String _density = 'medium';
  int _simpleTab = 0;
  bool _tabTwoLoaded = false;
  Timer? _tabTwoTimer;
  int _swipeTab = 0;
  final PageController _swipePages = PageController();
  final ScrollController _swipeScroll = ScrollController();
  final Map<int, double> _swipePanelHeights = {};

  void _onSwipePageChanged(int index) {
    if (_swipeTab == index) return;
    setState(() => _swipeTab = index);
    // Tab 1 owns PullToRefresh while Tab 2 does not. Changing that wrapper
    // remounts the nested PageView. Restore Embla's selected slide after its
    // new viewport attaches, otherwise Flutter resets it to initialPage=0.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_swipePages.hasClients || _swipeTab != index) return;
      if ((_swipePages.page ?? index).round() != index) {
        _swipePages.jumpToPage(index);
      }
    });
  }

  String _radioSelection = 'prefix-title-unchecked-suffix-none';
  String? _pendingRadioFocus;
  final ScrollController _radioScroll = ScrollController();
  late final List<_ListCase> _radioEntries = _variants();
  final Map<String, FocusNode> _radioFocusNodes = {};
  final Map<String, bool> _checks = {};
  bool _feedDialogShowing = false;
  bool _feedDialogClosedLocally = false;
  bool _feedDialogPushPending = false;
  Route<dynamic>? _feedDialogRoute;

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
    if (mounted) setState(() => _collapsed = collapsed);
  }

  void _setCollapsed(bool value) {
    setState(() => _collapsed = value);
    unawaited(SharedPreferencesAsync().setBool('sidebar-collapsed', value));
  }

  @override
  void dispose() {
    _tabTwoTimer?.cancel();
    _swipePages.dispose();
    _swipeScroll.dispose();
    _radioScroll.dispose();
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
    final current = _pendingRadioFocus == null && focused != -1
        ? focused
        : enabled.indexWhere((entry) => entry.key == _radioSelection);
    final next = enabled[(current + direction) % enabled.length].key;
    final scheduleReveal = _pendingRadioFocus == null;
    setState(() => _radioSelection = next);
    _pendingRadioFocus = next;
    // Keep receiving arrow keys while the newly selected row is built.
    if (_radioFocusNodes[next]?.context?.mounted != true) group.requestFocus();
    if (scheduleReveal) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealRadio(group));
    }
    return KeyEventResult.handled;
  }

  void _revealRadio(FocusNode group) {
    final key = _pendingRadioFocus;
    if (!mounted || key == null) return;
    if (!group.hasFocus || !_radioScroll.hasClients) {
      _pendingRadioFocus = null;
      return;
    }

    final position = _radioScroll.position;
    final node = _radioFocusNodes[key];
    final rowContext = node?.context;
    if (node != null && rowContext != null && rowContext.mounted) {
      final row = rowContext.findRenderObject()!;
      final viewport = RenderAbstractViewport.of(row);
      final leadingOffset = viewport.getOffsetToReveal(row, 0).offset;
      unawaited(
        position.ensureVisible(
          row,
          alignmentPolicy: leadingOffset < position.pixels
              ? ScrollPositionAlignmentPolicy.keepVisibleAtStart
              : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ),
      );
      _pendingRadioFocus = null;
      node.requestFocus();
      return;
    }

    // Lazy rows may wrap to a different height. Advance by a viewport and let
    // the list lay out more children until it can reveal the actual row.
    final firstBuilt = _radioEntries.indexWhere(
      (entry) => _radioFocusNodes[entry.key]?.context?.mounted ?? false,
    );
    final target = _radioEntries.indexWhere((entry) => entry.key == key);
    final step = target < firstBuilt ? -1 : 1;
    final offset = (position.pixels + step * position.viewportDimension).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (offset == position.pixels) {
      _pendingRadioFocus = null;
      return;
    }
    position.jumpTo(offset);
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealRadio(group));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.activity == 'ActivitySwipeableTabs') {
      final history = SpaHistoryDelegate.maybeOf(context);
      if (history != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _reconcileFeedDialog(history);
        });
      }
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
          child: _simpleTab == 1
              ? (_tabTwoLoaded
                    ? _outlinedTabsPanel('Tab 2 content')
                    : const Text('Loading...'))
              : _outlinedTabsPanel(
                  'Tab ${_simpleTab + 1} content',
                  contentHeight: _simpleTab == 0 ? 1000 : null,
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
      final content = SingleChildScrollView(
        key: const PageStorageKey<String>('swipeable-tabs-screen-scroll'),
        controller: _swipeScroll,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SeedPullToRefreshPreventPull(
              child: SeedTabs(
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
                  _swipePages.animateToPage(
                    index == 0 ? 0 : 1,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOut,
                  );
                },
              ),
            ),
            AnimatedContainer(
              duration: _swipePanelHeights.containsKey(_swipeTab)
                  ? const Duration(milliseconds: 250)
                  : Duration.zero,
              curve: Curves.easeOut,
              height: carouselHeight,
              child: PageView(
                key: const PageStorageKey<String>('swipeable-tabs-carousel'),
                // Embla's carousel also takes mouse drags.
                scrollBehavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: {
                    ...ScrollConfiguration.of(context).dragDevices,
                    PointerDeviceKind.mouse,
                  },
                ),
                controller: _swipePages,
                onPageChanged: _onSwipePageChanged,
                allowImplicitScrolling: true,
                scrollCacheExtent: ScrollCacheExtent.viewport(2),
                children: [
                  _swipeFeedPanel(0, withDialog: true),
                  _swipeFeedPanel(1, withDialog: false),
                ],
              ),
            ),
          ],
        ),
      );
      // React mounts PTR in the first TabsContent only. Flutter's listener
      // must enclose the actual vertical Scrollable to receive overscroll at
      // the top, and the second tab must have no PTR gesture handler.
      return _swipeTab == 0
          ? SeedPullToRefresh(
              onRefresh: () => Future<void>.delayed(const Duration(seconds: 1)),
              child: content,
            )
          : content;
    }
    if (animated) {
      return SingleChildScrollView(
        child: Column(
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
              fill: true,
              selectedIndex: _swipeTab == 0 ? 0 : 2,
              onTabSelected: (index) {
                if (index != 1) setState(() => _swipeTab = index == 0 ? 0 : 1);
              },
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              alignment: Alignment.topCenter,
              child: _swipeTab == 0
                  ? _outlinedTabsPanel('Tab 1 content', contentHeight: 1000)
                  : _animatedCompactPanel(),
            ),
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
        showBorder: false,
        color: context.seedColor.bg.informativeWeak,
        foreground: context.seedColor.fg.informativeContrast,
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
        showBorder: false,
        // React selected Tab3 has a 232px outer rect: 200px + p=x4 (32px).
        height: 232,
        color: context.seedColor.bg.positiveSolid,
        foreground: context.seedColor.fg.positiveContrast,
      ),
      _DelayedPanel(
        key: const ValueKey('lazy-4'),
        delay: const Duration(milliseconds: 1500),
        height: 432,
        label: 'Lazy loaded content (400px tall, 1500ms delay)',
        loadingLabel: 'Suspense loading...',
      ),
      _panel(
        'Tab 5: Immediate (150px)',
        showBorder: false,
        height: 182,
        color: context.seedColor.bg.warningSolid,
        foreground: context.seedColor.fg.warningContrast,
      ),
      if (chip)
        for (var n = 6; n <= 10; n++)
          _panel('Tab $n: Immediate (120px)', height: 152, showBorder: false),
    ];
    final explanation = chip
        ? 'Check 1 (DES-1532): tab 2/4 content loads after a delay and the carousel height follows.\n'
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
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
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
    EdgeInsetsGeometry padding = const EdgeInsets.all(SeedDimension.x4),
    Color? color,
    Color? foreground,
    bool showBorder = true,
  }) => Container(
    height: height,
    alignment: Alignment.topLeft,
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? Theme.of(context).colorScheme.surface,
      border: showBorder
          ? Border.all(color: Theme.of(context).dividerColor)
          : null,
    ),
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

  Widget _swipeFeedPanel(int index, {required bool withDialog}) => OverflowBox(
    minHeight: 0,
    maxHeight: double.infinity,
    alignment: Alignment.topCenter,
    child: _SwipePanelMeasure(
      onHeight: (height) {
        if (!mounted || !height.isFinite || height <= 0) return;
        if ((_swipePanelHeights[index] ?? -1) == height) return;
        setState(() => _swipePanelHeights[index] = height);
      },
      child: _feedList(withDialog: withDialog),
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
          SeedListItem(titleText: 'AlertDialog (step)', onTap: _showFeedDialog),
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

  void _showFeedDialog() {
    final history = SpaHistoryDelegate.maybeOf(context);
    if (history == null) {
      _openFeedDialog(null);
      return;
    }
    if (_feedDialogClosedLocally && history.isStepOpen('alert-dialog')) {
      // React's Step keeps the query parameter after setOpen(false). The
      // trigger can reopen that same Step without another history entry.
      _feedDialogClosedLocally = false;
      if (!_feedDialogShowing) _openFeedDialog(history);
    } else {
      history.pushStep('alert-dialog');
    }
  }

  void _removeFeedDialog() {
    final route = _feedDialogRoute;
    if (route != null && route.isActive) {
      Navigator.of(context, rootNavigator: true).removeRoute(route);
    }
  }

  void _reconcileFeedDialog(SpaHistoryDelegate history) {
    if (!history.isActiveActivity(context)) return;
    final expectedOpen = history.isStepOpen('alert-dialog');
    if (!expectedOpen) _feedDialogClosedLocally = false;
    if (expectedOpen && !_feedDialogShowing && !_feedDialogClosedLocally) {
      _openFeedDialog(history);
    } else if (!expectedOpen && _feedDialogShowing) {
      _removeFeedDialog();
    }
  }

  Future<void> _openFeedDialog(SpaHistoryDelegate? history) async {
    if (_feedDialogShowing) return;
    _feedDialogShowing = true;
    try {
      await showSeedDialog<void>(
        context: context,
        child: Builder(
          builder: (dialogContext) {
            _feedDialogRoute = ModalRoute.of(dialogContext);
            return SeedAlertDialog(
              title: '제목',
              description:
                  'Lorem ipsum dolor sit amet consectetur adipisicing elit.',
              footer: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SeedButton(
                    label: '확인',
                    onPressed: () {
                      _feedDialogClosedLocally = true;
                      _removeFeedDialog();
                    },
                  ),
                  const SizedBox(height: 8),
                  SeedButton(
                    label: 'ActivityChipButton',
                    variant: SeedButtonVariant.neutralSolid,
                    onPressed: () {
                      _feedDialogPushPending = true;
                      _removeFeedDialog();
                    },
                  ),
                ],
              ),
            );
          },
        ),
      );
    } finally {
      _feedDialogShowing = false;
      _feedDialogRoute = null;
      if (mounted && (history?.isActiveActivity(context) ?? true)) {
        if (_feedDialogPushPending) {
          _feedDialogPushPending = false;
          // Keep the source Step's history entry. Back from the child must
          // restore ?alert-dialog=open and its dialog, as React does.
          widget.navigate('ActivityChipButton');
        } else if (history != null &&
            !_feedDialogClosedLocally &&
            history.isStepOpen('alert-dialog')) {
          history.popStep('alert-dialog');
        }
      }
    }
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

  /// React's SelectBox.Group is a fixed-column CSS grid:
  /// repeat(columns, minmax(0, 1fr)). The *grid tracks* must always fill the
  /// real content inset, even when only a few pixels remain beside the 240px
  /// sidebar. React's SelectBox root clips its overflowing contents; Flutter
  /// otherwise lets its Row constraints leak out of the cell. Keep the native
  /// SeedSelectBox radio/focus semantics but clip its visual subtree inside
  /// each exact-width grid track at extremely narrow widths.
  Widget _scrollableSelectGroup({
    required int columns,
    required SeedSelectBoxGroup child,
  }) => LayoutBuilder(
    builder: (context, bounds) {
      const contentMinWidth = 68.0;
      final minWidth = columns * contentMinWidth + (columns - 1) * 12;
      // Official English option labels are indivisible words (normal CSS
      // word-break); Flutter's default character wrapping would grow even a
      // fully visible 69-100px card at high text scale.
      Widget keepLabelsOnOneLine(Widget subtree) => DefaultTextStyle.merge(
        softWrap: false,
        maxLines: 1,
        overflow: TextOverflow.clip,
        child: subtree,
      );
      if (bounds.maxWidth >= minWidth) {
        return keepLabelsOnOneLine(child);
      }
      final selected = child.value;
      return SeedSelectBoxGroup(
        semanticsLabel: child.semanticsLabel,
        columns: columns,
        value: selected,
        onValueChange: child.onValueChange,
        children: [
          for (final item in child.children)
            Stack(
              key: item is SeedSelectBox
                  ? ValueKey('side-nav-grid-card-${item.value}')
                  : null,
              children: [
                ClipRect(
                  child: OverflowBox(
                    fit: OverflowBoxFit.deferToChild,
                    alignment: Alignment.topLeft,
                    minWidth: contentMinWidth,
                    maxWidth: contentMinWidth,
                    child: keepLabelsOnOneLine(item),
                  ),
                ),
                // The original root's right border would otherwise be clipped
                // away with its content. CSS grid still paints that border at
                // the exact end of each minmax(0) track.
                if (item is SeedSelectBox)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: SeedBorderRadius.r3,
                          border: Border.all(
                            width: selected == item.value ? 2 : 1,
                            color: selected == item.value
                                ? context.seedColor.stroke.neutralContrast
                                : context.seedColor.stroke.neutralWeak,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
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
                  footer: Semantics(
                    container: true,
                    button: true,
                    selected: _navSelection == '알림',
                    child: Tooltip(
                      message: '알림',
                      // The visible text already names the official button.
                      excludeFromSemantics: true,
                      child: InkWell(
                        onTap: () => setState(() => _navSelection = '알림'),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color: _navSelection == '알림'
                                ? context.seedColor.bg.transparentSelected
                                : Colors.transparent,
                          ),
                          child: Row(
                            mainAxisAlignment: _collapsed
                                ? MainAxisAlignment.center
                                : MainAxisAlignment.start,
                            children: [
                              const Icon(Icons.notifications, size: 20),
                              if (!_collapsed) ...[
                                const SizedBox(width: 12),
                                Text(
                                  '알림',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.seedTypography.t4Medium,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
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
                          Text(
                            'Side Navigation Tone',
                            style: context.seedTypography.t5Medium,
                          ),
                          const SizedBox(height: 8),
                          _scrollableSelectGroup(
                            columns: 2,
                            child: SeedSelectBoxGroup(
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
                                    title: tone.name,
                                    value: tone.name,
                                    control: SeedSelectBoxControl.radiomark,
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Layout Density',
                            style: context.seedTypography.t5Medium,
                          ),
                          const SizedBox(height: 8),
                          _scrollableSelectGroup(
                            columns: 3,
                            child: SeedSelectBoxGroup(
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
    final list = ListView.builder(
      controller: isRadio ? _radioScroll : null,
      itemCount: entries.length,
      itemBuilder: (context, index) =>
          _variantItem(entries[index], index == entries.length - 1),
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
        ? SeedCheckmark(
            value: value,
            variant: entry.state.startsWith('ghost')
                ? SeedCheckboxShape.ghost
                : SeedCheckboxShape.square,
            size: SeedCheckboxSize.large,
            enabled: !entry.disabled,
          )
        : toggle
        ? SeedSwitchMark(
            checked: value,
            tone: tone,
            enabled: !entry.disabled,
            interactive: false,
          )
        : null;
    final prefix = selectable && entry.position == 'prefix'
        ? mark
        : _prefix(entry.prefix);
    final suffix = selectable && entry.position == 'suffix'
        ? mark
        : _suffix(
            entry.suffix,
            onPressed: button
                ? () {}
                : link
                ? () => unawaited(_showLinkDestination())
                : _showSuffixAlert,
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
    // React ListLinkItem has href=https://example.com, target=_blank.
    // The dedicated link row supplies URI/link semantics while the callback
    // continues to request an external browser tab.
    if (link) {
      return SeedListLinkItem(
        key: ValueKey(entry.key),
        uri: Uri.parse('https://example.com'),
        title: title,
        detailText: detail,
        prefix: prefix,
        suffix: suffix,
        highlighted: entry.content.contains('highlighted'),
        enabled: !entry.disabled,
        showDivider: !isLast,
        onTap: () => unawaited(_showLinkDestination()),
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
          ? () => _showListDialog()
          : null,
    );
    if (radio) {
      final node = _radioFocusNodes.putIfAbsent(
        entry.key,
        () => FocusNode(debugLabel: 'ListRadio ${entry.key}'),
      );
      return SeedPressable(
        focusNode: node,
        enabled: !entry.disabled,
        semanticButton: false,
        activateOnEnter: false,
        unfocusOnDisabledTap: true,
        enableScale: false,
        focusRingInside: true,
        checked: marked,
        inMutuallyExclusiveGroup: true,
        semanticsLabel: detail == null ? entry.key : '${entry.key}\n$detail',
        onTap: () {
          _pendingRadioFocus = null;
          node.requestFocus();
          setState(() => _radioSelection = entry.key);
        },
        child: row,
      );
    }
    return row;
  }

  Widget? _prefix(String variant) => switch (variant) {
    'icon' => const Icon(Icons.account_circle_outlined),
    'avatar' => const SeedAvatar(
      image: NetworkImage(
        'https://avatars.githubusercontent.com/u/54893898?v=4',
      ),
      placeholder: SeedIdentityPlaceholder(),
      size: SeedAvatarSize.size48,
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

  void _showListDialog() => showSeedAlertDialog(
    context: context,
    title: 'consectetur',
    description: 'Veniam qui nulla minim sit ad Lorem fugiat consequat ad consequat velit ullamco proident id.',
    confirmText: '닫기',
    cancelText: null,
  );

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

/// The React ListRadioItem prefix is a 24px Radiomark. Its row supplies the
/// single focus target and radio semantics.
class _RadioListMark extends StatelessWidget {
  const _RadioListMark({required this.checked, required this.enabled});

  final bool checked;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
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
              ? colors.bg.brandSolid
              : !enabled && !checked
              ? gray300
              : colors.bg.transparent,
          border: Border.all(
            color: checked && enabled
                ? colors.bg.brandSolid
                : !enabled && checked
                ? gray300
                : colors.stroke.neutralWeak,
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
  });
  final Duration delay;
  final String label;
  final String loadingLabel;
  final double height;

  @override
  State<_DelayedPanel> createState() => _DelayedPanelState();
}

class _DelayedPanelState extends State<_DelayedPanel> {
  Timer? _timer;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, () {
      if (mounted) setState(() => _loaded = true);
    });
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
