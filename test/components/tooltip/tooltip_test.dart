import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

Widget _tooltipApp({
  required ValueChanged<bool> onOpenChange,
  Duration? openDelay,
  Duration? closeDelay,
  bool? keepOpenOnContentHover,
  bool group = false,
  Duration? groupOpenDelay,
}) {
  const trigger = SizedBox(
    width: 120,
    height: 44,
    child: Center(child: Text('Hover here')),
  );
  final tooltip = keepOpenOnContentHover == null
      ? SeedHelpBubbleTooltip(
          title: 'Tooltip open',
          onOpenChange: onOpenChange,
          openDelay: openDelay,
          closeDelay: closeDelay,
          child: trigger,
        )
      : SeedHelpBubbleTooltip(
          title: 'Tooltip open',
          onOpenChange: onOpenChange,
          openDelay: openDelay,
          closeDelay: closeDelay,
          keepOpenOnContentHover: keepOpenOnContentHover,
          child: trigger,
        );
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: !group
            ? tooltip
            : groupOpenDelay == null
            ? SeedTooltipDelayGroup(child: tooltip)
            : SeedTooltipDelayGroup(openDelay: groupOpenDelay, child: tooltip),
      ),
    ),
  );
}

Future<TestGesture> _enterTrigger(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: const Offset(0, 0));
  await tester.pump();
  await mouse.moveTo(tester.getCenter(find.text('Hover here')));
  await tester.pump();
  return mouse;
}

Iterable<SemanticsData> _visibleSemantics(SemanticsNode node) sync* {
  if (node.isMergedIntoParent) return;
  yield node.getSemanticsData();
  final children = <SemanticsNode>[];
  node.visitChildren((child) {
    children.add(child);
    return true;
  });
  for (final child in children) {
    yield* _visibleSemantics(child);
  }
}

double _bubbleOpacity(WidgetTester tester, String title) {
  return tester
      .widgetList<FadeTransition>(
        find.ancestor(
          of: find.text(title),
          matching: find.byType(FadeTransition),
        ),
      )
      .map((fade) => fade.opacity.value)
      .reduce((a, b) => a < b ? a : b);
}

