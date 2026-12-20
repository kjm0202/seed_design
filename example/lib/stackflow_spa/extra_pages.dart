import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import 'spa_routes.dart';
import 'spa_types.dart';

/// React Stackflow SPA's indirect pages. The host provides the Scaffold/AppBar.
Widget? buildExtraPage(
  String activity,
  BuildContext context, {
  required SpaNavigate navigate,
  required VoidCallback goBack,
  Object? arguments,
}) {
  switch (activity) {
    case 'ActivityDetail':
      return _DetailPage(navigate: navigate, arguments: arguments);
    case 'ActivityCategorySheet':
      // The activity IS the modal; it has no independent AppBar behind it.
      return SpaOwnScaffold(child: _CategorySheetRoute(arguments: arguments));
    case 'ActivityAppBarSlot':
      return SpaOwnScaffold(
        child: _AppBarSlotPage(navigate: navigate, goBack: goBack),
      );
    case 'ActivityDialog':
      return _DialogPage(navigate: navigate);
    case 'ActivityAppScreenIntersectionObserver':
      return SpaOwnScaffold(child: _IntersectionObserverPage(goBack: goBack));
    case 'ActivityAlertDialogStackflow':
      // React mounts only AlertDialogRoot(defaultOpen), not an AppScreen bar.
      return SpaOwnScaffold(child: _StackflowAlertDialogPage(goBack: goBack));
    case 'ActivityArticlePreventDrag':
      return const _ArticlePreventDragPage();
    default:
      return null;
  }
}

const _styles = ['slideFromRightIOS', 'fadeFromBottomAndroid', 'fadeIn'];

Widget _button(
  String text,
  VoidCallback? action, {
  SeedButtonVariant variant = SeedButtonVariant.neutralSolid,
  bool fullWidth = true,
}) => SeedButton(
  label: text,
  onPressed: action,
  variant: variant,
  isFullWidth: fullWidth,
);

class _DetailPage extends StatelessWidget {
  const _DetailPage({required this.navigate, this.arguments});
  final SpaNavigate navigate;
  final Object? arguments;

