import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design_example/stackflow_spa/demo_pages.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

Future<void> _openDirect(WidgetTester tester, String path) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final dispatcher = tester.binding.platformDispatcher;
  dispatcher.defaultRouteNameTestValue = path;
  addTearDown(dispatcher.clearDefaultRouteNameTestValue);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
}

void main() {
  final unavailable = find.text('게시글을 찾을 수 없어요');

  for (final query in ['', '?articleId=invalid', '?articleId=999']) {
    final path = '/demo/article-detail$query';
    testWidgets(
      '$path starts with recovery and replaces the URL with Demo Home',
      (tester) async {
        final updates = <Map<dynamic, dynamic>>[];
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.navigation, (
          call,
        ) async {
          if (call.method == 'routeInformationUpdated') {
            updates.add(call.arguments as Map<dynamic, dynamic>);
          }
          return null;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(
            SystemChannels.navigation,
            null,
          ),
        );

        await _openDirect(tester, path);
        expect(find.text('게시글 상세'), findsOneWidget);
        expect(unavailable, findsOneWidget);
        expect(find.text('링크를 확인하거나 데모 홈에서 글을 다시 찾아보세요.'), findsOneWidget);
        expect(find.bySemanticsLabel('뒤로'), findsNothing);

        await tester.tap(find.text('데모 홈으로'));
        await tester.pumpAndSettle();

        expect(find.byType(SpaDemoHomePage), findsOneWidget);
        expect(unavailable, findsNothing);
        expect(
          tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
          isFalse,
        );
        expect(updates.last['uri'], '/demo/home');
        expect(updates.last['replace'], isTrue);
      },
    );
  }

  testWidgets('Back on an unavailable article restores the previous page', (
    tester,
  ) async {
    await _openDirect(tester, '/demo/home');
    final originalFeed = tester.state(find.byType(SpaDemoHomePage));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pushNamed('/demo/article-detail?articleId=999');
    await tester.pumpAndSettle();

    expect(unavailable, findsOneWidget);
    await tester.tap(find.bySemanticsLabel('뒤로'));
    await tester.pumpAndSettle();

    expect(tester.state(find.byType(SpaDemoHomePage)), same(originalFeed));
    expect(unavailable, findsNothing);
  });

  testWidgets('a valid direct URL still displays the requested article', (
    tester,
  ) async {
    await _openDirect(tester, '/demo/article-detail?articleId=3');

    expect(find.text('알프스 하이킹 가이드'), findsOneWidget);
    expect(unavailable, findsNothing);
    expect(find.bySemanticsLabel('닫기'), findsOneWidget);
  });
}
