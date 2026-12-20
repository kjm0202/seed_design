import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  testWidgets('only primary keyboard focus outlines the scroll area', (
    tester,
  ) async {
    final child = FocusNode();
    addTearDown(child.dispose);
    await tester.pumpWidget(
      seedAppCentered(
        SizedBox(
          height: 100,
          child: SeedScrollArea(
            showFog: false,
            focusableWhenScrollable: true,
            child: Focus(
              focusNode: child,
              child: const SizedBox(width: 150, height: 300),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final outline = find.descendant(
      of: find.byType(SeedScrollArea),
      matching: find.byType(DecoratedBox),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(outline, findsOneWidget);
    child.requestFocus();
    await tester.pumpAndSettle();
    expect(child.hasPrimaryFocus, isTrue);
    expect(outline, findsNothing);
  });

  testWidgets('reports scroll directions at boundaries and after resize', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final changes = <SeedScrollVisibility>[];
    Future<void> show(double height) => tester.pumpWidget(
      seedAppCentered(
        SizedBox(
          height: height,
          child: SeedScrollArea(
            controller: controller,
            onVisibilityChange: changes.add,
            showFog: false,
            child: const SizedBox(width: 200, height: 400),
          ),
        ),
      ),
    );
    await show(100);
    await tester.pumpAndSettle();
    for (final offset in [150.0, 170.0, 300.0]) {
      controller.jumpTo(offset);
      await tester.pumpAndSettle();
    }
    await show(400);
    await tester.pumpAndSettle();
    expect(changes, [
      (top: false, bottom: true, left: false, right: false),
      (top: true, bottom: true, left: false, right: false),
      (top: true, bottom: false, left: false, right: false),
      (top: false, bottom: false, left: false, right: false),
    ]);
  });

  for (final (axis, direction) in [
    (Axis.vertical, TextDirection.ltr),
    (Axis.horizontal, TextDirection.ltr),
    (Axis.horizontal, TextDirection.rtl),
  ]) {
    testWidgets('reports content resize in one frame for $axis $direction', (
      tester,
    ) async {
      final size = ValueNotifier<double>(400);
      final controller = ScrollController();
      addTearDown(size.dispose);
      addTearDown(controller.dispose);
      final changes = <SeedScrollVisibility>[];
      await tester.pumpWidget(
        seedAppCentered(
          Directionality(
            textDirection: direction,
            child: SizedBox.square(
              dimension: 100,
              child: SeedScrollArea(
                direction: axis,
                controller: controller,
                onVisibilityChange: changes.add,
                showFog: false,
                child: ValueListenableBuilder(
                  valueListenable: size,
                  builder: (_, value, _) => SizedBox.square(dimension: value),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final start = (
        top: false,
        bottom: axis == Axis.vertical,
        left: axis == Axis.horizontal && direction == TextDirection.rtl,
        right: axis == Axis.horizontal && direction == TextDirection.ltr,
      );
      const none = (top: false, bottom: false, left: false, right: false);
      expect(changes, [start]);
      size.value = 80;
      await tester.pump();
      expect(changes, [start, none]);
      size.value = 400;
      await tester.pump();
      expect(changes, [start, none, start]);

      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pump();
      final end = (
        top: start.bottom,
        bottom: false,
        left: start.right,
        right: start.left,
      );
      expect(changes, [start, none, start, end]);
      size.value = 500;
      await tester.pump();
      final middle = (
        top: axis == Axis.vertical,
        bottom: axis == Axis.vertical,
        left: axis == Axis.horizontal,
        right: axis == Axis.horizontal,
      );
      expect(changes, [start, none, start, end, middle]);

      controller.jumpTo(0);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(controller.hasClients, isFalse);
      expect(changes, [start, none, start, end, middle]);
    });
  }

  for (final direction in TextDirection.values) {
    testWidgets('horizontal scroll follows $direction', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final parentKeys = <LogicalKeyboardKey>[];
      await tester.pumpWidget(
        seedAppCentered(
          Focus(
            canRequestFocus: false,
            onKeyEvent: (_, event) {
              if (event is! KeyDownEvent) return KeyEventResult.ignored;
              parentKeys.add(event.logicalKey);
              return KeyEventResult.handled;
            },
            child: Directionality(
              textDirection: direction,
              child: SizedBox(
                width: 200,
                height: 100,
                child: SeedScrollArea(
                  controller: controller,
                  direction: Axis.horizontal,
                  showFog: false,
                  focusableWhenScrollable: true,
                  child: const SizedBox(width: 1000),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(controller.offset, 0);
      parentKeys.clear();

      final rtl = direction == TextDirection.rtl;
      await tester.sendKeyEvent(
        rtl ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight,
      );
      expect(controller.offset, 40);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      expect(controller.offset, 40);
      expect(parentKeys, [
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowUp,
      ]);

      await tester.sendKeyEvent(
        rtl ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft,
      );
      expect(controller.offset, 0);
    });
  }

  testWidgets('shared controller keeps each area independent', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    const first = Key('first scroll area');
    const second = Key('second scroll area');
    Widget area(Key key, double height, double contentHeight) => SizedBox(
      width: 200,
      height: height,
      child: SeedScrollArea(
        key: key,
        controller: controller,
        showFog: false,
        showScrolledDivider: true,
        focusableWhenScrollable: true,
        child: SizedBox(height: contentHeight),
      ),
    );
    Finder inside(Key key, Type type) =>
        find.descendant(of: find.byKey(key), matching: find.byType(type));
    ScrollPosition position(Key key) =>
        tester.state<ScrollableState>(inside(key, Scrollable)).position;

    await tester.pumpWidget(
      seedAppCentered(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [area(first, 100, 300), area(second, 80, 500)],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(
      controller.positions,
      unorderedEquals([position(first), position(second)]),
    );
    expect(inside(first, SeedDivider), findsNothing);
    expect(inside(second, SeedDivider), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(position(first).pixels, 200);
    expect(position(second).pixels, 0);
    expect(inside(first, SeedDivider), findsOneWidget);
    expect(inside(second, SeedDivider), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(position(first).pixels, 200);
    expect(position(second).pixels, 80);
    expect(inside(second, SeedDivider), findsOneWidget);

    controller.jumpTo(0);
    await tester.pumpAndSettle();
    expect(position(first).pixels, 0);
    expect(position(second).pixels, 0);
    expect(inside(first, SeedDivider), findsNothing);
    expect(inside(second, SeedDivider), findsNothing);
  });

  testWidgets('divider follows initial and replacement offsets', (
    tester,
  ) async {
    final initial = ScrollController(
      initialScrollOffset: 100,
      keepScrollOffset: false,
    );
    final replacement = ScrollController(keepScrollOffset: false);
    final corrected = ScrollController(
      keepScrollOffset: false,
      onAttach: (position) => position.correctPixels(0),
    );
    addTearDown(initial.dispose);
    addTearDown(replacement.dispose);
    addTearDown(corrected.dispose);
    final controller = ValueNotifier<ScrollController>(initial);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      seedAppCentered(
        SizedBox(
          width: 220,
          height: 100,
          child: ValueListenableBuilder(
            valueListenable: controller,
            builder: (_, value, child) => SeedScrollArea(
              controller: value,
              showFog: false,
              showScrolledDivider: true,
              child: child!,
            ),
            child: const SizedBox(height: 500),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final position = initial.position;
    expect(initial.offset, 100);
    expect(find.byType(SeedDivider), findsOneWidget);

    initial.jumpTo(110);
    await tester.pumpAndSettle();
    expect(find.byType(SeedDivider), findsOneWidget);

    controller.value = replacement;
    await tester.pumpAndSettle();
    expect(initial.hasClients, isFalse);
    expect(replacement.position, same(position));
    expect(replacement.offset, 110);
    expect(find.byType(SeedDivider), findsOneWidget);

    controller.value = corrected;
    await tester.pumpAndSettle();
    expect(replacement.hasClients, isFalse);
    expect(corrected.position, same(position));
    expect(corrected.offset, 0);
    expect(find.byType(SeedDivider), findsNothing);
  });

  testWidgets('ScrollArea focus and fog follow small changes in overflow', (
    tester,
  ) async {
    final height = ValueNotifier<double>(100);
    addTearDown(height.dispose);
    await tester.pumpWidget(
      seedAppCentered(
        ValueListenableBuilder(
          valueListenable: height,
          builder: (_, value, child) => SizedBox(height: value, child: child),
          child: const SeedScrollArea(
            focusableWhenScrollable: true,
            fogOnlyWhenScrollable: true,
            child: SizedBox(width: 200, height: 102),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Focus areaFocus() => tester.widget<Focus>(
      find
          .descendant(
            of: find.byType(SeedScrollArea),
            matching: find.byType(Focus),
          )
          .first,
    );
    expect(areaFocus().canRequestFocus, isTrue);
    expect(find.byType(SeedScrollFog), findsOneWidget);

    height.value = 102;
    await tester.pumpAndSettle();
    expect(areaFocus().canRequestFocus, isFalse);
    expect(find.byType(SeedScrollFog), findsNothing);

    height.value = 100;
    await tester.pumpAndSettle();
    expect(areaFocus().canRequestFocus, isTrue);
    expect(find.byType(SeedScrollFog), findsOneWidget);
  });

  group('Keyboard scrolling', () {
    testWidgets(
      'focused scroll area pages by viewport and clamps at Home and End',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          seedAppCentered(
            SizedBox(
              height: 120,
              child: SeedScrollArea(
                controller: controller,
                showFog: false,
                focusableWhenScrollable: true,
                child: const SizedBox(height: 550),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        for (final (key, expected) in [
          (LogicalKeyboardKey.pageDown, 120),
          (LogicalKeyboardKey.pageUp, 0),
          (LogicalKeyboardKey.end, 430),
          (LogicalKeyboardKey.pageDown, 430),
          (LogicalKeyboardKey.pageUp, 310),
          (LogicalKeyboardKey.home, 0),
          (LogicalKeyboardKey.pageUp, 0),
          (LogicalKeyboardKey.space, 120),
        ]) {
          await tester.sendKeyEvent(key);
          await tester.pumpAndSettle();
          expect(controller.offset, expected, reason: key.keyLabel);
        }
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
        expect(controller.offset, 0);
      },
    );
  });
}
