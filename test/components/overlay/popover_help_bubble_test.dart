import 'dart:ui' show PointerDeviceKind, SemanticsAction;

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
  for (final kind in ['Menu', 'Popover', 'HelpBubble']) {
    testWidgets('$kind button owns expanded state and one tap action', (
      tester,
    ) async {
      var taps = 0;
      Widget trigger(BuildContext _, bool _, VoidCallback toggle) => SizedBox(
        width: 160,
        child: SeedButton(
          label: 'Show',
          onPressed: () {
            taps++;
            toggle();
          },
        ),
      );
      Widget popup(BuildContext _) => const Text('Content');
      await _mount(
        tester,
        Center(
          child: switch (kind) {
            'Menu' => SeedMenuTrigger(triggerBuilder: trigger, builder: popup),
            'Popover' => SeedPopoverTrigger(
              triggerBuilder: trigger,
              builder: popup,
            ),
            _ => SeedHelpBubbleTrigger(
              triggerBuilder: trigger,
              title: 'Content',
            ),
          },
        ),
      );
      final button = find.byType(SeedButton);
      for (final expanded in [false, true]) {
        final node = tester.getSemantics(button);
        expect(
          node,
          isSemantics(
            label: 'Show',
            isButton: true,
            hasTapAction: true,
            hasExpandedState: true,
            isExpanded: expanded,
          ),
        );
        node.owner!.performAction(node.id, SemanticsAction.tap);
        await tester.pumpAndSettle();
        expect(taps, expanded ? 2 : 1);
        expect(find.text('Content'), expanded ? findsNothing : findsOneWidget);
      }
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(taps, 3);
      expect(find.text('Content'), findsOneWidget);
    });
  }

  testWidgets('disabled trigger has expanded state without a tap action', (
    tester,
  ) async {
    await _mount(
      tester,
      Center(
        child: SeedPopoverTrigger(
          triggerBuilder: (_, _, _) =>
              const SeedButton(label: 'Unavailable', onPressed: null),
          builder: (_) => const Text('Content'),
        ),
      ),
    );
    expect(
      tester.getSemantics(find.byType(SeedButton)),
      isSemantics(
        label: 'Unavailable',
        isButton: true,
        isEnabled: false,
        hasTapAction: false,
        hasExpandedState: true,
        isExpanded: false,
      ),
    );
  });

  testWidgets(
    'explicit child nodes preserve independent popover trigger actions',
    (tester) async {
      final taps = <String>[];
      await _mount(
        tester,
        SeedPopoverTrigger(
          triggerBuilder: (_, _, toggle) => Semantics(
            explicitChildNodes: true,
            child: Row(
              children: [
                for (final label in ['Other', 'Open'])
                  TextButton(
                    onPressed: () {
                      taps.add(label);
                      if (label == 'Open') toggle();
                    },
                    child: Text(label),
                  ),
              ],
            ),
          ),
          builder: (_) => const Text('Content'),
        ),
      );
      for (final label in ['Other', 'Open']) {
        final node = tester.getSemantics(find.text(label));
        expect(node, isSemantics(label: label, hasTapAction: true));
        node.owner!.performAction(node.id, SemanticsAction.tap);
        await tester.pumpAndSettle();
        expect(taps, [label]);
        taps.clear();
      }
      expect(find.text('Content'), findsOneWidget);
    },
  );

  for (final kind in ['Menu', 'Popover', 'HelpBubble']) {
    testWidgets('$kind returns to the opener and tabs past the trigger group', (
      tester,
    ) async {
      final opener = FocusNode();
      final after = FocusNode();
      addTearDown(opener.dispose);
      addTearDown(after.dispose);
      final reasons = <SeedOverlayDismissReason>[];
      void changed(bool open, SeedOverlayDismissReason reason) {
        if (!open) reasons.add(reason);
      }

      Widget trigger(BuildContext _, bool _, VoidCallback toggle) => Semantics(
        explicitChildNodes: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(onPressed: () {}, child: const Text('Other')),
            TextButton(
              focusNode: opener,
              onPressed: toggle,
              child: const Text('Open'),
            ),
            TextButton(onPressed: () {}, child: const Text('More')),
            const TextButton(onPressed: null, child: Text('Disabled')),
          ],
        ),
      );
      await _mount(
        tester,
        Column(
          children: [
            switch (kind) {
              'Menu' => SeedMenuTrigger(
                triggerBuilder: trigger,
                onOpenChange: changed,
                builder: (_) => const SeedMenu(
                  groups: [
                    SeedMenuGroupData(items: [SeedMenuItemData(label: 'Item')]),
                  ],
                ),
              ),
              'Popover' => SeedPopoverTrigger(
                triggerBuilder: trigger,
                onOpenChange: changed,
                builder: (_) => const Text('Content'),
              ),
              _ => SeedHelpBubbleTrigger(
                triggerBuilder: trigger,
                onOpenChange: changed,
                title: 'Content',
                showCloseButton: false,
              ),
            },
            const SizedBox(height: 200),
            TextButton(
              focusNode: after,
              onPressed: () {},
              child: const Text('After'),
            ),
          ],
        ),
      );
      opener.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      if (kind == 'HelpBubble') {
        expect(opener.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
      }
      expect(opener.hasFocus, isFalse);
      if (kind != 'Menu') {
        expect(
          Focus.of(tester.element(find.text('Content'))).hasPrimaryFocus,
          isTrue,
        );
      }
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(opener.hasPrimaryFocus, isTrue);
      expect(reasons, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(opener.hasFocus, isFalse);
      expect(after.hasFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(after.hasPrimaryFocus, isTrue);
      expect(reasons, [SeedOverlayDismissReason.focusOut]);
    });
  }

  testWidgets('HelpBubble Tab visits the surface before its close button', (
    tester,
  ) async {
    final trigger = FocusNode();
    final after = FocusNode();
    addTearDown(trigger.dispose);
    addTearDown(after.dispose);
    final reasons = <SeedOverlayDismissReason>[];
    await _mount(
      tester,
      Column(
        children: [
          SeedHelpBubbleTrigger(
            triggerBuilder: (_, _, toggle) => TextButton(
              focusNode: trigger,
              onPressed: toggle,
              child: const Text('Open'),
            ),
            title: 'Help',
            onOpenChange: (open, reason) {
              if (!open) reasons.add(reason);
            },
          ),
          const SizedBox(height: 200),
          TextButton(
            focusNode: after,
            onPressed: () {},
            child: const Text('After'),
          ),
        ],
      ),
    );
    trigger.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(trigger.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(Focus.of(tester.element(find.text('Help'))).hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(
      Focus.of(tester.element(find.byIcon(Icons.close_rounded)))
          .hasPrimaryFocus,
      isTrue,
    );
    expect(reasons, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(after.hasPrimaryFocus, isTrue);
    expect(reasons, [SeedOverlayDismissReason.focusOut]);
  });

  testWidgets('controlled child gets one dismissal per parent exit', (
    tester,
  ) async {
    final closes = <SeedOverlayDismissReason>[];
    Future<void> render(bool open, SeedOverlaySide side) => _mount(
      tester,
      SeedOverlayScope(
        close: (_) {},
        isOpen: open,
        isPopover: true,
        side: side,
        child: SeedPopoverTrigger(
          open: true,
          autoFocus: false,
          triggerBuilder: _trigger,
          onOpenChange: (open, reason) {
            if (!open) closes.add(reason);
          },
          builder: (_) => const SeedPopover(titleText: 'Child'),
        ),
      ),
    );
    await render(true, SeedOverlaySide.top);
    await render(false, SeedOverlaySide.top);
    await render(false, SeedOverlaySide.bottom);
    expect(closes, [SeedOverlayDismissReason.parentClosed]);
    await render(true, SeedOverlaySide.bottom);
    await render(false, SeedOverlaySide.bottom);
    expect(closes, List.filled(2, SeedOverlayDismissReason.parentClosed));
  });

  testWidgets('shared toolbar accepts taps and focus until focus leaves it', (
    tester,
  ) async {
    final toolbar = FocusNode();
    final first = FocusNode();
    final second = FocusNode();
    final outside = FocusNode();
    for (final node in [toolbar, first, second, outside]) {
      addTearDown(node.dispose);
    }
    final closes = <SeedOverlayDismissReason>[];
    Object? group;
    Future<void> render() => _mount(
      tester,
      Column(
        children: [
          TapRegion(
            groupId: group,
            child: Focus(
              focusNode: toolbar,
              canRequestFocus: false,
              child: Row(
                children: [
                  TextButton(
                    focusNode: first,
                    onPressed: first.requestFocus,
                    child: const Text('First'),
                  ),
                  TextButton(
                    focusNode: second,
                    onPressed: second.requestFocus,
                    child: const Text('Second'),
                  ),
                ],
              ),
            ),
          ),
          TextButton(
            focusNode: outside,
            onPressed: () {},
            child: const Text('Outside'),
          ),
          SeedPopoverTrigger(
            defaultOpen: true,
            sharedFocusNode: toolbar,
            triggerBuilder: _trigger,
            onOpenChange: (open, reason) {
              if (!open) closes.add(reason);
            },
            builder: (context) {
              group = SeedOverlayScope.maybeOf(context)!.tapGroup;
              return const SeedPopover(titleText: 'Child');
            },
          ),
        ],
      ),
    );
    await render();
    expect(group, isNotNull);
    await render();
    await tester.tap(find.text('First'));
    await tester.pumpAndSettle();
    expect(first.hasPrimaryFocus, isTrue);
    second.requestFocus();
    await tester.pumpAndSettle();
    expect(second.hasPrimaryFocus, isTrue);
    expect(closes, isEmpty);
    outside.requestFocus();
    await tester.pumpAndSettle();
    expect(closes, [SeedOverlayDismissReason.focusOut]);
    expect(outside.hasPrimaryFocus, isTrue);
  });

  testWidgets('closing a modal requests dismissal of a controlled popover', (
    tester,
  ) async {
    final modal = SeedOverlayController();
    addTearDown(modal.dispose);
    final closes = <SeedOverlayDismissReason>[];
    await _mount(
      tester,
      Center(
        child: SeedDialogTrigger(
          controller: modal,
          responsive: false,
          triggerBuilder: _trigger,
          builder: (_) => SeedDialog(
            title: 'Parent',
            content: SeedPopoverTrigger(
              open: true,
              autoFocus: false,
              triggerBuilder: _trigger,
              onOpenChange: (open, reason) {
                if (!open) closes.add(reason);
              },
              builder: (_) => const SeedPopover(titleText: 'Child'),
            ),
          ),
        ),
      ),
    );
    modal.open();
    await tester.pumpAndSettle();
    expect(find.text('Child'), findsOneWidget);
    modal.close();
    await tester.pumpAndSettle();
    expect(closes, [SeedOverlayDismissReason.parentClosed]);
    expect(find.text('Child'), findsNothing);
  });

  testWidgets('a direct focus move out of a menu requests dismissal once', (
    tester,
  ) async {
    final external = FocusNode();
    addTearDown(external.dispose);
    final closes = <SeedOverlayDismissReason>[];
    await _mount(
      tester,
      Column(
        children: [
          SeedMenuTrigger(
            defaultOpen: true,
            triggerBuilder: _trigger,
            onOpenChange: (open, reason) {
              if (!open) closes.add(reason);
            },
            builder: (_) => const SeedMenu(
              groups: [
                SeedMenuGroupData(items: [SeedMenuItemData(label: 'Option')]),
              ],
            ),
          ),
          TextButton(
            focusNode: external,
            onPressed: () {},
            child: const Text('Elsewhere'),
          ),
        ],
      ),
    );
    expect(find.text('Option'), findsOneWidget);
    external.requestFocus();
    await tester.pumpAndSettle();
    expect(external.hasPrimaryFocus, isTrue);
    expect(closes, [SeedOverlayDismissReason.focusOut]);
    expect(find.text('Option'), findsNothing);
  });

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
    final retained = find.text('Child bubble', skipOffstage: false);
    expect(retained, findsOneWidget);
    expect(find.text('Child bubble'), findsNothing);
    child.open();
    await tester.pumpAndSettle();
    expect(find.text('Child bubble').hitTestable(), findsOneWidget);
    await tester.tapAt(_outside);
    await tester.pumpAndSettle();
    expect(child.isOpen, isFalse);
    expect(parent.isOpen, isTrue);
    expect(closed, ['child:outside']);
    expect(retained, findsOneWidget);
    expect(find.text('Child bubble'), findsNothing);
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
