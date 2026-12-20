import 'dart:convert';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import 'spa_history.dart';
import 'spa_routes.dart';
import 'spa_types.dart';

/// The interactive overlay activities from the React stackflow-spa example.
/// The surrounding SPA owns the Scaffold and its top navigation bar.
Widget? buildOverlayPage(
  String activity,
  BuildContext context, {
  required SpaNavigate navigate,
  required VoidCallback goBack,
  Object? arguments,
}) {
  switch (activity) {
    case 'ActivityTabsInBottomSheet':
    case 'ActivityBottomSheet':
    case 'ActivityBottomSheetInputFocus':
    case 'ActivityBottomSheetTextField':
    case 'ActivityBottomSheetKeyboardPlayground':
    case 'ActivityNestedBottomSheet':
    case 'ActivityMenuSheet':
    case 'ActivityMenuSheetSimple':
    case 'ActivitySwipeableMenuSheet':
    case 'ActivitySidePanel':
    case 'ActivityResponsiveSidePanel':
    case 'ActivityAlertDialog':
    case 'ActivityResponsiveDialog':
    case 'ActivityBottomSheetModalTest':
      return SpaOwnScaffold(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          resizeToAvoidBottomInset:
              activity != 'ActivityBottomSheet' &&
              activity != 'ActivityBottomSheetKeyboardPlayground' &&
              activity != 'ActivityAlertDialog',
          body: _ModalActivityPage(
            key: ValueKey(activity),
            activity: activity,
            navigate: navigate,
            goBack: goBack,
          ),
        ),
      );
    case 'ActivityBottomSheetWithAlertDialogStep':
      return const _SheetDialogStepPage();
    case 'ActivityAlertDialogStep':
      return _StepHistoryPage(kind: _StepKind.alert, navigate: navigate);
    case 'ActivityBottomSheetStep':
      return _StepHistoryPage(kind: _StepKind.bottom, navigate: navigate);
    case 'ActivityMenuSheetStep':
      return _StepHistoryPage(kind: _StepKind.menu, navigate: navigate);
    case 'ActivityAlertDialogActivity':
      return _ActivityLaunchPage(
        activity: activity,
        overlayActivity: 'ActivityAlertDialog',
        navigate: navigate,
      );
    case 'ActivityBottomSheetActivity':
      return _ActivityLaunchPage(
        activity: activity,
        overlayActivity: 'ActivityBottomSheet',
        navigate: navigate,
      );
    case 'ActivityMenuSheetActivity':
      return _ActivityLaunchPage(
        activity: activity,
        overlayActivity: 'ActivityMenuSheetSimple',
        navigate: navigate,
      );
    case 'ActivitySidePanelActivity':
      return _ActivityLaunchPage(
        activity: activity,
        overlayActivity: 'ActivitySidePanel',
        navigate: navigate,
      );
    case 'ActivityMenu':
      return SpaOwnScaffold(child: _MenuDemoPage(navigate: navigate));
    case 'ActivityHelpBubble':
      return const _HelpBubbleDemoPage();
    case 'ActivityPopover':
      return const SpaOwnScaffold(child: _PopoverDemoPage());
    default:
      return null;
  }
}

class _SheetTabsSample extends StatelessWidget {
  const _SheetTabsSample({this.tone = SeedTabsTone.layer});
  final SeedTabsTone tone;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        tone == SeedTabsTone.layer
            ? 'tone="layer" (기본값)'
            : 'tone="transparent"',
        style: context.seedTypography.t4Bold,
      ),
      const SizedBox(height: SeedDimension.x2),
      SeedTabsView(
        tone: tone,
        defaultValue: '1',
        items: [
          for (var i = 1; i <= 3; i++) SeedTabItem(label: '라벨 $i', value: '$i'),
        ],
        children: [
          for (var i = 1; i <= 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: SeedDimension.x6),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('탭 $i 콘텐츠'),
              ),
            ),
        ],
      ),
    ],
  );
}

SeedButton _button(
  String label,
  VoidCallback onPressed, {
  SeedButtonVariant variant = SeedButtonVariant.neutralSolid,
  SeedButtonSize size = SeedButtonSize.medium,
}) => SeedButton(
  label: label,
  onPressed: onPressed,
  variant: variant,
  size: size,
);

// Exact normalized JSX <Article> text in the official ActivitySidePanel.tsx:
// 4690 characters, SHA-256 f5f4f2538aa3cd9bdce7e129ac8ee87680070ae5fbb42bc8ca54014edf71027e.
// Preserve punctuation without manufactured spaces (e.g. 'duis.Minim').
const String _sidePanelArticleText =
    'Exercitation sint voluptate sunt minim ut eiusmod deserunt consectetur elit sit ex. Duis eiusmod non'
    ' exercitation commodo mollit non elit consequat anim. Dolore enim deserunt ipsum dolor culpa incidid'
    'unt enim non sit non commodo. Quis ex pariatur aute eiusmod nisi adipisicing sint nulla id. Et conse'
    'ctetur officia velit. Reprehenderit in qui ea nostrud irure amet ex ullamco in dolore consequat exer'
    'citation ut qui duis.Minim incididunt id consectetur laboris culpa exercitation commodo excepteur co'
    'mmodo. Deserunt aliqua officia et est aliquip consectetur do elit ad quis anim ullamco aliquip repre'
    'henderit. Occaecat ex sint exercitation occaecat do exercitation Lorem exercitation deserunt sit pro'
    'ident ut Lorem ipsum et. Dolor ea eu sit qui amet. Qui pariatur ut voluptate laboris amet adipisicin'
    'g esse. Nulla duis nostrud Lorem eu veniam qui sunt. Magna id dolore deserunt labore. Deserunt nulla'
    ' labore sint officia commodo velit.Culpa labore eiusmod qui aute ea cupidatat. In velit est voluptat'
    'e Lorem dolore consequat ea officia duis ex velit amet. Consequat esse sunt anim nulla do ea est vel'
    'it occaecat duis aliqua non culpa ea. Labore ad non exercitation ex minim Lorem minim elit sint dese'
    'runt proident magna tempor voluptate nostrud. Qui eu qui ad quis fugiat mollit laboris incididunt do'
    ' enim labore. Incididunt aliquip enim amet cupidatat. Id sunt in deserunt amet sit consectetur molli'
    't irure officia ex non duis aute laborum. Aute elit adipisicing sunt exercitation cupidatat excepteu'
    'r et in.Nulla Lorem eu amet veniam ea. Laborum minim elit officia nulla ad ipsum ipsum est minim ali'
    'quip. Et proident minim sunt culpa magna consectetur. Aliqua cupidatat officia voluptate exercitatio'
    'n ad Lorem occaecat occaecat fugiat sint esse adipisicing nisi adipisicing. Aliqua tempor reprehende'
    'rit anim. Eiusmod culpa occaecat cupidatat adipisicing dolor fugiat velit ex ad. Qui culpa et except'
    'eur consectetur deserunt commodo ut esse velit labore ullamco adipisicing et et. Nulla commodo eu ma'
    'gna ex exercitation culpa sit.Non laborum velit nulla magna sint laboris commodo tempor. Aliquip vol'
    'uptate laborum proident aliquip adipisicing proident deserunt Lorem reprehenderit ipsum commodo exer'
    'citation tempor velit. Id laboris incididunt minim velit amet pariatur. Ut reprehenderit est aute de'
    'serunt aliqua anim commodo laboris consectetur laborum do elit amet non exercitation. Pariatur cillu'
    'm enim culpa esse. Eu irure id nostrud et in amet laboris sunt ut enim consequat amet magna qui. Adi'
    'pisicing enim ea in nisi commodo.Ullamco aute proident elit aute sit adipisicing dolore mollit nostr'
    'ud nulla excepteur pariatur aute amet commodo. Esse aliquip nulla reprehenderit est Lorem anim est e'
    'sse duis sint amet. Nulla duis do sit proident labore sit consequat duis fugiat anim cillum consecte'
    'tur. Esse anim dolore Lorem consequat commodo esse esse aliquip magna dolore est elit cupidatat id n'
    'on. Culpa qui est duis esse. Tempor est enim magna anim quis qui excepteur aliquip.Ad laboris ullamc'
    'o aliquip cillum elit. Id in nostrud sit aliqua ad adipisicing voluptate dolore consequat anim incid'
    'idunt ut mollit. Dolore occaecat incididunt dolore est tempor ad nulla. Lorem eu esse minim cupidata'
    't nulla eu id excepteur labore quis consectetur adipisicing ad consectetur. Aliqua ullamco officia o'
    'fficia duis et labore aliquip voluptate magna dolore fugiat labore aliqua eiusmod.Fugiat laborum qui'
    ' mollit mollit fugiat eiusmod commodo anim duis reprehenderit ut amet non. Nisi consectetur ea adipi'
    'sicing enim non sint est reprehenderit ea quis qui excepteur proident esse irure. Occaecat excepteur'
    ' velit mollit. Ea laboris amet non anim consequat proident voluptate sit duis ex deserunt cupidatat.'
    ' Reprehenderit minim veniam amet velit aute tempor aute.Minim nulla magna elit nisi anim amet cupida'
    'tat. Minim cillum tempor ut ex. Ipsum aliqua adipisicing incididunt nulla. Aute pariatur irure enim '
    'et do adipisicing est pariatur excepteur adipisicing Lorem tempor nisi exercitation. Proident veniam'
    ' excepteur quis anim minim sint consequat ut pariatur dolor nulla. Occaecat in minim non. Sit nisi i'
    'n consectetur id aliquip sunt consectetur ex sunt voluptate pariatur laboris sit.Sint ad aute est mo'
    'llit qui exercitation qui deserunt aliqua ea mollit aute aliqua incididunt ipsum. Adipisicing veniam'
    ' dolore qui duis ex dolor reprehenderit sint reprehenderit eiusmod aute ullamco deserunt. Aliqua vel'
    'it officia amet id dolore exercitation est culpa eiusmod dolore magna dolore. Ullamco in sint quis c'
    'onsequat culpa deserunt. Aute incididunt ex duis minim tempor deserunt aute cillum et eiusmod labori'
    's minim do. Duis veniam consequat consectetur duis tempor ea ipsum culpa nostrud pariatur.';

Widget _column(List<Widget> children, {double gap = 12}) => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    for (var i = 0; i < children.length; i++) ...[
      if (i > 0 && gap > 0) SizedBox(height: gap),
      children[i],
    ],
  ],
);

Widget _choices(
  List<String> values,
  String selected,
  ValueChanged<String> onChange,
) => Wrap(
  spacing: 6,
  runSpacing: 6,
  children: [
    for (final value in values)
      _button(
        value,
        () => onChange(value),
        size: SeedButtonSize.xsmall,
        variant: value == selected
            ? SeedButtonVariant.neutralSolid
            : SeedButtonVariant.neutralWeak,
      ),
  ],
);

SeedButtonVariant _toggleVariant(bool value) =>
    value ? SeedButtonVariant.neutralSolid : SeedButtonVariant.neutralWeak;

Widget _section(
  String title,
  Widget child, {
  String? hint,
  TextStyle? titleStyle,
  double verticalPadding = 12,
  double gap = 8,
}) => Padding(
  padding: EdgeInsets.symmetric(vertical: verticalPadding),
  child: _column([
    Text(
      title,
      style:
          titleStyle ??
          const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
    ),
    if (hint != null) Text(hint, style: const TextStyle(fontSize: 12)),
    child,
  ], gap: gap),
);

Widget _demoScroll(
  List<Widget> children, {
  EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(20, 24, 20, 240),
}) => SingleChildScrollView(padding: padding, child: _column(children, gap: 0));

Widget _launchContent(List<Widget> children) => SafeArea(
  top: false,
  left: false,
  right: false,
  child: SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: _column(children, gap: 16),
  ),
);

void _notify(BuildContext context, String message) {
  if (context.mounted) {
    SeedSnackbarProvider.of(context).show(
      child: SeedSnackbar(
        message: message,
        variant: SeedSnackbarVariant.positive,
      ),
    );
  }
}

class _ModalActivityPage extends StatefulWidget {
  const _ModalActivityPage({
    super.key,
    required this.activity,
    required this.navigate,
    required this.goBack,
  });
  final String activity;
  final SpaNavigate navigate;
  final VoidCallback goBack;

  @override
  State<_ModalActivityPage> createState() => _ModalActivityPageState();
}

class _ModalActivityPageState extends State<_ModalActivityPage> {
  bool _shown = false;
  Object? _result;

