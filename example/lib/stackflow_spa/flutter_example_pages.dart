import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import 'spa_catalog.dart';
import 'spa_types.dart';

Widget? buildFlutterExamplePage(
  String activity, {
  required SpaNavigate navigate,
}) => switch (activity) {
  'ActivityFlutterExamples' => ListView(
    children: [
      for (final (entry, types) in flutterExamples)
        SeedListItem(
          titleText: entry.title,
          detailText: types,
          suffix: const Icon(Icons.chevron_right),
          onTap: () => navigate(entry.activity),
        ),
    ],
  ),
  'ActivityFlutterScroll' => const _ScrollAndFloatingButtons(),
  'ActivityFlutterDisclosure' => const _BadgesAndDisclosure(),
  'ActivityFlutterLayout' => _FormAndLayout(navigate: navigate),
  _ => null,
};

class _ScrollAndFloatingButtons extends StatefulWidget {
  const _ScrollAndFloatingButtons();

  @override
  State<_ScrollAndFloatingButtons> createState() =>
      _ScrollAndFloatingButtonsState();
}

class _ScrollAndFloatingButtonsState extends State<_ScrollAndFloatingButtons> {
  final _scroll = ScrollController();
  int _added = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    minimum: const EdgeInsets.only(bottom: 8),
    top: false,
    child: Stack(
      fit: StackFit.expand,
      children: [
        SeedScrollArea(
          controller: _scroll,
          focusableWhenScrollable: true,
          hideScrollbar: false,
          showScrolledDivider: true,
          color: context.seedColor.bg.layerDefault,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Tab으로 목록에 포커스를 둔 뒤 방향키, Page Up/Down, Home/End로 '
                '이동해 보세요. 아래로 이동하면 추가 버튼이 아이콘으로 줄고 '
                '위로 이동하면 레이블이 다시 나타납니다.',
              ),
              const SizedBox(height: 12),
              Text('추가한 항목 $_added개'),
              for (var i = 1; i <= 32 + _added; i++)
                SeedListItem(titleText: '항목 $i', showDivider: true),
            ],
          ),
        ),
        PositionedDirectional(
          start: 16,
          bottom: 12,
          child: SeedContextualFloatingButton.iconOnly(
            icon: const Icon(Icons.arrow_upward),
            semanticsLabel: '목록 맨 위로',
            variant: SeedContextualFloatingButtonVariant.layer,
            onPressed: () => _scroll.animateTo(
              0,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
            ),
          ),
        ),
        PositionedDirectional(
          end: 16,
          bottom: 12,
          child: SeedFloatingActionButton.extended(
            icon: const Icon(Icons.add),
            label: '항목 추가',
            scrollController: _scroll,
            onPressed: () => setState(() => _added++),
          ),
        ),
      ],
    ),
  );
}

class _BadgesAndDisclosure extends StatefulWidget {
  const _BadgesAndDisclosure();

  @override
  State<_BadgesAndDisclosure> createState() => _BadgesAndDisclosureState();
}

class _BadgesAndDisclosureState extends State<_BadgesAndDisclosure> {
  bool _rtl = false;
  bool _modalOpen = false;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const _ExampleHeading('Notification Badge'),
      const Text('아이콘 모서리의 개수와 텍스트 끝의 점을 비교해 보세요.'),
      const SizedBox(height: 12),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: SeedSwitch(
          label: '오른쪽에서 왼쪽으로 배치',
          checked: _rtl,
          onCheckedChange: (value) => setState(() => _rtl = value),
        ),
      ),
      Directionality(
        textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Wrap(
            spacing: 48,
            runSpacing: 16,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                label: '읽지 않은 알림 3개',
                excludeSemantics: true,
                child: const SeedNotificationBadgePositioner(
                  badge: SeedNotificationBadge(count: 3),
                  child: Icon(Icons.notifications_none, size: 32),
                ),
              ),
              Semantics(
                label: '새 소식',
                excludeSemantics: true,
                child: const SeedNotificationBadgePositioner(
                  attach: SeedNotificationBadgeAttach.text,
                  badge: SeedNotificationBadge.dot(),
                  child: Text('소식'),
                ),
              ),
            ],
          ),
        ),
      ),
      const SeedDivider(),
      const _ExampleHeading('Collapsible'),
      const Text('메모를 입력하고 닫았다가 다시 열면 입력값이 남아 있습니다.'),
      const SizedBox(height: 8),
      const SeedCollapsible(
        defaultOpen: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SeedCollapsibleTrigger(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('메모 패널 열기 또는 닫기'),
              ),
            ),
            SeedCollapsibleContent(
              child: Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: SeedTextInput(placeholder: '메모 입력'),
              ),
            ),
          ],
        ),
      ),
      const SeedDivider(),
      const _ExampleHeading('Modal Trigger'),
      const Text('좁은 화면에서는 시트, 넓은 화면에서는 다이얼로그가 열립니다.'),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: SeedModalTrigger(
          open: _modalOpen,
          onOpenChange: (open, _) => setState(() => _modalOpen = open),
          responsive: true,
          triggerBuilder: (context, open, toggle) =>
              SeedTextButton(label: '안내 열기', onPressed: toggle),
          builder: (context) => SeedDialog(
            title: '모달 안내',
            content: Text(
              SeedModalScope.of(context).shouldUseBottomSheet
                  ? '시트로 열렸습니다.'
                  : '다이얼로그로 열렸습니다.',
            ),
          ),
        ),
      ),
    ],
  );
}

