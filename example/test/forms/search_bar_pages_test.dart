import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

Future<void> _open(
  WidgetTester tester,
  String path, {
  bool direct = false,
  double width = 440,
}) async {
  tester.view.physicalSize = Size(width, 960);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  if (direct && path != '/') {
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
  } else if (!direct) {
    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed(path);
  }
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('search submits, clears, and opens the registry search bar', (
    tester,
  ) async {
    await _open(tester, '/search-input');
    await tester.enterText(find.byType(EditableText), '동네');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('검색한 값: 동네'), findsOneWidget);

    final clear = find.bySemanticsLabel('지우기');
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      isEmpty,
    );

    await _tapText(tester, 'Search Bar 열기');
    final toolbar = find.ancestor(
      of: find.byType(SeedSearchInput).hitTestable(),
      matching: find.byType(SeedTopNavigation),
    );
    expect(
      find.descendant(of: toolbar, matching: find.byType(SeedSearchInput)),
      findsOneWidget,
    );
    await tester.enterText(find.byType(EditableText), '이웃');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('"이웃" 검색'), findsOneWidget);
    final back = find.descendant(
      of: toolbar,
      matching: find.byType(SeedTopNavigationIconButton),
    );
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.text('Search Bar 열기'), findsOneWidget);
    await _tapText(tester, 'Search Bar 열기');
    await _tapText(tester, '닫기');
    expect(find.text('Search Bar 열기'), findsOneWidget);
  });

  testWidgets('root search bar clears, dismisses focus, and closes in place', (
    tester,
  ) async {
    await _open(tester, '/search-bar', direct: true, width: 320);
    final editor = find.byType(EditableText);
    expect(ModalRoute.of(tester.element(editor))?.isFirst, isTrue);
    final toolbar = find.ancestor(
      of: editor,
      matching: find.byType(SeedTopNavigation),
    );
    expect(
      find.descendant(
        of: toolbar,
        matching: find.byType(SeedTopNavigationIconButton),
      ),
      findsNothing,
    );
    await tester.enterText(editor, '동네');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('지우기'));
    await tester.pumpAndSettle();
    final editable = tester.widget<EditableText>(editor);
    expect(editable.controller.text, isEmpty);
    expect(editable.focusNode.hasFocus, isTrue);
    await tester.tapAt(const Offset(20, 350));
    await tester.pumpAndSettle();
    expect(editable.focusNode.hasFocus, isFalse);
    await _tapText(tester, '닫기');
    expect(find.text('닫기를 눌렀습니다'), findsOneWidget);
    expect(editor, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('root search bar submit shows the official result text', (
    tester,
  ) async {
    await _open(tester, '/search-bar', direct: true);
    final editor = find.byType(EditableText);
    expect(ModalRoute.of(tester.element(editor))?.isFirst, isTrue);
    expect(find.text('검색어를 입력하고 검색해주세요'), findsOneWidget);
    await tester.tap(editor);
    await tester.pumpAndSettle();
    await tester.enterText(editor, '당근');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('"당근" 검색'), findsOneWidget);
    expect(find.text('검색어를 입력하고 검색해주세요'), findsNothing);
    expect(ModalRoute.of(tester.element(editor))?.isFirst, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('search bar close from Home pops exactly one screen', (
    tester,
  ) async {
    await _open(tester, '/', direct: true);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    expect(navigator.canPop(), isFalse);
    // Home -> Search Bar -> close returns to Home.
    await _tapText(tester, 'Search Bar');
    expect(find.byType(SeedSearchInput), findsOneWidget);
    expect(navigator.canPop(), isTrue);
    await _tapText(tester, '닫기');
    expect(find.byType(SeedSearchInput), findsNothing);
    expect(find.text('Search Bar'), findsOneWidget);
    expect(navigator.canPop(), isFalse);

    // Under a deeper stack, close still pops only the Search Bar.
    navigator.pushNamed('/safe-area-bleed');
    await tester.pumpAndSettle();
    navigator.pushNamed('/search-bar');
    await tester.pumpAndSettle();
    expect(find.byType(SeedSearchInput), findsOneWidget);
    await _tapText(tester, '닫기');
    expect(find.byType(SeedSearchInput), findsNothing);
    expect(find.text('좌우 safe area와 bleed'), findsWidgets);
    expect(find.byType(SeedTabsView), findsOneWidget);
    expect(navigator.canPop(), isTrue, reason: 'the safe-area page remains');
    expect(tester.takeException(), isNull);
  });

  group('Search Bar layout', () {
    Finder closeButton() => find.ancestor(
      of: find.text('닫기'),
      matching: find.byType(SeedTopNavigationTextButton),
    );

    testWidgets('root: input 16..close button, label ends at 374', (
      tester,
    ) async {
      await _open(tester, '/search-bar', direct: true, width: 390);
      final input = tester.getRect(find.byType(SeedSearchInput));
      final close = tester.getRect(closeButton());
      expect(input.left, closeTo(16, 0.01));
      expect(input.right, closeTo(close.left, 0.01));
      expect(close.right, closeTo(384, 0.01));
      expect(tester.getRect(find.text('닫기')).right, closeTo(374, 0.01));
    });

    testWidgets('pushed: input starts at the back button touch area', (
      tester,
    ) async {
      await _open(tester, '/search-bar', width: 390);
      final input = tester.getRect(find.byType(SeedSearchInput));
      final back = tester.getRect(
        find.byType(SeedTopNavigationIconButton).last,
      );
      expect(back.left, closeTo(6, 0.01));
      expect(input.left, closeTo(back.right, 0.01));
      expect(input.left, closeTo(50, 0.01));
    });
  });
}
