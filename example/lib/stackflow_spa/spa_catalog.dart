import 'package:material_ui/material_ui.dart';

class SpaEntry {
  const SpaEntry(this.title, this.activity, {this.arguments});

  final String title;
  final String activity;
  final Object? arguments;
}

class SpaSection {
  const SpaSection(this.title, this.icon, this.entries);

  final String title;
  final IconData icon;
  final List<SpaEntry> entries;
}

/// The twelve sections of React's ActivityHome, with Flutter examples.
const spaSections = <SpaSection>[
  SpaSection('AppScreen', Icons.layers_outlined, [
    SpaEntry('App Bar 슬롯과 긴 제목', 'ActivityLayerBar'),
    SpaEntry('App Bar 텍스트 버튼', 'ActivityAppBarTextButton'),
    SpaEntry('투명 App Bar', 'ActivityTransparentBar'),
    SpaEntry('Search Bar', 'ActivitySearchBar'),
    SpaEntry('좌우 safe area와 bleed', 'ActivitySafeAreaBleed'),
    SpaEntry('@stackflow/plugin-basic-ui', 'ActivityPluginBasicUI'),
    SpaEntry('중복 pop 가드', 'ActivityPopTest'),
    SpaEntry('스와이프백 키보드', 'ActivitySwipeBackKeyboard'),
    SpaEntry('animate: false 밀림 버그', 'ActivityAnimateFalseTest'),
    SpaEntry('홈 다시 push', 'ActivityHome'),
    SpaEntry(
      '전환: slideFromRightIOS',
      'ActivityTransitionStyle',
      arguments: {'transitionStyle': 'slideFromRightIOS'},
    ),
    SpaEntry(
      '전환: fadeFromBottomAndroid',
      'ActivityTransitionStyle',
      arguments: {'transitionStyle': 'fadeFromBottomAndroid'},
    ),
    SpaEntry(
      '전환: fadeIn',
      'ActivityTransitionStyle',
      arguments: {'transitionStyle': 'fadeIn'},
    ),
  ]),
  SpaSection('Drawer', Icons.vertical_align_bottom_rounded, [
    SpaEntry('Bottom Sheet', 'ActivityBottomSheet'),
    SpaEntry('Bottom Sheet modal 토글', 'ActivityBottomSheetModalTest'),
    SpaEntry('Text Field만 있는 Bottom Sheet', 'ActivityBottomSheetTextField'),
    SpaEntry(
      'Bottom Sheet snapPoints와 입력 포커스',
      'ActivityBottomSheetInputFocus',
    ),
    SpaEntry(
      'Bottom Sheet Keyboard Playground',
      'ActivityBottomSheetKeyboardPlayground',
    ),
    SpaEntry(
      'Bottom Sheet 위 Alert Dialog (step)',
      'ActivityBottomSheetWithAlertDialogStep',
    ),
    SpaEntry(
      'Bottom Sheet 위 Alert Dialog (activity)',
      'ActivityNestedBottomSheet',
    ),
    SpaEntry('Menu Sheet', 'ActivityMenuSheet'),
    SpaEntry('Swipeable Menu Sheet', 'ActivitySwipeableMenuSheet'),
    SpaEntry('Side Panel', 'ActivitySidePanel'),
    SpaEntry('Responsive Side Panel', 'ActivityResponsiveSidePanel'),
  ]),
  SpaSection('Dialog', Icons.web_asset_outlined, [
    SpaEntry('Alert Dialog (step)', 'HomeAlertDialogStep'),
    SpaEntry('Alert Dialog (activity)', 'ActivityAlertDialog'),
    SpaEntry('Responsive Dialog', 'ActivityResponsiveDialog'),
  ]),
  SpaSection('Menu & Popover', Icons.menu_open, [
    SpaEntry('Menu', 'ActivityMenu'),
    SpaEntry('List Button Item으로 여는 Menu', 'HomeListMenu'),
    SpaEntry('Help Bubble', 'ActivityHelpBubble'),
    SpaEntry('Popover', 'ActivityPopover'),
  ]),
  SpaSection('Pull to Refresh', Icons.refresh, [
    SpaEntry('기본', 'ActivityPullToRefreshPreview'),
    SpaEntry('Tabs와 조합', 'ActivityPullToRefreshTabs'),
    SpaEntry('preventPull', 'ActivityPullToRefreshPreventPull'),
    SpaEntry('Article 텍스트 선택 중 당김 차단', 'ActivityArticlePreventPull'),
  ]),
  SpaSection('Navigation', Icons.explore_outlined, [
    SpaEntry('Tabs', 'ActivityTabs'),
    SpaEntry('Bottom Sheet 안의 Tabs', 'ActivityTabsInBottomSheet'),
    SpaEntry('Animated Tabs', 'ActivityAnimatedTabs'),
    SpaEntry('Swipeable Tabs', 'ActivitySwipeableTabs'),
    SpaEntry('Tabs autoHeight와 지연 로딩', 'ActivityTabsAutoHeightLazy'),
    SpaEntry('Chip Tabs와 Scroll Fog', 'ActivityChipTabsScrollFog'),
    SpaEntry('Chip Tabs swipeable=false', 'ActivityChipTabsSwipeDisabled'),
    SpaEntry('Pagination', 'ActivityPagination'),
    SpaEntry('Side Navigation', 'ActivitySideNavigation'),
    SpaEntry('Navigation Menu', 'ActivityNavigationMenu'),
  ]),
  SpaSection('List', Icons.list_alt_rounded, [
    SpaEntry('List Item', 'ActivityListItem'),
    SpaEntry('List Image Frame', 'ActivityListImageFrame'),
    SpaEntry('List Button Item', 'ActivityListButtonItem'),
    SpaEntry('List Link Item', 'ActivityListLinkItem'),
    SpaEntry('List Switch Item', 'ActivityListSwitchItem'),
    SpaEntry('List Check Item', 'ActivityListCheckItem'),
    SpaEntry('List Radio Item', 'ActivityListRadioItem'),
  ]),
  SpaSection('Form', Icons.edit_note_outlined, [
    SpaEntry('Switch', 'ActivitySwitch'),
    SpaEntry('Checkbox', 'ActivityCheckbox'),
    SpaEntry('Quantity Picker', 'ActivityQuantityPicker'),
    SpaEntry('Radio Group', 'ActivityRadioGroup'),
    SpaEntry('Segmented Control', 'ActivitySegmentedControl'),
    SpaEntry('Select', 'ActivitySelect'),
    SpaEntry('Time Picker', 'ActivityTimePicker'),
    SpaEntry('Wheel Picker', 'ActivityWheelPicker'),
    SpaEntry('Attachment Field', 'ActivityAttachmentField'),
    SpaEntry('Attachment Display Field', 'ActivityAttachmentDisplayField'),
    SpaEntry('여러 필드 조합', 'ActivityForm'),
    SpaEntry('Search Input', 'ActivitySearchInput'),
    SpaEntry('Segmented Text Input', 'ActivitySegmentedTextInput'),
    SpaEntry('Date Picker 두 주 보기', 'ActivityDatePickerTwoWeeks'),
  ]),
  SpaSection('Button & Chip', Icons.touch_app_outlined, [
    SpaEntry('Action Button', 'ActivityActionButton'),
    SpaEntry('Toggle Button', 'ActivityToggleButton'),
    SpaEntry('Reaction Button', 'ActivityReactionButton'),
    SpaEntry('Chip Button', 'ActivityChipButton'),
    SpaEntry('Chip Toggle', 'ActivityChipToggle'),
  ]),
  SpaSection('Content Display', Icons.image_outlined, [
    SpaEntry('Avatar', 'ActivityAvatar'),
    SpaEntry('Avatar Stack', 'ActivityAvatarStack'),
    SpaEntry('Badge', 'ActivityBadge'),
    SpaEntry('Tag Group', 'ActivityTagGroup'),
    SpaEntry('Manner Temp Badge', 'ActivityMannerTempLevel'),
    SpaEntry('Accordion', 'ActivityAccordion'),
    SpaEntry('Accordion 슬롯과 Fieldset 오류', 'ActivityAccordionFieldset'),
    SpaEntry('Result Section', 'ActivityResultSection'),
    SpaEntry('Image Frame 로딩과 대체 이미지', 'ActivityE2EImageBehavior'),
  ]),
  SpaSection('Snackbar', Icons.message_outlined, [
    SpaEntry('기본', 'SnackbarDefault'),
    SpaEntry('positive', 'SnackbarPositive'),
    SpaEntry('critical', 'SnackbarCritical'),
    SpaEntry('queued', 'SnackbarQueued'),
    SpaEntry('dismiss 후 setTimeout 우회', 'SnackbarWorkaround'),
  ]),
  SpaSection('Foundation', Icons.palette_outlined, [
    SpaEntry('텍스트 너비·로딩·고정 글자 크기', 'ActivityTextAndLoading'),
    SpaEntry('컴포넌트 가로 안전 영역', 'ActivityExtendSafeAreaX'),
    SpaEntry('Box margin prop', 'ActivityMarginPlayground'),
    SpaEntry('IACVT 상속 누수 (구형 iOS)', 'ActivityIacvtLeak'),
    SpaEntry('Side Panel IACVT (구형 iOS)', 'ActivityIacvtSidePanel'),
    SpaEntry('오버레이 IACVT (구형 iOS)', 'ActivityIacvtOverlay'),
    SpaEntry('margin·bleed IACVT (구형 iOS)', 'ActivityIacvtMargin'),
    SpaEntry('IACVT: initial 폴백 가설 (순수 CSS)', 'ActivityIacvtExperiment'),
    SpaEntry('폰트 배율 레이아웃', 'ActivityFontMultiplierLayout'),
    SpaEntry('타이포그래피 스케일', 'ActivityTypographyScale'),
    SpaEntry('Scale Feedback', 'ActivityScaleFeedback'),
    SpaEntry('부분 다크 모드', 'ActivityPartialDarkMode'),
    SpaEntry('v2 변수 × v3 토큰 혼용', 'ActivityMixedVersionTest'),
  ]),
];

