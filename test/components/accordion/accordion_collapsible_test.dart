import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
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
