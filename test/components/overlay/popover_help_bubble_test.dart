import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Future<void> _mount(
  WidgetTester tester,
  Widget child, {
  TextDirection direction = TextDirection.ltr,
  double scale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      home: Scaffold(
        body: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: Directionality(textDirection: direction, child: child),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Widget _trigger(BuildContext context, bool open, VoidCallback toggle) =>
    TextButton(onPressed: toggle, child: const Text('Trigger'));

const _outside = Offset(12, 550);
const _escape = LogicalKeyboardKey.escape;

void main() {
  for (final helpBubble in [false, true]) {
    testWidgets(
      'external focus dismisses ${helpBubble ? 'HelpBubble' : 'Popover'} once',
      (tester) async {
        final controller = SeedOverlayController();
        final focus = FocusNode();
        addTearDown(controller.dispose);
        addTearDown(focus.dispose);
        final reasons = <SeedOverlayDismissReason>[];
        void onOpenChange(bool open, SeedOverlayDismissReason reason) {
          if (!open) reasons.add(reason);
        }

        await _mount(
          tester,
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                focusNode: focus,
                onPressed: () {},
                child: const Text('Outside'),
              ),
              if (helpBubble)
                SeedHelpBubbleTrigger(
                  controller: controller,
                  title: 'Popup content',
                  triggerBuilder: _trigger,
                  onOpenChange: onOpenChange,
                )
              else
                SeedPopoverTrigger(
                  controller: controller,
                  autoFocus: false,
                  triggerBuilder: _trigger,
                  onOpenChange: onOpenChange,
                  builder: (_) => const SeedPopover(titleText: 'Popup content'),
                ),
            ],
          ),
        );
        focus.requestFocus();
        await tester.pump();
        controller.open();
        await tester.pumpAndSettle();
        expect(focus.hasPrimaryFocus, isTrue);
        expect(find.text('Popup content').hitTestable(), findsOneWidget);
        await tester.sendKeyEvent(_escape);
        await tester.pumpAndSettle();
        expect(controller.isOpen, isFalse);
        expect(reasons, [SeedOverlayDismissReason.escapeKey]);
      },
    );
  }

  testWidgets(
    'disposed child immediately releases outside dismissal to parent',
    (tester) async {
      final parent = SeedOverlayController();
      final child = SeedOverlayController();
      final showChild = ValueNotifier(true);
      addTearDown(parent.dispose);
      addTearDown(child.dispose);
      addTearDown(showChild.dispose);
      final reasons = <SeedOverlayDismissReason>[];
      await _mount(
        tester,
        Center(
          child: SeedPopoverTrigger(
            controller: parent,
            autoFocus: false,
            closeOnFocusOut: false,
            triggerBuilder: _trigger,
            onOpenChange: (open, reason) {
              if (!open) reasons.add(reason);
            },
            builder: (_) => SeedPopover(
              titleText: 'Parent card',
              body: ValueListenableBuilder(
                valueListenable: showChild,
                builder: (_, show, _) => show
                    ? SeedPopoverTrigger(
                        controller: child,
                        autoFocus: false,
                        triggerBuilder: _trigger,
                        builder: (_) =>
                            const SeedPopover(titleText: 'Child card'),
                      )
                    : const SizedBox(height: 24),
              ),
            ),
          ),
        ),
      );
      parent.open();
      await tester.pumpAndSettle();
      child.open();
      await tester.pumpAndSettle();
      expect(find.text('Child card').hitTestable(), findsOneWidget);
      showChild.value = false;
      await tester.pump();
      expect(find.text('Child card'), findsNothing);
      await tester.tapAt(_outside);
      await tester.pumpAndSettle();
      expect(parent.isOpen, isFalse);
      expect(reasons, [SeedOverlayDismissReason.outside]);
    },
  );

  testWidgets('one Escape closes only the sibling opened last', (tester) async {
    final first = SeedOverlayController();
    final second = SeedOverlayController();
    final focus = FocusNode();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    addTearDown(focus.dispose);
    final closed = <String>[];
    await _mount(
      tester,
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TextButton(
            focusNode: focus,
            onPressed: () {},
            child: const Text('Outside'),
          ),
          for (final (name, controller) in [
            ('First', first),
            ('Second', second),
          ])
            SeedPopoverTrigger(
              controller: controller,
              autoFocus: false,
              closeOnInteractOutside: false,
              closeOnFocusOut: false,
              triggerBuilder: _trigger,
              builder: (_) => SeedPopover(titleText: name),
              onOpenChange: (open, reason) {
                if (!open) closed.add('$name:${reason.name}');
              },
            ),
        ],
      ),
    );
    focus.requestFocus();
    await tester.pump();
    second.open();
    await tester.pumpAndSettle();
    first.open();
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(_escape);
    await tester.pumpAndSettle();
    expect(first.isOpen, isFalse);
    expect(second.isOpen, isTrue);
    expect(closed, ['First:escapeKey']);
    await tester.sendKeyEvent(_escape);
    await tester.pumpAndSettle();
    expect(second.isOpen, isFalse);
    expect(closed, ['First:escapeKey', 'Second:escapeKey']);
  });

  testWidgets('one tap outside nested HelpBubble closes only the child', (
    tester,
  ) async {
    final parent = SeedOverlayController();
    final child = SeedOverlayController();
    addTearDown(parent.dispose);
    addTearDown(child.dispose);
    final closed = <String>[];
    await _mount(
      tester,
      Center(
        child: SeedPopoverTrigger(
          controller: parent,
          closeOnFocusOut: false,
          triggerBuilder: _trigger,
          onOpenChange: (open, reason) {
            if (!open) closed.add('parent:${reason.name}');
          },
          builder: (_) => SeedPopover(
            titleText: 'Parent surface',
            body: SeedHelpBubbleTrigger(
              controller: child,
              title: 'Child bubble',
              triggerBuilder: _trigger,
              onOpenChange: (open, reason) {
                if (!open) closed.add('child:${reason.name}');
              },
            ),
          ),
        ),
      ),
    );
    parent.open();
    await tester.pumpAndSettle();
    child.open();
    await tester.pumpAndSettle();
    expect(find.text('Child bubble').hitTestable(), findsOneWidget);
    await tester.tapAt(_outside);
    await tester.pumpAndSettle();
    expect(child.isOpen, isFalse);
    expect(parent.isOpen, isTrue);
    expect(closed, ['child:outside']);
    await tester.tapAt(_outside);
    await tester.pumpAndSettle();
    expect(closed, ['child:outside', 'parent:outside']);
  });

  testWidgets('description-only header has 24px top padding', (tester) async {
    const card = ValueKey('card');
    await _mount(
      tester,
      const Center(
        child: SeedPopover(key: card, descriptionText: 'Description only'),
      ),
    );
    final top = tester.getTopLeft(find.byKey(card)).dy;
    expect(tester.getTopLeft(find.text('Description only')).dy - top, 24);
  });

  testWidgets(
    'custom text slots inherit typography and accept style overrides',
    (tester) async {
      late SeedThemeData theme;
      await _mount(
        tester,
        Center(
          child: Builder(
            builder: (context) {
              theme = SeedTheme.of(context);
              return const SeedPopover(
                title: Text('Widget title'),
                description: Text(
                  'Widget description',
                  style: TextStyle(letterSpacing: 2),
                ),
              );
            },
          ),
        ),
      );
      TextStyle styleFor(String text) =>
          tester.renderObject<RenderParagraph>(find.text(text)).text.style!;
      final title = styleFor('Widget title');
      final description = styleFor('Widget description');
      expect(title.fontSize, 20);
      expect(title.fontWeight, FontWeight.w700);
      expect(title.color, theme.colorScheme.fg.neutral);
      expect(description.fontSize, 14);
      expect(description.fontWeight, FontWeight.w400);
      expect(description.color, theme.colorScheme.fg.neutralMuted);
      expect(description.letterSpacing, 2);
    },
  );

  testWidgets('nested footer remains usable at landscape height and 2x text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(2364, 1080);
    tester.view.devicePixelRatio = 2.4375;
    tester.view.padding = const FakeViewPadding(
      left: 152,
      top: 127,
      bottom: 59,
    );
    addTearDown(tester.view.reset);
    final outer = SeedOverlayController();
    final inner = SeedOverlayController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    await _mount(
      tester,
      Center(
        child: SeedPopoverTrigger(
          controller: outer,
          triggerBuilder: _trigger,
          builder: (_) => SeedPopover(
            titleText: 'A long heading for the outer popover with multiple lines of text',
            descriptionText: List.filled(
              5,
              'Additional information before choosing a nested action.',
            ).join(' '),
            body: const Text('Main content'),
            footer: SeedPopoverTrigger(
              controller: inner,
              triggerBuilder: (_, _, toggle) => TextButton(
                onPressed: toggle,
                child: const Text('Nested action'),
              ),
              builder: (_) => const SeedPopover(titleText: 'Nested card'),
            ),
          ),
        ),
      ),
      scale: 2,
    );
    await tester.tap(find.text('Trigger'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final action = find.text('Nested action');
    final cardScroll = find
        .descendant(
          of: find.byType(SeedPopover).first,
          matching: find.byType(Scrollable),
        )
        .first;
    expect(action.hitTestable(), findsNothing);
    const swipeDistance = 120.0;
    final position = tester.state<ScrollableState>(cardScroll).position;
    final maxSwipes = (position.maxScrollExtent / swipeDistance).ceil() + 1;
    for (
      var swipe = 0;
      swipe < maxSwipes && action.hitTestable().evaluate().isEmpty;
      swipe++
    ) {
      await tester.drag(cardScroll, const Offset(0, -swipeDistance));
      await tester.pumpAndSettle();
    }
    expect(action.hitTestable(), findsOneWidget);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(inner.isOpen, isTrue);
    expect(find.text('Nested card').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Escape cancels a pending hover open', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final changes = <bool>[];
    await _mount(
      tester,
      Center(
        child: SeedHelpBubbleTooltip(
          title: 'Hover tooltip',
          openDelay: const Duration(milliseconds: 200),
          onOpenChange: changes.add,
          child: TextButton(
            focusNode: focus,
            onPressed: () {},
            child: const Text('Tooltip trigger'),
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(changes, [true]);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(
      location: tester.getCenter(find.text('Tooltip trigger')),
    );
    await tester.pump();
    await tester.sendKeyEvent(_escape);
    expect(changes, [true, false]);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(changes, [true, false]);
    expect(find.text('Hover tooltip'), findsNothing);
    await mouse.removePointer();
  });

  testWidgets('Escape closes a hovered tooltip with external focus', (
    tester,
  ) async {
    final outside = FocusNode();
    addTearDown(outside.dispose);
    final reasons = <SeedOverlayDismissReason>[];
    await _mount(
      tester,
      Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              focusNode: outside,
              onPressed: () {},
              child: const Text('Outside'),
            ),
            SeedHelpBubbleTooltip(
              title: 'Hovered content',
              onOpenChanged: (open, reason) {
                if (!open) reasons.add(reason);
              },
              child: const Text('Hover target'),
            ),
          ],
        ),
      ),
    );
    outside.requestFocus();
    await tester.pump();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(
      location: tester.getCenter(find.text('Hover target')),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.text('Hovered content'), findsOneWidget);
    expect(outside.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(_escape);
    await tester.pumpAndSettle();
    expect(reasons, [SeedOverlayDismissReason.escapeKey]);
    expect(find.text('Hovered content'), findsNothing);
    expect(outside.hasPrimaryFocus, isTrue);
    await mouse.removePointer();
  });

  testWidgets('mouse focus honors hover delay and Tab opens immediately', (
    tester,
  ) async {
    final focus = FocusNode();
    final outside = FocusNode();
    addTearDown(focus.dispose);
    addTearDown(outside.dispose);
    await _mount(
      tester,
      Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              focusNode: outside,
              onPressed: () {},
              child: const Text('Previous'),
            ),
            SeedHelpBubbleTooltip(
              title: 'Delayed tooltip',
              openDelay: const Duration(seconds: 5),
              child: SeedButton(
                label: 'Tooltip button',
                focusNode: focus,
                onPressed: () {},
              ),
            ),
          ],
        ),
      ),
    );
    final button = find.text('Tooltip button');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(button));
    await mouse.down(tester.getCenter(button));
    await tester.pump(const Duration(milliseconds: 100));
    await mouse.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(focus.hasPrimaryFocus, isTrue);
    expect(find.text('Delayed tooltip'), findsNothing);
    await tester.pump(const Duration(milliseconds: 4800));
    await tester.pumpAndSettle();
    expect(find.text('Delayed tooltip'), findsOneWidget);
    await mouse.moveTo(Offset.zero);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(find.text('Delayed tooltip'), findsNothing);
    outside.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    expect(find.text('Delayed tooltip'), findsOneWidget);
    await mouse.removePointer();
  });

  for (final direction in TextDirection.values) {
    for (final side in [
      SeedHelpBubbleArrowPlacement.top,
      SeedHelpBubbleArrowPlacement.bottom,
      SeedHelpBubbleArrowPlacement.left,
      SeedHelpBubbleArrowPlacement.right,
    ]) {
      testWidgets('$direction $side keeps physical side and offset 24', (
        tester,
      ) async {
        await _mount(
          tester,
          Center(
            child: SeedHelpBubble(
              title: 'tip',
              arrowOffset: 24,
              maxWidth: 240,
              arrowPlacement: side,
            ),
          ),
          direction: direction,
        );
        final root = find.byType(SeedHelpBubble);
        final arrow = tester.getRect(
          find.descendant(
            of: root,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is CustomPaint && widget.size == const Size(12, 8),
            ),
          ),
        );
        final card = tester.getRect(
          find.descendant(of: root, matching: find.byType(DecoratedBox)).first,
        );
        switch (side) {
          case SeedHelpBubbleArrowPlacement.top:
            expect(arrow.bottom, closeTo(card.top, 0.01));
            expect(arrow.left - card.left, closeTo(24, 0.01));
          case SeedHelpBubbleArrowPlacement.bottom:
            expect(arrow.top, closeTo(card.bottom, 0.01));
            expect(arrow.left - card.left, closeTo(24, 0.01));
          case SeedHelpBubbleArrowPlacement.left:
            expect(arrow.right, closeTo(card.left, 0.01));
            expect(arrow.top - card.top, closeTo(24, 0.01));
          case SeedHelpBubbleArrowPlacement.right:
            expect(arrow.left, closeTo(card.right, 0.01));
            expect(arrow.top - card.top, closeTo(24, 0.01));
          case SeedHelpBubbleArrowPlacement.none:
            fail('Expected an arrow');
        }
      });
    }
  }

  testWidgets('right-placed RTL HelpBubble arrow points at its anchor', (
    tester,
  ) async {
    const anchor = ValueKey('anchor');
    await _mount(
      tester,
      Center(
        child: SeedHelpBubbleTrigger(
          open: true,
          title: 'Right placement',
          side: SeedOverlaySide.right,
          flip: false,
          skipAnimation: true,
          showCloseButton: false,
          triggerBuilder: (_, _, _) =>
              const SizedBox(key: anchor, width: 48, height: 48),
        ),
      ),
      direction: TextDirection.rtl,
    );
    final root = find.byType(SeedHelpBubble);
    final arrow = tester.getRect(
      find.descendant(
        of: root,
        matching: find.byWidgetPredicate(
          (widget) => widget is CustomPaint && widget.size == const Size(12, 8),
        ),
      ),
    );
    final card = tester.getRect(
      find.descendant(of: root, matching: find.byType(DecoratedBox)).first,
    );
    expect(arrow.right, closeTo(card.left, 0.01));
    expect(
      arrow.left - tester.getRect(find.byKey(anchor)).right,
      closeTo(4, 0.01),
    );
  });

  testWidgets('inactive kept-alive tab cannot own outside tap', (tester) async {
    final tabs = SeedTabsController();
    final first = SeedOverlayController();
    final second = SeedOverlayController();
    addTearDown(tabs.dispose);
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    await _mount(
      tester,
      SeedTabsView(
        controller: tabs,
        items: const [
          SeedTabItem(label: 'A'),
          SeedTabItem(label: 'B'),
        ],
        children: [
          for (final (name, controller) in [('A', first), ('B', second)])
            SizedBox(
              height: name == 'A' ? 240 : 320,
              child: Center(
                child: SeedPopoverTrigger(
                  controller: controller,
                  autoFocus: false,
                  closeOnFocusOut: false,
                  triggerBuilder: _trigger,
                  builder: (_) => SeedPopover(titleText: 'Popup $name'),
                ),
              ),
            ),
        ],
      ),
    );
    final popupA = find.text('Popup A').hitTestable();
    final popupB = find.text('Popup B').hitTestable();
    first.open();
    await tester.pumpAndSettle();
    final firstPosition = tester.getRect(popupA);
    tabs.animateTo(1);
    await tester.pumpAndSettle();
    expect(first.isOpen, isTrue);
    expect(popupA, findsNothing);
    second.open();
    await tester.pumpAndSettle();
    final secondPosition = tester.getRect(popupB);
    tabs.animateTo(0);
    await tester.pumpAndSettle();
    expect(popupA, findsOneWidget);
    expect(tester.getRect(popupA), firstPosition);
    expect(popupB, findsNothing);
    expect(first.isOpen, isTrue);
    expect(second.isOpen, isTrue);
    await tester.tapAt(_outside);
    await tester.pumpAndSettle();
    expect(first.isOpen, isFalse);
    expect(first.reason, SeedOverlayDismissReason.outside);
    expect(second.isOpen, isTrue);
    expect(popupB, findsNothing);
    tabs.animateTo(1);
    await tester.pumpAndSettle();
    expect(popupB, findsOneWidget);
    expect(tester.getRect(popupB), secondPosition);
    expect(second.isOpen, isTrue);
    await tester.tapAt(_outside);
    await tester.pumpAndSettle();
    expect(second.isOpen, isFalse);
    expect(second.reason, SeedOverlayDismissReason.outside);
  });
}