void main() {
  testWidgets('Tab keeps the button name and announces the help once', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    const triggerKey = ValueKey('save trigger');
    const title = 'Save options';
    const description = 'Keep these settings on this device';
    const hint = '$title. $description';
    var presses = 0;
    await tester.pumpWidget(
      seedAppCentered(
        SeedHelpBubbleTooltip(
          title: title,
          description: description,
          child: TextButton(
            key: triggerKey,
            onPressed: () => presses++,
            child: const Text('Save'),
          ),
        ),
      ),
    );
    final trigger = find.byKey(triggerKey);
    final hidden = tester.getSemantics(trigger).getSemanticsData();
    expect(hidden.label, 'Save');
    expect(hidden.flagsCollection.isButton, isTrue);
    expect(find.text(title), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text(title), findsOneWidget);
    final node = tester.getSemantics(trigger);
    final opened = node.getSemanticsData();
    expect(opened.label, 'Save');
    expect(opened.flagsCollection.isButton, isTrue);
    expect(opened.flagsCollection.isFocused, Tristate.isTrue);
    expect(opened.hint, hint);
    final exposed = _visibleSemantics(node.owner!.rootSemanticsNode!);
    expect(
      exposed.where((data) => data.hint.contains(description)),
      hasLength(1),
    );
    expect(exposed.where((data) => data.label.contains(description)), isEmpty);
    expect(
      exposed.where((data) => data.tooltip.contains(description)),
      isEmpty,
    );

    node.owner!.performAction(node.id, SemanticsAction.tap);
    expect(presses, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text(title), findsNothing);
    semantics.dispose();
  });

  testWidgets('a live group swaps both surfaces on the opening frame', (
    tester,
  ) async {
    final first = <bool>[];
    final second = <bool>[];
    await tester.pumpWidget(
      seedAppCentered(
        SeedTooltipDelayGroup(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SeedHelpBubbleTooltip(
                title: 'First help',
                onOpenChange: first.add,
                child: const Text('First trigger'),
              ),
              SeedHelpBubbleTooltip(
                title: 'Second help',
                onOpenChange: second.add,
                child: const Text('Second trigger'),
              ),
            ],
          ),
        ),
      ),
    );

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(
      location: tester.getCenter(find.text('First trigger')),
    );
    await tester.pump(const Duration(milliseconds: 199));
    expect(first, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(first, [true]);
    expect(_bubbleOpacity(tester, 'First help'), lessThan(1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_bubbleOpacity(tester, 'First help'), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();

    await mouse.moveTo(tester.getCenter(find.text('Second trigger')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(first, [true, false]);
    expect(second, [true]);
    expect(find.text('First help'), findsNothing);
    expect(_bubbleOpacity(tester, 'Second help'), 1);

    await mouse.moveTo(Offset.zero);
    await tester.pump(const Duration(milliseconds: 100));
    expect(second, [true, false]);
    await tester.pump(const Duration(milliseconds: 80));
    expect(_bubbleOpacity(tester, 'Second help'), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(find.text('Second help'), findsNothing);
    await mouse.removePointer();
  });

  testWidgets('keyboard focus swaps grouped tooltips without a fade', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppCentered(
        SeedTooltipDelayGroup(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SeedHelpBubbleTooltip(
                title: 'First help',
                child: TextButton(
                  onPressed: () {},
                  child: const Text('First trigger'),
                ),
              ),
              SeedHelpBubbleTooltip(
                title: 'Second help',
                child: TextButton(
                  onPressed: () {},
                  child: const Text('Second trigger'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text('First help'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(find.text('First help'), findsNothing);
    expect(_bubbleOpacity(tester, 'Second help'), 1);
  });

  testWidgets('a group swap finishes a previous exit still in flight', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppCentered(
        const SeedTooltipDelayGroup(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SeedHelpBubbleTooltip(
                title: 'First help',
                child: Text('First trigger'),
              ),
              SeedHelpBubbleTooltip(
                title: 'Second help',
                child: Text('Second trigger'),
              ),
            ],
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(
      location: tester.getCenter(find.text('First trigger')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 80));
    expect(_bubbleOpacity(tester, 'First help'), inExclusiveRange(0, 1));

    await mouse.moveTo(tester.getCenter(find.text('Second trigger')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text('First help'), findsNothing);
    expect(_bubbleOpacity(tester, 'Second help'), 1);
    await mouse.removePointer();
  });

  testWidgets('a standalone tooltip keeps enter and exit motion', (
    tester,
  ) async {
    await tester.pumpWidget(_tooltipApp(onOpenChange: (_) {}));
    final mouse = await _enterTrigger(tester);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_bubbleOpacity(tester, 'Tooltip open'), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_bubbleOpacity(tester, 'Tooltip open'), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(find.text('Tooltip open'), findsNothing);
    await mouse.removePointer();
  });

  testWidgets(
    'React Tooltip default opens exactly at 200ms and closes at 100ms',
    (tester) async {
      final events = <bool>[];
      await tester.pumpWidget(_tooltipApp(onOpenChange: events.add));
      final mouse = await _enterTrigger(tester);
      await tester.pump(const Duration(milliseconds: 199));
      expect(events, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(events, [true]);
      await mouse.moveTo(const Offset(0, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 99));
      expect(events, [true]);
      await tester.pump(const Duration(milliseconds: 1));
      expect(events, [true, false]);
      await mouse.removePointer();
    },
  );

  testWidgets(
    'React TooltipDelayGroup shares the 200ms default; overrides win',
    (tester) async {
      final events = <bool>[];
      await tester.pumpWidget(
        _tooltipApp(onOpenChange: events.add, group: true),
      );
      final mouse = await _enterTrigger(tester);
      await tester.pump(const Duration(milliseconds: 199));
      expect(events, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(events, [true]);
      await mouse.removePointer();
    },
  );

  testWidgets('explicit per-trigger 350ms open delay wins over group 200ms', (
    tester,
  ) async {
    final events = <bool>[];
    await tester.pumpWidget(
      _tooltipApp(
        onOpenChange: events.add,
        group: true,
        openDelay: const Duration(milliseconds: 350),
      ),
    );
    final mouse = await _enterTrigger(tester);
    await tester.pump(const Duration(milliseconds: 200));
    expect(events, isEmpty);
    await tester.pump(const Duration(milliseconds: 150));
    expect(events, [true]);
    await mouse.removePointer();
  });

  testWidgets('explicit group 350ms openDelay overrides the 200ms default', (
    tester,
  ) async {
    final events = <bool>[];
    await tester.pumpWidget(
      _tooltipApp(
        onOpenChange: events.add,
        group: true,
        groupOpenDelay: const Duration(milliseconds: 350),
      ),
    );
    final mouse = await _enterTrigger(tester);
    await tester.pump(const Duration(milliseconds: 200));
    expect(events, isEmpty);
    await tester.pump(const Duration(milliseconds: 150));
    expect(events, [true]);
    await mouse.removePointer();
  });

  testWidgets(
    'React Tooltip default does not keep floating content open on hover',
    (tester) async {
      final events = <bool>[];
      await tester.pumpWidget(_tooltipApp(onOpenChange: events.add));
      final widget = tester.widget<SeedHelpBubbleTooltip>(
        find.byType(SeedHelpBubbleTooltip),
      );
      expect(widget.keepOpenOnContentHover, false);
      final mouse = await _enterTrigger(tester);
      await tester.pump(const Duration(milliseconds: 200));
      expect(events, [true]);
      await tester.pump(const Duration(milliseconds: 300));
      final content = find.byType(SeedHelpBubble);
      expect(content, findsOneWidget);
      await mouse.moveTo(tester.getCenter(content));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(events, [true, false]);
      await mouse.removePointer();
    },
  );

  testWidgets(
    'explicit keepOpenOnContentHover=true still supports content hover',
    (tester) async {
      final events = <bool>[];
      await tester.pumpWidget(
        _tooltipApp(onOpenChange: events.add, keepOpenOnContentHover: true),
      );
      final mouse = await _enterTrigger(tester);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 300));
      final bubble = find.byType(SeedHelpBubble);
      await mouse.moveTo(tester.getCenter(bubble));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(events, [true]);
      await mouse.removePointer();
    },
  );

  testWidgets(
    'TooltipDelayGroup retains skip delay for quick successive hover',
    (tester) async {
      final events = <bool>[];
      await tester.pumpWidget(
        _tooltipApp(onOpenChange: events.add, group: true),
      );
      final mouse = await _enterTrigger(tester);
      await tester.pump(const Duration(milliseconds: 200));
      expect(events, [true]);
      await mouse.moveTo(const Offset(0, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(events, [true, false]);
      await mouse.moveTo(tester.getCenter(find.text('Hover here')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      expect(events, [true, false, true]);
      await mouse.removePointer();
    },
  );
  group('pointer exit', () {
    testWidgets('tooltip honors delay and closes after pointer exit', (
      tester,
    ) async {
      await tester.pumpWidget(
        koreanApp(
          const Center(
            child: SeedHelpBubbleTooltip(
              title: 'Tooltip content',
              openDelay: Duration(milliseconds: 300),
              child: Text('Hover here'),
            ),
          ),
        ),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(0, 0));
      await mouse.moveTo(tester.getCenter(find.text('Hover here')));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Tooltip content'), findsNothing);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('Tooltip content'), findsOneWidget);
      await mouse.moveTo(const Offset(0, 0));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.text('Tooltip content'), findsNothing);
      await mouse.removePointer();
    });
  });

  group('focus-out and group switching', () {
    testWidgets('group swaps when the parent updates both open values', (
      tester,
    ) async {
      final nextOpen = ValueNotifier(false);
      addTearDown(nextOpen.dispose);
      await tester.pumpWidget(
        seedAppCentered(
          ValueListenableBuilder(
            valueListenable: nextOpen,
            builder: (context, next, _) => SeedTooltipDelayGroup(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SeedHelpBubbleTooltip(
                    open: next,
                    title: 'Next help',
                    child: const Text('Next trigger'),
                  ),
                  SeedHelpBubbleTooltip(
                    open: !next,
                    title: 'Previous help',
                    child: const Text('Previous trigger'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Previous help'), findsOneWidget);

      nextOpen.value = true;
      await tester.pump();
      await tester.pump();
      expect(find.text('Previous help'), findsNothing);
      expect(_bubbleOpacity(tester, 'Next help'), 1);
    });

    testWidgets('a controlled group exit is instant when accepted', (
      tester,
    ) async {
      final requests = <bool>[];
      var firstOpen = true;
      await tester.pumpWidget(
        seedAppCentered(
          StatefulBuilder(
            builder: (context, setState) => SeedTooltipDelayGroup(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SeedHelpBubbleTooltip(
                    open: firstOpen,
                    title: 'Controlled help',
                    onOpenChange: (open) {
                      requests.add(open);
                      setState(() => firstOpen = open);
                    },
                    child: const Text('First trigger'),
                  ),
                  const SeedHelpBubbleTooltip(
                    title: 'Next help',
                    child: Text('Second trigger'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(
        location: tester.getCenter(find.text('Second trigger')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      expect(requests, [false]);
      expect(_bubbleOpacity(tester, 'Next help'), 1);
      await tester.pump();
      expect(find.text('Controlled help'), findsNothing);
      await mouse.removePointer();
    });

    testWidgets(
      'group switching proposes close even when previous tooltip is controlled',
      (tester) async {
        final first = <bool>[];
        final second = <bool>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SeedTooltipDelayGroup(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SeedHelpBubbleTooltip(
                        open: true,
                        title: 'first bubble',
                        onOpenChange: first.add,
                        child: const SizedBox(
                          width: 80,
                          height: 40,
                          child: Text('first'),
                        ),
                      ),
                      SeedHelpBubbleTooltip(
                        title: 'second bubble',
                        onOpenChange: second.add,
                        child: const SizedBox(
                          width: 80,
                          height: 40,
                          child: Text('second'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(0, 0));
        await mouse.moveTo(tester.getCenter(find.text('second')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1));
        expect(first, [false]);
        expect(second, [true]);
        expect(find.text('first bubble'), findsOneWidget);
        await mouse.removePointer();
      },
    );

    testWidgets('tooltip focus closes immediately and reports focus-out', (
      tester,
    ) async {
      final focus = FocusNode();
      final outside = FocusNode();
      addTearDown(focus.dispose);
      addTearDown(outside.dispose);
      final reasons = <SeedOverlayDismissReason>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                SeedHelpBubbleTooltip(
                  title: 'tooltip',
                  onOpenChanged: (open, reason) {
                    if (!open) reasons.add(reason);
                  },
                  child: TextButton(
                    focusNode: focus,
                    onPressed: () {},
                    child: const Text('trigger'),
                  ),
                ),
                TextButton(
                  focusNode: outside,
                  onPressed: () {},
                  child: const Text('outside'),
                ),
              ],
            ),
          ),
        ),
      );
      focus.requestFocus();
      await tester.pump();
      await tester.pump();
      expect(find.text('tooltip'), findsOneWidget);
      outside.requestFocus();
      await tester.pump();
      expect(reasons, [SeedOverlayDismissReason.focusOut]);
    });
  });
}