  @override
  Widget build(BuildContext context) {
    final map = arguments is Map ? arguments! as Map : const {};
    final body = map['body'] is String ? map['body'] as String : '';
    final current = map['transitionStyle'] is String
        ? map['transitionStyle'] as String
        : null;
    // React ActivityDetail.tsx:42–60: two sections (x3 vertical padding)
    // separated by x4, with an x2 gap inside each section. Keep the
    // articleBody typography rather than an unrelated literal TextStyle.
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The page title is already provided by host AppBarMain.
              if (body.isNotEmpty)
                Text(body, style: context.seedTypography.articleBody),
              if (current != null) ...[
                const SizedBox(height: 8),
                Text(
                  'transitionStyle: $current',
                  style: context.seedTypography.articleBody,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          // Leave room for the longest transition name on small screens.
          padding: EdgeInsets.symmetric(
            horizontal: ((MediaQuery.sizeOf(context).width - 312) / 2).clamp(
              4.0,
              16.0,
            ),
            vertical: 12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < _styles.length; i++) ...[
                if (i != 0) const SizedBox(height: 8),
                _button(
                  'transitionStyle: ${_styles[i]}',
                  () => navigate(
                    'ActivityTransitionStyle',
                    arguments: {'transitionStyle': _styles[i]},
                  ),
                  variant: current == _styles[i]
                      ? SeedButtonVariant.neutralWeak
                      : SeedButtonVariant.neutralSolid,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

const _categories = <({String value, String label})>[
  (value: 'electronics', label: '전자기기'),
  (value: 'fashion', label: '패션/의류'),
  (value: 'food', label: '식품/음료'),
  (value: 'home', label: '가구/인테리어'),
  (value: 'sports', label: '스포츠/레저'),
  (value: 'beauty', label: '뷰티/미용'),
  (value: 'books', label: '도서/음반'),
  (value: 'toys', label: '완구/취미'),
  (value: 'pet', label: '반려동물용품'),
  (value: 'baby', label: '유아동'),
  (value: 'digital', label: '디지털/가전'),
  (value: 'car', label: '자동차용품'),
  (value: 'office', label: '문구/오피스'),
  (value: 'health', label: '건강/의료'),
  (value: 'travel', label: '여행/티켓'),
  (value: 'kitchen', label: '주방용품'),
  (value: 'garden', label: '정원/원예'),
  (value: 'music', label: '악기/음향'),
  (value: 'art', label: '미술/공예'),
  (value: 'jewelry', label: '쥬얼리/시계'),
  (value: 'camping', label: '캠핑/아웃도어'),
  (value: 'fishing', label: '낚시용품'),
  (value: 'golf', label: '골프'),
  (value: 'cycling', label: '자전거'),
  (value: 'game', label: '게임/콘솔'),
  (value: 'collectibles', label: '수집품/굿즈'),
  (value: 'handmade', label: '핸드메이드'),
  (value: 'vintage', label: '빈티지/앤틱'),
  (value: 'rental', label: '대여서비스'),
  (value: 'etc', label: '기타'),
];

/// Presents a sheet automatically; returns {value, label} to the caller route.
class _CategorySheetRoute extends StatefulWidget {
  const _CategorySheetRoute({this.arguments});
  final Object? arguments;
  @override
  State<_CategorySheetRoute> createState() => _CategorySheetRouteState();
}

class _CategorySheetRouteState extends State<_CategorySheetRoute> {
  bool opened = false;
  String? _lastSelected;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (opened) return;
    opened = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _present();
    });
  }

  Future<void> _present() async {
    final args = widget.arguments is Map ? widget.arguments! as Map : const {};
    final initial = args['defaultValue'] is String
        ? args['defaultValue'] as String
        : null;
    // Stackflow keeps a directly opened root active. Avoid dismissing its
    // sheet so a no-op pop preserves the list position and focused option.
    final canPop = ModalRoute.of(context)?.isFirst == false;
    final result = await showSeedBottomSheet<Map<String, String>>(
      context: context,
      isDismissible: canPop,
      enableDrag: canPop,
      child: PopScope<Map<String, String>>(
        canPop: canPop,
        child: _CategorySheetContent(
          canPop: canPop,
          initial: _lastSelected ?? initial,
          onSelectionChanged: (next) => _lastSelected = next,
        ),
      ),
    );
    if (!mounted) return;
    _lastSelected = result?['value'] ?? _lastSelected;
    if (ModalRoute.of(context)?.isFirst ?? true) {
      // A programmatic Navigator.pop can bypass PopScope.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _present();
      });
      return;
    }
    // A sheet PUSH from Form has a caller: deliver its result and pop.
    Navigator.of(context).pop<Map<String, String>>(result);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

class _CategorySheetContent extends StatefulWidget {
  const _CategorySheetContent({
    required this.canPop,
    this.initial,
    this.onSelectionChanged,
  });
  final bool canPop;
  final String? initial;
  final ValueChanged<String?>? onSelectionChanged;
  @override
  State<_CategorySheetContent> createState() => _CategorySheetContentState();
}

class _CategorySheetContentState extends State<_CategorySheetContent> {
  late String? selected = _categories.any((c) => c.value == widget.initial)
      ? widget.initial
      : null;

  void _confirm() {
    final value = selected;
    if (value == null || !widget.canPop) return;
    final label = _categories.firstWhere((item) => item.value == value).label;
    Navigator.of(context)
        .pop<Map<String, String>>({'value': value, 'label': label});
  }

  @override
  Widget build(BuildContext context) => SeedBottomSheet(
    title: '카테고리 선택',
    showHandle: true,
    onClosePressed: widget.canPop ? null : () {},
    contentPadding: EdgeInsets.zero,
    content: ConstrainedBox(
      // React ActivityCategorySheet: maxHeight=400, not fixed height=400.
      constraints: const BoxConstraints(maxHeight: 400),
      child: RadioGroup<String>(
        groupValue: selected,
        onChanged: (next) {
          setState(() => selected = next);
          widget.onSelectionChanged?.call(next);
        },
        child: Semantics(
          label: '카테고리 선택',
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: _categories.length,
            itemBuilder: (context, index) {
              final category = _categories[index];
              return SeedRadioListItem<String>(
                title: category.label,
                value: category.value,
                groupValue: selected,
                showDivider: false,
                tone: SeedControlTone.neutral,
              );
            },
          ),
        ),
      ),
    ),
    footer: SeedButton(
      label: '완료',
      onPressed: selected == null ? null : _confirm,
      enabled: selected != null,
      size: SeedButtonSize.large,
      variant: SeedButtonVariant.neutralSolid,
      isFullWidth: true,
    ),
  );
}

class _AppBarSlotPage extends StatelessWidget {
  const _AppBarSlotPage({required this.navigate, required this.goBack});
  final SpaNavigate navigate;
  final VoidCallback goBack;

  @override
  Widget build(BuildContext context) {
    final isRoot = ModalRoute.of(context)?.isFirst ?? true;
    return spaCupertinoScaffold(
      context,
      background: context.seedColor.bg.layerDefault,
      bar: SeedTopNavigation(
        leading: isRoot
            ? null
            : SeedTopNavigationIconButton(
                icon: const Icon(Icons.chevron_left_rounded),
                semanticsLabel: '뒤로',
                onPressed: goBack,
              ),
        centerTitle: false,
        // React ActivityAppBarSlot FakeSearchBar: the AppBar is 56px tall.
        // Its outer Flex has py=x2 / px=x2_5 and an inner growing field
        // with px=x3, a 1px neutral-muted stroke and t4Medium placeholder.
        // Do not compress content-height and padding into a 36px box.
        // Official AppBarSlot is a growing flex item, not a centered AppBarMain
        // title; use the shared slot contract to keep the full x4 gutter and
        // icon-button edge margins without one-off width adjustments.
        slot: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: context.seedColor.bg.neutralWeak,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: context.seedColor.stroke.neutralMuted),
            ),
            child: Text(
              '검색어를 입력하세요',
              style: context.seedTypography.t4Medium.copyWith(
                // Keep the example label readable on its neutralWeak surface.
                color: context.seedColor.fg.neutralMuted,
              ),
            ),
          ),
        ),
        actions: [
          for (var i = 0; i < 2; i++)
            SeedTopNavigationIconButton(
              semanticsLabel: '알림',
              icon: const Icon(Icons.notifications_none_rounded),
              // Official ActivityAppBarSlot bells are enabled buttons without
              // an onClick handler. Preserve focus and enabled styling.
              onPressed: () {},
            ),
        ],
      ),
      body: spaSideSafeArea(
        ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'AppBar.Slot은 커스텀 요소에 stackflow 트랜지션 애니메이션을 적용합니다. 이 페이지에서 뒤로 swipe하면 검색바가 IconButton과 동일하게 fade 트랜지션됩니다.',
              style: context.seedTypography.articleBody,
            ),
            const SizedBox(height: 12),
            _button('이 액티비티 다시 열기', () => navigate('ActivityAppBarSlot')),
          ],
        ),
      ),
    );
  }
}

