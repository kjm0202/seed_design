import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

void main() {
  testWidgets(
    'untitled dialog names itself and items override group alignment',
    (tester) async {
      const first = SeedMenuItemData(label: 'Left');
      const second = SeedMenuItemData(label: 'Center');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showSeedMenuSheet<void>(
                  context: context,
                  semanticsLabel: 'Post actions',
                  labelAlign: TextAlign.center,
                  groupLabelAlignments: const [TextAlign.start],
                  itemLabelAlignments: const {second: TextAlign.center},
                  groups: const [
                    SeedMenuGroupData(items: [first, second]),
                  ],
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Post actions'), findsOneWidget);
      expect(find.text('Post actions'), findsNothing);
      expect(tester.widget<Text>(find.text('Left')).textAlign, TextAlign.start);
      expect(
        tester.widget<Text>(find.text('Center')).textAlign,
        TextAlign.center,
      );
      for (final (label, top, bottom) in [
        ('Left', 16.0, 0.0),
        ('Center', 0.0, 16.0),
      ]) {
        final row = tester.widget<SeedPressable>(
          find.ancestor(
            of: find.text(label),
            matching: find.byType(SeedPressable),
          ),
        );
        expect(row.focusRingInside, isTrue);
        expect(
          row.focusBorderRadius,
          BorderRadius.vertical(
            top: Radius.circular(top),
            bottom: Radius.circular(bottom),
          ),
        );
      }
    },
  );

  testWidgets('Tab reveals and focuses the hidden MenuSheet close action', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 700);
    tester.view.padding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.reset);
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showSeedMenuSheet<void>(
                context: context,
                closeOnSelect: false,
                showCancelButton: false,
                cancelLabel: 'Dismiss choices',
                groups: [
                  SeedMenuGroupData(
                    items: [
                      SeedMenuItemData(
                        label: 'Action',
                        onTap: () => selected++,
                      ),
                      SeedMenuItemData(
                        label: 'Another action',
                        onTap: () => selected += 10,
                      ),
                    ],
                  ),
                ],
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Dismiss choices'), findsNothing);
    final close = find.bySemanticsLabel('Dismiss choices');
    expect(close, findsOneWidget);
    expect(
      tester
          .getSemantics(close)
          .getSemanticsData()
          .hasAction(SemanticsAction.tap),
      isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(selected, 1);

    Future<FocusNode?> move({bool reverse = false}) async {
      if (reverse) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      if (reverse) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      return primaryFocus;
    }

    final first = primaryFocus;
    final last = await move();
    expect(last, isNot(same(first)));
    final dismiss = await move();
    expect(tester.getBottomRight(close).dy, lessThanOrEqualTo(700 - 24));
    final closeWasVisible = find
        .text('Dismiss choices')
        .hitTestable()
        .evaluate()
        .isNotEmpty;
    final closeFocus = tester
        .getSemantics(close)
        .getSemanticsData()
        .flagsCollection
        .isFocused;
    expect(await move(), same(first));
    expect(await move(reverse: true), same(dismiss));
    expect(await move(reverse: true), same(last));
    expect(await move(), same(dismiss));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(selected, 1);
    expect(closeWasVisible, isTrue);
    expect(closeFocus, Tristate.isTrue);
    expect(find.byType(SeedMenuSheet), findsNothing);
  });

  testWidgets(
    'reordering open MenuSheet actions keeps focus and Enter on the same action',
    (tester) async {
      final activated = <String>[];
      final alpha = SeedMenuItemData(
        label: 'Alpha',
        onTap: () => activated.add('Alpha'),
      );
      final beta = SeedMenuItemData(
        label: 'Beta',
        onTap: () => activated.add('Beta'),
      );
      final items = ValueNotifier([alpha, beta]);
      addTearDown(items.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SeedMenuSheetTrigger(
              skipAnimation: true,
              triggerBuilder: (_, _, toggle) =>
                  TextButton(onPressed: toggle, child: const Text('Open')),
              builder: (_) => ValueListenableBuilder(
                valueListenable: items,
                builder: (_, value, _) => SeedMenuSheet(
                  groups: [SeedMenuGroupData(items: value)],
                  closeOnSelect: false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 2; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
      }
      bool focused(String label) =>
          tester
              .getSemantics(find.bySemanticsLabel(label))
              .getSemanticsData()
              .flagsCollection
              .isFocused ==
          Tristate.isTrue;
      expect(focused('Beta'), isTrue);
      items.value = [beta, alpha];
      await tester.pumpAndSettle();
      final betaKeptFocus = focused('Beta');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(activated, ['Beta']);
      expect(betaKeptFocus, isTrue);
      items.value = [beta, alpha, alpha];
      await tester.pumpAndSettle();
      expect(focused('Beta'), isTrue);
      expect(find.byType(SeedMenuSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
