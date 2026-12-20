import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  testWidgets('wrapped alignment changes keep local state and focus', (
    tester,
  ) async {
    Widget stack(CrossAxisAlignment alignment) => seedAppCentered(
      SeedHStack(
        wrap: true,
        crossAxisAlignment: alignment,
        children: const [
          SizedBox(width: 120, child: TextField(key: Key('input'))),
          SizedBox(key: Key('peer'), width: 40, height: 100),
        ],
      ),
    );

    await tester.pumpWidget(stack(CrossAxisAlignment.center));
    final input = find.byKey(const Key('input'));
    final peer = find.byKey(const Key('peer'));
    expect(tester.getCenter(input).dy, tester.getCenter(peer).dy);
    await tester.enterText(input, 'seed');
    final editable = find.byType(EditableText);
    final state = tester.state(editable);
    for (final alignment in [
      CrossAxisAlignment.stretch,
      CrossAxisAlignment.start,
      CrossAxisAlignment.stretch,
      CrossAxisAlignment.center,
    ]) {
      await tester.pumpWidget(stack(alignment));
      expect(tester.state(editable), same(state));
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      expect(find.text('seed'), findsOneWidget);
      final field = tester.getRect(input);
      final sibling = tester.getRect(peer);
      if (alignment == CrossAxisAlignment.start) {
        expect(field.top, sibling.top);
      } else {
        expect(field.center.dy, sibling.center.dy);
      }
      expect(
        field.height,
        alignment == CrossAxisAlignment.stretch ? equals(100.0) : lessThan(100),
      );
    }
  });

  testWidgets('wrapped stretch respects each run in both directions', (
    tester,
  ) async {
    for (final reverse in [false, true]) {
      await tester.pumpWidget(
        seedAppCentered(
          SizedBox(
            width: 100,
            child: SeedHStack(
              wrap: true,
              wrapReverse: reverse,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: const [
                SeedBox(
                  key: Key('first'),
                  width: 50,
                  child: SizedBox(height: 20),
                ),
                SizedBox(width: 50, height: 48),
                SizedBox(key: Key('last'), width: 50, height: 24),
              ],
            ),
          ),
        ),
      );
      final first = tester.getRect(find.byKey(const Key('first')));
      final last = tester.getRect(find.byKey(const Key('last')));
      expect(first.height, 48);
      expect(last.height, 24);
      expect(first.top - last.top, reverse ? 24 : -48);
    }
  });

  testWidgets('zero-size runs stay separate when stretching without a gap', (
    tester,
  ) async {
    for (final axis in Axis.values) {
      for (final reverse in [false, true]) {
        final horizontal = axis == Axis.horizontal;
        Widget item(String name, double extent) => SizedBox(
          key: Key(name),
          width: horizontal ? 100 : extent,
          height: horizontal ? extent : 100,
        );
        await tester.pumpWidget(
          seedAppCentered(
            SizedBox(
              width: horizontal ? 100 : null,
              height: horizontal ? null : 100,
              child: SeedFlex(
                direction: axis,
                wrap: true,
                wrapReverse: reverse,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  item('before', 0),
                  item('full', 24),
                  item('after', 0),
                ],
              ),
            ),
          ),
        );
        final full = tester.getRect(find.byKey(const Key('full')));
        expect(
          full.size,
          horizontal ? const Size(100, 24) : const Size(24, 100),
        );
        for (final name in ['before', 'after']) {
          final empty = tester.getRect(find.byKey(Key(name)));
          expect(
            empty.size,
            horizontal ? const Size(100, 0) : const Size(0, 100),
          );
          final trailing = (name == 'after') != reverse;
          expect(
            empty.topLeft,
            !trailing
                ? full.topLeft
                : horizontal
                ? full.bottomLeft
                : full.topRight,
          );
        }
      }
    }
  });

  testWidgets('a constraint-dependent child stays inside its stretched run', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppCentered(
        SeedHStack(
          wrap: true,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              key: const Key('adaptive'),
              builder: (context, constraints) => SizedBox(
                width: 40,
                height: constraints.minHeight == 0 ? 20 : 80,
              ),
            ),
            const SizedBox(width: 40, height: 48),
          ],
        ),
      ),
    );
    expect(
      tester.getSize(find.byKey(const Key('adaptive'))),
      const Size(40, 48),
    );
    expect(tester.getSize(find.byType(SeedHStack)), const Size(80, 48));
  });

  for (final axis in Axis.values) {
    testWidgets('stretched $axis run follows child-only size changes', (
      tester,
    ) async {
      final horizontal = axis == Axis.horizontal;
      var extent = 20.0;
      late StateSetter update;
      Widget item(String name, double cross) => SizedBox(
        key: Key(name),
        width: horizontal ? 48 : cross,
        height: horizontal ? cross : 48,
      );
      await tester.pumpWidget(
        seedAppCentered(
          SizedBox(
            width: horizontal ? 100 : null,
            height: horizontal ? null : 100,
            child: SeedFlex(
              direction: axis,
              wrap: true,
              gap: 4,
              wrapReverse: true,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StatefulBuilder(
                  builder: (context, setState) {
                    update = setState;
                    return item('changing', extent);
                  },
                ),
                item('peer', 48),
                item('next', 24),
              ],
            ),
          ),
        ),
      );

      double cross(Finder finder) {
        final size = tester.getSize(finder);
        return horizontal ? size.height : size.width;
      }

      for (final value in [20.0, 80.0, 12.0, 60.0]) {
        update(() => extent = value);
        await tester.pump();
        final target = value < 48 ? 48.0 : value;
        expect(cross(find.byKey(const Key('changing'))), target);
        expect(cross(find.byKey(const Key('peer'))), target);
        expect(cross(find.byKey(const Key('next'))), 24);
        expect(cross(find.byType(SeedFlex)), target + 28);
      }
    });
  }
}