class _DialogPage extends StatefulWidget {
  const _DialogPage({required this.navigate});
  final SpaNavigate navigate;
  @override
  State<_DialogPage> createState() => _DialogPageState();
}

class _DialogPageState extends State<_DialogPage> {
  bool overflow = true;

  Future<void> _openDialog() => showSeedDialog<void>(
    // The official Dialog snippet this page ports sets closeOnInteractOutside.
    barrierDismissible: false,
    context: context,
    child: SeedDialog(
      size: SeedDialogSize.medium,
      title: '스크롤 테스트',
      description: 'body가 오버플로일 때만 하단 fade와 padding-bottom이 적용됩니다',
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 1; i <= (overflow ? 16 : 1); i++) ...[
            // React VStack gap=x4 separates siblings, with no trailing gap.
            if (i > 1) const SizedBox(height: 16),
            Text(
              '$i. 본문이 길어지면 Body 영역만 스크롤됩니다. '
              '오버플로 상태에서만 하단이 서서히 사라지는 마스크와 '
              'padding-bottom이 적용되고, 스크롤하면 헤더 아래에 구분선이 나타납니다.',
              style: context.seedTypography.t4Regular.copyWith(
                color: context.seedColor.fg.neutral,
              ),
            ),
          ],
        ],
      ),
      footer: Builder(
        builder: (dialogContext) => Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            _button(
              '취소',
              () => Navigator.of(dialogContext).pop(),
              fullWidth: false,
              variant: SeedButtonVariant.neutralWeak,
            ),
            const SizedBox(width: 8),
            _button(
              '확인',
              () => Navigator.of(dialogContext).pop(),
              fullWidth: false,
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      SeedSwitch(
        label: '긴 본문 (오버플로)',
        size: SeedSwitchSize.size16,
        tone: SeedControlTone.neutral,
        checked: overflow,
        onCheckedChange: (next) => setState(() => overflow = next),
      ),
      const SizedBox(height: 20),
      _button('다이얼로그 열기', _openDialog),
    ],
  );
}

class _IntersectionObserverPage extends StatefulWidget {
  const _IntersectionObserverPage({required this.goBack});
  final VoidCallback goBack;
  @override
  State<_IntersectionObserverPage> createState() =>
      _IntersectionObserverPageState();
}

class _IntersectionObserverPageState extends State<_IntersectionObserverPage> {
  final ScrollController scroll = ScrollController();
  bool whiteVisible = true;

  @override
  void initState() {
    super.initState();
    scroll.addListener(_updateTone);
  }

  void _updateTone() {
    if (!scroll.hasClients) return;
    final visible = scroll.offset <= 400;
    if (visible != whiteVisible) setState(() => whiteVisible = visible);
  }

