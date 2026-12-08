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

void main() {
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