  // The Navigator barrier still owns outside taps. Paint the dim layer on the
  // transparent Activity so it can fade independently of a retained route.
  double _dim = 0;
  void _setDim(double value) {
    if (mounted && _dim != value) setState(() => _dim = value);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shown) return;
    _shown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openActivity();
    });
  }

  Future<void> _openActivity() async {
    final activityRoute = ModalRoute.of(context);
    switch (widget.activity) {
      case 'ActivityTabsInBottomSheet':
        final canPop = _canPopActivity;
        await showSeedBottomSheet<void>(
          context: context,
          isDismissible: canPop,
          enableDrag: canPop,
          child: PopScope<void>(
            canPop: canPop,
            child: SeedBottomSheet(
              title: 'Tabs in Bottom Sheet',
              onClosePressed: canPop ? null : () {},
              content: const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SheetTabsSample(),
                  SizedBox(height: SeedDimension.x6),
                  _SheetTabsSample(tone: SeedTabsTone.transparent),
                ],
              ),
            ),
          ),
        );
      case 'ActivityBottomSheet':
        await _openFormSheet();
      case 'ActivityBottomSheetTextField':
        await _openNameSheet();
      case 'ActivityBottomSheetInputFocus':
        await _openChatSheet();
      case 'ActivityBottomSheetKeyboardPlayground':
        await _openKeyboardPlayground();
      case 'ActivityNestedBottomSheet':
        // React's onOpenChange calls Stackflow pop(), which does nothing when
        // a directly entered root Activity has no predecessor. The modal
        // BottomSheet route would otherwise handle Escape by popping itself.
        // A pushed nested sheet keeps its normal Escape dismissal behavior.
        final nestedHasPredecessor =
            SpaHistoryDelegate.of(context)
                .currentConfiguration
                .activities
                .length >
            1;
        await showSeedBottomSheet<void>(
          context: context,
          isDismissible: nestedHasPredecessor,
          enableDrag: nestedHasPredecessor,
          child: Builder(
            builder: (sheetContext) => SeedOverlayScope(
              side: SeedOverlaySide.bottom,
              close: (_) {
                if (nestedHasPredecessor &&
                    ModalRoute.of(sheetContext)?.isCurrent == true) {
                  Navigator.of(sheetContext).maybePop();
                }
              },
              child: PopScope<void>(
                canPop: nestedHasPredecessor,
                child: SeedBottomSheet(
                  title: 'BottomSheet × AlertDialog (Activity)',
                  description: '아래 버튼으로 AlertDialog Activity를 push해 위에 얹어보세요.',
                  showHandle: true,
                  content: const SeedCallout(
                    description:
                        'Activity 패턴: BottomSheet가 자체 Activity로 떠 있고, 그 위에 AlertDialog Activity가 push되어 얹힙니다. '
                        '위에 떠 있는 AlertDialog의 Backdrop이나 Content 빈 영역을 클릭해 동작을 관찰해보세요.',
                  ),
                  footer: _column(gap: 8, [
                    _button('Open AlertDialog', () {
                      widget.navigate('ActivityAlertDialog');
                    }),
                    Builder(
                      builder: (ctx) => _button(
                        '닫기',
                        () =>
                            SeedOverlayScope.maybeOf(ctx)
                                ?.close(SeedOverlayDismissReason.action),
                        variant: SeedButtonVariant.neutralWeak,
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        );
      case 'ActivityMenuSheet':
      case 'ActivitySwipeableMenuSheet':
        await _openMenuSheet();
      case 'ActivityMenuSheetSimple':
        await _openSimpleMenuSheet();
      case 'ActivityAlertDialog':
        // The source React pop() decision is tied to this Activity's root
        // identity. Navigator/history transitions can temporarily expose a
        // stale stack length after browser Back while the dialog is clickable.
        final canPopAlertActivity = activityRoute == null
            ? SpaHistoryDelegate.of(context)
                      .currentConfiguration
                      .activities
                      .length >
                  1
            : !activityRoute.isFirst;
        _result = await showSeedDialog<Map<String, String>>(
          context: context,
          // React AlertDialogRoot defaults closeOnInteractOutside to false.
          barrierDismissible: false,
          // The dialog route's shortcut dismisses directly, bypassing PopScope.
          // Root Stackflow Activities have no predecessor for pop() to remove.
          closeOnEscape: canPopAlertActivity,
          barrierColor: Colors.transparent,
          child: _ActivityAlertDialog(
            navigate: widget.navigate,
            canPopActivity: canPopAlertActivity,
            onDim: _setDim,
          ),
        );
        _result ??= {'message': 'hello'};
      case 'ActivitySidePanel':
      case 'ActivityResponsiveSidePanel':
      case 'ActivityResponsiveDialog':
        // The trigger in build owns its route across resizes.
        return;
      case 'ActivityBottomSheetModalTest':
        await _openModalTest();
    }
    // Browser history can remove this activity and its modal together. Its
    // completed modal Future must not pop the newly restored parent activity.
    // React Stackflow pop() also refuses to remove the directly entered root.
    if (mounted && activityRoute?.isCurrent == true) {
      if (_canPopActivity) {
        Navigator.of(context).pop(_result);
      } else {
        // A root Activity's overlay has no underlying page. Any close action
        // that reached the Flutter route presents it again, as React stays open.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openActivity();
        });
      }
    }
  }

  // Stackflow pop() does nothing on a directly entered root Activity, so React
  // keeps its sheet open on Escape, outside press, drag and the close actions.
  bool get _canPopActivity =>
      SpaHistoryDelegate.of(context).currentConfiguration.activities.length > 1;

  // Drawer focuses the surface on open. Tab should still enter the form.
  Widget _formSurface(Widget child) =>
      Focus(autofocus: true, skipTraversal: true, child: child);

  Future<void> _openFormSheet() async {
    final nameController = TextEditingController();
    final nameFocus = FocusNode();
    ModalRoute<dynamic>? sheetRoute;
    bool subscribe = false;
    bool keepMounted = false;
    String transition = 'slideFromRightIOS';
    String? error;
    try {
      final canPop = _canPopActivity;
      final sheet = PopScope<void>(
        canPop: canPop,
        child: StatefulBuilder(
          builder: (sheetContext, refresh) {
            sheetRoute = ModalRoute.of(sheetContext);

            void submit() {
              final name = nameController.text;
              if (name.isEmpty) {
                refresh(() => error = '이름을 입력해주세요.');
                return;
              }
              if (error != null) refresh(() => error = null);
              _notify(
                context,
                jsonEncode({
                  'name': name,
                  'subscribe': subscribe ? 'on' : null,
                }),
              );
              if (_canPopActivity) Navigator.pop(sheetContext);
            }

            return _RoutePresence(
              keepMounted: keepMounted,
              onDim: _setDim,
              onUnmount: () {
                nameController.clear();
                refresh(() => subscribe = false);
              },
              child: SeedBottomSheet(
                title: '정보 입력',
                showHandle: true,
                showCloseButton: false,
                content: _column([
                  _sheetInput(
                    SeedTextField(
                      controller: nameController,
                      focusNode: nameFocus,
                      label: '이름',
                      description: '본명이 아니어도 괜찮아요.',
                      required: true,
                      placeholder: '이름을 입력하세요',
                      errorMessage: error,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => submit(),
                    ),
                  ),
                  SeedCheckbox(
                    label: '뉴스레터 구독하기',
                    tone: SeedControlTone.neutral,
                    checked: subscribe,
                    onCheckedChange: (value) =>
                        refresh(() => subscribe = value),
                  ),
                ]),
                footer: _column([
                  Row(
                    children: [
                      // React lets only the submit action take the free width.
                      _button('닫기', () {
                        if (_canPopActivity) Navigator.pop(sheetContext);
                      }, variant: SeedButtonVariant.neutralWeak),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _button('제출', () {
                          if (!canPop) nameFocus.unfocus();
                          submit();
                        }),
                      ),
                    ],
                  ),
                  const SeedDivider(),
                  // Official VStack gap x2 groups the switch, chips and actions.
                  _column(gap: 8, [
                    Center(
                      child: SeedSwitch(
                        size: SeedSwitchSize.size16,
                        tone: SeedControlTone.neutral,
                        label: 'Push 이후에도 BottomSheet 마운트 유지',
                        checked: keepMounted,
                        onCheckedChange: (value) =>
                            refresh(() => keepMounted = value),
                      ),
                    ),
                    // Official ActivityBottomSheet uses Chip.RadioRoot.
                    SeedChipRadioGroup<String>(
                      semanticsLabel: 'Transition style',
                      value: transition,
                      onValueChange: (value) =>
                          refresh(() => transition = value),
                      options: [
                        for (final style in [
                          'slideFromRightIOS',
                          'fadeFromBottomAndroid',
                          'fadeIn',
                        ])
                          SeedChipOption<String>(value: style, label: style),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _button('ActivityDetail', () {
                            widget.navigate(
                              'ActivityDetail',
                              arguments: {
                                'title': 'ActivityDetail',
                                'body': keepMounted
                                    ? 'BottomSheet가 언마운트되지 않았으므로, 현재 Activity를 pop하는 경우 uncontrolled 상태의 TextField와 Checkbox 값이 유지되며 BottomSheet가 열린 상태로 표시됩니다.'
                                    : 'BottomSheet가 언마운트되었으므로, 현재 Activity를 pop하는 경우 uncontrolled 상태의 TextField와 Checkbox 값이 초기화되며 BottomSheet가 다시 enter 트랜지션을 재생하며 마운트됩니다.',
                                'transitionStyle': transition,
                              },
                            );
                          }),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _button('ActivityHome', () {
                            widget.navigate(
                              'ActivityHome',
                              arguments: {'transitionStyle': transition},
                            );
                          }),
                        ),
                      ],
                    ),
                  ]),
                ], gap: 16),
              ),
            );
          },
        ),
      );
      await showSeedBottomSheet<void>(
        context: context,
        isDismissible: canPop,
        enableDrag: canPop,
        barrierColor: Colors.transparent,
        onDrag: (pull) => _setDim(1 - pull),
        onRelease: (open) => _setDim(open ? 1 : 0),
        child: _formSurface(sheet),
      );
    } finally {
      await sheetRoute?.completed;
      nameController.dispose();
      nameFocus.dispose();
    }
  }

  Future<void> _openNameSheet() async {
    final nameController = TextEditingController();
    final nameFocus = FocusNode();
    ModalRoute<dynamic>? sheetRoute;
    // React drives this sheet with the activity's controlled isActive state.
    // When opened as the root URL, Stackflow pop() has no predecessor and
    // cannot dismiss the sheet on Escape, outside, drag, or submit.
    final canPopActivity =
        SpaHistoryDelegate.of(context).currentConfiguration.activities.length >
        1;
    try {
      await showSeedBottomSheet<void>(
        context: context,
        isDismissible: canPopActivity,
        enableDrag: canPopActivity,
        builder: (sheetContext) {
          sheetRoute = ModalRoute.of(sheetContext);
          void submit() {
            if (sheetRoute?.isCurrent != true) return;
            _notify(context, '입력한 이름: ${nameController.text}');
            if (canPopActivity) Navigator.pop(sheetContext);
          }

          return _formSurface(
            SeedOverlayScope(
              side: SeedOverlaySide.bottom,
              close: (_) {
                if (canPopActivity &&
                    ModalRoute.of(sheetContext)?.isCurrent == true) {
                  Navigator.of(sheetContext).maybePop();
                }
              },
              child: PopScope<void>(
                canPop: canPopActivity,
                child: SeedBottomSheet(
                  title: '이름 입력',
                  showHandle: true,
                  showCloseButton: false,
                  content: _sheetInput(
                    SeedTextField(
                      controller: nameController,
                      focusNode: nameFocus,
                      label: '이름',
                      placeholder: '이름을 입력하세요',
                      onFieldSubmitted: (_) => submit(),
                    ),
                  ),
                  footer: _button('제출', () {
                    if (!canPopActivity) nameFocus.unfocus();
                    submit();
                  }),
                ),
              ),
            ),
          );
        },
      );
    } finally {
      // The show result resolves at pop. The editor still rebuilds during exit.
      await sheetRoute?.completed;
      nameController.dispose();
      nameFocus.dispose();
    }
  }

  Future<void> _openChatSheet() async {
    const rooms = [
      ('잠실엘스', '145명', 'L'),
      ('Fufuf', '1명', 'F'),
      ('Rfwfwfwfaf', '1명', 'R'),
      ('실거주 인증 채팅방', '9명', '채'),
    ];
    final canPop = _canPopActivity;
    String? selected;
    final controller = SeedSheetController();
    final messageFocus = FocusNode();
    final roomFocus = [for (final _ in rooms) FocusNode()];
    (Size, EdgeInsets)? previousClosedViewport;
    var submittedWithKeyboard = false;
    ModalRoute<dynamic>? sheetRoute;
    try {
      await showSeedBottomSheet<void>(
        context: context,
        isDismissible: canPop,
        snapPoints: const [
          SeedSheetSnapPoint.fraction(.5),
          SeedSheetSnapPoint.fraction(.85),
        ],
        // React's viewport snap offsets are applied to a 90vh-capped surface.
        snapContentHeightFraction: .9,
        snapController: controller,
        builder: (routeContext) {
          sheetRoute = ModalRoute.of(routeContext);
          return SeedBottomSheet(
            title: '같이해요 공유',
            onClosePressed: canPop ? null : () {},
            showHandle: true,
            expand: true,
            content: StatefulBuilder(
              builder: (sheetContext, refresh) {
                final keyboardOpen =
                    MediaQuery.viewInsetsOf(sheetContext).bottom > 0;
                final closedViewport = keyboardOpen
                    ? null
                    : (
                        MediaQuery.sizeOf(sheetContext),
                        MediaQuery.paddingOf(sheetContext),
                      );
                // Done releases focus before iOS finishes closing the keyboard.
                // Consume that submission only on the first closed frame.
                final revealSubmission = !keyboardOpen && submittedWithKeyboard;
                if (!keyboardOpen) submittedWithKeyboard = false;
                if (closedViewport != null &&
                    closedViewport != previousClosedViewport &&
                    (messageFocus.hasFocus || revealSubmission)) {
                  // The draft ends the body. After the IME releases the lifted
                  // sheet, reveal its border only if the new viewport clips it.
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!sheetContext.mounted ||
                        sheetRoute?.isCurrent != true) {
                      return;
                    }
                    final focusCleared =
                        revealSubmission &&
                        FocusScope.of(
                          sheetContext,
                          createDependency: false,
                        ).hasPrimaryFocus;
                    if (!messageFocus.hasFocus && !focusCleared) return;
                    final body = Scrollable.of(sheetContext).position;
                    if (body.extentAfter > 0 &&
                        !body.isScrollingNotifier.value) {
                      body.jumpTo(body.maxScrollExtent);
                    }
                  });
                }
                previousClosedViewport = closedViewport;

                void selectRoom(String name) {
                  final firstSelection = selected == null;
                  refresh(() => selected = name);
                  controller.snapTo(1);
                  // Refocusing a desktop text field selects the whole draft.
                  if (!firstSelection) return;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (sheetContext.mounted) {
                      messageFocus.requestFocus();
                    }
                  });
                }

                Widget roomButton(int index) {
                  final room = rooms[index];
                  final isSelected = selected == room.$1;
                  // Web buttons lack aria-pressed, and toggled would make this
                  // a switch. Native readers already announce selected.
                  final suffix = kIsWeb && isSelected ? ', 선택됨' : '';
                  final focus = roomFocus[index];
                  return ListenableBuilder(
                    listenable: focus,
                    builder: (context, child) => Semantics(
                      button: true,
                      selected: isSelected,
                      focusable: true,
                      focused: focus.hasPrimaryFocus,
                      onFocus: focus.requestFocus,
                      label: '${room.$1}, ${room.$2}$suffix',
                      onTap: () => selectRoom(room.$1),
                      excludeSemantics: true,
                      child: child,
                    ),
                    child: InkWell(
                      focusNode: focus,
                      onTap: () => selectRoom(room.$1),
                      child: Column(
                        children: [
                          SizedBox.square(
                            dimension: 64,
                            child: Center(
                              child: CircleAvatar(
                                radius: 28,
                                backgroundColor: switch ((
                                  room.$1 == '잠실엘스',
                                  sheetContext.seedColor.isDark,
                                )) {
                                  (true, false) => SeedPalette.blue100Light,
                                  (true, true) => SeedPalette.blue100Dark,
                                  (false, false) => SeedPalette.purple100Light,
                                  (false, true) => SeedPalette.purple100Dark,
                                },
                                child: Text(
                                  room.$3,
                                  style: sheetContext.seedTypography.t5Bold
                                      .copyWith(
                                        color:
                                            sheetContext.seedColor.fg.neutral,
                                      ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            room.$1,
                            textAlign: TextAlign.center,
                            style: sheetContext.seedTypography.t2Medium
                                .copyWith(
                                  color: sheetContext.seedColor.fg.neutral,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            room.$2,
                            textAlign: TextAlign.center,
                            style: sheetContext.seedTypography.t2Regular
                                .copyWith(
                                  color: sheetContext.seedColor.fg.neutralMuted,
                                ),
                          ),
                          // Selection is conveyed through the input panel, as in React.
                        ],
                      ),
                    ),
                  );
                }

                return _column([
                  // Non-flex intrinsic columns share spare width equally.
                  // Keep the gaps inside cells so only the buttons grow.
                  LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: constraints.maxWidth,
                        ),
                        child: Table(
                          defaultColumnWidth: const IntrinsicColumnWidth(),
                          children: [
                            TableRow(
                              children: [
                                for (var i = 0; i < rooms.length; i++)
                                  Padding(
                                    padding: EdgeInsetsDirectional.only(
                                      end: i == rooms.length - 1 ? 0 : 12,
                                    ),
                                    child: roomButton(i),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (selected != null)
                    _sheetInput(
                      SeedTextField(
                        focusNode: messageFocus,
                        onFieldSubmitted: (_) {
                          submittedWithKeyboard = keyboardOpen;
                        },
                        label: '$selected에 보낼 메시지',
                        placeholder: '메시지를 입력해 주세요. (선택)',
                      ),
                    ),
                ], gap: 24);
              },
            ),
            // Keep SeedBottomSheet at the snap builder root. A descendant
            // PopScope guards the same modal route against system Back.
            footer: PopScope<void>(
              canPop: canPop,
              child: Text(
                '채팅방을 선택하면 더 큰 snap point로 확장됩니다.',
                style: routeContext.seedTypography.t2Regular.copyWith(
                  color: routeContext.seedColor.fg.neutralMuted,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          );
        },
      );
    } finally {
      await sheetRoute?.completed;
      controller.dispose();
      messageFocus.dispose();
      for (final focus in roomFocus) {
        focus.dispose();
      }
    }
  }

  Future<void> _openKeyboardPlayground() async {
    final canPop = _canPopActivity;
    String contentMode = 'short';
    String fieldMode = 'single';
    bool fixed = false;
    bool snap = false;
    var snapIndex = 0;
    bool reposition = true;
    var sheetKey = GlobalKey();
    var footerKey = GlobalKey();
    var metricsKey = GlobalKey<_SheetMetricsState>();
    double? naturalHeight;
    double minimumHeight = 0;
    double pull = 0;
    _setDim(1);
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: canPop,
      barrierLabel: '닫기',
      barrierColor: Colors.transparent,
      pageBuilder: (_, animation, secondaryAnimation) => StatefulBuilder(
        builder: (sheetContext, refresh) {
          // Match the SPA instanceKey. A fresh key also prevents the global
          // measurement key from reparenting the old form into a new drawer.
          void change(VoidCallback update) => refresh(() {
            update();
            _setDim(snap ? 0 : 1);
            sheetKey = GlobalKey();
            footerKey = GlobalKey();
            metricsKey = GlobalKey<_SheetMetricsState>();
            naturalHeight = null;
            snapIndex = 0;
            pull = 0;
          });

          final caption = sheetContext.seedTypography.t2Regular.copyWith(
            color: sheetContext.seedColor.fg.neutralMuted,
          );
          Widget row(String label, Widget controls) =>
              _column([Text(label, style: caption), controls], gap: 4);

          final fields = switch (fieldMode) {
            'multiple' => _column(const [
              SeedTextField(
                label: 'First',
                textInputAction: TextInputAction.next,
                placeholder: 'Tap here, then jump to the next',
              ),
              SeedTextField(
                label: 'Second',
                placeholder: 'Keyboard should stay up',
              ),
            ]),
            'textarea' => const SeedTextField.textarea(
              label: 'Memo',
              placeholder: 'Type several lines and watch the height',
            ),
            'editable' => const SeedTextField.textarea(
              label: 'contentEditable',
              defaultValue: 'contentEditable — tap to focus',
            ),
            'no-keyboard' => _column([
              const SeedCheckbox(label: 'checkbox (no keyboard)'),
              _button('button input (no keyboard)', () {}),
            ]),
            _ => const SeedTextField(
              label: 'Name',
              placeholder: 'Tap to raise the keyboard',
            ),
          };
          final contentHint = switch (contentMode) {
            'tall' => '키보드 위 공간에 맞춰 시트 높이가 제한되는지 확인하세요.',
            'scroll' => '시트 높이는 그대로 두고 본문만 스크롤하세요.',
            _ => '공간이 충분하면 시트 높이가 유지됩니다.',
          };
          final fieldHint = switch (fieldMode) {
            'multiple' => '입력란을 옮겨도 키보드와 시트가 내려가지 않아야 합니다.',
            'textarea' => '여러 줄 입력 시 처음 측정한 높이와 비교하세요.',
            'editable' => 'contentEditable에 해당하는 초기 문구를 편집하세요.',
            'no-keyboard' => '체크박스와 버튼은 키보드를 열거나 시트를 이동하지 않습니다.',
            _ => '기본 입력란입니다.',
          };
          final media = MediaQuery.of(sheetContext);
          final lift = reposition ? media.viewInsets.bottom : 0.0;
          final sheet = SeedBottomSheet(
            key: sheetKey,
            // fixed controls keyboard anchoring, not the sheet's expanded size.
            // React uses the same intrinsic content in both keyboard modes.
            maxHeightFraction: 1,
            title: 'Keyboard playground',
            showHandle: true,
            showCloseButton: false,
            content: _column(gap: 16, [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color.fromRGBO(127, 127, 127, .14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: DefaultTextStyle.merge(
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    height: 1.7,
                  ),
                  child: _column([
                    Text(
                      'screen ${media.size.height.toStringAsFixed(0)}px · '
                      'keyboard ${media.viewInsets.bottom.toStringAsFixed(0)}px · '
                      'visible ${(media.size.height - media.viewInsets.bottom).toStringAsFixed(0)}px',
                    ),
                    _SheetMetrics(
                      key: metricsKey,
                      keyboardInset: media.viewInsets.bottom,
                      footerKey: snap ? footerKey : null,
                      sheetKey: sheetKey,
                      onMeasure: (height, bodyHeight) {
                        if (snap &&
                            (lift == 0 || naturalHeight == null) &&
                            ((naturalHeight ?? 0) - height).abs() > .01) {
                          refresh(() => naturalHeight = height);
                        }
                        if (lift == 0) {
                          if (!snap) naturalHeight = height;
                          // Reserve the header, footer and one touch target even
                          // when a large IME covers most of the closed drawer.
                          minimumHeight =
                              (sheetKey.currentContext?.size?.height ??
                                  height) -
                              bodyHeight +
                              kMinInteractiveDimension;
                        } else {
                          _revealPlaygroundInput(sheetKey);
                        }
                      },
                    ),
                  ], gap: 0),
                ),
              ),
              row(
                'content',
                _choices(const ['short', 'tall', 'scroll'], contentMode, (
                  value,
                ) {
                  if (value != contentMode) change(() => contentMode = value);
                }),
              ),
              row(
                'field',
                _choices(
                  const [
                    'single',
                    'multiple',
                    'textarea',
                    'editable',
                    'no-keyboard',
                  ],
                  fieldMode,
                  (value) {
                    if (value != fieldMode) change(() => fieldMode = value);
                  },
                ),
              ),
              row(
                'drawer props',
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _button(
                      'fixed: ${fixed ? "on" : "off"}',
                      () => change(() => fixed = !fixed),
                      size: SeedButtonSize.xsmall,
                      variant: _toggleVariant(fixed),
                    ),
                    _button(
                      'snapPoints: ${snap ? "on" : "off"}',
                      () => change(() => snap = !snap),
                      size: SeedButtonSize.xsmall,
                      variant: _toggleVariant(snap),
                    ),
                    _button(
                      'repositionInputs: ${reposition ? "on" : "off"}',
                      () => change(() => reposition = !reposition),
                      size: SeedButtonSize.xsmall,
                      variant: _toggleVariant(reposition),
                    ),
                  ],
                ),
              ),
              Text('$contentHint $fieldHint', style: caption),
              if (contentMode == 'scroll')
                SizedBox(
                  height: 160,
                  child: SingleChildScrollView(
                    child: _playgroundFields(fields, 14),
                  ),
                )
              else
                _playgroundFields(fields, contentMode == 'tall' ? 8 : 0),
            ]),
            footer: KeyedSubtree(
              key: footerKey,
              child: _button('Close', () {
                if (canPop) Navigator.pop(sheetContext);
              }),
            ),
          );
          Widget surface = snap
              ? SeedSnappingBottomSheet(
                  sheet: sheet,
                  // Compensate for the active stop's translation while the IME
                  // is visible. Keep both indices so closing it restores the
                  // selected stop without remounting the editor.
                  snapPoints: [
                    if (lift > 0 && !fixed)
                      const SeedSheetSnapPoint.fraction(1)
                    else
                      const SeedSheetSnapPoint.pixels(360),
                    const SeedSheetSnapPoint.fraction(1),
                  ],
                  initialSnapIndex: 0,
                  fadeFromIndex: 1,
                  onSnapChanged: (index) {
                    snapIndex = index;
                    if (lift > 0 && !fixed) _setDim(index.toDouble());
                  },
                  onFadeChanged: (opacity) {
                    _setDim(lift > 0 && !fixed && snapIndex == 0 ? 0 : opacity);
                  },
                  onPositionChange: (_) =>
                      metricsKey.currentState?.refreshPosition(),
                  dismissible: canPop,
                )
              : sheet;
          // useDrawer captures the closed height once per keyboard session.
          // Resolve the fractional stop within the same natural surface.
          final height = naturalHeight;
          final targetHeight = lift > 0 && height != null
              ? (height - (fixed ? lift : 0)).clamp(
                  minimumHeight,
                  double.infinity,
                )
              : null;
          surface = snap
              ? ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: targetHeight ?? height ?? double.infinity,
                  ),
                  child: surface,
                )
              : SizedBox(height: targetHeight, child: surface);
          if (!snap && canPop) {
            // This playground owns its dialog route so the snap switch can
            // remount the drawer without dismissing the Activity.
            surface = GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              dragStartBehavior: DragStartBehavior.down,
              onVerticalDragUpdate: (details) {
                refresh(
                  () => pull = (pull + details.delta.dy).clamp(
                    0.0,
                    media.size.height,
                  ),
                );
              },
              onVerticalDragCancel: () => refresh(() => pull = 0),
              onVerticalDragEnd: (details) {
                final height =
                    sheetKey.currentContext?.size?.height ?? media.size.height;
                if (pull > 0 &&
                    (pull >= height * .25 ||
                        details.velocity.pixelsPerSecond.dy > 400)) {
                  Navigator.maybePop(sheetContext);
                } else {
                  refresh(() => pull = 0);
                }
              },
              child: Listener(
                // A canceled pointer on an accepted drag also fires dragEnd.
                onPointerCancel: (_) => refresh(() => pull = 0),
                child: Transform.translate(
                  offset: Offset(0, pull),
                  child: surface,
                ),
              ),
            );
          }
          return MediaQuery(
            data: reposition
                ? media
                : media.copyWith(viewInsets: EdgeInsets.zero),
            child: SafeArea(
              bottom: false,
              // useDrawer reserves the larger of WINDOW_TOP_OFFSET and the
              // safe inset while lifting a non-fixed drawer above the IME.
              minimum: EdgeInsets.only(top: lift > 0 && !fixed ? 26 : 0),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  key: ObjectKey(sheetKey),
                  padding: EdgeInsets.only(bottom: lift),
                  child: PopScope<void>(
                    canPop: canPop,
                    child: NotificationListener<SizeChangedLayoutNotification>(
                      onNotification: (_) {
                        if (!snap) metricsKey.currentState?.measure();
                        return false;
                      },
                      child: SizeChangedLayoutNotifier(child: surface),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    _setDim(0);
  }

  Widget _playgroundFields(Widget fields, int count) => _column([
    // This dialog owns its scroll view. A touch outside the editor can start
    // a scroll, and the user must be able to keep typing without another tap.
    _sheetInput(fields, includeWeb: true),
    for (var i = 0; i < count; i++)
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text('filler ${i + 1}'),
      ),
  ]);

  Future<Map<String, String>?> _showActivityMenuSheet({
    required bool swipeable,
    required List<SeedMenuGroupData> groups,
    List<TextAlign>? groupLabelAlignments,
  }) {
    final canPop = _canPopActivity;
    final enableDrag = swipeable && canPop;
    final sheet = SeedMenuSheet(
      title: 'Actions',
      groups: groups,
      groupLabelAlignments: groupLabelAlignments,
      closeOnSelect: false,
      showHandle: swipeable,
      showCancelButton: !swipeable,
      swipeable: swipeable,
      handleDragDismissible: canPop,
    );
    return showSeedBottomSheet<Map<String, String>>(
      context: context,
      isDismissible: canPop,
      enableDrag: enableDrag,
      // Stackflow ignores root pop(). Block both Navigator Back and the
      // sheet's own close action before either starts the exit animation.
      child: canPop
          ? sheet
          : PopScope<Map<String, String>>(
              canPop: false,
              child: SeedOverlayScope(
                side: SeedOverlaySide.bottom,
                close: (_) {},
                child: sheet,
              ),
            ),
    );
  }

  Future<void> _openMenuSheet() async {
    final swipeable = widget.activity == 'ActivitySwipeableMenuSheet';
    void selectAction(String action) {
      if (swipeable) _notify(context, '선택한 액션: $action');
      if (_canPopActivity) Navigator.of(context).pop({'action': action});
    }

    _result = await _showActivityMenuSheet(
      swipeable: swipeable,
      groupLabelAlignments: const [TextAlign.start, TextAlign.center],
      groups: [
        SeedMenuGroupData(
          items: [
            SeedMenuItemData(
              label: 'Add',
              prefixIcon: const Icon(Icons.add),
              onTap: () => selectAction('add'),
            ),
            SeedMenuItemData(
              label: 'Edit Proident pariatur do cillum labore nisi ex velit fugiat laboris pariatur consequat mollit ex culpa cillum.',
              description: 'Aliqua reprehenderit nostrud ea laborum. Aliquip qui sint amet nulla aliqua mollit consequat sint nostrud cupidatat nisi.',
              prefixIcon: const Icon(Icons.edit_outlined),
              onTap: () => selectAction('edit'),
            ),
          ],
        ),
        SeedMenuGroupData(
          items: [
            SeedMenuItemData(
              label: 'Test1',
              onTap: () => selectAction('test1'),
            ),
            SeedMenuItemData(
              label: 'Test2',
              onTap: () => selectAction('test2'),
            ),
            SeedMenuItemData(
              label: 'Adipisicing commodo et ex ad reprehenderit. Excepteur sint aute voluptate id.',
              isDestructive: true,
              onTap: () => selectAction('delete'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _openSimpleMenuSheet() async {
    void selectAction(String action) {
      _notify(context, '선택한 액션: $action');
      if (_canPopActivity) Navigator.of(context).pop({'action': action});
    }

    _result = await _showActivityMenuSheet(
      swipeable: true,
      groups: [
        SeedMenuGroupData(
          items: [
            SeedMenuItemData(
              label: '추가',
              prefixIcon: const Icon(Icons.add),
              onTap: () => selectAction('add'),
            ),
            SeedMenuItemData(
              label: '수정',
              prefixIcon: const Icon(Icons.edit_outlined),
              onTap: () => selectAction('edit'),
            ),
            SeedMenuItemData(
              label: '삭제',
              prefixIcon: const Icon(Icons.delete_outline),
              isDestructive: true,
              onTap: () => selectAction('delete'),
            ),
          ],
        ),
      ],
    );
  }

  // These options belong to the Activity even if its root route reopens.
  String direction = 'right';
  String size = 'medium';
  bool showTitle = true,
      showDescription = true,
      showCloseButton = true,
      showFooter = true;

  Widget _buildSidePanel() {
    final responsive = widget.activity == 'ActivityResponsiveSidePanel';
    final activity = ModalRoute.of(context);
    final canPop = !(activity?.isFirst ?? true);
    return SeedSidePanelTrigger(
      responsive: responsive,
      fromRight: direction == 'right',
      // A direct Stackflow entry has no predecessor. Keep the panel open
      // even if the Navigator removes just its popup route.
      open: canPop ? null : true,
      defaultOpen: true,
      dismissible: canPop,
      canClose: (_) => canPop,
      triggerBuilder: (_, _, _) => const SizedBox.expand(),
      onOpenChange: (open, _) {
        if (open || !canPop) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && activity?.isCurrent == true && _canPopActivity) {
            Navigator.of(context).pop();
          }
        });
      },
      builder: (_) {
        final title = responsive ? 'Responsive Side Panel' : 'Side Panel';
        final description = responsive
            ? 'md 이상에서는 Side Panel, sm 이하에서는 Bottom Sheet로 표시됩니다. 뷰포트를 줄여서 자동 전환을 확인해보세요.'
            : 'Side Panel 컴포넌트 데모입니다.';
        final sizeControl = SeedSegmentedControl<String>(
          semanticsLabel: '패널 크기',
          segments: const [
            SeedSegment(value: 'small', label: 'Small'),
            SeedSegment(value: 'medium', label: 'Medium'),
            SeedSegment(value: 'large', label: 'Large'),
          ],
          value: size,
          onValueChange: (next) => setState(() => size = next),
        );
        final controls = _column([
          if (!responsive)
            SeedSegmentedControl<String>(
              semanticsLabel: '패널 방향',
              value: direction,
              onValueChange: (next) => setState(() => direction = next),
              segments: const [
                SeedSegment(value: 'left', label: 'Left'),
                SeedSegment(value: 'right', label: 'Right'),
              ],
            ),
          sizeControl,
          if (!responsive)
            _column([
              for (final (label, value, change)
                  in <(String, bool, ValueChanged<bool>)>[
                    ('제목 표시', showTitle, (v) => showTitle = v),
                    ('설명 표시', showDescription, (v) => showDescription = v),
                    ('닫기 버튼 표시', showCloseButton, (v) => showCloseButton = v),
                    ('푸터 표시', showFooter, (v) => showFooter = v),
                  ])
                SeedSwitch(
                  tone: SeedControlTone.neutral,
                  size: SeedSwitchSize.size16,
                  label: label,
                  checked: value,
                  onCheckedChange: (v) => setState(() => change(v)),
                ),
            ], gap: 12),
        ], gap: 16);
        // React SidePanelBody has no gap between its Article and the
        // following VStack; that VStack supplies its own 16px gaps.
        final body = _column([
          if (!responsive)
            const SeedArticle(
              child: Text(
                _sidePanelArticleText,
                style: TextStyle(fontSize: 16, height: 18 / 16),
              ),
            ),
          controls,
        ], gap: 0);

        final footer = showFooter || responsive
            ? Builder(
                builder: (context) {
                  void closePanel() =>
                      SeedOverlayScope.maybeOf(context)!
                          .close(SeedOverlayDismissReason.action);
                  return responsive
                      ? Row(
                          children: [
                            Expanded(
                              child: _button(
                                '닫기',
                                closePanel,
                                variant: SeedButtonVariant.neutralWeak,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: _button('확인', () {})),
                          ],
                        )
                      : _column([
                          _button(
                            '닫기',
                            closePanel,
                            variant: SeedButtonVariant.neutralWeak,
                          ),
                          // React ActivitySidePanel's confirm has no onClick.
                          _button('확인', () {}),
                        ], gap: 8);
                },
              )
            : null;
        return SeedSidePanel(
          title: showTitle || responsive ? title : '',
          semanticsLabel: title,
          description: showDescription || responsive ? description : null,
          fromRight: direction == 'right',
          size: switch (size) {
            'small' => SeedSidePanelSize.small,
            'large' => SeedSidePanelSize.large,
            _ => SeedSidePanelSize.medium,
          },
          showCloseButton: showCloseButton,
          body: body,
          footer: footer,
        );
      },
    );
  }

  SeedDialogSize _dialogSize = SeedDialogSize.medium;

  Widget _buildResponsiveDialog() {
    final activity = ModalRoute.of(context);
    final canPop = !(activity?.isFirst ?? true);
    return SeedDialogTrigger(
      defaultOpen: true,
      dismissible: canPop,
      canClose: (_) => canPop,
      // The SPA registry disables outside interaction only for Dialog.Root.
      closeOnInteractOutside: canPop && MediaQuery.sizeOf(context).width < 768,
      triggerBuilder: (_, _, _) => const SizedBox.expand(),
      onOpenChange: (open, _) {
        if (open || !canPop) return;
        // The trigger closes its popup after this callback. Only pop the
        // activity if browser navigation hasn't already removed it.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && activity?.isCurrent == true && _canPopActivity) {
            Navigator.of(context).pop();
          }
        });
      },
      builder: (ctx) => SeedDialog(
        title: 'Responsive Dialog',
        description: 'md 이상에서는 Dialog, sm 이하에서는 Bottom Sheet로 표시됩니다. 뷰포트를 줄여서 자동 전환을 확인해보세요.',
        size: _dialogSize,
        content: SeedSegmentedControl<String>(
          semanticsLabel: '다이얼로그 크기',
          segments: const [
            SeedSegment(value: 'medium', label: 'Medium'),
            SeedSegment(value: 'large', label: 'Large'),
          ],
          value: _dialogSize.name,
          onValueChange: (next) =>
              setState(() => _dialogSize = SeedDialogSize.values.byName(next)),
        ),
        footer: Builder(
          builder: (context) {
            void close() =>
                SeedOverlayScope.maybeOf(context)!
                    .close(SeedOverlayDismissReason.action);
            return Row(
              children: [
                Expanded(
                  child: _button(
                    '취소',
                    close,
                    variant: SeedButtonVariant.neutralWeak,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: _button('확인', close)),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _openModalTest() async {
    const description =
        '이 화면은 BottomSheet의 modal prop을 동적으로 변경할 때 애니메이션이 재실행되지 않는지 테스트하기 위한 화면입니다.';
    final canPop = _canPopActivity;
    final modal = ValueNotifier(true);
    try {
      await showSeedBottomSheet<void>(
        context: context,
        isDismissible: canPop,
        enableDrag: canPop,
        modalListenable: modal,
        child: StatefulBuilder(
          builder: (ctx, refresh) {
            final bodyStyle = ctx.seedTypography.t4Regular.copyWith(
              color: ctx.seedColor.fg.neutral,
            );
            return SeedBottomSheet(
              title: 'BottomSheet Modal Prop 테스트',
              description: description,
              headerAlign: SeedBottomSheetHeaderAlign.center,
              showHandle: true,
              showCloseButton: false,
              content: _column([
                Text(description, style: bodyStyle),
                _column(gap: 8, [
                  Text.rich(
                    TextSpan(
                      text: '현재 modal: ',
                      children: [
                        TextSpan(
                          text: '${modal.value}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    style: bodyStyle,
                  ),
                  SeedSwitch(
                    size: SeedSwitchSize.size16,
                    tone: SeedControlTone.neutral,
                    label: 'modal prop 토글',
                    checked: modal.value,
                    onCheckedChange: (value) =>
                        refresh(() => modal.value = value),
                  ),
                ]),
                PopScope<void>(
                  canPop: canPop,
                  child: _button('닫기', () => Navigator.maybePop(ctx)),
                ),
              ]),
            );
          },
        ),
      );
    } finally {
      modal.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.activity == 'ActivitySidePanel' ||
        widget.activity == 'ActivityResponsiveSidePanel') {
      return _buildSidePanel();
    }
    if (widget.activity == 'ActivityResponsiveDialog') {
      return _buildResponsiveDialog();
    }
    if (widget.activity != 'ActivityBottomSheet' &&
        widget.activity != 'ActivityBottomSheetKeyboardPlayground' &&
        widget.activity != 'ActivityAlertDialog') {
      return const SizedBox.expand();
    }
    return SizedBox.expand(
      child: AnimatedOpacity(
        key: const ValueKey('activity-backdrop'),
        opacity: _dim,
        duration:
            MediaQuery.disableAnimationsOf(context) || (_dim > 0 && _dim < 1)
            ? Duration.zero
            : widget.activity == 'ActivityAlertDialog'
            ? SeedDuration.d2
            : _dim == 0
            ? SeedDuration.d4
            : SeedDuration.d6,
        curve: _dim == 0 ? SeedCurves.exit : SeedCurves.enter,
        child: IgnorePointer(
          child: ColoredBox(color: context.seedColor.bg.overlay),
        ),
      ),
    );
  }
}

class _ActivityAlertDialog extends StatefulWidget {
  const _ActivityAlertDialog({
    required this.navigate,
    required this.canPopActivity,
    required this.onDim,
  });
  final ValueChanged<double> onDim;
  final SpaNavigate navigate;
  final bool canPopActivity;
  @override
  State<_ActivityAlertDialog> createState() => _ActivityAlertDialogState();
}

class _ActivityAlertDialogState extends State<_ActivityAlertDialog> {
  bool keepMounted = false;
  @override
  Widget build(BuildContext context) => PopScope<void>(
    // Stackflow pop() is a no-op for a directly entered root Activity.
    // A Flutter dialog route is separately poppable, so it must honor the
    // Activity stack depth for keyboard/Escape and Android system Back.
    canPop: widget.canPopActivity,
    child: _RoutePresence(
      keepMounted: keepMounted,
      onDim: widget.onDim,
      dialog: true,
      child: SeedAlertDialog(
        title: '제목',
        description: '다람쥐 헌 쳇바퀴에 타고파',
        footer: _column(gap: 16, [
          SeedResponsivePair(
            gap: 8,
            children: [
              _button('확인', () {
                // The React AlertDialogAction invokes useFlow().pop().
                // Closing only the Flutter dialog would leave an empty
                // root Activity when no predecessor exists.
                if (widget.canPopActivity) {
                  Navigator.pop(context, {'message': 'hello'});
                }
              }, variant: SeedButtonVariant.neutralWeak),
              _button('Push', () {
                widget.navigate(
                  'ActivityDetail',
                  arguments: {
                    'title': 'AlertDialog에서 Push됨',
                    'body': keepMounted
                        ? 'AlertDialog가 언마운트되지 않았으므로, 현재 Activity를 pop하는 경우 AlertDialog가 열린 상태로 표시됩니다.'
                        : 'AlertDialog가 언마운트되었으므로, 현재 Activity를 pop하는 경우 AlertDialog가 다시 enter 트랜지션을 재생하며 마운트됩니다.',
                  },
                );
              }),
            ],
          ),
          Center(
            child: SeedSwitch(
              label: 'Push 이후에도 AlertDialog 마운트 유지',
              tone: SeedControlTone.neutral,
              size: SeedSwitchSize.size16,
              checked: keepMounted,
              onCheckedChange: (value) => setState(() => keepMounted = value),
            ),
          ),
        ]),
      ),
    ),
  );
}

class _SheetDialogStepPage extends StatefulWidget {
  const _SheetDialogStepPage();

  @override
  State<_SheetDialogStepPage> createState() => _SheetDialogStepPageState();
}

class _SheetDialogStepPageState extends State<_SheetDialogStepPage> {
  bool _sheetShowing = false;
  bool _alertShowing = false;
  Route<dynamic>? _sheetRoute;
  Route<dynamic>? _alertRoute;
  BuildContext? _sheetContext;

  void _dismissRoute(Route<dynamic>? route) {
    if (route != null && route.isActive) {
      Navigator.of(context, rootNavigator: true).removeRoute(route);
    }
  }

  // Footer taps and interactive dismissals share one popStep in
  // _onModalDismissed, after the route completes.
  void _closeModal(Route<dynamic>? route) {
    if (route?.isCurrent == true) route!.navigator!.pop();
  }

  void _onModalDismissed(SpaHistoryDelegate history, String key) {
    if (mounted &&
        history.isActiveActivity(context) &&
        history.isStepOpen(key) &&
        !history.wasStepClosedLocally(key)) {
      history.setStepClosedLocally(key, true);
      history.popStep(key);
    }
  }

  void _requestOpen(SpaHistoryDelegate history, String key) {
    if (history.isStepOpen(key)) {
      history.setStepClosedLocally(key, false);
      _reconcile(history);
    } else {
      history.pushStep(key);
    }
  }

  Future<void> _openAlert(SpaHistoryDelegate history) async {
    final sheetContext = _sheetContext;
    if (sheetContext == null || !sheetContext.mounted || _alertShowing) return;
    _alertShowing = true;
    try {
      await showSeedDialog<void>(
        context: sheetContext,
        // React enables outside-press dismissal only for this nested alert.
        barrierDismissible: true,
        child: Builder(
          builder: (dialogContext) {
            _alertRoute = ModalRoute.of(dialogContext);
            return SeedAlertDialog(
              title: '제목',
              description:
                  'AlertDialog Backdrop 또는 Content 빈 영역을 클릭해 동작을 관찰해보세요.',
              footer: _button('닫기', () => _closeModal(_alertRoute)),
            );
          },
        ),
      );
    } finally {
      _alertShowing = false;
      _alertRoute = null;
      _onModalDismissed(history, 'alert-dialog');
    }
  }

  Future<void> _openSheet(SpaHistoryDelegate history) async {
    if (_sheetShowing) return;
    _sheetShowing = true;
    try {
      await showSeedBottomSheet<void>(
        context: context,
        child: Builder(
          builder: (sheetContext) {
            _sheetRoute = ModalRoute.of(sheetContext);
            _sheetContext = sheetContext;
            // A direct URL can contain both Step keys. Mount the parent
            // BottomSheet before opening the child AlertDialog.
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _reconcile(history),
            );
            return SeedBottomSheet(
              showHandle: true,
              title: 'BottomSheet (step)',
              description: '이 BottomSheet 위에 AlertDialog를 얹어볼 수 있어요.',
              content: _button(
                'Open AlertDialog',
                () => _requestOpen(history, 'alert-dialog'),
              ),
              footer: _button(
                '닫기',
                () => _closeModal(_sheetRoute),
                variant: SeedButtonVariant.neutralWeak,
              ),
            );
          },
        ),
      );
    } finally {
      _sheetShowing = false;
      _sheetRoute = null;
      _sheetContext = null;
      _onModalDismissed(history, 'bottom-sheet');
    }
  }

  void _reconcile(SpaHistoryDelegate history) {
    if (!mounted || !history.isActiveActivity(context)) return;
    final sheetOpen = history.isStepOpen('bottom-sheet');
    final alertOpen = history.isStepOpen('alert-dialog');
    if (!sheetOpen) history.setStepClosedLocally('bottom-sheet', false);
    if (!alertOpen) history.setStepClosedLocally('alert-dialog', false);
    if (!sheetOpen || history.wasStepClosedLocally('bottom-sheet')) {
      _dismissRoute(_alertRoute);
      _dismissRoute(_sheetRoute);
    } else {
      if (!_sheetShowing) _openSheet(history);
      if (alertOpen &&
          !_alertShowing &&
          !history.wasStepClosedLocally('alert-dialog') &&
          _sheetRoute != null) {
        _openAlert(history);
      } else if (!alertOpen) {
        _dismissRoute(_alertRoute);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final history = SpaHistoryDelegate.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reconcile(history));
    return _launchContent([
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: SeedCallout(
          title: 'Step 패턴',
          description:
              'useStepOverlay로 BottomSheet step과 AlertDialog step을 한 Activity 안에서 동시에 사용합니다. '
              'BottomSheet 위에 AlertDialog를 얹은 상태에서 AlertDialog의 Backdrop이나 Content 빈 영역을 클릭해 동작을 관찰해보세요.',
        ),
      ),
      _button('Open BottomSheet', () => _requestOpen(history, 'bottom-sheet')),
    ]);
  }
}

enum _StepKind { alert, bottom, menu }

/// One Stackflow Activity owns its Step query, even while its modal route is
/// present. Browser Back/Forward changes the query without replacing the page.
class _StepHistoryPage extends StatefulWidget {
  const _StepHistoryPage({required this.kind, required this.navigate});

  final _StepKind kind;
  final SpaNavigate navigate;

  @override
  State<_StepHistoryPage> createState() => _StepHistoryPageState();
}

class _StepHistoryPageState extends State<_StepHistoryPage> {
  bool _showing = false;
  bool _closedLocally = false;
  Route<dynamic>? _modalRoute;
  Map<String, String>? _pendingDetail;

  String get _stepKey => switch (widget.kind) {
    _StepKind.alert => 'alert-dialog',
    _StepKind.bottom => 'bottom-sheet',
    _StepKind.menu => 'menu-sheet',
  };

  String get _launchLabel => switch (widget.kind) {
    _StepKind.alert => 'Alert Dialog 열기',
    _StepKind.bottom => 'Bottom Sheet 열기',
    _StepKind.menu => 'Menu Sheet 열기',
  };

  void _captureRoute(BuildContext overlayContext) {
    _modalRoute = ModalRoute.of(overlayContext);
  }

  void _close() {
    // The controlled React actions call setOpen(false), retaining the Step.
    _closedLocally = true;
    SpaHistoryDelegate.of(context).setStepClosedLocally(_stepKey, true);
    final route = _modalRoute;
    if (route?.isCurrent == true) route!.navigator!.pop();
  }

  void _openStep(SpaHistoryDelegate history) {
    if (_closedLocally && history.isStepOpen(_stepKey)) {
      // React's controlled trigger calls setOpen(true) without pushing a new
      // Step if the old URL still contains the open query.
      _closedLocally = false;
      history.setStepClosedLocally(_stepKey, false);
      if (!_showing) _openModal(history);
      return;
    }
    history.pushStep(_stepKey);
  }

  void _pushDetail(String title, String body) {
    _pendingDetail = {'title': title, 'body': body};
    _close();
  }

  Future<void> _openModal(SpaHistoryDelegate history) async {
    _showing = true;
    try {
      switch (widget.kind) {
        case _StepKind.alert:
          await showSeedDialog<void>(
            context: context,
            barrierDismissible: false,
            child: Builder(
              builder: (dialogContext) {
                _captureRoute(dialogContext);
                return SeedAlertDialog(
                  title: 'Step',
                  description:
                      'Alert Dialog가 Step으로 만들어져 있기 때문에 뒤로 가기로 닫을 수 있습니다.',
                  footer: Row(
                    children: [
                      _button(
                        '닫기',
                        _close,
                        variant: SeedButtonVariant.neutralWeak,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _button(
                          'Push',
                          () => _pushDetail(
                            'Alert Dialog에서 이동한 화면',
                            'Alert Dialog를 닫고 이동했습니다.',
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        case _StepKind.bottom:
          await showSeedBottomSheet<void>(
            context: context,
            child: Builder(
              builder: (sheetContext) {
                _captureRoute(sheetContext);
                return SeedBottomSheet(
                  title: 'Step',
                  showHandle: true,
                  description:
                      'Bottom Sheet가 Step으로 만들어져 있기 때문에 뒤로 가기로 닫을 수 있습니다.',
                  content: const SizedBox.shrink(),
                  footer: Row(
                    children: [
                      _button(
                        '닫기',
                        _close,
                        variant: SeedButtonVariant.neutralWeak,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _button(
                          'Push',
                          () => _pushDetail(
                            'Bottom Sheet에서 이동한 화면',
                            'Bottom Sheet를 닫고 이동했습니다.',
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        case _StepKind.menu:
          // The menu's public helper creates an unnamed BottomSheet route.
          // Inline composition lets us retain the exact route identity for
          // query-driven browser Back/Forward without popping an Activity.
          await showSeedBottomSheet<void>(
            context: context,
            child: Builder(
              builder: (sheetContext) {
                _captureRoute(sheetContext);
                return SeedMenuSheet(
                  title: 'Step',
                  showCancelButton: false,
                  closeOnSelect: false,
                  groupLabelAlignments: const [
                    TextAlign.start,
                    TextAlign.center,
                  ],
                  groups: [
                    SeedMenuGroupData(
                      items: [
                        for (final action in ['add', 'edit', 'delete'])
                          SeedMenuItemData(
                            label: switch (action) {
                              'add' => '추가',
                              'edit' => '수정',
                              _ => '삭제',
                            },
                            prefixIcon: Icon(switch (action) {
                              'add' => Icons.add,
                              'edit' => Icons.edit_outlined,
                              _ => Icons.delete_outline,
                            }),
                            isDestructive: action == 'delete',
                            onTap: () {
                              _notify(context, '선택한 액션: $action');
                              _close();
                            },
                          ),
                      ],
                    ),
                    SeedMenuGroupData(
                      items: [
                        SeedMenuItemData(
                          label: 'Push',
                          onTap: () => _pushDetail(
                            'Menu Sheet에서 이동한 화면',
                            'Menu Sheet를 닫고 이동했습니다.',
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          );
      }
    } finally {
      _showing = false;
      _modalRoute = null;
      if (mounted && history.isActiveActivity(context)) {
        // Escape, drag or outside tap closes the unnamed modal first. Mirror
        // React onOpenChange(false) once that exact route has gone away.
        if (history.isStepOpen(_stepKey) && !_closedLocally) {
          // Keep the modal closed while the browser delivers popstate.
          _closedLocally = true;
          history.setStepClosedLocally(_stepKey, true);
          history.popStep(_stepKey);
        }
        final pending = _pendingDetail;
        _pendingDetail = null;
        if (pending != null) {
          widget.navigate('ActivityDetail', arguments: pending);
        }
      }
    }
  }

  void _reconcile(SpaHistoryDelegate history) {
    if (!mounted || !history.isActiveActivity(context)) return;
    final shouldOpen = history.isStepOpen(_stepKey);
    _closedLocally = history.wasStepClosedLocally(_stepKey);
    if (!shouldOpen) {
      _closedLocally = false;
      history.setStepClosedLocally(_stepKey, false);
    }
    if (shouldOpen && !_showing && !_closedLocally) {
      _openModal(history);
    } else if (!shouldOpen && _showing) {
      final route = _modalRoute;
      if (route != null && route.isActive) {
        // Remove the precise modal route. A push to another Activity must not
        // accidentally get popped as a side effect of Step history changes.
        Navigator.of(context, rootNavigator: true).removeRoute(route);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Registers the _SpaStepScope dependency for browser Back/Forward updates.
    final history = SpaHistoryDelegate.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reconcile(history));
    void open() => _openStep(history);
    return _demoScroll([
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: _button(_launchLabel, open),
        ),
      ),
    ], padding: EdgeInsets.zero);
  }
}

/// The React Activity examples are plain screens that push a modal activity or
/// another copy of themselves. The SPA shell already owns the top app bar.
class _ActivityLaunchPage extends StatelessWidget {
  const _ActivityLaunchPage({
    required this.activity,
    required this.overlayActivity,
    required this.navigate,
  });

  final String activity;
  final String overlayActivity;
  final SpaNavigate navigate;

  @override
  Widget build(BuildContext context) => _launchContent([
    _button(
      '$overlayActivity${overlayActivity == 'ActivityAlertDialog' ? '를' : '을'} Push',
      () => navigate(overlayActivity),
    ),
    _button(
      '지금 열린 이 Activity를 Push',
      () => navigate(activity),
      variant: SeedButtonVariant.neutralWeak,
    ),
  ]);
}

// A blank tap in AppScreenContent sets the starting point for traversal.
// Child controls win their own taps, and Tab skips the body itself.
Widget _overlayDemoRegion(Widget child) => Focus(
  skipTraversal: true,
  includeSemantics: false,
  child: Builder(
    builder: (context) => GestureDetector(
      excludeFromSemantics: true,
      onTap: () {
        // Let outside dismissal settle first. A pinned overlay or another
        // control may still own focus instead of the route scope.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted && FocusScope.of(context).hasPrimaryFocus) {
            Focus.of(context).requestFocus();
          }
        });
      },
      child: child,
    ),
  ),
);

Widget _overlayDemoScaffold({
  required Color backgroundColor,
  required SeedTopNavigation appBar,
  required Widget body,
}) => spaActivityScaffold(
  backgroundColor: backgroundColor,
  appBar: PreferredSize(
    preferredSize: appBar.preferredSize,
    child: _overlayDemoRegion(appBar),
  ),
  body: _overlayDemoRegion(spaSideSafeArea(body)),
);

class _MenuDemoPage extends StatefulWidget {
  const _MenuDemoPage({required this.navigate});
  final SpaNavigate navigate;

  @override
  State<_MenuDemoPage> createState() => _MenuDemoPageState();
}

class _MenuDemoPageState extends State<_MenuDemoPage> {
  bool _anchorOpen = false;
  String _lastReason = '-';

  // Placement-only examples render the two simple items in ActivityMenu.tsx,
  // not the separate Basic Trigger's grouped actions.
  List<SeedMenuGroupData> _placementGroups() => const [
    SeedMenuGroupData(
      items: [
        SeedMenuItemData(label: 'Item 1'),
        SeedMenuItemData(label: 'Item 2'),
      ],
    ),
  ];

  List<SeedMenuGroupData> _basicGroups() => [
    SeedMenuGroupData(
      label: '작업',
      items: [
        const SeedMenuItemData(label: '라이브러리에 추가', prefixIcon: Icon(Icons.add)),
        const SeedMenuItemData(
          label: '수정',
          description: '현재 항목을 수정합니다',
          prefixIcon: Icon(Icons.edit_outlined),
        ),
        const SeedMenuItemData(
          label: '공유',
          description: '다른 사람과 공유합니다',
          prefixIcon: Icon(Icons.share),
        ),
        const SeedMenuItemData(
          label: '비활성 항목',
          enabled: false,
          prefixIcon: Icon(Icons.add),
        ),
      ],
    ),
    const SeedMenuGroupData(
      items: [
        SeedMenuItemData(
          label: '삭제',
          description: '이 작업은 되돌릴 수 없습니다',
          prefixIcon: Icon(Icons.delete_outline),
          isDestructive: true,
        ),
      ],
    ),
  ];

  Widget _menuButton(
    String label,
    List<SeedMenuGroupData> groups, {
    SeedMenuSize size = SeedMenuSize.medium,
    SeedButtonVariant variant = SeedButtonVariant.brandSolid,
    SeedOverlaySide side = SeedOverlaySide.bottom,
    // useMenu's default placement is "bottom".
    SeedOverlayAlign align = SeedOverlayAlign.center,
    double maxHeight = 480,
    bool fullWidth = false,
    SeedOverlayOpenChanged? onOpenChange,
  }) => SeedMenuTrigger(
    side: side,
    align: align,
    onOpenChange: onOpenChange,
    triggerBuilder: (context, open, toggle) => SeedButton(
      label: label,
      onPressed: toggle,
      variant: variant,
      isFullWidth: fullWidth,
    ),
    builder: (ctx) => SeedMenu(
      groups: groups,
      semanticsLabel: label,
      size: size,
      maxHeight: maxHeight,
    ),
  );

  void _openSheet(BuildContext context, {bool showMenu = false}) {
    showSeedBottomSheet<void>(
      context: context,
      child: Builder(
        builder: (sheetContext) => SeedBottomSheet(
          title: showMenu ? 'Menu in BottomSheet' : 'Menu에서 열림',
          showHandle: true,
          content: Text(
            showMenu
                ? 'BottomSheet 내부에서 Menu를 열 수 있습니다.'
                : 'Menu item 클릭으로 열린 BottomSheet입니다.',
          ),
          footer: showMenu
              ? _menuButton(
                  'Open Menu',
                  [
                    const SeedMenuGroupData(
                      items: [
                        SeedMenuItemData(
                          label: '추가',
                          prefixIcon: Icon(Icons.add),
                        ),
                        SeedMenuItemData(
                          label: '수정',
                          prefixIcon: Icon(Icons.edit_outlined),
                        ),
                        SeedMenuItemData(
                          label: '공유',
                          prefixIcon: Icon(Icons.share),
                        ),
                      ],
                    ),
                    const SeedMenuGroupData(
                      items: [
                        SeedMenuItemData(
                          label: '삭제',
                          isDestructive: true,
                          prefixIcon: Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ],
                  variant: SeedButtonVariant.neutralWeak,
                  fullWidth: true,
                )
              : null,
        ),
      ),
    );
  }

  void _openDialogWithMenu() {
    showSeedDialog<void>(
      context: context,
      barrierDismissible: false,
      child: Builder(
        builder: (dialogContext) => SeedAlertDialog(
          title: 'Menu in AlertDialog',
          description: 'AlertDialog 내부에서 Menu를 열 수 있습니다.',
          footer: SeedResponsivePair(
            gap: 8,
            children: [
              _menuButton('Open Menu', [
                const SeedMenuGroupData(
                  items: [
                    SeedMenuItemData(label: '추가', prefixIcon: Icon(Icons.add)),
                    SeedMenuItemData(
                      label: '수정',
                      prefixIcon: Icon(Icons.edit_outlined),
                    ),
                  ],
                ),
              ], variant: SeedButtonVariant.neutralWeak),
              _button('확인', () => Navigator.pop(dialogContext)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuSection(String title, Widget child) => _section(
    title,
    child,
    titleStyle: context.seedTypography.t5Bold,
    gap: 12,
  );

  @override
  Widget build(BuildContext context) => _overlayDemoScaffold(
    backgroundColor: context.seedColor.bg.layerDefault,
    appBar: SeedTopNavigation(
      // React keeps an empty AppBarLeft at the root, reserving its 14px
      // additional title inset even when Back is hidden.
      title: spaHasEmptyAppBarLeft(context)
          ? spaRootTitle(context, 'Menu')
          : null,
      titleText: spaHasEmptyAppBarLeft(context) ? null : 'Menu',
      actions: [
        SeedMenuTrigger(
          triggerBuilder: (ctx, open, toggle) => SeedTopNavigationIconButton(
            semanticsLabel: '알림',
            icon: const Icon(Icons.notifications_none),
            onPressed: toggle,
          ),
          builder: (ctx) => SeedMenu(
            semanticsLabel: '알림',
            groups: const [
              SeedMenuGroupData(
                label: '알림',
                items: [
                  SeedMenuItemData(label: '모두 읽음 처리'),
                  SeedMenuItemData(label: '알림 설정'),
                ],
              ),
            ],
          ),
        ),
        SeedMenuTrigger(
          align: SeedOverlayAlign.end,
          triggerBuilder: (ctx, open, toggle) => SeedTopNavigationIconButton(
            semanticsLabel: '더보기',
            icon: const Icon(Icons.more_vert),
            onPressed: toggle,
          ),
          builder: (ctx) => SeedMenu(
            semanticsLabel: '더보기',
            groups: [
              SeedMenuGroupData(
                items: [
                  const SeedMenuItemData(
                    label: '공유',
                    prefixIcon: Icon(Icons.ios_share),
                  ),
                  const SeedMenuItemData(
                    label: '북마크',
                    prefixIcon: Icon(Icons.bookmark_outline),
                  ),
                  SeedMenuItemData(
                    label: '홈으로 이동',
                    prefixIcon: const Icon(Icons.home_outlined),
                    onTap: () => widget.navigate('ActivityHome'),
                  ),
                ],
              ),
              const SeedMenuGroupData(
                items: [
                  SeedMenuItemData(
                    label: '신고',
                    isDestructive: true,
                    prefixIcon: Icon(Icons.flag_outlined),
                  ),
                ],
              ),
            ],
          ),
        ),
        SeedTopNavigationIconButton(
          semanticsLabel: 'Home',
          icon: const Icon(Icons.home_outlined),
          onPressed: () => widget.navigate('ActivityHome'),
        ),
      ],
    ),
    body: _demoScroll([
      _menuSection(
        'Basic Trigger',
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _menuButton('Medium', _basicGroups()),
            _menuButton('Small', const [
              SeedMenuGroupData(
                items: [
                  SeedMenuItemData(label: '추가', prefixIcon: Icon(Icons.add)),
                  SeedMenuItemData(
                    label: '수정',
                    prefixIcon: Icon(Icons.edit_outlined),
                  ),
                  SeedMenuItemData(
                    label: '삭제',
                    prefixIcon: Icon(Icons.delete_outline),
                    isDestructive: true,
                  ),
                ],
              ),
            ], size: SeedMenuSize.small),
          ],
        ),
      ),
      _menuSection(
        'Placement',
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _menuButton(
              align: SeedOverlayAlign.start,
              'bottom-start',
              _placementGroups(),
              variant: SeedButtonVariant.neutralWeak,
            ),
            _menuButton(
              'bottom-end',
              _placementGroups(),
              align: SeedOverlayAlign.end,
              variant: SeedButtonVariant.neutralWeak,
            ),
            _menuButton(
              'top',
              _placementGroups(),
              side: SeedOverlaySide.top,
              align: SeedOverlayAlign.center,
              variant: SeedButtonVariant.neutralWeak,
            ),
          ],
        ),
      ),
      _menuSection(
        'Anchor (Controlled)',
        // React: <HStack align="center" gap="x4" justify="space-between">.
        // The Switch keeps its intrinsic width (inline-flex root).
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 16,
          children: [
            Flexible(
              child: SeedSwitch(
                label: '메뉴',
                tone: SeedControlTone.neutral,
                checked: _anchorOpen,
                onCheckedChange: (v) => setState(() => _anchorOpen = v),
              ),
            ),
            SeedMenuTrigger(
              open: _anchorOpen,
              onOpenChange: (next, reason) {
                if (!next && reason == SeedOverlayDismissReason.outside) {
                  return;
                }
                setState(() => _anchorOpen = next);
              },
              triggerBuilder: (ctx, open, toggle) => ClipOval(
                child: Image.network(
                  'https://avatars.githubusercontent.com/u/54893898?v=4',
                  width: 80,
                  height: 80,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const CircleAvatar(
                    radius: 40,
                    child: Icon(Icons.person, size: 40),
                  ),
                ),
              ),
              builder: (ctx) => const SeedMenu(
                groups: [
                  SeedMenuGroupData(
                    items: [
                      SeedMenuItemData(label: '프로필 보기'),
                      SeedMenuItemData(label: '메시지 보내기'),
                    ],
                  ),
                  SeedMenuGroupData(
                    items: [
                      SeedMenuItemData(
                        label: '숨기기',
                        prefixIcon: Icon(Icons.visibility_off),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      _menuSection(
        'Many Items (Scroll)',
        _menuButton(
          '30개 항목',
          [
            SeedMenuGroupData(
              label: 'Recently Played',
              items: [
                for (var i = 1; i <= 30; i++)
                  SeedMenuItemData(label: 'Track $i'),
              ],
            ),
          ],
          variant: SeedButtonVariant.neutralWeak,
          fullWidth: true,
        ),
      ),
      _menuSection(
        'Max Height',
        Row(
          children: [
            _menuButton(
              '30개 항목 (높이 제한)',
              [
                SeedMenuGroupData(
                  label: 'Recently Played',
                  items: [
                    for (var i = 1; i <= 30; i++)
                      SeedMenuItemData(label: 'Track $i'),
                  ],
                ),
              ],
              maxHeight: 160,
              variant: SeedButtonVariant.neutralWeak,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                '--seed-menu-max-height로 기본 480px 대신 160px까지만 열립니다 · 화면에 남은 공간이 더 좁으면 그쪽을 따릅니다',
                style: context.seedTypography.t3Regular.copyWith(
                  color: context.seedColor.fg.neutralMuted,
                ),
              ),
            ),
          ],
        ),
      ),
      _menuSection(
        'onOpenChange Reason',
        Row(
          children: [
            _menuButton(
              'Reason 추적',
              const [
                SeedMenuGroupData(items: [SeedMenuItemData(label: '항목')]),
              ],
              variant: SeedButtonVariant.neutralWeak,
              onOpenChange: (open, reason) {
                // React omits details on focus-out, so the last explicit
                // reason stays visible after Tab leaves the menu.
                if (reason == SeedOverlayDismissReason.focusOut) return;
                setState(
                  () => _lastReason = switch (reason) {
                    SeedOverlayDismissReason.outside => 'interactOutside',
                    SeedOverlayDismissReason.escapeKey => 'escapeKeyDown',
                    _ => reason.name,
                  },
                );
              },
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                '마지막: $_lastReason',
                style: context.seedTypography.t3Regular.copyWith(
                  color: context.seedColor.fg.neutralMuted,
                ),
              ),
            ),
          ],
        ),
      ),
      _menuSection(
        'Menu → BottomSheet',
        _menuButton('메뉴에서 시트 열기', [
          SeedMenuGroupData(
            items: [
              const SeedMenuItemData(label: '추가', prefixIcon: Icon(Icons.add)),
              SeedMenuItemData(
                label: 'BottomSheet 열기',
                prefixIcon: const Icon(Icons.ios_share),
                onTap: () => WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _openSheet(context);
                }),
              ),
            ],
          ),
        ], fullWidth: true),
      ),
      _menuSection(
        'Menu in BottomSheet',
        _button(
          'BottomSheet 열기',
          () => _openSheet(context, showMenu: true),
          variant: SeedButtonVariant.brandSolid,
        ),
      ),
      _menuSection(
        'Menu in AlertDialog',
        _button(
          'AlertDialog 열기',
          _openDialogWithMenu,
          variant: SeedButtonVariant.brandSolid,
        ),
      ),
    ], padding: const EdgeInsets.fromLTRB(16, 4, 16, 16)),
  );
}

class _HelpBubbleDemoPage extends StatefulWidget {
  const _HelpBubbleDemoPage();

  @override
  State<_HelpBubbleDemoPage> createState() => _HelpBubbleDemoPageState();
}

class _HelpBubbleDemoPageState extends State<_HelpBubbleDemoPage> {
  double triggerWidth = 40;
  static const _longDescription =
      '당근은 동네 이웃과 따뜻한 거래를 나누는 공간이에요. 중고 거래부터 동네 가게, 알바, 부동산까지 '
      '우리 동네의 다양한 소식을 만나보세요. 이 도움말은 컨텐츠가 길 때 말풍선이 세로로 얼마나 '
      '늘어나는지 확인하기 위한 예시예요. 가로 너비는 size 미들웨어가 제한하지만, '
      '세로 넘침은 flip과 shift가 처리합니다.';
  static const _portalDescription = '말풍선을 포털로 렌더링하며 화면 너비를 넘지 않도록 조정합니다.';

  Widget _helpButton(
    String label, {
    String? title,
    String? description,
    SeedButtonVariant variant = SeedButtonVariant.brandSolid,
    SeedOverlaySide side = SeedOverlaySide.top,
    SeedOverlayAlign align = SeedOverlayAlign.center,
    bool flip = true,
    List<SeedOverlaySide>? flipFallbackSides,
    bool showCloseButton = false,
    bool dismissOutside = true,
    bool fullWidth = false,
  }) => SeedHelpBubbleTrigger(
    title: title ?? label,
    description: description,
    side: side,
    align: align,
    flip: flip,
    flipFallbackSides: flipFallbackSides,
    showCloseButton: showCloseButton,
    closeOnInteractOutside: dismissOutside,
    triggerBuilder: (context, open, toggle) => SeedButton(
      label: label,
      onPressed: toggle,
      variant: variant,
      isFullWidth: fullWidth,
    ),
  );

  void _showSheet() {
    final sheet = Builder(
      builder: (ctx) => SeedBottomSheet(
        title: 'BottomSheet',
        showHandle: true,
        content: const Text(
          '왼쪽 말풍선은 Escape나 바깥 탭 한 번에 말풍선만 닫히고 시트는 남아 있어야 해요. '
          '오른쪽 말풍선은 바깥 탭으로 닫히지 않으니, 열어둔 채 시트 닫기를 누르면 시트와 함께 닫혀야 해요.',
        ),
        // React BottomSheetHelpBubble uses an HStack with space-between.
        // Its three actions share one row and distribute the free width.
        footer: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _helpButton(
              '기본',
              title: 'sheet 위의 help bubble',
              description: '시트 스크림 위로 올라와야 해요.',
              align: SeedOverlayAlign.start,
              variant: SeedButtonVariant.neutralWeak,
            ),
            _helpButton(
              '바깥 탭 무시',
              title: 'closeOnInteractOutside=false',
              description: '시트를 닫으면 함께 닫혀야 해요.',
              dismissOutside: false,
              variant: SeedButtonVariant.neutralWeak,
            ),
            _button('시트 닫기', () => Navigator.pop(ctx)),
          ],
        ),
      ),
    );
    // Drawer focuses its surface on open and on blank clicks. The registry
    // renders footer actions before the header's close button in Tab order.
    showSeedBottomSheet<void>(
      context: context,
      child: FocusTraversalGroup(
        policy: WidgetOrderTraversalPolicy(),
        child: Focus(
          autofocus: true,
          skipTraversal: true,
          includeSemantics: false,
          child: Builder(
            builder: (context) => GestureDetector(
              excludeFromSemantics: true,
              onTap: Focus.of(context).requestFocus,
              child: sheet,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _demoScroll(
    [
      Center(
        child: _button(
          'BottomSheet 안에서 테스트',
          _showSheet,
          variant: SeedButtonVariant.brandSolid,
        ),
      ),
      for (final demo
          in <
            ({
              String label,
              SeedOverlaySide side,
              SeedOverlayAlign align,
              bool flip,
              bool close,
              String? description,
            })
          >[
            (
              label: 'Flip 테스트',
              side: SeedOverlaySide.top,
              align: SeedOverlayAlign.center,
              flip: true,
              close: false,
              description: null,
            ),
            (
              label: 'Flip off 테스트',
              side: SeedOverlaySide.top,
              align: SeedOverlayAlign.center,
              flip: false,
              close: false,
              description: null,
            ),
            (
              label: 'Slide 테스트',
              side: SeedOverlaySide.top,
              align: SeedOverlayAlign.center,
              flip: true,
              close: false,
              description: '어흥어흥어흥어흥 야옹야옹야옹야옹야옹야옹',
            ),
            (
              label: 'Close Button 테스트',
              side: SeedOverlaySide.top,
              align: SeedOverlayAlign.center,
              flip: true,
              close: true,
              description: '어흥어흥어흥어흥 야옹야옹야옹야옹야옹야옹',
            ),
            (
              label: 'Placement=bottom 테스트',
              side: SeedOverlaySide.bottom,
              align: SeedOverlayAlign.center,
              flip: true,
              close: false,
              description: null,
            ),
            (
              label: 'Placement=right 테스트',
              side: SeedOverlaySide.right,
              align: SeedOverlayAlign.center,
              flip: true,
              close: false,
              description: '어흥어흥어흥어흥 야옹야옹야옹야옹야옹야옹',
            ),
            (
              label: 'Placement=left 테스트',
              side: SeedOverlaySide.left,
              align: SeedOverlayAlign.center,
              flip: true,
              close: false,
              description: '어흥어흥어흥어흥 야옹야옹야옹야옹야옹야옹',
            ),
            (
              label: 'Placement=right-start 테스트',
              side: SeedOverlaySide.right,
              align: SeedOverlayAlign.start,
              flip: true,
              close: false,
              description: null,
            ),
            (
              label: 'Placement=left-end 테스트',
              side: SeedOverlaySide.left,
              align: SeedOverlayAlign.end,
              flip: true,
              close: false,
              description: null,
            ),
          ])
        Padding(
          padding: EdgeInsets.only(top: MediaQuery.sizeOf(context).height * .2),
          child: Align(
            alignment:
                demo.label == 'Slide 테스트' || demo.side == SeedOverlaySide.left
                ? Alignment.centerRight
                : demo.side == SeedOverlaySide.right
                ? Alignment.centerLeft
                : Alignment.center,
            child: _helpButton(
              demo.label,
              description: demo.description,
              side: demo.side,
              align: demo.align,
              flip: demo.flip,
              showCloseButton: demo.close,
            ),
          ),
        ),
      // The width-control VStack also starts after a 20vh interval in React.
      SizedBox(height: MediaQuery.sizeOf(context).height * .2),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _section(
              'Trigger 너비: ${triggerWidth.round()}%',
              SeedSlider(
                semanticsLabel: 'Trigger 너비',
                semanticsValueFormatter: (value, _) => '${value.round()}%',
                min: 20,
                max: 100,
                step: 1,
                values: [triggerWidth],
                onValuesChange: (next) =>
                    setState(() => triggerWidth = next.single),
              ),
            ),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: triggerWidth / 100,
              child: _helpButton(
                '너비 ${triggerWidth.round()}%',
                title: 'Width 조절 테스트',
                side: SeedOverlaySide.right,
                flipFallbackSides: const [
                  SeedOverlaySide.right,
                  SeedOverlaySide.left,
                  SeedOverlaySide.top,
                  SeedOverlaySide.bottom,
                ],
                dismissOutside: false,
                fullWidth: true,
                description:
                    'trigger를 넓혀 좌우 공간이 없어지면 top/bottom으로 폴백돼요. '
                    '말풍선을 열어둔 채 슬라이더를 움직여 보세요.',
              ),
            ),
          ],
        ),
      ),
      for (final side in [SeedOverlaySide.top, SeedOverlaySide.bottom])
        Padding(
          padding: EdgeInsets.only(top: MediaQuery.sizeOf(context).height * .2),
          child: Center(
            child: _helpButton(
              '긴 컨텐츠 ${side.name} 테스트',
              title: '긴 컨텐츠 (placement=${side.name})',
              side: side,
              description: _longDescription,
            ),
          ),
        ),
      for (final side in SeedOverlaySide.values)
        Padding(
          padding: EdgeInsets.only(top: MediaQuery.sizeOf(context).height * .2),
          child: Align(
            alignment: side == SeedOverlaySide.left
                ? Alignment.centerRight
                : side == SeedOverlaySide.right
                ? Alignment.centerLeft
                : Alignment.center,
            child: _helpButton(
              'Portal (${side.name})',
              title: 'Portal placement=${side.name}',
              side: side,
              description: _portalDescription,
            ),
          ),
        ),
      Padding(
        padding: EdgeInsets.only(top: MediaQuery.sizeOf(context).height * .2),
        child: Center(
          child: SeedHelpBubbleTooltip(
            title: 'Hover 트리거 테스트',
            description: '포인터를 올리거나 키보드로 포커스해보세요.',
            maxWidth: 200,
            child: _button(
              'Hover 트리거 테스트',
              () {},
              variant: SeedButtonVariant.brandSolid,
            ),
          ),
        ),
      ),
      Padding(
        padding: EdgeInsets.only(top: MediaQuery.sizeOf(context).height * .2),
        child: Center(
          child: SeedHelpBubbleTooltip(
            title: 'Portal 트리거 테스트',
            description: '포털로 body에 렌더되는 변종이에요.',
            maxWidth: 200,
            child: _button(
              'Portal 트리거 테스트',
              () {},
              variant: SeedButtonVariant.brandSolid,
            ),
          ),
        ),
      ),
    ],
    padding: EdgeInsets.only(
      top: 24,
      // React ends the HelpBubble activity with a 100vh spacer.
      bottom: MediaQuery.sizeOf(context).height,
    ),
  );
}

class _PopoverDemoPage extends StatefulWidget {
  const _PopoverDemoPage();

  @override
  State<_PopoverDemoPage> createState() => _PopoverDemoPageState();
}

Widget _popoverScroll(BuildContext context, List<Widget> sections) =>
    SpaDemoScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.sizeOf(context).height * 0.4,
      ),
      sections: sections,
    );

Widget _popoverGroup(BuildContext context, String title) => Container(
  margin: const EdgeInsets.only(top: 40),
  padding: const EdgeInsets.only(top: 24),
  decoration: BoxDecoration(
    border: Border(
      top: BorderSide(color: context.seedColor.stroke.neutralMuted),
    ),
  ),
  child: Semantics(
    headingLevel: 2,
    child: Text(
      title,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.bold,
        color: context.seedColor.fg.brand,
      ),
    ),
  ),
);

Widget _popoverSection(String title, Widget child, {String? hint}) => Builder(
  builder: (context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        if (hint != null) ...[
          const SizedBox(height: 4),
          Text(
            hint,
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: context.seedColor.fg.neutralSubtle,
            ),
          ),
        ],
        const SizedBox(height: 12),
        // The official Row centers its triggers.
        Center(child: child),
      ],
    ),
  ),
);

class _PopoverDemoPageState extends State<_PopoverDemoPage> {
  static const placements = [
    'top',
    'top-start',
    'top-end',
    'bottom',
    'bottom-start',
    'bottom-end',
    'left',
    'left-start',
    'left-end',
    'right',
    'right-start',
    'right-end',
  ];
  String placement = 'bottom';
  bool flip = true;
  bool slide = true;
  bool outerOpen = false;
  final List<String> eventLog = [];

  // The ListView can dispose the trigger while the activity is still mounted.
  final _keepMemo = TextEditingController();

  @override
  void dispose() {
    _keepMemo.dispose();
    super.dispose();
  }

  SeedOverlaySide _side(String value) => switch (value.split('-').first) {
    'top' => SeedOverlaySide.top,
    'left' => SeedOverlaySide.left,
    'right' => SeedOverlaySide.right,
    _ => SeedOverlaySide.bottom,
  };

  SeedOverlayAlign _align(String value) =>
      switch (value.split('-').length == 1 ? '' : value.split('-')[1]) {
        'start' => SeedOverlayAlign.start,
        'end' => SeedOverlayAlign.end,
        _ => SeedOverlayAlign.center,
      };

  // The demo displays React PopoverOpenChangeDetails reasons, rather than the
  // names of Flutter's internal dismissal enum.
  String _reactDismissReason(SeedOverlayDismissReason? reason) =>
      switch (reason) {
        null => '-',
        SeedOverlayDismissReason.escapeKey => 'escapeKeyDown',
        SeedOverlayDismissReason.outside => 'interactOutside',
        SeedOverlayDismissReason.parentClosed => 'cascadeDismiss',
        _ => reason.name,
      };

  void _record(String scope, bool open, SeedOverlayDismissReason? reason) {
    if (!mounted) return;
    setState(() {
      eventLog.insert(
        0,
        '$scope ${open ? "open" : "close"} · ${_reactDismissReason(reason)}',
      );
      if (eventLog.length > 8) eventLog.removeLast();
    });
  }

  Widget _placementDemo(BuildContext context, BoxConstraints constraints) {
    final typography = context.seedTypography;
    double labelWidth(String text, TextStyle style) => TextPainter.computeWidth(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );

    const gap = SeedDimension.x2;
    final choiceWidth =
        labelWidth('bottom-start', typography.t3Bold) +
        SeedButtonSize.xsmall.padding.horizontal;
    final columns = ((constraints.maxWidth + gap) / (choiceWidth + gap))
        .floor()
        .clamp(1, 3);
    final label = 'placement=$placement';
    final side = _side(placement);
    final horizontal =
        side == SeedOverlaySide.left || side == SeedOverlaySide.right;
    // The centered trigger leaves the same space on both sides. If neither
    // can fit the confirmation button, let the card flip above/below instead.
    double buttonWidth(String text) =>
        labelWidth(text, typography.t4Bold) +
        SeedButtonSize.medium.padding.horizontal;
    final screenWidth =
        MediaQuery.sizeOf(context).width -
        MediaQuery.paddingOf(context).horizontal;
    final sideRoom = (screenWidth - buttonWidth(label)) / 2 - 16 - 8;
    final useVertical = horizontal && sideRoom < buttonWidth('확인') + gap;
    return _column([
      // A top placement can overlap the choices. Keep Tab in row order
      // instead of sorting them together with the floating card's action.
      FocusTraversalGroup(
        policy: WidgetOrderTraversalPolicy(),
        child: _column([
          for (var row = 0; row < placements.length; row += columns)
            Row(
              spacing: gap,
              children: [
                for (final value in placements.skip(row).take(columns))
                  Expanded(
                    child: _button(
                      value,
                      () => setState(() => placement = value),
                      size: SeedButtonSize.xsmall,
                      variant: placement == value
                          ? SeedButtonVariant.neutralSolid
                          : SeedButtonVariant.neutralWeak,
                    ),
                  ),
              ],
            ),
        ], gap: gap),
      ),
      Center(
        child: _popoverButton(
          label,
          triggerKey: const ValueKey('popover-placement-demo'),
          title: placement,
          placement: useVertical ? 'bottom' : placement,
          showCloseButton: false,
          closeOnInteractOutside: false,
          bodyText: '요청 placement: $placement',
        ),
      ),
    ], gap: gap);
  }

  Widget _popoverButton(
    String label, {
    Key? triggerKey,
    String? title,
    String? description,
    String? bodyText,
    String placement = 'bottom',
    bool flip = true,
    bool slide = true,
    bool lazyMount = true,
    bool unmountOnExit = false,
    bool closeOnInteractOutside = true,
    bool showCloseButton = true,
    bool? open,
    SeedOverlayOpenChanged? onOpenChange,
    String footerLabel = '확인',
    VoidCallback? onFooterPressed,
    String? semanticsLabel,
    double maxWidth = 480,
    double? fixedWidth,
    double maxHeight = 600,
    double? bodyMaxHeight,
    WidgetBuilder? customBody,
    bool fullWidth = false,
  }) => SeedPopoverTrigger(
    key: triggerKey ?? ValueKey('popover-$label'),
    open: open,
    onOpenChange: onOpenChange,
    side: _side(placement),
    align: _align(placement),
    flip: flip,
    slide: slide,
    lazyMount: lazyMount,
    unmountOnExit: unmountOnExit,
    closeOnInteractOutside: closeOnInteractOutside,
    maxWidth: maxWidth,
    maxHeight: maxHeight,
    triggerBuilder: (ctx, isOpen, toggle) => SizedBox(
      width: fullWidth ? double.infinity : null,
      child: _button(label, toggle, variant: SeedButtonVariant.neutralSolid),
    ),
    builder: (overlayContext) => SeedPopover(
      // An explicit empty title means the React sample omits the title slot.
      // Supplying Text('') would still reserve an empty header row in Flutter.
      titleText: title == '' ? null : title ?? label,
      semanticsLabel: semanticsLabel,
      descriptionText: description,
      showCloseButton: showCloseButton,
      bodyMaxHeight: bodyMaxHeight,
      maxWidth: fixedWidth ?? maxWidth,
      maxHeight: maxHeight,
      // In the width=400px example React specifies the content width, not
      // merely its max-width. The parent overlay still clips to available space.
      minWidth: fixedWidth ?? (maxWidth < 320 ? maxWidth : 320),
      body:
          customBody?.call(overlayContext) ??
          Text(bodyText ?? 'Header / Body / Footer 구조를 가진 기본 Popover입니다.'),
      // The short actions fit the minimum card width. Give auto sizing
      // a finite footer width while letting wider bodies stretch the slot.
      footer: SizedBox(
        width: 320 - 2 * SeedDimension.x6,
        child: Align(
          alignment: Alignment.centerRight,
          child: _button(
            footerLabel,
            onFooterPressed ??
                () =>
                    SeedOverlayScope.maybeOf(overlayContext)
                        ?.close(SeedOverlayDismissReason.action),
          ),
        ),
      ),
    ),
  );

  void _openLayerSheet() {
    showSeedBottomSheet<void>(
      context: context,
      child: Builder(
        builder: (ctx) => SeedBottomSheet(
          title: 'BottomSheet',
          showHandle: true,
          content: const Text('시트 안에서 popover를 열어보세요.'),
          footer: _popoverButton(
            'popover 열기',
            title: 'sheet 위의 popover',
            placement: 'top',
            bodyText: '시트 스크림 위로 올라와야 합니다.',
            fullWidth: true,
          ),
        ),
      ),
    );
  }

  void _openLayerDialog() {
    showSeedDialog<void>(
      context: context,
      barrierDismissible: false,
      child: Builder(
        builder: (ctx) => SeedDialog(
          title: 'Dialog',
          content: const Text('다이얼로그 안에서 popover를 열어보세요.'),
          footer: _popoverButton(
            'popover 열기',
            title: 'dialog 위의 popover',
            fullWidth: true,
            bodyText: 'Escape 한 번에 popover만 닫히고 dialog는 남아 있어야 합니다.',
          ),
        ),
      ),
    );
  }

  Widget _nestedPopovers() => SeedPopoverTrigger(
    lazyMount: true,
    open: outerOpen,
    onOpenChange: (next, reason) {
      setState(() => outerOpen = next);
      _record('outer', next, reason);
    },
    triggerBuilder: (ctx, isOpen, toggle) => _button('바깥 popover', toggle),
    builder: (ctx) => SeedPopover(
      titleText: '바깥 레이어',
      descriptionText: '여기서 안쪽 popover를 열 수 있어요',
      showCloseButton: true,
      body: const Text('Escape / 바깥 클릭 / 닫기 버튼으로 각각 닫아보세요.'),
      footer: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: _popoverButton(
          '안쪽 popover',
          title: '안쪽 레이어',
          placement: 'bottom-end',
          onOpenChange: (next, reason) => _record('nested', next, reason),
          bodyText:
              '아래 버튼으로 부모 레이어를 먼저 닫으면, 남아 있던 이 popover가 cascadeDismiss로 닫힙니다.',
          footerLabel: '바깥 popover 닫기',
          onFooterPressed: () {
            setState(() => outerOpen = false);
            _record('outer', false, null);
          },
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => _overlayDemoScaffold(
    backgroundColor: context.seedColor.bg.layerDefault,
    appBar: SeedTopNavigation(
      title: spaHasEmptyAppBarLeft(context)
          ? spaRootTitle(context, 'Popover')
          : null,
      titleText: spaHasEmptyAppBarLeft(context) ? null : 'Popover',
      actions: [
        SeedPopoverTrigger(
          lazyMount: true,
          align: SeedOverlayAlign.end,
          triggerBuilder: (ctx, open, toggle) => SeedTopNavigationIconButton(
            semanticsLabel: '도움말',
            icon: const Icon(Icons.help_outline),
            onPressed: toggle,
          ),
          builder: (ctx) => SeedPopover(
            titleText: 'AppBar 트리거',
            showCloseButton: true,
            body: const Text(
              '상단 safe-area 바로 아래에서 열립니다. 노치가 있는 기기에서 잘리지 않는지 확인하세요.',
            ),
            footer: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: _button(
                '확인',
                () =>
                    SeedOverlayScope.maybeOf(ctx)
                        ?.close(SeedOverlayDismissReason.action),
              ),
            ),
          ),
        ),
        SeedTopNavigationIconButton(
          semanticsLabel: 'Home',
          icon: const Icon(Icons.home_outlined),
          onPressed: () => Navigator.of(context).pushNamed('/'),
        ),
      ],
    ),
    body: _popoverScroll(context, [
      _column([
        _popoverGroup(context, '기본'),
        _popoverSection(
          hint: 'title, description, 닫기 버튼이 모두 있는 기본 구성입니다.',
          'Header / Body / Footer',
          Center(
            child: _popoverButton(
              '기본',
              title: '제목',
              description: '설명을 작성할 수 있어요',
            ),
          ),
        ),
      ], gap: 0),
      _popoverSection(
        hint: 'title이 없으면 aria-labelledby를 붙이지 않고 aria-label을 이름으로 씁니다. description만 있으면 aria-describedby만 연결됩니다.',
        '헤더 구성과 접근 가능한 이름',
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            _popoverButton(
              '닫기 버튼 없음',
              title: 'showCloseButton=false',
              showCloseButton: false,
              bodyText: 'Escape 키, 바깥 클릭, 확인 버튼으로 닫을 수 있습니다.',
            ),
            _popoverButton(
              '설명만',
              title: '',
              semanticsLabel: '설명 전용',
              description: '이 popover는 title이 없습니다.',
              bodyText: 'aria-describedby만 Description을 가리켜야 합니다.',
            ),
            _popoverButton(
              '헤더 없음',
              title: '',
              semanticsLabel: '필터',
              showCloseButton: false,
              bodyText: 'Header 슬롯 자체가 렌더되지 않습니다.',
              footerLabel: '적용',
            ),
          ],
        ),
      ),
      _popoverGroup(context, '배치'),
      _popoverSection(
        hint: '열어둔 채로 placement를 바꿔보세요. 공간이 좁으면 요청한 방향과 다르게 열릴 수 있어요.',
        'placement 12종',
        LayoutBuilder(builder: _placementDemo),
      ),
      _popoverSection(
        hint: 'popover를 열어둔 채 값을 바꾸면 재배치가 실시간으로 보입니다.',
        'positioning 옵션',
        _column([
          SeedSwitch(
            label: 'flip',
            checked: flip,
            onCheckedChange: (v) => setState(() => flip = v),
          ),
          SeedSwitch(
            label: 'slide',
            checked: slide,
            onCheckedChange: (v) => setState(() => slide = v),
          ),
          // React wraps the trigger in a centered flex Row.
          Center(
            child: _popoverButton(
              '옵션 적용 popover',
              title: 'positioning',
              placement: 'top',
              flip: flip,
              slide: slide,
              closeOnInteractOutside: false,
              bodyText: 'flip $flip / slide $slide',
            ),
          ),
        ]),
      ),
      _popoverGroup(context, '콘텐츠'),
      _popoverSection(
        hint: 'Body가 max-height를 넘으면 스크롤되고, 스크롤 시 상단 divider와 하단 scroll fog가 나타납니다.',
        '긴 콘텐츠 스크롤',
        _popoverButton(
          '약관 동의',
          title: '약관 동의',
          footerLabel: '동의',
          description: '아래 내용을 확인해주세요',
          customBody: (ctx) => _column([
            for (var i = 1; i <= 24; i++)
              Text('$i. 본문이 길어지면 Body만 스크롤되고 Header / Footer는 고정됩니다.'),
          ], gap: 0),
        ),
      ),
      _popoverSection(
        hint: 'Content는 width / maxWidth를, Body는 maxHeight / paddingX를 받습니다.',
        '크기 style props',
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            _popoverButton(
              'width 고정',
              title: 'width=400px',
              fixedWidth: 400,
              bodyText: '콘텐츠 길이와 무관하게 너비가 고정됩니다.',
            ),
            _popoverButton(
              'Body 높이 제한',
              title: 'maxHeight=120px',
              maxWidth: 360,
              // React's maxHeight belongs to PopoverBody; the header and
              // footer remain outside that cap.
              bodyMaxHeight: 120,
              customBody: (ctx) => _column([
                for (var i = 1; i <= 12; i++)
                  Text('$i. 좌우 padding과 최대 높이를 직접 지정한 Body입니다.'),
              ], gap: 0),
            ),
          ],
        ),
      ),
      _popoverGroup(context, '상태'),
      _popoverSection(
        hint: 'trigger / closeButton / escapeKeyDown / interactOutside / focusOut을 확인해보세요. Tab으로 바깥으로 이동하면 focusOut이 기록됩니다. cascadeDismiss는 안쪽 popover를 열어둔 채 아래 버튼으로 바깥을 직접 닫아야 나옵니다.',
        'onOpenChange reason + 중첩 dismiss',
        _column([
          // React wraps the trigger in a centered flex Row.
          Center(child: _nestedPopovers()),
          // React log box: bg.neutralWeak, 12px monospace entries and a
          // 13px fg.neutralSubtle placeholder (hintStyle).
          Container(
            constraints: const BoxConstraints(minHeight: 120),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.seedColor.bg.neutralWeak,
              borderRadius: BorderRadius.circular(8),
            ),
            child: _column(
              eventLog.isEmpty
                  ? [
                      Text(
                        '아직 이벤트가 없습니다.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: context.seedColor.fg.neutralSubtle,
                        ),
                      ),
                    ]
                  : [
                      for (final entry in eventLog)
                        Text(
                          entry,
                          style: const TextStyle(
                            fontSize: 12,
                            fontFamily: 'monospace',
                          ),
                        ),
                    ],
              gap: 4,
            ),
          ),
        ]),
      ),
      _popoverSection(
        hint: '바깥을 눌러도 닫히지 않습니다. Escape와 닫기 버튼은 그대로 동작합니다.',
        'closeOnInteractOutside=false',
        _popoverButton(
          '바깥 클릭 무시',
          title: 'closeOnInteractOutside=false',
          closeOnInteractOutside: false,
          bodyText: '바깥 아무 데나 눌러보세요.',
        ),
      ),
      _popoverSection(
        hint: '입력값을 적고 닫았다 다시 열어보세요. 기본값은 content를 남겨 입력과 스크롤 위치를 유지하고, unmountOnExit은 닫을 때 버립니다.',
        'lazyMount / unmountOnExit',
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            _popoverButton(
              '기본 (유지)',
              title: '상태 유지',
              maxWidth: 320,
              customBody: (ctx) => SeedTextField(
                controller: _keepMemo,
                label: '메모',
                placeholder: '적고 닫아보세요',
              ),
            ),
            _popoverButton(
              'unmountOnExit',
              unmountOnExit: true,
              title: '상태 초기화',
              maxWidth: 320,
              customBody: (ctx) =>
                  const SeedTextField(label: '메모', placeholder: '닫으면 사라집니다'),
            ),
            _popoverButton(
              'lazyMount=false',
              lazyMount: false,
              title: '선마운트',
              bodyText: '열기 전에도 content가 DOM에 있습니다.',
            ),
          ],
        ),
      ),
      _popoverGroup(context, '레이어'),
      _popoverSection(
        hint: 'BottomSheet / Dialog 안에서 열고, 스크림 위로 올라오는지와 닫을 때 focus가 어디로 돌아가는지 확인하세요.',
        '다른 레이어 위의 popover',
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            _button('BottomSheet 안에서', _openLayerSheet),
            _button('Dialog 안에서', _openLayerDialog),
          ],
        ),
      ),
      _popoverGroup(context, '포커스'),
      _popoverSection(
        hint: 'trigger 앞뒤에 focusable을 둬서 Tab / Shift+Tab 순회와 닫은 뒤 focus 복귀를 관찰합니다.',
        'focus 경계',
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            _button('이전 버튼', () {}),
            _popoverButton(
              '가운데 trigger',
              title: '경계 테스트',
              bodyText: 'Tab / Shift+Tab이 dialog 안에서 어떻게 도는지 봅니다.',
            ),
            _button('다음 버튼', () {}),
          ],
        ),
      ),
    ]),
  );
}

bool get _nativeMobile =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

Widget _sheetInput(Widget child, {bool includeWeb = false}) {
  if (!_nativeMobile && !(kIsWeb && includeWeb)) return child;
  return Actions(
    actions: {EditableTextTapOutsideIntent: _SheetTapOutsideAction()},
    child: child,
  );
}

// Observe the focused editor's outside touch without competing with controls
// or scrolling. EditableText supplies the node even for uncontrolled fields.
class _SheetTapOutsideAction extends Action<EditableTextTapOutsideIntent> {
  @override
  Object? invoke(EditableTextTapOutsideIntent intent) {
    final down = intent.pointerDownEvent;
    if (down.kind != PointerDeviceKind.touch) {
      return callingAction?.invoke(intent);
    }
    final focus = intent.focusNode;
    if (!focus.hasPrimaryFocus) return null;
    // A semantics tap supplies only a synthetic down with no pointer ID.
    // It is already a completed action and will never send an up event.
    if (down.pointer == 0) {
      focus.unfocus();
      return null;
    }
    final slop = computeHitSlop(
      down.kind,
      MediaQuery.gestureSettingsOf(focus.context!),
    );
    final router = GestureBinding.instance.pointerRouter;

    // Stop tracking at the first excursion, even if a drag returns to start.
    void track(PointerEvent event) {
      final moved = (event.position - down.position).distance > slop;
      if (!moved && event is! PointerCancelEvent && event is! PointerUpEvent) {
        return;
      }
      router.removeRoute(down.pointer, track);
      if (!moved && event is PointerUpEvent && focus.hasPrimaryFocus) {
        focus.unfocus();
      }
    }

    router.addRoute(down.pointer, track);
    return null;
  }
}

void _revealPlaygroundInput(GlobalKey sheetKey) {
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null || !focused.mounted) return;
  final sheet = focused.findAncestorWidgetOfExactType<SeedBottomSheet>();
  if (sheet?.key == sheetKey) {
    Scrollable.ensureVisible(focused, alignment: .5);
  }
}

/// Measures the live sheet after layout, including changes caused by the IME.
class _SheetMetrics extends StatefulWidget {
  const _SheetMetrics({
    super.key,
    required this.sheetKey,
    required this.footerKey,
    required this.keyboardInset,
    required this.onMeasure,
  });
  final void Function(double height, double bodyHeight) onMeasure;
  final GlobalKey sheetKey;
  final GlobalKey? footerKey;
  final double keyboardInset;
  @override
  State<_SheetMetrics> createState() => _SheetMetricsState();
}

class _SheetMetricsState extends State<_SheetMetrics>
    with WidgetsBindingObserver {
  Rect? bounds;
  bool pending = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeMetrics() => measure();
  void measure() {
    if (pending) return;
    pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      pending = false;
      if (!mounted) return;
      _readBounds(notifyLayout: true);
    });
  }

  @override
  void didUpdateWidget(_SheetMetrics oldWidget) {
    super.didUpdateWidget(oldWidget);
    measure();
  }

  // Snap positions arrive after layout. Only refresh the readout here so
  // dragging never triggers the keyboard's focused-input reveal.
  void refreshPosition() {
    if (!pending) _readBounds(notifyLayout: false);
  }

  void _readBounds({required bool notifyLayout}) {
    final box = widget.sheetKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    if (notifyLayout) {
      final body = Scrollable.of(context).position;
      var fittedHeight = rect.height;
      final footer = widget.footerKey?.currentContext;
      if (footer != null) {
        // The footer viewport includes its padding. Its bottom excludes any
        // blank space in an expanded sheet after the content reflows.
        final viewport =
            Scrollable.of(footer).context.findRenderObject() as RenderBox;
        fittedHeight =
            viewport.localToGlobal(Offset.zero, ancestor: box).dy +
            viewport.size.height +
            body.maxScrollExtent +
            MediaQuery.paddingOf(context).bottom;
      }
      widget.onMeasure(fittedHeight, body.viewportDimension);
    }
    if (rect == bounds) return;
    // The new readout can wrap and change the body extent.
    if (notifyLayout) measure();
    setState(() => bounds = rect);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rect = bounds;
    if (rect == null) {
      measure();
      return const Text('sheet metrics: measuring');
    }
    final visibleBottom =
        MediaQuery.sizeOf(context).height - widget.keyboardInset;
    final contact = widget.keyboardInset == 0
        ? '(keyboard down)'
        : (rect.bottom - visibleBottom).abs() <= 1
        ? 'ok'
        : '⚠ NOT ON KEYBOARD';
    return _column(gap: 0, [
      Text(
        'sheet top ${rect.top.round()}px · bottom ${rect.bottom.round()}px · height ${rect.height.round()}px',
      ),
      Text('top ${rect.top < 0 ? "⚠ CLIPPED" : "ok"} · bottom $contact'),
    ]);
  }
}

/// React's inactive overlay presence mapped to the containing Navigator route.
class _RoutePresence extends StatefulWidget {
  const _RoutePresence({
    required this.keepMounted,
    required this.onDim,
    this.dialog = false,
    required this.child,
    this.onUnmount,
  });
  final bool keepMounted;
  final ValueChanged<double> onDim;
  final bool dialog;
  final Widget child;
  final VoidCallback? onUnmount;
  @override
  State<_RoutePresence> createState() => _RoutePresenceState();
}

class _RoutePresenceState extends State<_RoutePresence> {
  bool? wasActive;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    // A closing route already has its own exit transition.
    final active = route == null || route.isCurrent || !route.isActive;
    final returning = wasActive == false && active && !widget.keepMounted;
    if (wasActive != active) {
      wasActive = active;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || wasActive != active) return;
        widget.onDim(active ? 1 : 0);
        if (!active && !widget.keepMounted && route.isActive) {
          widget.onUnmount?.call();
        }
      });
    }
    if (!active && !widget.keepMounted) return const SizedBox.shrink();
    // Keep a stable subtree when the switch changes on the active screen.
    return IgnorePointer(
      ignoring: !active,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: returning ? 0 : 1, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : widget.dialog
            ? SeedDuration.d4
            : SeedDuration.d6,
        builder: (_, progress, child) {
          final remaining = 1 - SeedCurves.enterExpressive.transform(progress);
          return widget.dialog
              ? Opacity(
                  opacity: progress,
                  child: Transform.scale(
                    scale: 1 + .3 * remaining,
                    child: child,
                  ),
                )
              : FractionalTranslation(
                  translation: Offset(0, remaining),
                  child: child,
                );
        },
        child: widget.child,
      ),
    );
  }
}