  @override
  void dispose() {
    scroll.removeListener(_updateTone);
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.seedColor.bg.layerDefault,
    extendBodyBehindAppBar: true,
    appBar: SeedTopNavigation(
      titleText: 'Preview',
      platform: SeedTopNavigationPlatform.cupertino,
      tone: whiteVisible
          ? SeedTopNavigationTone.transparent
          : SeedTopNavigationTone.layer,
      automaticallyImplyLeading: false,
      // React AppBarCloseButton renders only for activity.isRoot. The SPA
      // Navigator's isFirst corresponds to its retained Activity root, not
      // to whether this route was reached through a deep link or a PUSH.
      leading: (ModalRoute.of(context)?.isFirst ?? true)
          ? SeedTopNavigationIconButton(
              semanticsLabel: 'Close',
              icon: const Icon(Icons.close),
              onPressed: widget.goBack,
            )
          : null,
      actions: [
        SeedTopNavigationIconButton(
          semanticsLabel: 'Notification',
          icon: const Icon(Icons.notifications),
          // ActivityAppScreenIntersectionObserver.tsx:63-66 has no click
          // handler. Keep the visual/semantic button enabled (white icon in
          // the transparent bar), but do not invent a snackbar side effect.
          onPressed: () {},
        ),
      ],
    ),
    body: Stack(
      fit: StackFit.expand,
      children: [
        spaSideSafeArea(
          ListView(
            controller: scroll,
            padding: EdgeInsets.zero,
            children: [
              // The text inherits the page color, so it disappears in dark mode, as
              // it does in the official example.
              const SizedBox(
                height: 400,
                child: ColoredBox(
                  color: Colors.white,
                  child: Center(child: Text('하얀 이미지')),
                ),
              ),
              SizedBox(
                height: 1000,
                child: ColoredBox(
                  color: context.seedColor.isDark
                      ? SeedPalette.gray800Dark
                      : SeedPalette.gray800Light,
                  child: Center(
                    child: Text(
                      '컨텐츠 영역',
                      style: TextStyle(
                        color: context.seedColor.fg.onNeutralSolid,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // AppScreen's fade extends 10px beyond the 56px toolbar.
        if (whiteVisible)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 66 + MediaQuery.paddingOf(context).top,
            child: const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x59000000), Color(0x00000000)],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _StackflowAlertDialogPage extends StatefulWidget {
  const _StackflowAlertDialogPage({required this.goBack});
  final VoidCallback goBack;
  @override
  State<_StackflowAlertDialogPage> createState() =>
      _StackflowAlertDialogPageState();
}

class _StackflowAlertDialogPageState extends State<_StackflowAlertDialogPage> {
  bool shown = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (shown) return;
    shown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showAlert();
    });
  }

  Future<void> _showAlert() async {
    await showSeedDialog<void>(
      context: context,
      barrierDismissible: false,
      child: SeedAlertDialog(
        title: '제목',
        description: 'Stackflow',
        cancelText: null,
        footer: Builder(
          builder: (dialogContext) => SeedButton(
            label: '확인',
            variant: SeedButtonVariant.neutralSolid,
            isFullWidth: true,
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ),
      ),
    );
    if (mounted) widget.goBack();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

class _ArticlePreventDragPage extends StatelessWidget {
  const _ArticlePreventDragPage();

  @override
  Widget build(BuildContext context) => SeedTabsView(
    items: const [
      SeedTabItem(label: 'Tab 1', value: '1'),
      SeedTabItem(label: 'Tab 2', value: '2'),
    ],
    carousel: true,
    swipeable: true,
    fill: true,
    children: [
      ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          const SeedPageBanner(
            prefixIcon: Icon(Icons.error),
            description: '상위 요소에 `user-select: none;` 스타일 적용됨',
            tone: SeedPageBannerTone.warning,
            variant: SeedPageBannerVariant.solid,
          ),
          const SizedBox(height: 32),
          GestureDetector(
            // Tabs.carouselPreventDrag covers the Article's padding too.
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) {},
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SeedArticle(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      container: true,
                      header: true,
                      headingLevel: 1,
                      child: Text(
                        'Article',
                        style: context.seedTypography.t6Bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '이 요소는 Article 내부에 있으므로 텍스트 선택이 가능합니다. '
                      '이 Article은 Tabs 제스처를 호출하지 않도록 설정되어 있습니다. '
                      '여기를 왼쪽으로 스와이프하면 탭이 전환되는 대신 텍스트가 선택됩니다.',
                      style: context.seedTypography.articleBody,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 32),
          const SeedDivider(),
          const SizedBox(height: 32),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  container: true,
                  header: true,
                  headingLevel: 1,
                  child: Text(
                    'Article 외부',
                    style: context.seedTypography.t6Bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '이 요소는 Article 외부에 있으므로 텍스트 선택이 불가능합니다. '
                  '이 요소는 탭 스와이프를 호출할 수 있습니다. '
                  '여기를 왼쪽으로 스와이프해보세요.',
                  style: context.seedTypography.articleBody,
                ),
              ],
            ),
          ),
        ],
      ),
      const Padding(padding: EdgeInsets.all(16), child: Text('안녕하세요!')),
    ],
  );
}
