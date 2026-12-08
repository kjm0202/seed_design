import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

FocusNode _itemFocus(WidgetTester tester, String label) => tester
    .widget<SeedPressable>(
      find.ancestor(of: find.text(label), matching: find.byType(SeedPressable)),
    )
    .focusNode!;

void main() {
  testWidgets('an empty standalone menu has no menu role', (tester) async {
    await tester.pumpWidget(
      seedAppSized(
        const SeedMenu(groups: [], semanticsLabel: 'Available actions'),
        width: 320,
      ),
    );
    expect(tester.takeException(), isNull);
    final node = tester.getSemantics(
      find.bySemanticsLabel('Available actions'),
    );
    expect(node.role, SemanticsRole.none);
  });

  for (final keyboard in [false, true]) {
    testWidgets('an empty menu can open and close, keyboard=$keyboard', (
      tester,
    ) async {
      final changes = <(bool, SeedOverlayDismissReason)>[];
      final groups = ValueNotifier<List<SeedMenuGroupData>>([]);
      addTearDown(groups.dispose);
      await tester.pumpWidget(
        seedAppTopLeft(
          SeedMenuTrigger(
            onOpenChange: (open, reason) => changes.add((open, reason)),
            triggerBuilder: (_, open, toggle) =>
                TextButton(onPressed: toggle, child: const Text('Actions')),
            builder: (_) => ValueListenableBuilder(
              valueListenable: groups,
              builder: (_, groups, _) =>
                  SeedMenu(groups: groups, semanticsLabel: 'Available actions'),
            ),
          ),
        ),
      );
      if (keyboard) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      } else {
        await tester.tap(find.text('Actions'));
      }
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(changes, [(true, SeedOverlayDismissReason.trigger)]);

      final surface = find.bySemanticsLabel('Available actions');
      expect(tester.getSemantics(surface).role, SemanticsRole.none);
      groups.value = const [SeedMenuGroupData(label: 'Editing', items: [])];
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getSemantics(surface).role, SemanticsRole.none);
      expect(find.text('Editing'), findsOneWidget);
      expect(find.bySemanticsLabel('Editing'), findsOneWidget);

      groups.value = const [
        SeedMenuGroupData(
          label: 'Editing',
          items: [SeedMenuItemData(label: 'Unavailable', enabled: false)],
        ),
      ];
      await tester.pumpAndSettle();
      expect(tester.getSemantics(surface).role, SemanticsRole.menu);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Unavailable')).role,
        SemanticsRole.menuItem,
      );
      groups.value = [];
      await tester.pumpAndSettle();
      expect(tester.getSemantics(surface).role, SemanticsRole.none);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(SeedMenu), findsNothing);
      expect(changes.last, (false, SeedOverlayDismissReason.escapeKey));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a floating action button can open an empty menu', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppCentered(
        const SeedFloatingActionButton.menu(
          icon: Icon(Icons.add),
          label: 'Create',
          groups: [],
        ),
      ),
    );
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(SeedMenu), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(SeedMenu), findsNothing);
  });

  testWidgets('holding a character cycles Menu actions', (tester) async {
    final chosen = <String>[];
    await tester.pumpWidget(
      seedAppCentered(
        SeedMenuTrigger(
          triggerBuilder: (_, open, toggle) =>
              TextButton(onPressed: toggle, child: const Text('Actions')),
          builder: (_) => SeedMenu(
            groups: [
              SeedMenuGroupData(
                items: [
                  for (final label in ['Alpha', 'Apple', 'Banana'])
                    SeedMenuItemData(
                      label: label,
                      onTap: () => chosen.add(label),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Actions'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(_itemFocus(tester, 'Banana').hasPrimaryFocus, isTrue);

    const key = LogicalKeyboardKey.keyA;
    await tester.sendKeyDownEvent(key, character: 'a');
    await tester.pump(const Duration(milliseconds: 250));
    final focusAfterDown = _itemFocus(tester, 'Alpha').hasPrimaryFocus;
    await tester.sendKeyRepeatEvent(key, character: 'a');
    await tester.pump();
    final focusAfterRepeat = _itemFocus(tester, 'Apple').hasPrimaryFocus;
    await tester.sendKeyUpEvent(key);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(chosen, ['Apple']);
    expect((focusAfterDown, focusAfterRepeat), (true, true));
  });

  for (final acrossGroups in [false, true]) {
    testWidgets('reordered focus follows the item, across=$acrossGroups', (
      tester,
    ) async {
      final selected = <String>[];
      final alpha = SeedMenuItemData(
        label: 'Alpha',
        onTap: () => selected.add('Alpha'),
      );
      final beta = SeedMenuItemData(
        label: 'Beta',
        onTap: () => selected.add('Beta'),
      );
      final items = [alpha, beta];
      final other = <SeedMenuItemData>[];
      final groups = [
        SeedMenuGroupData(items: items),
        if (acrossGroups) SeedMenuGroupData(items: other),
      ];
      final update = ValueNotifier(0);
      addTearDown(update.dispose);
      await tester.pumpWidget(
        seedAppTopLeft(
          SeedMenuTrigger(
            triggerBuilder: (_, open, toggle) =>
                TextButton(onPressed: toggle, child: const Text('Actions')),
            builder: (_) => ValueListenableBuilder(
              valueListenable: update,
              builder: (_, _, _) => SeedMenu(
                groups: groups,
                maxHeight: 136,
                closeOnSelect: false,
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Actions'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(_itemFocus(tester, 'Beta').hasPrimaryFocus, isTrue);

      items.remove(beta);
      if (acrossGroups) {
        items.insert(0, const SeedMenuItemData(label: 'New'));
        other.addAll(List.filled(20, const SeedMenuItemData(label: 'Other')));
        other.add(beta);
      } else {
        items.insert(0, beta);
      }
      update.value++;
      await tester.pumpAndSettle();
      final retainedFocus = _itemFocus(tester, 'Beta').hasPrimaryFocus;
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(selected, ['Beta']);
      expect(retainedFocus, isTrue);

      (acrossGroups ? other : items).remove(beta);
      update.value++;
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(selected, ['Beta']);
    });
  }

  group('Leaving the menu', () {
    for (final accepts in [true, false]) {
      testWidgets('Tab follows the reordered focus scope when the parent '
          '${accepts ? 'accepts' : 'refuses'} Menu dismissal', (tester) async {
        var open = false;
        var reordered = false;
        final before = FocusNode();
        final after = FocusNode();
        final reasons = <SeedOverlayDismissReason>[];
        addTearDown(before.dispose);
        addTearDown(after.dispose);
        await tester.pumpWidget(
          seedApp(
            StatefulBuilder(
              builder: (context, update) => FocusTraversalGroup(
                policy: OrderedTraversalPolicy(),
                child: Column(
                  children: [
                    FocusTraversalOrder(
                      order: NumericFocusOrder(reordered ? 3 : 1),
                      child: TextButton(
                        focusNode: before,
                        onPressed: () {},
                        child: const Text('First on page'),
                      ),
                    ),
                    FocusTraversalOrder(
                      order: const NumericFocusOrder(2),
                      child: FocusScope(
                        child: SizedBox(
                          width: 200,
                          child: SeedMenuTrigger(
                            open: open,
                            skipAnimation: true,
                            onOpenChange: (next, reason) {
                              if (!next) reasons.add(reason);
                              update(() {
                                if (!next) reordered = true;
                                if (next || accepts) open = next;
                              });
                            },
                            triggerBuilder: _trigger,
                            builder: (_) => const SeedMenu(
                              groups: [
                                SeedMenuGroupData(
                                  items: [SeedMenuItemData(label: 'Command')],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    FocusTraversalOrder(
                      order: NumericFocusOrder(reordered ? 1 : 3),
                      child: TextButton(
                        focusNode: after,
                        onPressed: () {},
                        child: const Text('Last on page'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.text('Command').hitTestable(), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(open, !accepts);
        expect(before.hasPrimaryFocus, isTrue);
        expect(after.hasFocus, isFalse);
        expect(reasons, [SeedOverlayDismissReason.focusOut]);

        if (!accepts) {
          expect(find.text('Command').hitTestable(), findsOneWidget);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(reasons, [
            SeedOverlayDismissReason.focusOut,
            SeedOverlayDismissReason.escapeKey,
          ]);
        }
      });
    }
  });
}

Widget _trigger(BuildContext context, bool open, VoidCallback toggle) =>
    TextButton(onPressed: toggle, child: const Text('Open'));
