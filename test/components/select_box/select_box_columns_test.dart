import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  testWidgets('a stretched horizontal trigger centers above its footer', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppSized(
        const SeedSelectBoxGroup(
          columns: 2,
          children: [
            SeedSelectBox(
              title: 'A',
              layout: SeedSelectBoxLayout.horizontal,
              footerVisibility: SeedSelectBoxFooterVisibility.always,
              footer: SizedBox(key: ValueKey('footer'), height: 24),
            ),
            SeedSelectBox(title: 'B', customContent: SizedBox(height: 100)),
          ],
        ),
      ),
    );
    final card = tester.getRect(find.byType(SeedSelectBox).first);
    final footer = tester.getRect(find.byKey(const ValueKey('footer')));
    expect(footer.bottom, card.bottom);
    expect(
      tester.getCenter(find.text('A')).dy,
      closeTo((card.top + footer.top) / 2, 0.01),
    );
  });

  testWidgets('overflowing cards and dynamic content share a finite height', (
    tester,
  ) async {
    Widget group(double height) => seedAppSized(
      SingleChildScrollView(
        child: SeedSelectBoxGroup(
          columns: 2,
          children: [
            Stack(
              children: [
                ClipRect(
                  child: OverflowBox(
                    minWidth: 180,
                    maxWidth: 180,
                    child: SizedBox(height: height),
                  ),
                ),
                const Positioned.fill(child: SizedBox()),
              ],
            ),
            LayoutBuilder(
              builder: (context, constraints) => const SizedBox(height: 64),
            ),
          ],
        ),
      ),
    );

    for (final height in [32.0, 96.0, 48.0]) {
      await tester.pumpWidget(group(height));
      final grid = find.byType(SeedSelectBoxGroup);
      final stack = find.descendant(of: grid, matching: find.byType(Stack));
      final expectedHeight = height < 64 ? 64.0 : height;
      expect(tester.getSize(stack), Size(144, expectedHeight));
      expect(tester.getSize(grid).height, expectedHeight);
    }
  });

  for (final (before, after, selectedTitle) in [
    (1, 2, 'B'),
    (2, 1, 'B'),
    (2, 3, 'C'),
    (3, 2, 'C'),
    (null, 2, 'B'),
    (2, null, 'B'),
  ]) {
    final transition = '${before ?? 'default'} → ${after ?? 'default'}';
    testWidgets('preserves a checked card across $transition columns', (
      tester,
    ) async {
      final changes = <bool>[];
      final titles = selectedTitle == 'B' ? ['A', 'B'] : ['A', 'B', 'C', 'D'];
      final selected = find.byKey(ValueKey(selectedTitle));
      final pressable = find.descendant(
        of: selected,
        matching: find.byType(SeedPressable),
      );

      Widget group(int? columns) => seedAppSized(
        SeedSelectBoxGroup(
          columns: columns,
          children: [
            for (final title in titles)
              SeedSelectBox(
                key: ValueKey(title),
                title: title,
                onCheckedChange: changes.add,
              ),
          ],
        ),
      );

      await tester.pumpWidget(group(before));
      await tester.tap(find.text(selectedTitle));
      await tester.pumpAndSettle();
      final state = tester.state(selected);
      final originalPosition = tester.getTopLeft(selected);
      expect(tester.widget<SeedPressable>(pressable).checked, isTrue);
      expect(changes, [true]);

      await tester.pumpWidget(group(after));
      expect(tester.getTopLeft(selected), isNot(originalPosition));
      expect(changes, [true]);
      expect(
        (
          tester.state(selected),
          tester.widget<SeedPressable>(pressable).checked,
        ),
        (state, true),
      );

      await tester.tap(find.text(selectedTitle));
      await tester.pumpAndSettle();
      expect(tester.widget<SeedPressable>(pressable).checked, isFalse);
      expect(changes, [true, false]);
    });
  }

  testWidgets('radio selection and focus survive a column change', (
    tester,
  ) async {
    final changes = <Object?>[];
    Widget group(int columns) => seedAppSized(
      SeedSelectBoxGroup.radio(
        columns: columns,
        onValueChange: changes.add,
        children: const [
          SeedSelectBox(title: 'A', value: 'a'),
          SeedSelectBox(key: ValueKey('b'), title: 'B', value: 'b'),
        ],
      ),
    );

    final pressables = find.byType(SeedPressable);
    final selected = find.descendant(
      of: find.byKey(const ValueKey('b')),
      matching: pressables,
    );
    await tester.pumpWidget(group(1));
    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    final focus = tester.widget<SeedPressable>(selected).focusNode!;
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);

    await tester.pumpWidget(group(2));
    final card = tester.widget<SeedPressable>(selected);
    expect(card.checked, isTrue);
    expect(card.focusNode, same(focus));
    expect(focus.hasPrimaryFocus, isTrue);
    expect(changes, ['b']);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(changes, ['b', 'a']);
    expect(tester.widget<SeedPressable>(pressables.first).checked, isTrue);
  });

  testWidgets('one column keeps the natural height of each card', (
    tester,
  ) async {
    Widget group(int columns) => seedAppSized(
      SizedBox(
        height: 320,
        child: SeedSelectBoxGroup(
          columns: columns,
          children: [
            const SeedSelectBox(title: 'Short'),
            SeedSelectBox(
              title: 'Tall',
              customContent: LayoutBuilder(
                builder: (context, constraints) => const SizedBox(height: 72),
              ),
            ),
          ],
        ),
      ),
    );

    final cards = find.byType(SeedSelectBox);
    await tester.pumpWidget(group(1));
    final short = tester.getRect(cards.first);
    final tall = tester.getRect(cards.last);
    expect(short.width, 300);
    expect(tall.width, 300);
    expect(tall.height, greaterThan(short.height));
    expect(tall.top, short.bottom + 12);

    await tester.pumpWidget(group(2));
    expect(
      tester.getSize(cards.first).height,
      tester.getSize(cards.last).height,
    );
    await tester.pumpWidget(group(1));
    expect(tester.getRect(cards.first), short);
    expect(tester.getRect(cards.last), tall);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one column supports flex children without Directionality', (
    tester,
  ) async {
    const flexChild = ValueKey('flex child');
    await tester.pumpWidget(
      const Center(
        child: SizedBox(
          width: 200,
          height: 100,
          child: SeedSelectBoxGroup(
            columns: 1,
            children: [
              SizedBox(height: 20),
              Expanded(child: SizedBox(key: flexChild)),
            ],
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byKey(flexChild)), const Size(200, 68));
    expect(tester.takeException(), isNull);
  });
}
