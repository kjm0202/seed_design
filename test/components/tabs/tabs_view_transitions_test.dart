import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

const _items = [
  SeedTabItem(value: 'a', label: 'Tab A'),
  SeedTabItem(value: 'b', label: 'Tab B'),
  SeedTabItem(value: 'c', label: 'Tab C'),
];
const _panels = [
  Center(child: Text('Panel A')),
  Center(child: Text('Panel B')),
  Center(child: Text('Panel C')),
];
final _viewport = find.byType(PageView);

PageController _pageController(WidgetTester tester) =>
    tester.widget<PageView>(_viewport).controller!;

void _expectPage(WidgetTester tester, int index, String panel) {
  expect(tester.widget<SeedTabs>(find.byType(SeedTabs)).selectedIndex, index);
  expect(_pageController(tester).page, index);
  expect(find.text(panel).hitTestable(), findsOneWidget);
}

Future<TestGesture> _dragTowardB(
  WidgetTester tester, {
  PointerDeviceKind kind = PointerDeviceKind.touch,
}) async {
  final bounds = tester.getRect(_viewport);
  final gesture = await tester.startGesture(
    bounds.centerRight - const Offset(20, 0),
    kind: kind,
  );
  await gesture.moveBy(const Offset(-25, 0));
  await gesture.moveBy(Offset(-bounds.width * .8, 0));
  return gesture;
}

class _CounterPanel extends StatefulWidget {
  const _CounterPanel({super.key, required this.label, required this.height});

  final String label;
  final double height;

  @override
  State<_CounterPanel> createState() => _CounterPanelState();
}

class _CounterPanelState extends State<_CounterPanel> {
  int _count = 0;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    child: Center(
      child: GestureDetector(
        onTap: () => setState(() => _count++),
        child: Text('${widget.label}:$_count'),
      ),
    ),
  );
}

