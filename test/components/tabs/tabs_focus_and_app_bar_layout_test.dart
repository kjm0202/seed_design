// Exercise compatibility with apps using the SDK AppBar.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: SeedThemeData.light().toThemeData(), home: child);

Finder _tab(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(SeedPressable));

bool _hasFocus(WidgetTester tester, String label) =>
    tester.widget<SeedPressable>(_tab(label)).focusNode!.hasPrimaryFocus;

SeedTabItem _item(String value, {bool enabled = true}) =>
    SeedTabItem(label: value.toUpperCase(), value: value, enabled: enabled);

void main() {
  for (final carousel in [false, true]) {
    testWidgets(
      'value carousel=$carousel follows the focused tab on rotation',
      (tester) async {
        final order = ValueNotifier(['a', 'b', 'x', 'c']);
        addTearDown(order.dispose);
        final changes = <String>[];
        await tester.pumpWidget(
          _host(
            Scaffold(
              body: ValueListenableBuilder(
                valueListenable: order,
                builder: (_, values, _) => SeedTabsView(
                  defaultValue: 'a',
                  carousel: carousel,
                  swipeable: carousel,
                  onValueChange: changes.add,
                  items: [
                    for (final value in values)
                      _item(value, enabled: value != 'x'),
                  ],
                  children: [
                    for (final value in values)
                      Text('Panel $value', key: ValueKey(value)),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        expect(_hasFocus(tester, 'A'), isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(_hasFocus(tester, 'B'), isTrue);

        order.value = ['c', 'a', 'b', 'x'];
        await tester.pumpAndSettle();
        final stayedOnB = _hasFocus(tester, 'B');
        expect(find.text('Panel b').hitTestable(), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(changes, ['b', 'c']);
        expect(stayedOnB, isTrue);
        expect(_hasFocus(tester, 'C'), isTrue);
        expect(find.text('Panel c').hitTestable(), findsOneWidget);
      },
    );
  }

  for (final fill in [true, false]) {
    for (final resolveSize in [false, true]) {
      testWidgets(
        'Material AppBar line fill=$fill resolved=$resolveSize stays aligned',
        (tester) async {
          final scale = ValueNotifier(1.0);
          addTearDown(scale.dispose);
          final tabs = SeedTabBar(
            fill: fill,
            items: const [
              SeedTabItem(label: 'First'),
              SeedTabItem(label: 'Second'),
            ],
          );
          await tester.pumpWidget(
            _host(
              DefaultTabController(
                length: 2,
                child: ValueListenableBuilder(
                  valueListenable: scale,
                  builder: (context, value, _) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: TextScaler.linear(value)),
                    child: Builder(
                      builder: (context) => Scaffold(
                        appBar: AppBar(
                          title: const Text('Toolbar'),
                          bottom: resolveSize
                              ? tabs.withPreferredSize(context)
                              : tabs,
                        ),
                        body: const TabBarView(
                          children: [Text('Page one'), Text('Page two')],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );

          void checkLayout(double headerHeight) {
            final toolbar = tester.getRect(find.byType(NavigationToolbar));
            final appBar = tester.getRect(find.byType(AppBar));
            final header = tester.getRect(find.byType(SeedTabs));
            final label = tester.getRect(find.text('First'));
            expect(toolbar.height, 56);
            expect(header.top - appBar.top, 56);
            expect(header.top, toolbar.bottom);
            expect(header.height, headerHeight);
            expect(label.top, greaterThanOrEqualTo(header.top));
            expect(label.bottom, lessThanOrEqualTo(header.bottom));
            expect(
              tester.getTopLeft(find.byType(TabBarView)).dy,
              header.bottom,
            );
            expect(tester.takeException(), isNull);
          }

          checkLayout(40);
          final normalLabelHeight = tester.getSize(find.text('First')).height;
          scale.value = 2;
          await tester.pumpAndSettle();
          checkLayout(resolveSize ? 58 : 40);
          expect(
            tester.getSize(find.text('First')).height,
            2 * normalLabelHeight,
          );
          await tester.tap(find.text('Second'));
          await tester.pumpAndSettle();
          expect(find.text('Page two').hitTestable(), findsOneWidget);
        },
      );
    }
  }

  testWidgets(
    'the SDK AppBar reserves its normal toolbar with a bare line tab bar',
    (tester) async {
      const tabs = SeedTabBar(items: [SeedTabItem(label: 'First')]);
      await tester.pumpWidget(
        flutter.MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: DefaultTabController(
            length: 1,
            child: flutter.Scaffold(
              appBar: flutter.AppBar(
                title: const Text('Toolbar'),
                bottom: tabs,
              ),
              body: const SizedBox.expand(key: ValueKey('body')),
            ),
          ),
        ),
      );
      final appBar = tester.getRect(find.byType(flutter.AppBar));
      final header = tester.getRect(find.byType(SeedTabs));
      expect(header.top - appBar.top, 56);
      expect(header.height, 40);
      expect(tester.getSize(find.text('First')).height, 38);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('body'))).dy,
        header.bottom,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final chip in [false, true]) {
    testWidgets(
      'chip=$chip tab view updates arrow navigation without losing selection',
      (tester) async {
        final changes = <String>[];
        final items = [
          _item('a'),
          _item('x', enabled: false),
          _item('b'),
          _item('c'),
        ];
        final panels = [for (final item in items) Text('Panel ${item.value}')];

        Future<void> pumpView(Axis orientation) async {
          final view = chip
              ? SeedChipTabsView(
                  orientation: orientation,
                  items: items,
                  onValueChange: changes.add,
                  children: panels,
                )
              : SeedTabsView(
                  orientation: orientation,
                  items: items,
                  onValueChange: changes.add,
                  children: panels,
                );
          await tester.pumpWidget(_host(Scaffold(body: view)));
          await tester.pumpAndSettle();
        }

        Future<void> press(LogicalKeyboardKey key, String selected) async {
          await tester.sendKeyEvent(key);
          await tester.pumpAndSettle();
          expect(_hasFocus(tester, selected.toUpperCase()), isTrue);
          expect(find.text('Panel $selected'), findsOneWidget);
        }

        await pumpView(Axis.vertical);
        await press(LogicalKeyboardKey.tab, 'a');
        await press(LogicalKeyboardKey.arrowRight, 'a');
        await press(LogicalKeyboardKey.arrowDown, 'b');
        await press(LogicalKeyboardKey.arrowUp, 'a');
        await press(LogicalKeyboardKey.arrowUp, 'c');
        expect(changes, ['b', 'a', 'c']);

        await pumpView(Axis.horizontal);
        expect(_hasFocus(tester, 'C'), isTrue);
        expect(find.text('Panel c'), findsOneWidget);
        await press(LogicalKeyboardKey.arrowDown, 'c');
        await press(LogicalKeyboardKey.arrowLeft, 'b');
        expect(changes, ['b', 'a', 'c', 'b']);
      },
    );
  }

  for (final width in [390.0, 744.0]) {
    testWidgets('horizontal tabs at $width keep focus on cross-axis arrows', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final outside = FocusNode();
      addTearDown(outside.dispose);
      final changes = <String>[];
      await tester.pumpWidget(
        _host(
          Scaffold(
            body: Column(
              children: [
                SeedTabsView(
                  onValueChange: changes.add,
                  items: [_item('a'), _item('b')],
                  children: const [Text('Panel a'), Text('Panel b')],
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    focusNode: outside,
                    onPressed: () {},
                    child: const Text('Outside'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(_hasFocus(tester, 'B'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(outside.hasFocus, isFalse);
      expect(_hasFocus(tester, 'B'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(_hasFocus(tester, 'B'), isTrue);
      expect(changes, ['b']);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(outside.hasPrimaryFocus, isTrue);
    });
  }

  for (final direction in TextDirection.values) {
    for (final initialFog in [false, true]) {
      testWidgets('chip fog $initialFog keeps scroll and focus in $direction', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(380, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final fog = ValueNotifier(initialFog);
        addTearDown(fog.dispose);
        final items = List.generate(12, (i) => _item('category $i'));
        final changes = <String>[];
        await tester.pumpWidget(
          _host(
            Directionality(
              textDirection: direction,
              child: Scaffold(
                body: ValueListenableBuilder(
                  valueListenable: fog,
                  builder: (_, showFog, _) => SeedTabsView(
                    items: items,
                    defaultValue: 'category 11',
                    onValueChange: changes.add,
                    variant: SeedTabsVariant.chipSolid,
                    showScrollFog: showFog,
                    children: [
                      for (final item in items) Text('Panel ${item.value}'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        const label = 'CATEGORY 11';
        final header = find.byType(SeedTabs);
        final scrollable = find.descendant(
          of: header,
          matching: find.byType(Scrollable),
        );
        ScrollPosition position() =>
            tester.state<ScrollableState>(scrollable).position;
        final previousPosition = position();
        final offset = previousPosition.pixels;
        final selected = tester.getRect(_tab(label));
        expect(offset, greaterThan(0));
        expect(tester.getRect(header).contains(selected.center), isTrue);
        expect(_hasFocus(tester, label), isTrue);

        fog.value = !initialFog;
        await tester.pumpAndSettle();
        expect(position().pixels, offset);
        expect(position(), same(previousPosition));
        expect(tester.getRect(_tab(label)), selected);
        expect(_hasFocus(tester, label), isTrue);
        expect(find.text('Panel category 11').hitTestable(), findsOneWidget);
        expect(changes, isEmpty);
      });
    }
  }
}
