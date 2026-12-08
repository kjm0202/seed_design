import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

const _items = [SeedTabItem(label: 'Tab A'), SeedTabItem(label: 'Tab B')];

PageController _pageController(WidgetTester tester) =>
    tester.widget<PageView>(find.byType(PageView)).controller!;

FocusNode _headerFocus(WidgetTester tester, String label) => tester
    .widget<SeedPressable>(
      find.ancestor(of: find.text(label), matching: find.byType(SeedPressable)),
    )
    .focusNode!;

class _CountingTab extends SeedTabItem {
  const _CountingTab({
    required super.label,
    required super.value,
    required super.enabled,
    required this.onValueRead,
  });

  final VoidCallback onValueRead;

  @override
  String? get value {
    onValueRead();
    return super.value;
  }
}

void main() {
  for (final chip in [false, true]) {
    testWidgets(
      'carousel moves exiting panel focus to the selected header (chip=$chip)',
      (tester) async {
        final controller = SeedTabsController();
        final first = FocusNode(), second = FocusNode(), outside = FocusNode();
        final changes = <int>[];
        var firstActivations = 0, secondActivations = 0;
        addTearDown(controller.dispose);
        addTearDown(first.dispose);
        addTearDown(second.dispose);
        addTearDown(outside.dispose);
        final pages = [
          Center(
            child: SeedButton(
              focusNode: first,
              label: 'Action A',
              onPressed: () => firstActivations++,
            ),
          ),
          Center(
            child: SeedButton(
              focusNode: second,
              label: 'Action B',
              onPressed: () => secondActivations++,
            ),
          ),
        ];
        final tabs = chip
            ? SeedChipTabsView(
                items: _items,
                controller: controller,
                onTabSelected: changes.add,
                carousel: true,
                height: 120,
                children: pages,
              )
            : SeedTabsView(
                items: _items,
                controller: controller,
                onTabSelected: changes.add,
                carousel: true,
                height: 120,
                children: pages,
              );
        await tester.pumpWidget(
          seedApp(
            Column(
              children: [
                tabs,
                SeedButton(
                  focusNode: outside,
                  label: 'Outside',
                  onPressed: () {},
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        first.requestFocus();
        await tester.pumpAndSettle();
        expect(first.hasPrimaryFocus, isTrue);
        controller.animateTo(1);
        controller.animateTo(0);
        await tester.pumpAndSettle();
        expect(first.hasPrimaryFocus, isTrue);
        expect(_pageController(tester).page, 0);

        controller.animateTo(1);
        await tester.pumpAndSettle();
        expect(_pageController(tester).page, 1);
        expect(find.text('Action A').hitTestable(), findsNothing);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(firstActivations, 0);
        expect(secondActivations, 0);
        expect(changes, isEmpty);
        expect(_headerFocus(tester, 'Tab B').hasPrimaryFocus, isTrue);
        expect(first.canRequestFocus, isFalse);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(second.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(secondActivations, 1);

        outside.requestFocus();
        await tester.pumpAndSettle();
        controller.animateTo(0);
        await tester.pumpAndSettle();
        expect(outside.hasPrimaryFocus, isTrue);
        expect(first.canRequestFocus, isTrue);
        expect(second.canRequestFocus, isFalse);

        first.requestFocus();
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(outside.hasPrimaryFocus, isTrue);
        expect(_pageController(tester).page, 0);
        expect(changes, isEmpty);
      },
    );
  }

  testWidgets(
    'controlled removal transfers focus to the enabled header even with lazy panels',
    (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      Widget host(bool replaced) => seedApp(
        SeedChipTabsView(
          items: [
            if (!replaced) _items.first,
            if (replaced)
              const SeedTabItem(label: 'Tab C', value: 'c', enabled: false),
            _items.last,
          ],
          value: replaced ? 'c' : '0',
          carousel: true,
          lazyMount: true,
          height: 120,
          children: [
            if (!replaced)
              Center(
                child: SeedButton(
                  label: 'Removed action',
                  focusNode: focus,
                  onPressed: () {},
                ),
              )
            else
              const Text('Panel C'),
            const Text('Panel B'),
          ],
        ),
      );
      await tester.pumpWidget(host(false));
      await tester.pumpAndSettle();
      focus.requestFocus();
      await tester.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isTrue);
      await tester.pumpWidget(host(true));
      await tester.pumpAndSettle();
      expect(find.text('Removed action', skipOffstage: false), findsNothing);
      expect(find.text('Panel C').hitTestable(), findsOneWidget);
      expect(_headerFocus(tester, 'Tab B').hasPrimaryFocus, isTrue);
    },
  );

  for (final duration in [
    Duration.zero,
    const Duration(milliseconds: -1),
    const Duration(seconds: 1),
  ]) {
    testWidgets('carousel controller duration ${duration.inMilliseconds}ms', (
      tester,
    ) async {
      final controller = SeedTabsController();
      final changes = <int>[];
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        seedApp(
          SeedTabsView(
            items: _items,
            controller: controller,
            onTabSelected: changes.add,
            carousel: true,
            duration: duration,
            height: 120,
            children: const [Text('Panel A'), Text('Panel B')],
          ),
        ),
      );
      await tester.pumpAndSettle();

      controller.animateTo(1);
      await tester.pump();
      final page = _pageController(tester).page;
      if (duration <= Duration.zero) {
        expect(page, 1);
        expect(find.text('Panel B').hitTestable(), findsOneWidget);
      } else {
        expect(page, 0);
        await tester.pump(const Duration(milliseconds: 100));
        expect(_pageController(tester).page, inExclusiveRange(0, 1));
      }
      await tester.pumpAndSettle();
      expect(_pageController(tester).page, 1);
      expect(controller.index, 1);
      expect(changes, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  for (final controlled in [false, true]) {
    testWidgets('a zero-duration header tap lands without elapsed time '
        '(controlled=$controlled)', (tester) async {
      var selected = '0';
      final changes = <String>[];
      await tester.pumpWidget(
        seedApp(
          StatefulBuilder(
            builder: (context, setState) => SeedTabsView(
              items: _items,
              value: controlled ? selected : null,
              onValueChange: (value) {
                changes.add(value);
                if (controlled) setState(() => selected = value);
              },
              carousel: true,
              dynamicHeight: true,
              duration: Duration.zero,
              children: const [
                SizedBox(height: 60, child: Text('Panel A')),
                SizedBox(height: 100, child: Text('Panel B')),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tab B'));
      // A controlled value updates after the parent's build. Lay out that
      // jump and the measured height without advancing the test clock.
      await tester.pump();
      await tester.pump();
      expect(_pageController(tester).page, 1);
      expect(find.text('Panel B').hitTestable(), findsOneWidget);
      expect(tester.getSize(find.byType(PageView)).height, 100);
      expect(changes, ['1']);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('hidden retained Skeleton ticks only while selected', (
    tester,
  ) async {
    final controller = SeedTabsController();
    addTearDown(controller.dispose);
    const skeletonKey = ValueKey('retained-skeleton');
    final skeleton = find.byKey(skeletonKey, skipOffstage: false);
    await tester.pumpWidget(
      seedApp(
        SeedTabsView(
          items: _items,
          controller: controller,
          children: const [
            SizedBox(height: 80, child: Text('Static panel')),
            SizedBox(
              height: 80,
              child: SeedSkeleton(key: skeletonKey, width: 80, height: 32),
            ),
          ],
        ),
      ),
    );
    final state = tester.state(skeleton);
    final shimmer = find.descendant(
      of: skeleton,
      matching: find.byType(AnimatedBuilder, skipOffstage: false),
      skipOffstage: false,
    );
    final animation =
        tester.widget<AnimatedBuilder>(shimmer).listenable
            as AnimationController;
    var ticks = 0;
    animation.addListener(() => ticks++);
    Future<void> pumpFrames() async {
      for (var frame = 0; frame < 6; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    expect(skeleton.hitTestable(), findsNothing);
    expect(TickerMode.valuesOf(tester.element(skeleton)).enabled, isFalse);
    await pumpFrames();
    expect(ticks, 0);

    controller.animateTo(1);
    await tester.pump();
    expect(skeleton.hitTestable(), findsOneWidget);
    expect(TickerMode.valuesOf(tester.element(skeleton)).enabled, isTrue);
    await pumpFrames();
    expect(ticks, greaterThan(0));
    expect(tester.state(skeleton), same(state));

    controller.animateTo(0);
    await tester.pump();
    final ticksAtExit = ticks;
    await pumpFrames();
    expect(ticks, ticksAtExit);
    expect(tester.state(skeleton), same(state));
  });

  testWidgets('retained keys and heights survive carousel reordering', (
    tester,
  ) async {
    const count = 40;
    final indices = List.generate(count, (index) => index);
    final firstHeight = ValueNotifier<double>(50);
    addTearDown(firstHeight.dispose);
    var valueReads = 0;

    Widget host(
      List<int> order, {
      String? value,
      int? disabled,
      double changedHeight = 67,
    }) => seedApp(
      SeedTabsView(
        value: value,
        carousel: true,
        dynamicHeight: true,
        duration: Duration.zero,
        height: 140,
        items: [
          for (final index in order)
            _CountingTab(
              label: 'Tab $index',
              value: 'value-$index',
              enabled: index != disabled,
              onValueRead: () => valueReads++,
            ),
        ],
        children: [
          for (final index in order)
            StatefulBuilder(
              key: ValueKey('panel-$index'),
              builder: (context, setState) => index == 0
                  ? ValueListenableBuilder<double>(
                      valueListenable: firstHeight,
                      builder: (context, height, child) =>
                          SizedBox(height: height, child: child),
                      child: const Text('Panel 0'),
                    )
                  : SizedBox(
                      height: index == 17
                          ? changedHeight
                          : 50 + index.toDouble(),
                      child: Text('Panel $index'),
                    ),
            ),
        ],
      ),
    );

    Finder panel(int index) =>
        find.byKey(ValueKey('panel-$index'), skipOffstage: false);
    final carousel = find.byType(PageView);
    int? Function(Key) lookup() {
      final delegate =
          tester.widget<PageView>(carousel).childrenDelegate
              as SliverChildBuilderDelegate;
      return delegate.findChildIndexCallback!;
    }

    await tester.pumpWidget(host(indices));
    await tester.pumpAndSettle();
    final states = [for (final index in indices) tester.state(panel(index))];
    final initialLookup = lookup();
    expect([
      for (final index in indices) initialLookup(ValueKey('value-$index')),
    ], indices);
    expect(tester.getSize(carousel).height, 50);

    // Only the existing panel changes during the first frame. Its
    // measurement callback can use the keys indexed during the widget update.
    valueReads = 0;
    firstHeight.value = 61;
    await tester.pump();
    expect(valueReads, 0);
    await tester.pumpAndSettle();
    expect(tester.getSize(carousel).height, 61);
    firstHeight.value = 50;
    await tester.pumpAndSettle();

    final reversed = indices.reversed.toList();
    await tester.pumpWidget(host(reversed));
    await tester.pumpAndSettle();
    final reorderedLookup = lookup();
    expect([
      for (final index in indices) reorderedLookup(ValueKey('value-$index')),
    ], reversed);
    for (final index in indices) {
      expect(tester.state(panel(index)), same(states[index]));
    }
    expect(_pageController(tester).page, count - 1);
    expect(tester.getSize(carousel).height, 50);
    expect(find.text('Panel 0').hitTestable(), findsOneWidget);

    // Delete one value and filter a different, disabled value out of the
    // slides. The delegate still has to recover the page for each kept key.
    final withoutRemoved = reversed.where((index) => index != 17).toList();
    await tester.pumpWidget(host(withoutRemoved, disabled: 12));
    await tester.pumpAndSettle();
    final remaining = withoutRemoved.where((index) => index != 12).toList();
    final filteredLookup = lookup();
    expect([
      for (final index in remaining) filteredLookup(ValueKey('value-$index')),
    ], List.generate(remaining.length, (page) => page));
    expect(filteredLookup(const ValueKey('value-12')), isNull);
    expect(filteredLookup(const ValueKey('value-17')), isNull);
    expect(panel(17), findsNothing);
    expect(tester.state(panel(8)), same(states[8]));

    // Reusing the deleted key must measure the new content. Before the new
    // first layout reports its height, use the previous viewport height.
    await tester.pumpWidget(
      host(reversed, value: 'value-17', disabled: 12, changedHeight: 143),
    );
    expect(tester.getSize(carousel).height, 50);
    await tester.pumpAndSettle();
    expect(tester.getSize(carousel).height, 143);
    expect(find.text('Panel 17').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
