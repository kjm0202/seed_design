import 'dart:collection';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  testWidgets('grandchild taps are inside every ancestor menu', (tester) async {
    final closes = <(String, SeedOverlayDismissReason)>[];
    var outerGroupOutsideTaps = 0;
    var leafTaps = 0;

    Widget menu(String name, WidgetBuilder builder) => SeedMenuTrigger(
      side: SeedOverlaySide.right,
      gap: 12,
      skipAnimation: true,
      triggerBuilder: (_, open, toggle) =>
          TextButton(onPressed: toggle, child: Text(name)),
      onOpenChange: (open, reason) {
        if (!open) closes.add((name, reason));
      },
      builder: builder,
    );

    await tester.pumpWidget(
      seedAppTopLeft(
        menu(
          'Outer',
          (context) => TapRegion(
            groupId: SeedOverlayScope.maybeOf(context)!.tapGroup,
            onTapOutside: (_) => outerGroupOutsideTaps++,
            child: menu(
              'Middle',
              (_) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  menu(
                    'Inner',
                    (_) => SeedMenu(
                      closeOnSelect: false,
                      groups: [
                        SeedMenuGroupData(
                          items: [
                            SeedMenuItemData(
                              label: 'Leaf action',
                              onTap: () => leafTaps++,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Text('Middle surface'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    for (final name in ['Outer', 'Middle', 'Inner']) {
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }
    expect(outerGroupOutsideTaps, 0);

    // Observe the outer group directly as well as the public close callback.
    // The topmost-layer dismissal policy can suppress an outside callback.
    await tester.tap(find.text('Leaf action'));
    await tester.pumpAndSettle();
    expect(leafTaps, 1);
    expect(closes, isEmpty);
    expect(outerGroupOutsideTaps, 0);
    expect(find.text('Leaf action').hitTestable(), findsOneWidget);

    await tester.tap(find.text('Middle surface'));
    await tester.pumpAndSettle();
    expect(closes, [('Inner', SeedOverlayDismissReason.outside)]);
    expect(outerGroupOutsideTaps, 0);
    expect(find.text('Middle surface').hitTestable(), findsOneWidget);
  });

  testWidgets('mounts visible rows and reuses the keyboard index', (
    tester,
  ) async {
    var activated = -1;
    final items = _CountedItems([
      for (var index = 0; index < 500; index++)
        SeedMenuItemData(
          label: 'Command $index',
          onTap: () => activated = index,
        ),
    ]);
    final groups = [SeedMenuGroupData(items: items)];
    Widget buildMenu() =>
        seedAppCentered(SeedMenu(closeOnSelect: false, groups: groups));
    await tester.pumpWidget(buildMenu());
    final root = FocusManager.instance.rootScope.descendants.singleWhere(
      (node) => node.debugLabel == 'SeedMenu',
    );
    root.requestFocus();
    await tester.pumpAndSettle();
    final rows = find.descendant(
      of: find.byType(SeedMenu),
      matching: find.byType(SeedPressable),
    );
    final mounted = rows.evaluate().length;
    final hitTestable = rows.hitTestable().evaluate().length;
    final viewport = tester.getSize(find.byType(Scrollable)).height;
    final arrowReads = <int>[];
    for (var i = 0; i < 3; i++) {
      items.reads = 0;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      arrowReads.add(items.reads);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    // Keep the operation counts comparable without depending on a font metric
    // or the framework's exact cache extent.
    expect(hitTestable, greaterThan(0));
    expect(mounted, lessThan(50));
    expect(viewport, lessThanOrEqualTo(480));
    expect(arrowReads, [0, 0, 0]);
    expect(activated, 2);

    // Traverse the complete scrollable list in both directions. The loop must
    // reach offscreen rows without rereading the consumer's input list.
    items.reads = 0;
    for (var i = 3; i <= 500; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
    }
    expect(find.text('Command 0').hitTestable(), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(find.text('Command 499').hitTestable(), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(activated, 499);
    for (var i = 498; i >= 0; i--) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(activated, 0);
    expect(items.reads, 0);
    expect(rows.evaluate().length, lessThan(50));

    // Pointer scrolling keeps the last focused item as the keyboard origin.
    await tester.drag(find.byType(Scrollable), const Offset(0, -350));
    await tester.pumpAndSettle();
    expect(find.text('Command 0').hitTestable(), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(find.text('Command 1').hitTestable(), findsOneWidget);

    items.values[2] = const SeedMenuItemData(
      label: 'Command 2',
      enabled: false,
    );
    await tester.pumpWidget(buildMenu());
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(activated, 3);
  });

  testWidgets('reveals variable-height matches across menu groups', (
    tester,
  ) async {
    final chosen = <String>[];
    await tester.pumpWidget(
      seedAppCentered(
        SeedMenuTrigger(
          triggerBuilder: (_, open, toggle) =>
              TextButton(onPressed: toggle, child: const Text('Commands')),
          builder: (_) => SeedMenu(
            maxHeight: 160,
            closeOnSelect: false,
            groups: [
              SeedMenuGroupData(
                label: 'Top group',
                items: [
                  SeedMenuItemData(
                    label: 'First',
                    onTap: () => chosen.add('First'),
                  ),
                  for (var i = 0; i < 25; i++)
                    const SeedMenuItemData(
                      label: 'Unavailable',
                      enabled: false,
                    ),
                ],
              ),
              SeedMenuGroupData(
                label: 'Lower group',
                items: [
                  for (var i = 0; i < 25; i++)
                    SeedMenuItemData(
                      label: 'Command $i',
                      enabled: false,
                      description: i.isEven
                          ? 'A longer description\nwith variable height'
                          : null,
                    ),
                  SeedMenuItemData(
                    label: 'Remote',
                    typeaheadLabel: 'Zebra',
                    onTap: () => chosen.add('Remote'),
                  ),
                  const SeedMenuItemData(
                    label: 'Disabled tail',
                    enabled: false,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Commands'));
    await tester.pumpAndSettle();
    expect(find.text('Remote'), findsNothing);
    await _sendCharacter(tester, LogicalKeyboardKey.keyZ, 'z');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Remote').hitTestable(), findsOneWidget);
    expect(chosen, ['Remote']);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    expect(find.text('First').hitTestable(), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(find.text('Remote').hitTestable(), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(find.text('Remote').hitTestable(), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(chosen, ['Remote', 'Remote']);
  });

  for (final (keys, pause, expected) in [
    ('openl', 600, 'Link'),
    ('aa', 600, 'Aaron'),
    ('za', 600, 'Aaron'),
    ('ap', 600, 'April'),
    ('ap', 751, 'Peach'),
  ]) {
    testWidgets(
      'typeahead matches $keys to $expected at ${pause}ms intervals',
      (tester) async {
        String? selected;
        await tester.pumpWidget(
          seedAppCentered(
            SeedMenuTrigger(
              triggerBuilder: (_, open, toggle) =>
                  SeedButton(label: 'Show', onPressed: toggle),
              builder: (_) => SeedMenu(
                groups: [
                  SeedMenuGroupData(
                    items: [
                      for (final label in [
                        'Aaron',
                        'Alice',
                        'April',
                        'Peach',
                        'File',
                        'Link',
                      ])
                        SeedMenuItemData(
                          label: label == 'File' || label == 'Link'
                              ? 'Open'
                              : label,
                          description: label == 'File' || label == 'Link'
                              ? label
                              : null,
                          onTap: () => selected = label,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.tap(find.text('Show'));
        await tester.pumpAndSettle();
        for (final character in keys.split('')) {
          final key = LogicalKeyboardKey.findKeyByKeyId(
            character.codeUnitAt(0),
          )!;
          await _sendCharacter(tester, key, character);
          await tester.pump(Duration(milliseconds: pause));
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(selected, expected);
      },
    );
  }

  testWidgets('typeahead cycles, skips disabled matches and times out', (
    tester,
  ) async {
    final chosen = <String>[];
    await tester.pumpWidget(
      seedAppCentered(
        SeedMenuTrigger(
          triggerBuilder: (_, open, toggle) =>
              SeedButton(label: 'Open', onPressed: toggle),
          builder: (_) => SeedMenu(
            groups: [
              SeedMenuGroupData(
                items: [
                  const SeedMenuItemData(label: 'One', typeaheadLabel: 'Apple'),
                  const SeedMenuItemData(
                    label: 'Disabled',
                    typeaheadLabel: 'Apricot',
                    enabled: false,
                  ),
                  const SeedMenuItemData(
                    label: 'Two',
                    typeaheadLabel: 'Avocado',
                  ),
                  SeedMenuItemData(
                    label: 'Three',
                    typeaheadLabel: 'Banana',
                    onTap: () => chosen.add('Three'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    Future<String?> key(LogicalKeyboardKey key, String character) async {
      await _sendCharacter(tester, key, character);
      return tester
          .widgetList<SeedPressable>(find.byType(SeedPressable))
          .where((row) => row.focusNode?.hasPrimaryFocus ?? false)
          .map((row) {
            final label = find.descendant(
              of: find.byWidget(row),
              matching: find.byType(Text),
            );
            return tester.widget<Text>(label).data;
          })
          .firstOrNull;
    }

    final sequence = [
      await key(LogicalKeyboardKey.keyA, 'a'),
      await key(LogicalKeyboardKey.keyA, 'a'),
    ];
    await tester.pump(const Duration(milliseconds: 749));
    sequence.add(await key(LogicalKeyboardKey.keyB, 'b'));
    await tester.pump(const Duration(milliseconds: 751));
    sequence.add(await key(LogicalKeyboardKey.keyB, 'b'));
    expect(sequence, ['One', 'Two', 'Two', 'Three']);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(chosen, ['Three']);
    expect(find.byType(SeedMenu), findsNothing);
  });
}

Future<void> _sendCharacter(
  WidgetTester tester,
  LogicalKeyboardKey key,
  String character,
) async {
  await tester.sendKeyDownEvent(key, character: character);
  await tester.sendKeyUpEvent(key);
  await tester.pump();
}

class _CountedItems extends ListBase<SeedMenuItemData> {
  _CountedItems(this.values);

  final List<SeedMenuItemData> values;
  int reads = 0;

  @override
  int get length => values.length;

  @override
  set length(int value) => throw UnsupportedError('Read only');

  @override
  SeedMenuItemData operator [](int index) {
    reads++;
    return values[index];
  }

  @override
  void operator []=(int index, SeedMenuItemData value) =>
      throw UnsupportedError('Read only');
}
