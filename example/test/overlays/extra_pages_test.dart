// Official ActivityCategorySheet at the root of the history:
// Stackflow pop() cannot pop the only history activity, so the sheet remains.
// Pushed CategorySheet from Form still sends its result and closes normally.
import 'dart:async';
import 'dart:ui' show SemanticsRole;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/extra_pages.dart';
import 'package:seed_design_example/stackflow_spa/spa_history.dart';
import 'package:seed_design_example/stackflow_spa/spa_types.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

Future<void> _route(
  WidgetTester tester,
  String route, {
  Object? arguments,
}) async {
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  tester
      .state<NavigatorState>(find.byType(Navigator).first)
      .pushNamed(route, arguments: arguments);
  await tester.pumpAndSettle();
}

Future<void> _direct(WidgetTester tester, String route) async {
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  final done = Completer<void>();
  tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(
      MethodCall('pushRouteInformation', {'location': route, 'state': null}),
    ),
    (_) => done.complete(),
  );
  await tester.pump();
  await done.future;
  await tester.pumpAndSettle();
}

// Official sources: ActivityDemoHome.tsx:69-112,159-339,
// ActivityDemoArticleDetail.tsx:81-169, ActivityCategorySheet.tsx:72-106,
// ActivityDialog.tsx:53-92 and the CSS tabs.css:152-165.
Future<void> _openDemo(
  WidgetTester tester,
  String route, {
  double width = 390,
  double height = 844,
  Object? arguments,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  tester
      .state<NavigatorState>(find.byType(Navigator).first)
      .pushNamed(route, arguments: arguments);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<NavigatorState> _openScreenRoutes(
  WidgetTester tester,
  String path,
  double width,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, width == 390 ? 844 : 800);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  final nav = tester.state<NavigatorState>(find.byType(Navigator));
  nav.pushNamed(path);
  await tester.pumpAndSettle();
  return nav;
}

Finder _innerSearchField() => find.byWidgetPredicate((w) {
  if (w is! Container) return false;
  return w.constraints?.maxHeight == 40 &&
      w.padding == const EdgeInsets.symmetric(horizontal: 12) &&
      w.decoration is BoxDecoration;
});

// Source: ActivityAppScreenIntersectionObserver.tsx:56-89 and
// seed-design/ui/app-bar.tsx:99-130. AppBarCloseButton is rendered only
// for an activity with isRoot=true; the notification icon always remains.
Future<NavigatorState> _startAt(WidgetTester tester, double width) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  return tester.state<NavigatorState>(find.byType(Navigator).first);
}

Future<void> _openAsBrowserRoot(WidgetTester tester, String path) async {
  final done = Completer<void>();
  tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    SystemChannels.navigation.codec.encodeMethodCall(
      MethodCall('pushRouteInformation', {'location': path, 'state': null}),
    ),
    (_) => done.complete(),
  );
  await tester.pump();
  await done.future;
  await tester.pumpAndSettle();
}

SeedTopNavigation _appBar(WidgetTester tester) =>
    tester.widget<SeedTopNavigation>(find.byType(SeedTopNavigation).last);

void _scrollPastHeader(WidgetTester tester) {
  expect(_appBar(tester).tone, SeedTopNavigationTone.transparent);
  final controller = tester.widget<ListView>(find.byType(ListView)).controller!;
  controller.jumpTo(401);
}