class _FormAndLayout extends StatefulWidget {
  const _FormAndLayout({required this.navigate});

  final SpaNavigate navigate;

  @override
  State<_FormAndLayout> createState() => _FormAndLayoutState();
}

class _FormAndLayoutState extends State<_FormAndLayout> {
  final _form = GlobalKey<FormState>();
  int _tab = 0;
  String? _savedValue;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _ExampleHeading(_tab == 0 ? '게시글 미리보기' : '상품 미리보기'),
            SeedGrid(
              columns: 2,
              gap: 12,
              children: [
                SeedGridItem(
                  columnSpan: 2,
                  child: SeedContentPlaceholder(
                    type: _tab == 0
                        ? SeedContentPlaceholderType.post
                        : SeedContentPlaceholderType.buySell,
                    height: 120,
                    borderRadius: SeedBorderRadius.r2,
                  ),
                ),
                const Text('첨부 파일'),
                const SeedMiddleTruncate(
                  'seed-design-flutter-example-final.png',
                  end: 8,
                ),
              ],
            ),
            const SizedBox(height: 16),
            const _ExampleHeading('Select Form Field'),
            Form(
              key: _form,
              child: SeedSelectFormField<String>(
                label: '공개 범위',
                placeholder: '범위 선택',
                autovalidateMode: AutovalidateMode.onUserInteraction,
                groups: const [
                  SeedSelectGroup(
                    items: [
                      SeedSelectItem(value: 'public', label: '전체 공개'),
                      SeedSelectItem(value: 'private', label: '나만 보기'),
                    ],
                  ),
                ],
                validator: (value) =>
                    value == null || value.isEmpty ? '범위를 선택해 주세요.' : null,
                onSaved: (value) => setState(() => _savedValue = value?.single),
              ),
            ),
            Wrap(
              spacing: 8,
              children: [
                SeedTextButton(
                  label: '저장',
                  onPressed: () {
                    if (_form.currentState!.validate()) {
                      _form.currentState!.save();
                    }
                  },
                ),
                SeedTextButton(
                  label: '초기화',
                  onPressed: () {
                    _form.currentState!.reset();
                    setState(() => _savedValue = null);
                  },
                ),
              ],
            ),
            if (_savedValue != null) Text('저장한 값 $_savedValue'),
            const SizedBox(height: 16),
            SeedFooter(
              brandName: 'SEED Design',
              policyLinks: [
                SeedFooterLink(
                  label: 'Flutter 예제 목록',
                  onTap: () => widget.navigate('ActivityFlutterExamples'),
                ),
              ],
            ),
          ],
        ),
      ),
      SeedBottomNavigation(
        currentIndex: _tab,
        onTap: (index) => setState(() => _tab = index),
        items: const [
          SeedBottomNavigationItem(
            icon: Icon(Icons.article_outlined),
            activeIcon: Icon(Icons.article),
            label: '게시글',
          ),
          SeedBottomNavigationItem(
            icon: Icon(Icons.shopping_bag_outlined),
            activeIcon: Icon(Icons.shopping_bag),
            label: '상품',
          ),
        ],
      ),
    ],
  );
}

class _ExampleHeading extends StatelessWidget {
  const _ExampleHeading(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Semantics(
      header: true,
      child: Text(title, style: context.seedTypography.t6Bold),
    ),
  );
}
