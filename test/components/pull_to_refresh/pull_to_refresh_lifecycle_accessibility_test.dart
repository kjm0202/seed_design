import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  testWidgets('ignores move and release after replacing a held pull', (
    tester,
  ) async {
    var originalReady = 0;
    var originalRefreshes = 0;
    var replacementRefreshes = 0;
    Widget host({required bool replacement}) => seedApp(
      SeedPullToRefresh(
        key: ValueKey(replacement),
        onReady: replacement ? null : () => originalReady++,
        onRefresh: () async {
          if (replacement) {
            replacementRefreshes++;
          } else {
            originalRefreshes++;
          }
        },
        child: ListView(children: const [SizedBox(height: 1200)]),
      ),
    );

    await tester.pumpWidget(host(replacement: false));
    final gesture = await tester.startGesture(const Offset(200, 100));
    for (var move = 0; move < 4; move++) {
      await gesture.moveBy(const Offset(0, 35));
      await tester.pump();
    }
    final progress = tester.widget<SeedProgressCircle>(
      find.byType(SeedProgressCircle),
    );
    expect(progress.value, allOf(greaterThan(0), lessThan(1)));
    expect(originalReady, 0);

    await tester.pumpWidget(host(replacement: true));
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(originalReady, 0);
    expect(originalRefreshes, 0);
    expect(replacementRefreshes, 0);

    final fresh = await tester.startGesture(const Offset(200, 100));
    await fresh.moveBy(const Offset(0, 30));
    await tester.pump();
    await fresh.moveBy(const Offset(0, 160));
    await tester.pump();
    await fresh.up();
    await tester.pumpAndSettle();
    expect(replacementRefreshes, 1);
  });

  testWidgets('removal cancels a ready pull before pointer up', (tester) async {
    var ready = 0;
    var refreshes = 0;
    await tester.pumpWidget(
      seedApp(
        SeedPullToRefresh(
          onReady: () => ready++,
          onRefresh: () async => refreshes++,
          child: ListView(children: const [SizedBox(height: 1200)]),
        ),
      ),
    );
    final gesture = await tester.startGesture(const Offset(200, 100));
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 160));
    await tester.pump();
    expect(ready, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(refreshes, 0);
  });

  testWidgets('keyboard refresh is scoped to the focused region', (
    tester,
  ) async {
    final childFocus = FocusNode();
    addTearDown(childFocus.dispose);
    final pending = Completer<void>();
    var childPresses = 0;
    var refreshes = 0;
    var ready = 0;
    await tester.pumpWidget(
      seedApp(
        SeedPullToRefresh(
          onReady: () => ready++,
          onRefresh: () {
            refreshes++;
            return pending.future;
          },
          child: ListView(
            children: [
              SeedButton(
                focusNode: childFocus,
                onPressed: () => childPresses++,
                label: 'Open row',
              ),
              const SizedBox(height: 1200),
            ],
          ),
        ),
      ),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(childFocus.hasPrimaryFocus, isFalse);
    final refreshArea = find.bySemanticsLabel('Refresh');
    expect(refreshArea, findsOneWidget);
    expect(
      tester
          .getSemantics(refreshArea)
          .getSemanticsData()
          .flagsCollection
          .isFocused,
      Tristate.isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    expect(refreshes, 0);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(refreshes, 1);
    expect(ready, 0);
    expect(
      tester.widget<SeedProgressCircle>(find.byType(SeedProgressCircle)).value,
      isNull,
    );
    final mouse = TestPointer(20, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.down(const Offset(300, 300)));
    await tester.sendEventToBinding(
      mouse.move(
        const Offset(300, 330),
        buttons: kPrimaryButton | kSecondaryButton,
      ),
    );
    await tester.sendEventToBinding(mouse.up());
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(refreshes, 1);
    pending.complete();
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(refreshes, 2);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(childFocus.hasPrimaryFocus, isTrue);
    expect(
      tester
          .getSemantics(refreshArea)
          .getSemanticsData()
          .flagsCollection
          .isFocused,
      Tristate.isFalse,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(childPresses, 1);
    expect(refreshes, 2);
  });

  testWidgets('localized semantics refresh keeps its scroll action', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final pending = Completer<void>();
    var refreshes = 0;
    var ready = 0;
    Widget host({bool enabled = true, bool preventPull = false}) => koreanApp(
      SeedPullToRefresh(
        enabled: enabled,
        preventPull: preventPull,
        onReady: () => ready++,
        onRefresh: () {
          refreshes++;
          return pending.future;
        },
        child: ListView(
          controller: scroll,
          children: const [
            SizedBox(height: 1200, child: Text('Refreshable row')),
          ],
        ),
      ),
    );
    await tester.pumpWidget(host());
    SemanticsNode region() =>
        tester.getSemantics(find.byType(SeedPullToRefresh));
    final owner = tester.binding.renderViews.single.owner!.semanticsOwner!;
    final action = CustomSemanticsAction.getIdentifier(
      const CustomSemanticsAction(label: '새로고침'),
    );
    expect(region().getSemanticsData().customSemanticsActionIds, [action]);

    SemanticsNode? scrollNode;
    void findScrollNode(SemanticsNode node) {
      if (node.getSemanticsData().hasAction(SemanticsAction.scrollUp)) {
        scrollNode = node;
      }
      node.visitChildren((child) {
        findScrollNode(child);
        return true;
      });
    }

    findScrollNode(region());
    expect(scrollNode, isNotNull);
    owner.performAction(scrollNode!.id, SemanticsAction.scrollUp);
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect(refreshes, 0);

    // Dispatch twice before the next semantics update, as a platform could.
    owner.performAction(region().id, SemanticsAction.customAction, action);
    owner.performAction(region().id, SemanticsAction.customAction, action);
    await tester.pump();
    expect(refreshes, 1);
    expect(ready, 0);
    expect(
      region().getSemanticsData().hasAction(SemanticsAction.customAction),
      isFalse,
    );
    pending.complete();
    await tester.pumpAndSettle();
    expect(region().getSemanticsData().customSemanticsActionIds, [action]);

    for (final disabled in [host(enabled: false), host(preventPull: true)]) {
      await tester.pumpWidget(disabled);
      await tester.pumpAndSettle();
      expect(
        region().getSemanticsData().hasAction(SemanticsAction.customAction),
        isFalse,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(refreshes, 1);
    }
  });
}