const flutterExamplesTitle = 'Flutter 패키지 예제';

const flutterExamples = <(SpaEntry, String)>[
  (
    SpaEntry('Scroll Area와 플로팅 버튼', 'ActivityFlutterScroll'),
    'SeedScrollArea · SeedFloatingActionButton · SeedContextualFloatingButton',
  ),
  (
    SpaEntry('알림 배지와 열고 닫는 패널', 'ActivityFlutterDisclosure'),
    'SeedNotificationBadge · SeedCollapsible · SeedModalTrigger · SeedTextButton',
  ),
  (
    SpaEntry('폼과 화면 레이아웃', 'ActivityFlutterLayout'),
    'SeedSelectFormField · SeedBottomNavigation · SeedGrid · '
        'SeedContentPlaceholder · SeedMiddleTruncate · SeedFooter',
  ),
];

String spaActivityTitle(String activity) {
  const titles = {
    'ActivityFlutterExamples': flutterExamplesTitle,
    'ActivityChipTabsSwipeDisabled': 'ChipTabs swipeable',
    'ActivityCodegenTest': 'Codegen Test',
    'ActivityPerfCheck': 'Performance Check',
    'ActivityMixedVersionTest': 'Mixed Version Test',
    'ActivityIacvtLeak': 'IACVT Leak Check',
    'ActivityIacvtSidePanel': 'SidePanel IACVT',
    'ActivityIacvtOverlay': 'Overlay IACVT',
    'ActivityIacvtMargin': 'Margin/Bleed IACVT',
    'ActivityIacvtExperiment': 'IACVT initial-fallback 실험',
    'ActivityAnimateFalseTest': 'animate: false Test',
    'ActivityPopTest': 'Pop Test',
    'ActivityE2EImageBehavior': 'E2E Image Behavior',
    'ActivityAlertDialogStep': 'Step',
    'ActivityBottomSheetStep': 'Step',
    'ActivityMenuSheetStep': 'Step',
    'ActivityAttachmentDisplayField': 'AttachmentDisplayField',
    'ActivityAttachmentField': 'AttachmentField',
    'ActivityBottomSheetWithAlertDialogStep':
        'BottomSheet × AlertDialog (Step)',
    'ActivityChipButton': 'Chip.Button',
    'ActivityChipToggle': 'Chip.Toggle',
    'ActivityFontMultiplierLayout': 'Font Multiplier Layout',
    'ActivityListImageFrame': 'ListImageFrame',
    'ActivityListItem': 'ListItem',
    'ActivityListButtonItem': 'ListButtonItem',
    'ActivityListCheckItem': 'ListCheckItem',
    'ActivityListLinkItem': 'ListLinkItem',
    'ActivityListRadioItem': 'ListRadioItem',
    'ActivityListSwitchItem': 'ListSwitchItem',
    'ActivityMarginPlayground': 'Margin Playground',
    'ActivityRadioGroup': 'RadioGroup',
    'ActivityTypographyScale': 'Typography Scale',
    'ActivityE2ETextareaAutoresizeScroll': 'E2E Textarea Autoresize Scroll',
    'ActivityPullToRefreshPreview': 'Pull To Refresh',
    'ActivityPullToRefreshTabs': 'Pull To Refresh',
    'ActivityPullToRefreshPreventPull': 'Pull To Refresh',
    'ActivityArticlePreventPull': 'Pull To Refresh',
    'ActivityArticlePreventDrag': 'Tabs',
    'ActivityAppScreenPreview': 'Preview',
    'ActivityAppScreenTransparent': 'Preview',
    'ActivityResultSectionCtaProgressCircle': '환불 요청',
    'ActivityBottomSheetActivity': 'Activity',
    'ActivityMenuSheetActivity': 'Activity',
    'ActivitySidePanelActivity': 'Side Panel Activity',
  };
  if (titles.containsKey(activity)) return titles[activity]!;
  if (activity == 'ActivityHome') return 'Home';
  if (activity == 'ActivityDemoHome') return 'Demo';
  if (activity == 'ActivityDemoArticleDetail') return '';
  for (final (entry, _) in flutterExamples) {
    if (entry.activity == activity) return entry.title;
  }
  for (final section in spaSections) {
    for (final entry in section.entries) {
      if (entry.activity == activity) return entry.title;
    }
  }
  return activity.replaceFirst(RegExp(r'^Activity'), '');
}
