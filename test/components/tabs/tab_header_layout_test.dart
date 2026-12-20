import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: SeedThemeData.light().toThemeData(), home: child);

Finder get _indicator => find.descendant(
  of: find.byType(SeedTabs),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Positioned && widget.height == 2 && widget.width != null,
  ),
);

Finder _tab(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(SeedPressable));

Widget _strip({
  required int selectedIndex,
  required SeedTabsScrollAlign? align,
  required List<SeedTabItem> items,
  TextDirection direction = TextDirection.ltr,
  SeedTabsVariant variant = SeedTabsVariant.line,
  bool fill = false,
  double width = 240,
  EdgeInsetsGeometry? chipPadding,
}) => _host(
  Directionality(
    textDirection: direction,
    child: Center(
      child: SizedBox(
        width: width,
        child: SeedTabs(
          items: items,
          selectedIndex: selectedIndex,
          onTabSelected: (_) {},
          variant: variant,
          fill: fill,
          scrollAlign: align,
          chipListPadding: chipPadding,
        ),
      ),
    ),
  ),
);

void main() {
  ScrollPosition currentPosition(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable)).position;

  for (final align in [null, SeedTabsScrollAlign.nearest]) {
    testWidgets('returning to a visible tab stops the old reveal ($align)', (
      tester,
    ) async {
      final items = List.generate(18, (i) => SeedTabItem(label: 'Tab $i'));
      Future<void> select(int index) => tester.pumpWidget(
        _strip(selectedIndex: index, align: align, items: items),
      );

      await select(0);
      await tester.pumpAndSettle();
      await select(17);
      expect(currentPosition(tester).isScrollingNotifier.value, isTrue);
      // No animation tick before the new selection. Its target is already here.
      await select(0);
      await tester.pumpAndSettle();
      expect(currentPosition(tester).pixels, closeTo(0, .5));
      final strip = tester.getRect(find.byType(SeedTabs));
      final first = tester.getRect(_tab('Tab 0'));
      expect(first.left, greaterThanOrEqualTo(strip.left));
      expect(first.right, lessThanOrEqualTo(strip.right));

      await tester.drag(find.byType(Scrollable), const Offset(-180, 0));
      await tester.pumpAndSettle();
      final manual = currentPosition(tester).pixels;
      expect(manual, greaterThan(0));
      await select(0);
      await tester.pumpAndSettle();
      expect(currentPosition(tester).pixels, closeTo(manual, .5));
    });
  }

  final chips = List.generate(
    10,
    (i) => SeedTabItem(label: i == 0 ? 'Immediate' : 'Tab $i'),
  );
  Future<void> renderChips(
    WidgetTester tester,
    double width, {
    int selected = 0,
    TextDirection direction = TextDirection.ltr,
  }) => tester.pumpWidget(
    _strip(
      width: width,
      selectedIndex: selected,
      items: chips,
      variant: SeedTabsVariant.chipSolid,
      direction: direction,
      align: null,
      chipPadding: const EdgeInsets.symmetric(horizontal: 20),
    ),
  );

  testWidgets(
    'a resize before the first reveal tick keeps the selected chip visible',
    (tester) async {
      await renderChips(tester, 104);
      await renderChips(tester, 320);
      await tester.pumpAndSettle();
      expect(currentPosition(tester).pixels, closeTo(0, .5));
      await renderChips(tester, 320, selected: 7);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 36));
      final position = currentPosition(tester);
      expect(position.isScrollingNotifier.value, isTrue);
      position.jumpTo(22);
      await renderChips(tester, 360, selected: 7);
      await tester.pumpAndSettle();
      expect(position.pixels, closeTo(22, .5));
    },
  );

  for (final direction in TextDirection.values) {
    testWidgets(
      'a chip reveal follows a wider viewport without overriding later drags in $direction',
      (tester) async {
        // A mobile Web view can start out much narrower than the final
        // viewport while the browser processes the viewport meta tag.
        await renderChips(tester, 104, direction: direction);
        expect(currentPosition(tester).isScrollingNotifier.value, isTrue);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 45));
        expect(currentPosition(tester).pixels, greaterThan(0));
        await renderChips(tester, 320, direction: direction);
        await tester.pumpAndSettle();
        final strip = tester.getRect(find.byType(SeedTabs));
        final chip = tester.getRect(_tab('Immediate'));
        expect(
          direction == TextDirection.ltr
              ? chip.left - strip.left
              : strip.right - chip.right,
          closeTo(20, .5),
        );
        final delta = direction == TextDirection.ltr ? -180.0 : 180.0;
        await tester.drag(find.byType(Scrollable), Offset(delta, 0));
        await tester.pumpAndSettle();
        final manual = currentPosition(tester).pixels;
        expect(manual, greaterThan(0));
        await renderChips(tester, 360, direction: direction);
        await tester.pumpAndSettle();
        expect(currentPosition(tester).pixels, closeTo(manual, .5));
      },
    );

    for (final (variant, fill) in [
      (SeedTabsVariant.line, true),
      (SeedTabsVariant.line, false),
      (SeedTabsVariant.chipSolid, false),
    ]) {
      testWidgets(
        '$variant fill=$fill tracks redistributed widths and preserves manual scroll in $direction',
        (tester) async {
          Future<void> render({required bool swapped}) async {
            final labels = List.generate(18, (i) => 'T$i');
            labels[12] = 'WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW';
            if (swapped) {
              final short = labels[4];
              labels[4] = labels[12];
              labels[12] = short;
            }
            await tester.pumpWidget(
              _strip(
                selectedIndex: 8,
                align: SeedTabsScrollAlign.center,
                direction: direction,
                variant: variant,
                fill: fill,
                items: List.generate(
                  18,
                  (i) => SeedTabItem(value: '$i', label: labels[i]),
                ),
              ),
            );
            await tester.pumpAndSettle();
          }

          await render(swapped: false);
          final extent = currentPosition(tester).maxScrollExtent;
          final center = tester.getCenter(find.byType(SeedTabs)).dx;
          expect(tester.getCenter(_tab('T8')).dx, closeTo(center, .5));

          await render(swapped: true);
          expect(
            currentPosition(tester).maxScrollExtent,
            closeTo(extent, .001),
          );
          expect(tester.getCenter(_tab('T8')).dx, closeTo(center, .5));

          await tester.drag(
            find.byType(Scrollable),
            Offset(direction == TextDirection.ltr ? 120 : -120, 0),
          );
          await tester.pumpAndSettle();
          final manual = currentPosition(tester).pixels;
          expect(tester.getCenter(_tab('T8')).dx, isNot(closeTo(center, .5)));
          await render(swapped: true);
          expect(currentPosition(tester).pixels, closeTo(manual, .5));
        },
      );

      testWidgets(
        '$variant fill=$fill aligns within safe edges in $direction',
        (tester) async {
          final items = List.generate(18, (i) => SeedTabItem(label: 'Tab $i'));
          Future<void> select(
            int index,
            SeedTabsScrollAlign? align, {
            double width = 280,
          }) async {
            await tester.pumpWidget(
              _host(
                Directionality(
                  textDirection: direction,
                  child: Center(
                    child: SizedBox(
                      width: width,
                      child: SeedTabs(
                        items: items,
                        selectedIndex: index,
                        onTabSelected: (_) {},
                        variant: variant,
                        fill: fill,
                        scrollAlign: align,
                        chipListPadding: const EdgeInsetsDirectional.only(
                          start: 24,
                          end: 32,
                        ),
                        extendSafeAreaX: true,
                        safeAreaLeft: 8,
                        safeAreaRight: 28,
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
          }

          await select(8, SeedTabsScrollAlign.start);
          final safe = tester.getRect(find.byType(SeedTabs));
          final rtl = direction == TextDirection.rtl;
          final chip = variant != SeedTabsVariant.line;
          final start = chip ? 24 : (fill ? 0 : 16);
          final end = chip ? 32 : (fill ? 0 : 16);
          Rect tab(int index) => tester.getRect(_tab('Tab $index'));
          double startGap(int i) =>
              rtl ? safe.right - tab(i).right : tab(i).left - safe.left;
          double endGap(int i) =>
              rtl ? tab(i).left - safe.left : safe.right - tab(i).right;
          expect(startGap(8), closeTo(start, .5));

          await select(8, SeedTabsScrollAlign.end);
          expect(endGap(8), closeTo(end, .5));
          await select(9, SeedTabsScrollAlign.center);
          expect(tab(9).center.dx, closeTo(safe.center.dx, .5));

          await select(9, SeedTabsScrollAlign.center, width: 220);
          expect(tab(9).center.dx, closeTo(safe.center.dx, .5));
          await select(0, SeedTabsScrollAlign.center);
          expect(startGap(0), closeTo(start, .5));
          await select(17, SeedTabsScrollAlign.center);
          expect(endGap(17), closeTo(end, .5));

          await select(8, SeedTabsScrollAlign.nearest);
          expect(startGap(8), closeTo(start, .5));
          await select(14, SeedTabsScrollAlign.nearest);
          expect(endGap(14), closeTo(end, .5));

          // Put the selected trigger just inside the safe edge. Nearest keeps
          // it there, whereas React requires another 12dp of visibility.
          await select(14, SeedTabsScrollAlign.center);
          final position = tester
              .state<ScrollableState>(find.byType(Scrollable))
              .position;
          position.jumpTo(position.pixels - endGap(14) + 4);
          await tester.pump();
          await select(14, SeedTabsScrollAlign.nearest);
          expect(endGap(14), closeTo(4, .5));
          await select(14, null);
          expect(endGap(14), closeTo(16, .5));
        },
      );
    }
  }

  testWidgets(
    'tab views and TabController forward programmatic center alignment',
    (tester) async {
      final items = List.generate(16, (i) => SeedTabItem(label: 'Tab $i'));
      final children = List.generate(16, (i) => Text('Page $i'));
      final controller = SeedTabsController();
      final material = TabController(length: items.length, vsync: tester);
      addTearDown(material.dispose);
      addTearDown(controller.dispose);
      for (final header in [
        SeedTabsView(
          items: items,
          controller: controller,
          scrollAlign: SeedTabsScrollAlign.center,
          children: children,
        ),
        SeedChipTabsView(
          items: items,
          controller: controller,
          scrollAlign: SeedTabsScrollAlign.center,
          children: children,
        ),
        SeedTabBar(
          items: items,
          controller: material,
          scrollAlign: SeedTabsScrollAlign.center,
        ),
      ]) {
        await tester.pumpWidget(
          _host(Scaffold(body: SizedBox(width: 280, child: header))),
        );
        await tester.pumpAndSettle();
        controller.animateTo(8);
        material.index = 8;
        await tester.pumpAndSettle();
        final strip = tester.getRect(find.byType(SeedTabs));
        expect(
          tester.getRect(_tab('Tab 8')).center.dx,
          closeTo(strip.center.dx, .5),
        );
        controller.animateTo(0);
        material.index = 0;
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'rejected keyboard selection reveals focus without centering it',
    (tester) async {
      final proposals = <int>[];
      await tester.pumpWidget(
        _host(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 250,
              child: SeedTabs(
                items: List.generate(12, (i) => SeedTabItem(label: 'Tab $i')),
                selectedIndex: 0,
                fill: false,
                scrollAlign: SeedTabsScrollAlign.center,
                onTabSelected: proposals.add,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      for (var i = 0; i < 7; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
      }
      expect(proposals.last, 7);
      expect(tester.widget<SeedTabs>(find.byType(SeedTabs)).selectedIndex, 0);
      final focused = tester.getRect(_tab('Tab 7'));
      final strip = tester.getRect(find.byType(SeedTabs));
      expect(focused.left, greaterThanOrEqualTo(strip.left - .5));
      expect(focused.right, lessThanOrEqualTo(strip.right + .5));
      expect(focused.center.dx, greaterThan(strip.center.dx));
    },
  );

  testWidgets('fill tabs keep their width when inset overrides are enabled', (
    tester,
  ) async {
    for (final extend in [false, true]) {
      await tester.pumpWidget(
        _host(
          Center(
            child: SizedBox(
              width: 300,
              child: SeedTabs(
                items: const [
                  SeedTabItem(label: 'A'),
                  SeedTabItem(label: 'B'),
                ],
                selectedIndex: 0,
                extendSafeAreaX: extend,
                safeAreaLeft: 8,
                safeAreaRight: 20,
                onTabSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final tabs = tester.getRect(find.byType(SeedTabs));
      final strip = tester.getRect(find.byType(SingleChildScrollView));
      expect(strip.left, tabs.left - (extend ? 8 : 0));
      expect(strip.right, tabs.right + (extend ? 20 : 0));
      expect(tester.getRect(_tab('A')).left, tabs.left);
      expect(tester.getRect(_tab('B')).right, tabs.right);
    }
  });

  for (final variant in SeedTabsVariant.values) {
    testWidgets(
      '$variant uses physical inset overrides for layout and reveal',
      (tester) async {
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(400, 400);
        tester.view.padding = const FakeViewPadding(left: 24, right: 24);
        tester.view.viewPadding = const FakeViewPadding(left: 24, right: 24);
        for (final direction in TextDirection.values) {
          final rtl = direction == TextDirection.rtl;
          await tester.pumpWidget(
            _host(
              Directionality(
                textDirection: direction,
                child: SafeArea(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: SeedTabs(
                      key: ValueKey(direction),
                      items: List.generate(
                        16,
                        (i) => SeedTabItem(label: 'Tab $i'),
                      ),
                      selectedIndex: 9,
                      variant: variant,
                      fill: false,
                      extendSafeAreaX: true,
                      safeAreaLeft: rtl ? 0 : null,
                      safeAreaRight: rtl ? null : 0,
                      onTabSelected: (_) {},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final strip = find.descendant(
            of: find.byType(SeedTabs),
            matching: find.byType(SingleChildScrollView),
          );
          final bounds = tester.getRect(strip);
          expect(bounds.left, rtl ? 24 : 0);
          expect(bounds.right, rtl ? 400 : 376);
          final padding = tester
              .widget<SingleChildScrollView>(strip)
              .padding!
              .resolve(direction);
          expect(padding.left, rtl ? 16 : 40);
          expect(padding.right, rtl ? 40 : 16);
          final tab = tester.getRect(_tab('Tab 9'));
          expect(rtl ? tab.left : 400 - tab.right, closeTo(40, 0.5));
        }
      },
    );
  }

  for (final variant in [
    SeedTabsVariant.chipSolid,
    SeedTabsVariant.chipOutline,
  ]) {
    testWidgets('AppBar reserves the scaled $variant header height', (
      tester,
    ) async {
      final scale = ValueNotifier(1.0);
      addTearDown(scale.dispose);
      final tabs = SeedTabBar(
        variant: variant,
        items: const [
          SeedTabItem(label: 'First', notificationCount: 105),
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
                    appBar: SeedTopNavigation(
                      bottom: tabs.withPreferredSize(context),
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
      expect(tabs.preferredSize.height, 44);
      expect(tester.getSize(find.byType(SeedTabs)).height, 36);
      final state = tester.state(find.byType(SeedTabBar));

      scale.value = 3;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.state(find.byType(SeedTabBar)), same(state));
      final header = tester.getRect(find.byType(SeedTabs));
      final appBar = tester.widget<SeedTopNavigation>(
        find.byType(SeedTopNavigation),
      );
      expect(header.height, greaterThan(44));
      expect(appBar.preferredSize.height, closeTo(56 + header.height, 0.01));
      expect(tester.getTopLeft(find.byType(TabBarView)).dy, header.bottom);

      await tester.tap(find.text('Second'));
      await tester.pumpAndSettle();
      expect(find.text('Page two').hitTestable(), findsOneWidget);
      scale.value = 1;
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(SeedTabs)).height, 36);
    });
  }

  testWidgets('chip AppBar sizing uses theme metrics and vertical padding', (
    tester,
  ) async {
    final theme = SeedThemeData.light();
    final typography = theme.typography;
    const tabs = SeedTabBar(
      variant: SeedTabsVariant.chipOutline,
      size: SeedTabsSize.small,
      items: [SeedTabItem(label: 'First', notificationCount: 105)],
      chipListPadding: EdgeInsetsDirectional.fromSTEB(16, 5, 12, 9),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme
            .copyWith(
              typography: typography.mapStyles(
                (style) => identical(style, typography.t1Bold)
                    ? style.copyWith(fontSize: 60)
                    : style,
              ),
            )
            .toThemeData(),
        home: DefaultTabController(
          length: 1,
          child: Builder(
            builder: (context) => Scaffold(
              appBar: SeedTopNavigation(
                bottom: tabs.withPreferredSize(context),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final badge = tester.getSize(find.byType(SeedNotificationBadge));
    expect(badge.height, greaterThan(60));
    final header = tester.getSize(find.byType(SeedTabs));
    expect(header.height, closeTo(badge.height + 2 + 5 + 9, .01));
    expect(
      tester
          .widget<SeedTopNavigation>(find.byType(SeedTopNavigation))
          .preferredSize
          .height,
      closeTo(56 + header.height, .01),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'narrow fill keeps all 200 minimum widths and reveals the last tab',
    (tester) async {
      const label = 'Long label for narrow fill tabs';
      const viewportWidth = 320.0;
      final tabs = SeedTabs(
        items: List.filled(200, const SeedTabItem(label: label)),
        selectedIndex: 199,
        onTabSelected: (_) {},
      );
      await tester.pumpWidget(
        _host(
          Scaffold(
            body: SizedBox(width: viewportWidth, child: tabs),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scrollable = find.descendant(
        of: find.byType(SeedTabs),
        matching: find.byType(Scrollable),
      );
      final position = tester.state<ScrollableState>(scrollable).position;
      final labels = find.text(label);
      expect(labels, findsNWidgets(200));
      final minimum =
          tester.getSize(labels.first).width + 2 * SeedDimension.x2_5;
      expect(tester.getSize(_tab(label).first).width, minimum);
      expect(tester.getSize(_tab(label).last).width, minimum);
      expect(position.viewportDimension, viewportWidth);
      expect(
        position.maxScrollExtent,
        closeTo(minimum * 200 - viewportWidth, .01),
      );
      expect(position.pixels, position.maxScrollExtent);
      expect(tester.getRect(labels.last).right, lessThan(viewportWidth));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('fill distributes remaining width equally around wider labels', (
    tester,
  ) async {
    const width = 550.0;
    const first = 'A';
    const second = 'Moderate';
    const third = 'Longest tab label';
    const fourth = 'D';
    await tester.pumpWidget(
      _host(
        Scaffold(
          body: SizedBox(
            width: width,
            child: SeedTabs(
              items: const [
                SeedTabItem(label: first),
                SeedTabItem(label: second),
                SeedTabItem(label: third),
                SeedTabItem(label: fourth),
              ],
              selectedIndex: 0,
              onTabSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    double minimum(String label) =>
        tester.getSize(find.text(label)).width + 2 * SeedDimension.x2_5;
    double tabWidth(String label) => tester.getSize(_tab(label)).width;
    final share = (width - minimum(second) - minimum(third)) / 2;
    expect(minimum(second), lessThan(width / 4));
    expect(minimum(second), greaterThan((width - minimum(third)) / 3));
    expect(share, greaterThan(minimum(first)));
    expect(tabWidth(first), closeTo(share, .01));
    expect(tabWidth(second), closeTo(minimum(second), .01));
    expect(tabWidth(third), closeTo(minimum(third), .01));
    expect(tabWidth(fourth), closeTo(share, .01));
    expect(tester.takeException(), isNull);
  });

  for (final direction in TextDirection.values) {
    testWidgets('fill indicator follows swipe near tab 100 in $direction', (
      tester,
    ) async {
      const initialIndex = 99;
      const first = 'Tab 99';
      const second = 'A wider tab 100';
      const count = 105;
      final proposals = <int>[];
      await tester.pumpWidget(
        _host(
          Directionality(
            textDirection: direction,
            child: Scaffold(
              body: SizedBox(
                width: 700,
                child: SeedTabsView(
                  items: List.generate(
                    count,
                    (i) => SeedTabItem(label: i == 100 ? second : 'Tab $i'),
                  ),
                  initialIndex: initialIndex,
                  carousel: true,
                  height: 140,
                  onTabSelected: proposals.add,
                  children: List.generate(count, (i) => Text('Page $i')),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final pages = find.byType(PageView);
      final controller = tester.widget<PageView>(pages).controller!;
      final from = tester.getRect(_tab(first));
      final to = tester.getRect(_tab(second));
      expect(from.width, lessThan(to.width));
      expect(tester.getRect(_indicator).left, closeTo(from.left, .01));
      final sign = direction == TextDirection.ltr ? -1.0 : 1.0;
      final gesture = await tester.startGesture(tester.getCenter(pages));
      await gesture.moveBy(Offset(sign * 86, 0));
      await tester.pump();
      for (var i = 0; i < 4; i++) {
        await gesture.moveBy(Offset(sign * 40, 0));
        await tester.pump(const Duration(milliseconds: 16));
        final progress = controller.page! - initialIndex;
        expect(progress, inExclusiveRange(0.0, .5));
        final expected = Rect.lerp(from, to, progress)!;
        final indicator = tester.getRect(_indicator);
        expect(indicator.left, closeTo(expected.left, .01));
        expect(indicator.width, closeTo(expected.width, .01));
      }
      expect(proposals, isEmpty);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the same hug header follows inherited direction and text size', (
    tester,
  ) async {
    final direction = ValueNotifier(TextDirection.ltr);
    final scale = ValueNotifier(1.0);
    addTearDown(direction.dispose);
    addTearDown(scale.dispose);
    final tabs = SeedTabs(
      items: const [
        SeedTabItem(label: 'First tab'),
        SeedTabItem(label: 'B'),
        SeedTabItem(label: 'Third'),
      ],
      selectedIndex: 0,
      onTabSelected: (_) {},
      fill: false,
    );
    await tester.pumpWidget(
      _host(
        ValueListenableBuilder(
          valueListenable: direction,
          child: tabs,
          builder: (context, direction, child) => Directionality(
            textDirection: direction,
            child: ValueListenableBuilder(
              valueListenable: scale,
              child: child,
              builder: (context, scale, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: Scaffold(body: child),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    void expectUnderSelectedTab() {
      final selected = tester.getRect(_tab('First tab'));
      final indicator = tester.getRect(_indicator);
      expect(indicator.left, closeTo(selected.left, .01));
      expect(indicator.right, closeTo(selected.right, .01));
    }

    expectUnderSelectedTab();
    final ltr = tester.getRect(_indicator);
    final state = tester.state(find.byType(SeedTabs));
    direction.value = TextDirection.rtl;
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(SeedTabs)), same(state));
    expectUnderSelectedTab();
    final rtl = tester.getRect(_indicator);
    expect(rtl.left, greaterThan(ltr.left));

    scale.value = 2;
    await tester.pumpAndSettle();
    expectUnderSelectedTab();
    expect(tester.getRect(_indicator).width, greaterThan(rtl.width));
    expect(tester.takeException(), isNull);
  });

  testWidgets('scroll fog applies to both chip headers when enabled', (
    tester,
  ) async {
    for (final variant in SeedTabsVariant.values) {
      for (final showScrollFog in [false, true]) {
        await tester.pumpWidget(
          _host(
            Scaffold(
              body: SeedTabsView(
                items: const [SeedTabItem(label: 'One')],
                variant: variant,
                showScrollFog: showScrollFog,
                children: const [Text('Panel')],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final fog = find.byType(SeedScrollFog);
        if (showScrollFog && variant != SeedTabsVariant.line) {
          expect(
            find.descendant(of: find.byType(SeedTabs), matching: fog),
            findsNWidgets(2),
          );
          expect(
            tester.widgetList<SeedScrollFog>(fog).map((fog) => fog.placement),
            unorderedEquals([
              SeedScrollFogPlacement.left,
              SeedScrollFogPlacement.right,
            ]),
          );
        } else {
          expect(fog, findsNothing);
        }
      }
    }
  });
}
