import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  for (final mode in ['standalone', 'single', 'multiple', 'controlled']) {
    testWidgets('$mode setOpen compares against the current expansion', (
      tester,
    ) async {
      late SeedAccordionItemScope scope;
      final changes = <bool>[];
      final row = SeedAccordionItem(
        value: 'a',
        title: 'A',
        initiallyExpanded: true,
        onExpansionChanged: changes.add,
        content: Builder(
          builder: (context) {
            scope = SeedAccordionItemScope.maybeOf(context)!;
            return const Text('Body');
          },
        ),
      );
      await tester.pumpWidget(
        seedAppSized(
          mode == 'standalone'
              ? row
              : SeedAccordion(
                  items: [row],
                  defaultValues: const {'a'},
                  values: mode == 'controlled' ? const {'a'} : null,
                  multiple: mode == 'multiple' || mode == 'controlled',
                ),
        ),
      );
      final request = scope.setOpen;
      request(false);
      request(false);
      request(true);
      await tester.pumpAndSettle();
      expect(changes, mode == 'controlled' ? [false, false] : [false, true]);
      expect(scope.open, isTrue);
      request(false);
      await tester.pumpAndSettle();
      request(true);
      await tester.pumpAndSettle();
      expect(scope.open, isTrue);
      await tester.pumpWidget(const SizedBox());
      request(false);
      scope.toggle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('retained group actions follow current enabled items by ID', (
    tester,
  ) async {
    final events = <String>[];
    late SeedAccordionScope group;
    Widget host(
      List<String> ids, {
      bool enabled = true,
      bool disableB = false,
    }) => seedAppSized(
      SeedAccordion(
        enabled: enabled,
        items: [
          for (final id in ids)
            SeedAccordionItem(
              value: id,
              title: id,
              enabled: id != 'b' || !disableB,
              onExpansionChanged: (open) => events.add('$id $open'),
              content: Builder(
                builder: (context) {
                  group = SeedAccordionScope.maybeOf(context)!;
                  return const SizedBox();
                },
              ),
            ),
        ],
      ),
    );
    await tester.pumpWidget(host(['a', 'b']));
    final saved = group;
    await tester.pumpWidget(host(['b', 'a']));
    saved.toggle('b');
    await tester.pumpAndSettle();
    expect(group.values, {'b'});
    saved.toggle('b');
    await tester.pumpAndSettle();
    expect(group.values, isEmpty);
    await tester.pumpWidget(host(['a', 'b'], disableB: true));
    saved.toggle('b');
    await tester.pumpWidget(host(['a', 'b'], enabled: false));
    saved.toggle('a');
    await tester.pumpWidget(host(['a']));
    await tester.pumpAndSettle();
    saved.toggle('b');
    saved.focusLast();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SeedPressable>(find.byType(SeedPressable))
          .focusNode!
          .hasFocus,
      isTrue,
    );
    await tester.pumpWidget(const SizedBox());
    saved.toggle('a');
    saved.focusFirst();
    expect(events, ['b true', 'b false']);
  });

  testWidgets(
    'an open panel eases to the reflowed height while keeping its top edge',
    (tester) async {
      const body = Key('body');
      Widget host(double width) => seedAppTopLeft(
        SizedBox(
          width: width,
          child: SeedAccordionItem(
            title: 'Resize',
            initiallyExpanded: true,
            content: LayoutBuilder(
              builder: (context, constraints) => SizedBox(
                key: body,
                height: constraints.maxWidth < 250 ? 120 : 40,
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(host(300));
      await tester.pumpAndSettle();
      final row = find.byType(SeedAccordionItem);
      final top = tester.getTopLeft(find.byKey(body)).dy;
      final before = tester.getSize(row).height;
      await tester.pumpWidget(host(200));
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.getSize(row).height, inExclusiveRange(before, before + 80));
      expect(tester.getTopLeft(find.byKey(body)).dy, top);
      await tester.pumpAndSettle();
      expect(tester.getSize(row).height, before + 80);
    },
  );

  testWidgets(
    'panel content can read expansion, activate another item and navigate enabled headers',
    (tester) async {
      final last = FocusNode();
      addTearDown(last.dispose);
      late SeedAccordionScope group;
      late SeedAccordionItemScope item;
      await tester.pumpWidget(
        seedAppSized(
          SeedAccordion(
            defaultValues: const {'a'},
            items: [
              SeedAccordionItem(
                value: 'a',
                title: 'A',
                content: Builder(
                  builder: (context) {
                    group = SeedAccordionScope.maybeOf(context)!;
                    item = SeedAccordionItemScope.maybeOf(context)!;
                    return const SizedBox(height: 20);
                  },
                ),
              ),
              const SeedAccordionItem(
                value: 'b',
                title: 'B',
                enabled: false,
                content: SizedBox(),
              ),
              SeedAccordionItem(
                value: 'c',
                title: 'C',
                focusNode: last,
                content: const SizedBox(),
              ),
            ],
          ),
        ),
      );
      expect(item.open, isTrue);
      group.focusNext('a');
      await tester.pumpAndSettle();
      expect(last.hasFocus, isTrue);
      group.toggle('c');
      await tester.pumpAndSettle();
      expect(group.values, {'c'});
      expect(item.open, isFalse);
      item.setOpen(true);
      await tester.pumpAndSettle();
      expect(group.isOpen('a'), isTrue);
    },
  );

  testWidgets('releasing controlled values uses the original defaults', (
    tester,
  ) async {
    Widget host(Set<String>? values, String initial) => seedAppSized(
      SeedAccordion(
        values: values,
        defaultValues: {initial},
        items: const [
          SeedAccordionItem(
            value: 'a',
            title: 'A',
            content: SizedBox(height: 30),
          ),
          SeedAccordionItem(
            value: 'b',
            title: 'B',
            content: SizedBox(height: 30),
          ),
        ],
      ),
    );
    await tester.pumpWidget(host({}, 'a'));
    await tester.pumpWidget(host({}, 'b'));
    await tester.pumpWidget(host(null, 'b'));
    await tester.pumpAndSettle();
    final rows = find.byType(SeedAccordionItem);
    expect(tester.widget<SeedAccordionItem>(rows.first).expanded, isTrue);
    expect(tester.widget<SeedAccordionItem>(rows.last).expanded, isFalse);
  });

  testWidgets(
    'empty description is omitted and collapse eases from the open height',
    (tester) async {
      await tester.pumpWidget(
        seedAppSized(
          const SeedAccordionItem(
            title: 'Toggle',
            description: '',
            initiallyExpanded: true,
            content: SizedBox(height: 100),
          ),
        ),
      );
      expect(find.text(''), findsNothing);
      final row = find.byType(SeedAccordionItem);
      final full = tester.getSize(row).height;
      await tester.tap(find.text('Toggle'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final progress = SeedCurves.easing.transform(0.5);
      expect(tester.getSize(row).height, closeTo(full - 100 * progress, 0.1));
      final rotation = find.descendant(
        of: row,
        matching: find.byType(RotationTransition),
      );
      expect(
        tester.widget<RotationTransition>(rotation).turns.value,
        closeTo((1 - progress) / 2, 0.001),
      );
      await tester.pumpAndSettle();
    },
  );

  testWidgets('Accordion End reveals the last header for keyboard use', (
    tester,
  ) async {
    final scroll = ScrollController();
    final first = FocusNode();
    final last = FocusNode();
    addTearDown(scroll.dispose);
    addTearDown(first.dispose);
    addTearDown(last.dispose);
    final changes = <Set<String>>[];

    await tester.pumpWidget(
      seedApp(
        SizedBox(
          width: 360,
          height: 200,
          child: SingleChildScrollView(
            controller: scroll,
            child: SeedAccordion(
              onValuesChange: changes.add,
              items: [
                for (var i = 0; i < 20; i++)
                  SeedAccordionItem(
                    value: '$i',
                    title: 'Header $i',
                    focusNode: i == 0 ? first : (i == 19 ? last : null),
                    content: Text('Panel $i'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    first.requestFocus();
    await tester.pump();
    final lastHeader = find.text('Header 19').hitTestable();
    expect(lastHeader, findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(scroll.offset, 0, reason: 'Header 1 is already visible');

    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(last.hasPrimaryFocus, isTrue);
    expect(scroll.offset, greaterThan(0));
    expect(lastHeader, findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(changes, [
      {'19'},
    ]);
    expect(lastHeader, findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    expect(first.hasPrimaryFocus, isTrue);
    expect(scroll.offset, 0);
    expect(find.text('Header 0').hitTestable(), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(last.hasPrimaryFocus, isTrue);
    expect(lastHeader, findsOneWidget);
  });

  const items = [
    SeedAccordionItem(value: 'A', title: 'A', content: Text('Panel A')),
    SeedAccordionItem(value: 'B', title: 'B', content: Text('Panel B')),
  ];

  testWidgets('uncontrolled Accordion accumulates taps before the next frame', (
    tester,
  ) async {
    final changes = <Set<String>>[];
    final itemChanges = <bool>[];
    await tester.pumpWidget(
      seedApp(
        SeedAccordion(
          multiple: true,
          onValuesChange: changes.add,
          items: [
            SeedAccordionItem(
              value: 'A',
              title: 'A',
              content: const Text('Panel A'),
              onExpansionChanged: itemChanges.add,
            ),
            items[1],
          ],
        ),
      ),
    );

    await tester.tap(find.text('A'));
    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    expect(changes, [
      {'A'},
      {'A', 'B'},
    ]);
    expect(find.text('Panel A').hitTestable(), findsOneWidget);
    expect(find.text('Panel B').hitTestable(), findsOneWidget);

    await tester.tap(find.text('A'));
    await tester.tap(find.text('A'));
    await tester.pumpAndSettle();
    expect(changes.skip(2), [
      {'B'},
      {'A', 'B'},
    ]);
    expect(itemChanges, [true, false, true]);
    expect(find.text('Panel A').hitTestable(), findsOneWidget);
    expect(() => changes.first.add('B'), throwsUnsupportedError);
  });

  testWidgets('controlled Accordion keeps using the parent values per tap', (
    tester,
  ) async {
    final changes = <Set<String>>[];
    await tester.pumpWidget(
      seedApp(
        SeedAccordion(
          values: const {'A'},
          multiple: true,
          onValuesChanged: changes.add,
          items: items,
        ),
      ),
    );

    await tester.tap(find.text('B'));
    await tester.tap(find.text('A'));
    await tester.pumpAndSettle();
    expect(changes, [
      {'A', 'B'},
      <String>{},
    ]);
    expect(find.text('Panel A').hitTestable(), findsOneWidget);
    expect(find.text('Panel B').hitTestable(), findsNothing);
  });

  for (final (curve, elapsed, expectedHeight) in [
    (Curves.easeOutBack, const Duration(milliseconds: 130), greaterThan(100)),
    (Curves.easeInBack, const Duration(milliseconds: 70), equals(0)),
  ]) {
    testWidgets('Collapsible lays out and paints $curve safely', (
      tester,
    ) async {
      await tester.pumpWidget(_collapsible(open: false, curve: curve));
      await tester.pumpWidget(_collapsible(open: true, curve: curve));
      await tester.pump(elapsed);
      expect(tester.takeException(), isNull);
      expect(_contentHeight(tester), expectedHeight);
      await tester.pumpAndSettle();
      expect(_contentHeight(tester), 100);
    });
  }

  testWidgets(
    'Collapsible settles opening and closing when motion is reduced',
    (tester) async {
      const duration = Duration(seconds: 4);
      await tester.pumpWidget(_collapsible(open: false, duration: duration));
      for (final open in [true, false]) {
        await tester.pumpWidget(_collapsible(open: open, duration: duration));
        await tester.pump(const Duration(seconds: 1));
        expect(_contentHeight(tester), inExclusiveRange(0, 100));

        await tester.pumpWidget(
          _collapsible(open: open, duration: duration, reduceMotion: true),
        );
        expect(_contentHeight(tester), open ? 100 : 0);
        await tester.pump(const Duration(milliseconds: 200));
        expect(_contentHeight(tester), open ? 100 : 0);
      }
    },
  );
}

Widget _collapsible({
  required bool open,
  bool reduceMotion = false,
  Curve curve = Curves.easeInOut,
  Duration duration = const Duration(milliseconds: 200),
}) => seedApp(
  Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: SeedCollapsible(
        open: open,
        child: SeedCollapsibleContent(
          duration: duration,
          curve: curve,
          child: const SizedBox(width: 100, height: 100),
        ),
      ),
    ),
  ),
);

double _contentHeight(WidgetTester tester) =>
    tester.getSize(find.byType(SeedCollapsibleContent)).height;