void main() {
  testWidgets(
    'category URL selects the initial option in a named radio group',
    (tester) async {
      await _direct(tester, '/category-sheet?defaultValue=fashion');
      expect(
        tester
            .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
            .groupValue,
        'fashion',
      );
      final groups = tester.semantics.simulatedAccessibilityTraversal().where(
        (node) => node.role == SemanticsRole.radioGroup,
      );
      expect(groups.map((node) => node.label), contains('카테고리 선택'));
      expect(
        tester
            .widget<SeedButton>(find.widgetWithText(SeedButton, '완료'))
            .enabled,
        isTrue,
      );
    },
  );

  testWidgets('dialog overflow switch toggles across the padded width', (
    tester,
  ) async {
    await _openDemo(tester, '/dialog');
    final toggle = find.byType(SeedSwitch);
    expect(tester.getSize(toggle).width, 390 - 48);
    await tester.tapAt(
      tester.getRect(toggle).centerRight - const Offset(60, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<SeedSwitch>(toggle).checked, isFalse);
  });

  testWidgets('animation scenarios compare the current and previous layers', (
    tester,
  ) async {
    await _direct(tester, '/animate-false-test');
    await tester.tap(find.text('Push (애니메이션 없음)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('최상단   0.0%'), findsOneWidget);
    expect(find.textContaining('바로 뒤   -30.0%'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Pop (애니메이션 없음)')).dy,
      lessThan(tester.getTopLeft(find.text('Push (애니메이션 없음)')).dy),
    );
  });

  testWidgets('batch pop removes two native activities in one request', (
    tester,
  ) async {
    await _direct(tester, '/pop-test');
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.textContaining('화면 더 쌓기 (push)'));
      await tester.pumpAndSettle();
    }
    final root = ModalRoute.of(
      tester.element(find.text('깊이 1', skipOffstage: false)),
    )!;
    await tester.tap(find.textContaining('pop(2) —'));
    expect(root.isCurrent, isTrue);
    await tester.pumpAndSettle();
    expect(find.text('깊이 1'), findsOneWidget);
  });

  for (final width in [390.0, 800.0]) {
    testWidgets('direct URL app-bar-slot has no back $width', (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _direct(tester, '/app-bar-slot');
      final description = find.textContaining('AppBar.Slot은');
      expect(
        tester.widget<Text>(description).style,
        tester.element(description).seedTypography.articleBody,
      );
      expect(
        tester.getTopLeft(find.widgetWithText(SeedButton, '이 액티비티 다시 열기')).dy -
            tester.getBottomLeft(description).dy,
        closeTo(12, .1),
      );
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
      expect(find.byType(SeedTopNavigation), findsOneWidget);
    });

    testWidgets(
      'direct URL AlertDialogStackflow has no stray host AppBar $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await _direct(tester, '/alert-dialog-stackflow');
        expect(find.byType(SeedTopNavigation), findsNothing);
        final action = find.widgetWithText(SeedButton, '확인');
        expect(
          tester.widget<SeedButton>(action).variant,
          SeedButtonVariant.neutralSolid,
        );
      },
    );

    testWidgets('direct URL CategorySheet has no stray host AppBar $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _direct(tester, '/category-sheet');
      expect(find.byType(SeedTopNavigation), findsNothing);
      expect(find.byType(SeedBottomSheet), findsOneWidget);
    });
    testWidgets(
      'detail: one header title, body once, no invented Home text $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await _route(
          tester,
          '/detail',
          arguments: {'title': 'Only Real Title', 'body': 'Only Real Body'},
        );
        expect(find.text('Only Real Title'), findsOneWidget);
        expect(find.text('Only Real Body'), findsOneWidget);
        expect(find.text('홈으로'), findsNothing);
      },
    );

    testWidgets(
      'stackflow alert: backdrop no AppBar and neutral confirm $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await _route(tester, '/alert-dialog-stackflow');
        expect(find.byType(SeedAlertDialog), findsOneWidget);
        // React AlertDialogRoot is an overlay above the retained Activity.
        // Its own route has no AppBar, but Home remains visible behind the
        // non-opaque modal barrier (the same contract as CategorySheet).
        expect(find.byType(SeedTopNavigation), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(SpaOwnScaffold).last,
            matching: find.byType(SeedTopNavigation),
          ),
          findsNothing,
        );
        final action = find.widgetWithText(SeedButton, '확인');
        expect(
          tester.widget<SeedButton>(action).variant,
          SeedButtonVariant.neutralSolid,
        );
        await tester.tap(action);
        await tester.pumpAndSettle();
        expect(find.byType(SeedAlertDialog), findsNothing);
      },
    );

    testWidgets(
      'category: background no AppBar and zero invented row dividers $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await _route(tester, '/category-sheet');
        expect(find.byType(SeedBottomSheet), findsOneWidget);
        // Only the retained parent's AppBar, visible behind the modal activity.
        expect(find.byType(SeedTopNavigation), findsOneWidget);
        final rows = find.byType(SeedRadioListItem<String>);
        expect(rows, findsWidgets);
        for (final row in tester.widgetList<SeedRadioListItem<String>>(rows)) {
          expect(row.showDivider, false);
        }
        await tester.tap(find.text('전자기기'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('완료'));
        await tester.pumpAndSettle();
        expect(find.byType(SeedBottomSheet), findsNothing);
      },
    );
  }

  testWidgets(
    'app-bar-slot root hides back and bell buttons do nothing; nested has back',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              final page = buildExtraPage(
                'ActivityAppBarSlot',
                context,
                navigate: (name, {arguments}) {},
                goBack: () {},
              );
              return page as SpaOwnScaffold;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
      final bell = tester
          .widgetList<SeedTopNavigationIconButton>(
            find.byType(SeedTopNavigationIconButton),
          )
          .toList();
      expect(bell.length, 2);
      for (final icon in bell) {
        // Official React AppBarIconButton is enabled/focusable even when it
        // has no onClick handler. An inert callback preserves that contract.
        expect(icon.onPressed, isNotNull);
        expect(icon.enabled, isTrue);
      }
      for (var index = 0; index < bell.length; index++) {
        await tester.tap(find.byType(SeedTopNavigationIconButton).at(index));
        await tester.pumpAndSettle();
        expect(find.byType(SeedSnackbar), findsNothing);
        expect(find.text('알림 1'), findsNothing);
        expect(find.text('알림 2'), findsNothing);
        expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
      }
      await tester.pumpWidget(const StackflowSpaApp());
      await tester.pumpAndSettle();
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pushNamed('/app-bar-slot');
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.chevron_left_rounded), findsOneWidget);
    },
  );
  testWidgets('category sheet uses the default cap above the keyboard', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 640);
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    addTearDown(tester.view.reset);
    await _direct(tester, '/category-sheet');

    final sheetFinder = find.byType(SeedBottomSheet);
    final sheet = tester.widget<SeedBottomSheet>(sheetFinder);
    expect(tester.getSize(sheetFinder).height, 351);
    expect(tester.getBottomLeft(sheetFinder).dy, 390);
    expect(sheet.maxHeight, isNull);
    expect((sheet.content as ConstrainedBox).constraints.maxHeight, 400);
    expect(tester.takeException(), isNull);
  });

  group('CategorySheet root retention', () {
    testWidgets('root dismissal keeps the last category in view', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _direct(tester, '/category-sheet');
      final list = find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first;
      final last = find.text('기타');
      await tester.scrollUntilVisible(last, 280, scrollable: list);
      await tester.pumpAndSettle();
      await tester.tap(last);
      await tester.pumpAndSettle();
      final state = tester.state<ScrollableState>(list);
      final offset = state.position.pixels;
      expect(offset, greaterThan(0));
      for (final dismiss in <Future<void> Function()>[
        () => tester.tap(find.text('완료')),
        () => tester.tap(find.bySemanticsLabel('닫기').first),
        () => tester.tapAt(const Offset(15, 40)),
        () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
        () => tester.drag(find.text('카테고리 선택'), const Offset(0, 400)),
      ]) {
        await dismiss();
        await tester.pumpAndSettle();
        expect(tester.state<ScrollableState>(list), same(state));
        expect(state.position.pixels, offset);
        expect(last.hitTestable(), findsOneWidget);
        expect(
          tester
              .widget<RadioGroup<String>>(find.byType(RadioGroup<String>))
              .groupValue,
          'etc',
        );
      }
    });

    for (final viewport in [const Size(390, 844), const Size(800, 800)]) {
      testWidgets(
        '${viewport.width.toInt()} direct root Fashion→완료 keeps visible sheet, does not leave empty route',
        (tester) async {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await _direct(tester, '/category-sheet');
          expect(find.byType(SeedBottomSheet), findsOneWidget);
          await tester.tap(find.text('패션/의류'));
          await tester.pumpAndSettle();
          final fashion = find.byWidgetPredicate(
            (w) => w is SeedRadioListItem<String> && w.value == 'fashion',
          );
          expect(
            tester.widget<SeedRadioListItem<String>>(fashion).groupValue,
            'fashion',
          );
          await tester.tap(find.widgetWithText(SeedButton, '완료'));
          await tester.pumpAndSettle();
          expect(find.byType(SeedBottomSheet), findsOneWidget);
          expect(find.text('카테고리 선택'), findsOneWidget);
          expect(
            tester.widget<SeedRadioListItem<String>>(fashion).groupValue,
            'fashion',
          );
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        '${viewport.width.toInt()} parent push Fashion→완료 returns value and closes sheet',
        (tester) async {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(const StackflowSpaApp());
          await tester.pumpAndSettle();
          final nav = tester.state<NavigatorState>(
            find.byType(Navigator).first,
          );
          final result = nav.pushNamed('/category-sheet');
          await tester.pumpAndSettle();
          await tester.tap(find.text('패션/의류'));
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(SeedButton, '완료'));
          await tester.pumpAndSettle();
          expect(await result, {'value': 'fashion', 'label': '패션/의류'});
          expect(find.byType(SeedBottomSheet), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('CategorySheet footer', () {
    testWidgets('CategorySheet last item stays reachable with footer', (
      tester,
    ) async {
      await _openDemo(tester, '/category-sheet', width: 390, height: 600);
      final list = find.byType(ListView).last;
      await tester.scrollUntilVisible(
        find.text('기타'),
        280,
        scrollable: find
            .descendant(of: list, matching: find.byType(Scrollable))
            .first,
        maxScrolls: 20,
      );
      await tester.pumpAndSettle();
      expect(find.text('기타').hitTestable(), findsOneWidget);
      expect(find.widgetWithText(SeedButton, '완료'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('IntersectionObserver, ArticlePreventDrag and AppBarSlot', () {
    for (final width in [390.0, 800.0]) {
      testWidgets(
        'intersection scroller leaves and returns to white region $width',
        (tester) async {
          await _openScreenRoutes(
            tester,
            '/app-screen-intersection-observer',
            width,
          );
          SeedTopNavigation appBar() =>
              tester.widget(find.byType(SeedTopNavigation));
          expect(appBar().tone, SeedTopNavigationTone.transparent);
          final scroll = tester
              .widget<ListView>(find.byType(ListView))
              .controller!;
          expect(appBar().automaticallyImplyLeading, isFalse);
          final fade = find.byWidgetPredicate(
            (widget) =>
                widget is Positioned &&
                widget.height == 66 &&
                widget.child is IgnorePointer,
          );
          expect(fade, findsOneWidget);
          scroll.jumpTo(400);
          await tester.pumpAndSettle();
          expect(appBar().tone, SeedTopNavigationTone.transparent);
          scroll.jumpTo(401);
          await tester.pumpAndSettle();
          expect(appBar().tone, SeedTopNavigationTone.layer);
          expect(fade, findsNothing);
          scroll.jumpTo(0);
          await tester.pumpAndSettle();
          expect(appBar().tone, SeedTopNavigationTone.transparent);
        },
      );

      testWidgets(
        'article drag preserves first tab on protected gesture $width',
        (tester) async {
          await _openScreenRoutes(tester, '/article-prevent-drag', width);
          SeedTabs tabs() => tester.widget(find.byType(SeedTabs).first);
          expect(tabs().selectedIndex, 0);
          final paragraph = find.textContaining('이 요소는 Article 내부에 있으므로');
          for (final title in ['Article', 'Article 외부']) {
            expect(
              tester.getSemantics(find.text(title)).flagsCollection.isHeader,
              isTrue,
            );
          }
          expect(
            find.ancestor(
              of: find.text('Article'),
              matching: find.byType(SelectionArea),
            ),
            findsOneWidget,
          );
          expect(
            find.ancestor(
              of: find.text('Article 외부'),
              matching: find.byType(SelectionArea),
            ),
            findsNothing,
          );
          await tester.dragFrom(
            Offset(width - 6, tester.getCenter(paragraph).dy),
            Offset(-width * .65, 0),
          );
          await tester.pumpAndSettle();
          expect(tabs().selectedIndex, 0);
          await tester.drag(paragraph, const Offset(-170, 0));
          await tester.pumpAndSettle();
          expect(tabs().selectedIndex, 0);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'article drag outside protected text advances to second tab $width',
        (tester) async {
          await _openScreenRoutes(tester, '/article-prevent-drag', width);
          SeedTabs tabs() => tester.widget(find.byType(SeedTabs).first);
          expect(tabs().selectedIndex, 0);
          final outside = find.textContaining('이 요소는 Article 외부에 있으므로');
          // Commit the page change at both viewport widths; 220px is less than
          // half of the 800px carousel and correctly snaps back at that size.
          await tester.drag(outside, Offset(-width * 0.65, 0));
          await tester.pumpAndSettle();
          expect(tabs().selectedIndex, 1);
          expect(find.text('안녕하세요!'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
    for (final width in [390.0, 800.0]) {
      testWidgets('AppBarSlot PUSH retains back, two reachable bells $width', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        tester
            .state<NavigatorState>(find.byType(Navigator).first)
            .pushNamed('/app-bar-slot');
        await tester.pumpAndSettle();

        expect(_innerSearchField(), findsOneWidget);
        expect(
          tester.getRect(_innerSearchField()),
          rectMoreOrLessEquals(
            Rect.fromLTWH(50, 8, width - 144, 40),
            epsilon: .1,
          ),
          reason:
              'the official left AppBarIconButton has a 44px hit target '
              'but takes 24px of Flex layout, so the growing field starts '
              '24px later on PUSH without changing the trailing icons',
        );
        expect(find.byIcon(Icons.chevron_left_rounded), findsWidgets);
        final bell = find.byWidgetPredicate(
          (w) => w is SeedTopNavigationIconButton && w.semanticsLabel == '알림',
        );
        expect(bell, findsNWidgets(2));
        final lastBellRect = tester.getRect(bell.last);
        expect(lastBellRect.right, lessThanOrEqualTo(width));
        expect(
          tester.getRect(_innerSearchField()).right,
          lessThanOrEqualTo(tester.getRect(bell.first).left + .1),
        );
        await tester.tap(bell.last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('IntersectionObserver Close and AlertDialogStackflow', () {
    const path = '/app-screen-intersection-observer';
    for (final width in [390.0, 800.0]) {
      testWidgets('Direct root shows inert Close and stable tone at $width', (
        tester,
      ) async {
        await _startAt(tester, width);
        await _openAsBrowserRoot(tester, path);
        final appBar = find.byType(SeedTopNavigation).last;
        final history = SpaHistoryDelegate.of(tester.element(appBar));
        expect(history.currentConfiguration.activities.map((e) => e.name), [
          path,
        ]);
        expect(ModalRoute.of(tester.element(appBar))?.isFirst, true);
        final leading = _appBar(tester).leading;
        expect(leading, isA<SeedTopNavigationIconButton>());
        expect(
          (leading! as SeedTopNavigationIconButton).semanticsLabel,
          'Close',
        );
        expect(find.byIcon(Icons.close), findsOneWidget);
        expect(find.byIcon(Icons.notifications), findsOneWidget);
        expect(find.text('Preview'), findsOneWidget);

        _scrollPastHeader(tester);
        await tester.pumpAndSettle();
        expect(_appBar(tester).tone, SeedTopNavigationTone.layer);
        tester.widget<ListView>(find.byType(ListView)).controller!.jumpTo(0);
        await tester.pumpAndSettle();
        expect(_appBar(tester).tone, SeedTopNavigationTone.transparent);

        // Official AppBarCloseButton has no default navigation action.
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(history.currentConfiguration.activities.map((e) => e.name), [
          path,
        ]);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
        'PUSH nonroot hides Close while retaining bar and tone $width',
        (tester) async {
          final navigator = await _startAt(tester, width);
          navigator.pushNamed(path);
          await tester.pumpAndSettle();
          final appBar = find.byType(SeedTopNavigation).last;
          final history = SpaHistoryDelegate.of(tester.element(appBar));
          expect(history.currentConfiguration.activities.map((e) => e.name), [
            '/',
            path,
          ]);
          expect(ModalRoute.of(tester.element(appBar))?.isFirst, false);
          expect(_appBar(tester).leading, isNull);
          expect(find.byIcon(Icons.close), findsNothing);
          expect(find.byIcon(Icons.notifications), findsOneWidget);
          expect(find.text('Preview'), findsOneWidget);

          _scrollPastHeader(tester);
          await tester.pumpAndSettle();
          expect(_appBar(tester).tone, SeedTopNavigationTone.layer);
          tester.widget<ListView>(find.byType(ListView)).controller!.jumpTo(0);
          await tester.pumpAndSettle();
          expect(_appBar(tester).tone, SeedTopNavigationTone.transparent);
          navigator.pop();
          await tester.pumpAndSettle();
          expect(history.currentConfiguration.activities.map((e) => e.name), [
            '/',
          ]);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('stackflow AlertDialog Activity is a non-opaque route', (
      tester,
    ) async {
      expect(spaModalActivities, contains('ActivityAlertDialogStackflow'));
      await tester.pumpWidget(const StackflowSpaApp());
      await tester.pumpAndSettle();
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pushNamed('/alert-dialog-stackflow');
      await tester.pumpAndSettle();
      final ownScaffold = find.byType(SpaOwnScaffold).last;
      expect(ownScaffold, findsOneWidget);
      expect(ModalRoute.of(tester.element(ownScaffold))!.opaque, isFalse);
      expect(find.widgetWithText(SeedButton, '확인'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
