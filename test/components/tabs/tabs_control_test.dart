import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void _expectSelection(WidgetTester tester, int index, String label) {
  expect(tester.takeException(), isNull);
  expect(tester.widget<SeedTabs>(find.byType(SeedTabs)).selectedIndex, index);
  for (final tab in ['A', 'B', 'C']) {
    expect(
      find.text('Page $tab').hitTestable(),
      tab == label ? findsOneWidget : findsNothing,
    );
  }
}

const _pages = [
  Center(child: Text('Page A')),
  Center(child: Text('Page B')),
  Center(child: Text('Page C')),
];

void main() {
  for (final keepAlive in [true, false]) {
    for (final bEnabled in [true, false]) {
      testWidgets('controlled disabled panels (keepAlive=$keepAlive, '
          'B enabled=$bEnabled)', (tester) async {
        final proposals = <String>[];
        Widget host(String value) => seedApp(
          SeedTabsView(
            value: value,
            onValueChange: proposals.add,
            carousel: true,
            keepAlive: keepAlive,
            height: 240,
            items: [
              const SeedTabItem(value: 'A', label: 'A', enabled: false),
              SeedTabItem(value: 'B', label: 'B', enabled: bEnabled),
              const SeedTabItem(value: 'C', label: 'C', enabled: false),
            ],
            children: _pages,
          ),
        );

        await tester.pumpWidget(host('A'));
        await tester.pumpAndSettle();
        _expectSelection(tester, 0, 'A');

        await tester.tap(find.text('C'), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(proposals, isEmpty);
        _expectSelection(tester, 0, 'A');

        final pageView = find.byType(PageView);
        await tester.drag(pageView, const Offset(-600, 0));
        await tester.pumpAndSettle();
        expect(proposals, bEnabled ? ['B'] : isEmpty);
        _expectSelection(tester, 0, 'A');

        if (bEnabled) {
          await tester.pumpWidget(host('B'));
          await tester.pumpAndSettle();
          _expectSelection(tester, 1, 'B');
          await tester.drag(pageView, const Offset(600, 0));
          await tester.pumpAndSettle();
          _expectSelection(tester, 1, 'B');
          expect(proposals, ['B']);
        }

        await tester.pumpWidget(host('C'));
        await tester.pumpAndSettle();
        _expectSelection(tester, 2, 'C');
        expect(proposals, bEnabled ? ['B'] : isEmpty);
      });
    }
  }

  for (final drag in [true, false]) {
    testWidgets('releasing swipe control preserves the last selection '
        '(${drag ? 'held drag' : 'fling'})', (tester) async {
      String? value = 'A';
      final proposals = <String>[];
      await tester.pumpWidget(
        seedApp(
          StatefulBuilder(
            builder: (context, setState) => SeedTabsView(
              value: value,
              carousel: true,
              height: 240,
              items: const [
                SeedTabItem(value: 'A', label: 'A'),
                SeedTabItem(value: 'B', label: 'B'),
                SeedTabItem(value: 'C', label: 'C'),
              ],
              children: _pages,
              onValueChange: (next) {
                proposals.add(next);
                if (value != null) setState(() => value = null);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final pageView = find.byType(PageView);
      if (drag) {
        final gesture = await tester.startGesture(
          tester.getCenter(pageView) + const Offset(240, 0),
        );
        await gesture.moveBy(const Offset(-25, 0));
        await gesture.moveBy(const Offset(-485, 0));
        expect(proposals, ['B']);
        expect(value, isNull);
        await tester.pump();
        await gesture.up();
      } else {
        await tester.fling(pageView, const Offset(-220, 0), 1600);
      }
      await tester.pumpAndSettle();

      expect(value, isNull);
      expect(proposals, ['B']);
      _expectSelection(tester, 0, 'A');

      await tester.tap(find.text('B'));
      await tester.pumpAndSettle();
      _expectSelection(tester, 1, 'B');
      expect(proposals, ['B', 'B']);
    });
  }
}