void main() {
  for (final chips in [false, true]) {
    final name = chips ? 'ChipTabs' : 'Tabs';
    testWidgets('$name keeps drag disabled after resize and adding a page, '
        'and pairs callbacks once per enabled swipe', (tester) async {
      final events = <String>[];
      final changes = <String>[];
      Future<void> show(bool enabled, int count, double height) async {
        final items = _items.take(count).toList();
        final panels = [
          for (final panel in _panels.take(count))
            SizedBox(height: height, child: panel),
        ];
        void start() => events.add('start');
        void end() => events.add('end');
        await tester.pumpWidget(
          seedApp(
            chips
                ? SeedChipTabsView(
                    items: items,
                    carousel: true,
                    dynamicHeight: true,
                    swipeable: enabled,
                    onSwipeStart: start,
                    onSwipeEnd: end,
                    onValueChange: changes.add,
                    children: panels,
                  )
                : SeedTabsView(
                    items: items,
                    carousel: true,
                    dynamicHeight: true,
                    swipeable: enabled,
                    onSwipeStart: start,
                    onSwipeEnd: end,
                    onValueChange: changes.add,
                    children: panels,
                  ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.getSize(_viewport).height, height);
      }

      for (final (count, height) in [(2, 100.0), (2, 180.0), (3, 180.0)]) {
        await show(false, count, height);
        await tester.drag(_viewport, const Offset(-620, 0));
        await tester.pumpAndSettle();
        _expectPage(tester, 0, 'Panel A');
        expect(events, isEmpty);
        expect(changes, isEmpty);
      }
      for (final index in [1, 2]) {
        await show(true, 3, 180);
        final gesture = await _dragTowardB(tester);
        await tester.pump();
        expect(events, ['start']);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(events, ['start', 'end']);
        events.clear();
        _expectPage(tester, index, index == 1 ? 'Panel B' : 'Panel C');
      }
      await show(false, 3, 100);
      await tester.drag(_viewport, const Offset(620, 0));
      await tester.pumpAndSettle();
      _expectPage(tester, 2, 'Panel C');
      expect(events, isEmpty);
      expect(changes, ['b', 'c']);
    });
  }

  for (final accepts in [true, false]) {
    testWidgets('controlled scroll reset (accepts=$accepts)', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final changes = <String>[];
      var selected = 'b';
      var acceptChange = true;
      await tester.pumpWidget(
        seedApp(
          StatefulBuilder(
            builder: (context, setState) => SeedTabsView(
              value: selected,
              onValueChange: (value) {
                changes.add(value);
                if (acceptChange) setState(() => selected = value);
              },
              items: _items.take(2).toList(),
              scrollToTopOnChange: true,
              contentScrollControllers: [null, scroll],
              children: [
                _panels[0],
                SizedBox(
                  height: 160,
                  child: ListView(
                    controller: scroll,
                    children: const [SizedBox(height: 600)],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      scroll.jumpTo(240);
      await tester.tap(find.text('Tab A'));
      await tester.pumpAndSettle();
      expect(scroll.offset, 240);

      acceptChange = accepts;
      await tester.tap(find.text('Tab B'));
      await tester.pumpAndSettle();
      expect(changes, ['a', 'b']);
      expect(selected, accepts ? 'b' : 'a');
      expect(scroll.offset, accepts ? 0 : 240);
    });
  }

  for (final carousel in [false, true]) {
    testWidgets('accepted lazy destination attaches its controller '
        '(carousel=$carousel)', (tester) async {
      final scroll = ScrollController(initialScrollOffset: 240);
      addTearDown(scroll.dispose);
      var selected = 0;
      await tester.pumpWidget(
        seedApp(
          StatefulBuilder(
            builder: (context, setState) => SeedTabsView(
              selectedIndex: selected,
              onTabSelected: (index) => setState(() => selected = index),
              items: _items,
              carousel: carousel,
              height: 160,
              lazyMount: true,
              scrollToTopOnChange: true,
              contentScrollControllers: [null, null, scroll],
              children: [
                ..._panels.take(2),
                SizedBox(
                  height: 160,
                  child: ListView(
                    controller: scroll,
                    children: const [SizedBox(height: 600)],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(scroll.hasClients, isFalse);
      await tester.tap(find.text('Tab C'));
      await tester.pumpAndSettle();
      expect(scroll.offset, 0);
    });
  }

  for (final lazyMount in [false, true]) {
    testWidgets(
      'retained panels follow the selected height (lazyMount=$lazyMount)',
      (tester) async {
        const tallKey = ValueKey('tall-panel');
        await tester.pumpWidget(
          seedAppTopLeft(
            SeedTabsView(
              items: _items.take(2).toList(),
              lazyMount: lazyMount,
              children: const [
                SizedBox(height: 50),
                _CounterPanel(key: tallKey, label: 'Tall', height: 240),
              ],
            ),
          ),
        );
        final tall = find.byKey(tallKey, skipOffstage: false);
        double bodyHeight() =>
            tester.getSize(find.byType(SeedTabsView)).height -
            tester.getSize(find.byType(SeedTabs)).height;

        expect(tall, lazyMount ? findsNothing : findsOneWidget);
        expect(bodyHeight(), 50);
        await tester.tap(find.text('Tab B'));
        await tester.pumpAndSettle();
        expect(bodyHeight(), 240);
        final state = tester.state(tall);
        await tester.tap(find.text('Tall:0'));
        await tester.pump();
        await tester.tap(find.text('Tab A'));
        await tester.pumpAndSettle();
        expect(bodyHeight(), 50);
        expect(tall.hitTestable(), findsNothing);
        expect(tester.state(tall), same(state));

        await tester.tap(find.text('Tab B'));
        await tester.pumpAndSettle();
        expect(find.text('Tall:1').hitTestable(), findsOneWidget);
      },
    );
  }

  testWidgets('reentering carousel follows the non-carousel selection', (
    tester,
  ) async {
    final changes = <String>[];
    Widget host(bool carousel) => seedApp(
      SeedTabsView(
        items: _items,
        carousel: carousel,
        height: 200,
        onValueChange: changes.add,
        children: _panels,
      ),
    );

    await tester.pumpWidget(host(true));
    await tester.tap(find.text('Tab B'));
    await tester.pumpAndSettle();
    _expectPage(tester, 1, 'Panel B');

    await tester.pumpWidget(host(false));
    await tester.tap(find.text('Tab C'));
    await tester.pumpAndSettle();
    expect(find.text('Panel C').hitTestable(), findsOneWidget);

    await tester.pumpWidget(host(true));
    await tester.pumpAndSettle();
    _expectPage(tester, 2, 'Panel C');
    expect(changes, ['b', 'c']);
  });

  for (final (kind, cancel) in [
    (PointerDeviceKind.touch, false),
    (PointerDeviceKind.touch, true),
    (PointerDeviceKind.mouse, false),
  ]) {
    testWidgets('$kind (cancel=$cancel) ends before settling', (tester) async {
      final events = <String>[];
      await tester.pumpWidget(
        seedApp(
          SeedTabsView(
            carousel: true,
            height: 200,
            items: _items,
            children: _panels,
            onSwipeStart: () => events.add('start'),
            onSwipeEnd: () => events.add('end'),
            onSettle: (index) => events.add('settle:$index'),
          ),
        ),
      );
      final drag = await _dragTowardB(tester, kind: kind);
      expect(events, ['start']);
      expect(_pageController(tester).page, closeTo(.8, .1));
      if (cancel) {
        await drag.cancel();
      } else {
        await drag.up();
      }
      expect(events, ['start', 'end']);
      await tester.pumpAndSettle();
      expect(events, ['start', 'end', 'settle:1']);
    });
  }

  for (final (method, acceptSwipe) in [
    ('value', true),
    ('selectedIndex', true),
    ('second pointer', true),
    ('selectedIndex', false),
  ]) {
    testWidgets('controlled $method wins while a drag is held '
        '(acceptSwipe=$acceptSwipe)', (tester) async {
      var selected = 0;
      final changes = <String>[];
      final settled = <int>[];
      late VoidCallback selectC;
      await tester.pumpWidget(
        seedApp(
          StatefulBuilder(
            builder: (context, setState) {
              selectC = () => setState(() => selected = 2);
              return SeedTabsView(
                carousel: true,
                height: 200,
                value: method == 'selectedIndex'
                    ? null
                    : _items[selected].value,
                selectedIndex: method == 'selectedIndex' ? selected : null,
                items: _items,
                onSettle: settled.add,
                onValueChange: (value) {
                  changes.add(value);
                  if (value == 'b' && acceptSwipe) {
                    setState(() => selected = 1);
                  }
                  if (value == 'c') selectC();
                },
                children: _panels,
              );
            },
          ),
        ),
      );

      final drag = await _dragTowardB(tester);
      expect(_pageController(tester).page, closeTo(.8, .1));
      expect(changes, ['b']);
      await tester.pump();
      expect(selected, acceptSwipe ? 1 : 0);
      if (method == 'second pointer') {
        await tester.tap(find.text('Tab C'));
      } else {
        selectC();
      }
      await tester.pump();
      expect(tester.widget<SeedTabs>(find.byType(SeedTabs)).selectedIndex, 2);
      await drag.up();
      await tester.pumpAndSettle();
      _expectPage(tester, 2, 'Panel C');
      expect(changes, method == 'second pointer' ? ['b', 'c'] : ['b']);
      expect(settled, [2]);
    });
  }

  for (final (oldHeight, oldDynamic, newHeight, newDynamic) in [
    (null, false, 180.0, false),
    (180.0, false, null, false),
    (180.0, false, 180.0, true),
    (180.0, true, 180.0, false),
    (180.0, false, 220.0, false),
  ]) {
    testWidgets('preserves pages across ($oldHeight, $oldDynamic) to '
        '($newHeight, $newDynamic)', (tester) async {
      const aKey = ValueKey('counter-a');
      const bKey = ValueKey('counter-b');
      final a = find.byKey(aKey, skipOffstage: false);
      final b = find.byKey(bKey, skipOffstage: false);
      Widget host(double? height, bool dynamicHeight) => seedApp(
        SeedTabsView(
          items: _items.take(2).toList(),
          carousel: true,
          keepAlive: true,
          height: height,
          dynamicHeight: dynamicHeight,
          children: const [
            _CounterPanel(key: aKey, label: 'A', height: 96),
            _CounterPanel(key: bKey, label: 'B', height: 128),
          ],
        ),
      );

      await tester.pumpWidget(host(oldHeight, oldDynamic));
      await tester.pumpAndSettle();
      await tester.tap(find.text('A:0'));
      await tester.pump();
      await tester.tap(find.text('Tab B'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('B:0'));
      await tester.pump();
      final aState = tester.state(a);
      final bState = tester.state(b);

      await tester.pumpWidget(host(newHeight, newDynamic));
      await tester.pumpAndSettle();
      expect(tester.state(a), same(aState));
      expect(tester.state(b), same(bState));
      _expectPage(tester, 1, 'B:1');
      expect(
        tester.getSize(_viewport).height,
        newDynamic
            ? 128
            : newHeight ?? 600 - tester.getSize(find.byType(SeedTabs)).height,
      );

      await tester.tap(find.text('Tab A'));
      await tester.pumpAndSettle();
      _expectPage(tester, 0, 'A:1');
    });
  }
}
