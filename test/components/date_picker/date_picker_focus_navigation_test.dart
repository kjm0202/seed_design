import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _host(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    MaterialApp(
      locale: const Locale('en', 'US'),
      theme: SeedThemeData.light().toThemeData(),
      home: Scaffold(
        body: Directionality(
          textDirection: direction,
          child: Align(alignment: Alignment.topCenter, child: child),
        ),
      ),
    );

Finder _day(String label) {
  final date = DateFormat.yMMMMd('en_US').parseStrict(label);
  final fullLabel = DateFormat.yMMMMEEEEd('en_US').format(date);
  return find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.label == fullLabel,
  );
}

FocusNode _dayNode(WidgetTester tester, String label) => tester
    .widgetList<Focus>(
      find.ancestor(of: _day(label), matching: find.byType(Focus)),
    )
    .firstWhere((focus) => focus.onKeyEvent != null && focus.focusNode != null)
    .focusNode!;

Set<FocusNode> _traversableDays(WidgetTester tester) => tester
    .widgetList<Focus>(
      find.descendant(
        of: find.byType(SeedDatePicker),
        matching: find.byType(Focus),
      ),
    )
    .where((focus) => focus.onKeyEvent != null && focus.focusNode != null)
    .map((focus) => focus.focusNode!)
    .where((node) => node.canRequestFocus && !node.skipTraversal)
    .toSet();

Future<Uint8List> _pixels(WidgetTester tester, GlobalKey boundary) async =>
    (await tester.runAsync(() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage();
      try {
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        return bytes!.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    }))!;

void main() {
  testWidgets('vertical arrows clamp focus to the calendar bounds', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        SeedDatePicker(
          today: DateTime(2026, 1, 3),
          yearRange: (start: 2026, end: 2026),
        ),
      ),
    );
    _dayNode(tester, 'January 3, 2026').requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(_dayNode(tester, 'January 1, 2026').hasPrimaryFocus, isTrue);
  });

  testWidgets(
    'navigation changes the multiple calendar Tab target without taking focus',
    (tester) async {
      final controller = SeedDatePickerController();
      addTearDown(controller.dispose);
      final cells = <int, SeedDateCellInfo>{};
      await tester.pumpWidget(
        _host(
          SeedDatePicker.multiple(
            controller: controller,
            today: DateTime(2026, 6, 15),
            defaultValue: [DateTime(2026, 6, 12), DateTime(2026, 6, 5)],
            dateCellContent: (_, info) {
              cells[info.date.day] = info;
              return Text(info.label);
            },
          ),
        ),
      );
      expect(_traversableDays(tester), {_dayNode(tester, 'June 5, 2026')});
      expect(cells[5]!.focusTarget, isTrue);
      expect(cells[5]!.focused, isFalse);
      controller.navigateToDate(DateTime(2026, 6, 20));
      await tester.pumpAndSettle();
      expect(_traversableDays(tester), {_dayNode(tester, 'June 20, 2026')});
      expect(cells[20]!.focusTarget, isTrue);
      expect(cells[20]!.focused, isFalse);
      expect(cells[5]!.focusTarget, isFalse);
    },
  );

  testWidgets('a controlled month change replaces an out-of-view Tab target', (
    tester,
  ) async {
    final controller = SeedDatePickerController();
    addTearDown(controller.dispose);
    Widget calendar(int month) => _host(
      SeedDatePicker(controller: controller, viewDate: DateTime(2026, month)),
    );
    await tester.pumpWidget(calendar(6));
    controller.navigateToDate(DateTime(2026, 6, 20));
    await tester.pumpAndSettle();
    expect(_traversableDays(tester), {_dayNode(tester, 'June 20, 2026')});
    final focus = FocusManager.instance.primaryFocus;
    for (final (month, label) in [(7, 'July 1, 2026'), (6, 'June 1, 2026')]) {
      await tester.pumpWidget(calendar(month));
      await tester.pumpAndSettle();
      expect(_traversableDays(tester), {_dayNode(tester, label)});
      expect(FocusManager.instance.primaryFocus, same(focus));
    }
  });

  for (final (layout, last) in [
    (SeedDatePickerLayout.week, 13),
    (SeedDatePickerLayout.twoWeeks, 20),
  ]) {
    testWidgets('${layout.name} restores the Tab target after regrouping', (
      tester,
    ) async {
      Widget calendar(int weekday) => _host(
        SeedDatePicker(
          visibleRange: layout,
          defaultViewDate: DateTime(2024, 1, 10),
          defaultValue: DateTime(2024, 1, last),
          weekStartsOn: weekday,
        ),
      );
      for (final weekday in [
        DateTime.sunday,
        DateTime.monday,
        DateTime.sunday,
      ]) {
        await tester.pumpWidget(calendar(weekday));
        final day = weekday == DateTime.sunday ? last : 1;
        expect(_traversableDays(tester), {
          _dayNode(tester, 'January $day, 2024'),
        });
      }
    });
  }

  testWidgets('continuous flings report intermediate months before settling', (
    tester,
  ) async {
    final views = <DateTime>[];
    await tester.pumpWidget(
      _host(
        SeedDatePicker(
          defaultViewDate: DateTime(2026, 6),
          height: 420,
          visibleRange: SeedDatePickerLayout.continuous,
          onViewDateChange: views.add,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final viewport = find.byType(CustomScrollView);
    final scroll = tester.widget<CustomScrollView>(viewport).controller!;
    await tester.fling(viewport, const Offset(0, -160), 4000);
    await tester.pump();
    for (var i = 0; i < 40 && views.length < 2; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(scroll.position.isScrollingNotifier.value, isTrue);
    expect(views, [DateTime(2026, 7), DateTime(2026, 8)]);
    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    expect(views, List.generate(views.length, (i) => DateTime(2026, 7 + i)));
  });

  testWidgets(
    'continuous scrolling reports the top month and keeps the accepted offset',
    (tester) async {
      final views = <DateTime>[];
      var view = DateTime(2026, 6);
      late StateSetter changeView;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, update) {
              changeView = update;
              return SeedDatePicker(
                viewDate: view,
                height: 420,
                visibleRange: SeedDatePickerLayout.continuous,
                onViewDateChange: (date) {
                  views.add(date);
                  update(() => view = date);
                },
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scroll = tester
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .controller!;
      final extent =
          tester.getTopLeft(find.text('July 2026')).dy -
          tester.getTopLeft(find.text('June 2026')).dy;
      scroll.jumpTo(extent - 4);
      await tester.pumpAndSettle();
      expect(views, isEmpty);
      scroll.jumpTo(extent + 36);
      await tester.pumpAndSettle();
      expect(views, [DateTime(2026, 7)]);
      expect(scroll.offset, closeTo(extent + 36, 0.01));

      changeView(() => view = DateTime(2026, 6));
      await tester.pumpAndSettle();
      expect(scroll.offset, 0);
      expect(_traversableDays(tester), {_dayNode(tester, 'June 1, 2026')});
      expect(views, [DateTime(2026, 7)]);
    },
  );

  testWidgets('default day paints a ring only for visible focus', (
    tester,
  ) async {
    final manager = FocusManager.instance;
    final strategy = manager.highlightStrategy;
    manager.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() => manager.highlightStrategy = strategy);
    final boundary = GlobalKey();
    await tester.pumpWidget(
      _host(
        RepaintBoundary(
          key: boundary,
          child: SizedBox(
            width: 350,
            child: SeedDatePicker(today: DateTime(2026, 3, 8)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = await _pixels(tester, boundary);
    final day = _dayNode(tester, 'March 12, 2026');
    day.requestFocus();
    await tester.pumpAndSettle();
    expect(day.hasPrimaryFocus, isTrue);
    expect(listEquals(before, await _pixels(tester, boundary)), isFalse);

    manager.highlightStrategy = FocusHighlightStrategy.alwaysTouch;
    await tester.pumpAndSettle();
    expect(day.hasPrimaryFocus, isTrue);
    expect(listEquals(before, await _pixels(tester, boundary)), isTrue);

    manager.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    await tester.pumpAndSettle();
    expect(listEquals(before, await _pixels(tester, boundary)), isFalse);
    day.unfocus();
    await tester.pumpAndSettle();
    expect(listEquals(before, await _pixels(tester, boundary)), isTrue);
  });

  testWidgets(
    'arrows keep both visible months and notify only on leaving them',
    (tester) async {
      final views = <DateTime>[];
      final selections = <DateTime?>[];
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 650,
            child: SeedDatePicker(
              visibleRange: SeedDatePickerLayout.twoMonths,
              today: DateTime(2026, 3, 8),
              onViewDateChange: views.add,
              onValueChange: selections.add,
            ),
          ),
        ),
      );
      for (final (origin, target) in [
        ('March 10, 2026', 'March 11, 2026'),
        ('March 31, 2026', 'April 1, 2026'),
      ]) {
        _dayNode(tester, origin).requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(_dayNode(tester, target).hasPrimaryFocus, isTrue);
        expect(find.text('March 2026'), findsOneWidget);
        expect(find.text('April 2026'), findsOneWidget);
        expect(find.text('May 2026'), findsNothing);
        expect(views, isEmpty);
      }

      _dayNode(tester, 'April 30, 2026').requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(_dayNode(tester, 'May 1, 2026').hasPrimaryFocus, isTrue);
      expect(find.text('May 2026'), findsOneWidget);
      expect(find.text('June 2026'), findsOneWidget);
      expect(views, [DateTime(2026, 5)]);
      expect(selections, isEmpty);
    },
  );

  testWidgets('the two-month grids share one day in the Tab sequence', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 650,
          child: SeedDatePicker(
            visibleRange: SeedDatePickerLayout.twoMonths,
            today: DateTime(2026, 3, 8),
          ),
        ),
      ),
    );
    final march = _dayNode(tester, 'March 1, 2026');
    final april = _dayNode(tester, 'April 1, 2026');
    expect(_traversableDays(tester), {march});
    final visited = <FocusNode?>{};
    for (var i = 0; i < 8; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      visited.add(FocusManager.instance.primaryFocus);
    }
    expect(visited, contains(march));
    expect(visited, isNot(contains(april)));

    _dayNode(tester, 'March 31, 2026').requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(april.hasPrimaryFocus, isTrue);
    expect(_traversableDays(tester), {april});
  });

  testWidgets('held arrows advance and held activation selects only once', (
    tester,
  ) async {
    final selections = <DateTime>[];
    final views = <DateTime>[];
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 350,
          child: SeedDatePicker(
            visibleRange: SeedDatePickerLayout.twoWeeks,
            weekStartsOn: DateTime.sunday,
            today: DateTime(2026, 3, 8),
            onDateSelected: selections.add,
            onViewDateChange: views.add,
          ),
        ),
      ),
    );
    _dayNode(tester, 'March 9, 2026').requestFocus();
    await tester.pump();
    const right = LogicalKeyboardKey.arrowRight;
    await tester.sendKeyDownEvent(right);
    await tester.pumpAndSettle();
    expect(_dayNode(tester, 'March 10, 2026').hasPrimaryFocus, isTrue);
    for (final day in [11, 12]) {
      await tester.sendKeyRepeatEvent(right);
      await tester.pumpAndSettle();
      expect(_dayNode(tester, 'March $day, 2026').hasPrimaryFocus, isTrue);
    }
    await tester.sendKeyUpEvent(right);
    expect(views, isEmpty);
    expect(selections, isEmpty);

    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
      await tester.sendKeyDownEvent(key);
      await tester.sendKeyRepeatEvent(key);
      await tester.sendKeyUpEvent(key);
      await tester.pumpAndSettle();
    }
    expect(selections, [DateTime(2026, 3, 12), DateTime(2026, 3, 12)]);
  });

  testWidgets('scrolling disposes day nodes as their months unmount', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 360,
          child: SeedDatePicker(
            visibleRange: SeedDatePickerLayout.continuous,
            height: 420,
            today: DateTime(2026, 3, 8),
            firstDate: DateTime(2026, 3),
            lastDate: DateTime(2028, 12, 31),
            dateCellContent: (_, info) => Text(info.label),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final march = {
      for (var day = 1; day <= 31; day++)
        'March $day, 2026': _dayNode(tester, 'March $day, 2026'),
    };
    final initialTabStops = _traversableDays(tester);
    final scroll = tester
        .widget<CustomScrollView>(find.byType(CustomScrollView))
        .controller!;
    final scrolledTabCounts = <int>[];
    for (var i = 1; i <= 12; i++) {
      scroll.jumpTo(i * 300);
      await tester.pumpAndSettle();
      scrolledTabCounts.add(_traversableDays(tester).length);
    }
    for (final entry in march.entries) {
      expect(_day(entry.key), findsNothing);
      expect(entry.value.parent, isNull);
      expect(() => entry.value.addListener(() {}), throwsFlutterError);
    }
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    for (final entry in march.entries) {
      expect(_dayNode(tester, entry.key), isNot(same(entry.value)));
    }
    expect(initialTabStops, {march['March 1, 2026']});
    expect(scrolledTabCounts, everyElement(1));
    expect(_traversableDays(tester), {_dayNode(tester, 'March 1, 2026')});
  });

  for (final layout in [
    SeedDatePickerLayout.month,
    SeedDatePickerLayout.twoMonths,
  ]) {
    testWidgets(
      '${layout.name} chevrons paint in each direction and keep their actions',
      (tester) async {
        for (final direction in TextDirection.values) {
          final months = <int>[];
          await tester.pumpWidget(
            _host(
              SizedBox(
                width: 650,
                child: SeedDatePicker(
                  key: ValueKey(direction),
                  visibleRange: layout,
                  today: DateTime(2026, 7, 12),
                  onViewDateChange: (date) => months.add(date.month),
                ),
              ),
              direction: direction,
            ),
          );
          await tester.pumpAndSettle();
          for (final (label, next) in [
            ('Previous month', false),
            ('Next month', true),
          ]) {
            final button = find.byTooltip(label);
            final icon = find.descendant(
              of: button,
              matching: find.byType(Icon),
            );
            final glyph = find.descendant(
              of: icon,
              matching: find.byType(RichText),
            );
            final glyphScale = tester
                .renderObject<RenderBox>(glyph)
                .getTransformTo(tester.renderObject<RenderBox>(icon))
                .entry(0, 0);
            final rtl = direction == TextDirection.rtl;
            final iconData = tester.widget<Icon>(icon).icon;
            expect(iconData, anyOf(Icons.chevron_left, Icons.chevron_right));
            final pointsRight =
                (iconData == Icons.chevron_right) != (glyphScale < 0);
            expect(pointsRight, next != rtl);
            await tester.tap(button);
            await tester.pumpAndSettle();
          }
          expect(months, [6, 7]);

          if (direction == TextDirection.rtl) {
            _dayNode(tester, 'July 12, 2026').requestFocus();
            await tester.pump();
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
            await tester.pumpAndSettle();
            expect(_dayNode(tester, 'July 11, 2026').hasPrimaryFocus, isTrue);
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
            await tester.pumpAndSettle();
            expect(_dayNode(tester, 'July 12, 2026').hasPrimaryFocus, isTrue);
            expect(months, [6, 7]);
          }
        }
      },
    );
  }

  test('date constraints count calendar days and reject invalid counts', () {
    final start = DateTime(2028, 2, 28, 23, 59);
    final minimum = seedRangeDayCountAtLeast(2);
    final maximum = seedRangeDayCountAtMost(2);
    for (final (end, days, meetsMinimum, meetsMaximum) in [
      (null, null, true, true),
      (DateTime.utc(2028, 2, 28), 1, false, true),
      (DateTime.utc(2028, 2, 29), 2, true, true),
      (DateTime.utc(2028, 3, 1), 3, true, false),
    ]) {
      if (end != null) expect(seedCalendarDayCount(start, end), days);
      final proposal = SeedDateSelection(start: start, end: end);
      expect(minimum(end ?? start, proposal), meetsMinimum);
      expect(maximum(end ?? start, proposal), meetsMaximum);
    }
    final singleDay = SeedDateSelection(start: start, end: start);
    expect(seedRangeDayCountAtLeast(1)(start, singleDay), isTrue);
    expect(seedRangeDayCountAtMost(1)(start, singleDay), isTrue);
    for (final constraint in [
      seedRangeDayCountAtLeast,
      seedRangeDayCountAtMost,
      seedMaxSelectionCount,
    ]) {
      for (final count in [-1, 0]) {
        expect(
          () => constraint(count),
          throwsA(
            isA<RangeError>()
                .having((error) => error.name, 'parameter', 'count')
                .having((error) => error.invalidValue, 'invalid value', count),
          ),
        );
      }
    }
  });

  testWidgets('range bounds constrain actual end-date selection', (
    tester,
  ) async {
    final proposals = <SeedDateRange?>[];
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 350,
          child: SeedDatePicker.range(
            today: DateTime(2028, 2, 28),
            visibleRange: SeedDatePickerLayout.twoMonths,
            constraints: [
              seedRangeDayCountAtLeast(2),
              seedRangeDayCountAtMost(2),
            ],
            onValueChange: proposals.add,
          ),
        ),
      ),
    );
    await tester.tap(_day('February 28, 2028'));
    await tester.pump();
    expect(proposals, hasLength(1));
    expect(proposals.single!.start, DateTime(2028, 2, 28));
    expect(proposals.single!.end, isNull);
    for (final label in ['February 28, 2028', 'March 1, 2028']) {
      await tester.tap(_day(label));
      await tester.pump();
      expect(proposals, hasLength(1));
    }
    await tester.tap(_day('February 29, 2028'));
    await tester.pump();
    expect(proposals, hasLength(2));
    expect(proposals.last!.start, DateTime(2028, 2, 28));
    expect(proposals.last!.end, DateTime(2028, 2, 29));
  });

  testWidgets('controller navigation and focus leave selection intact', (
    tester,
  ) async {
    final controller = SeedDatePickerController();
    final outside = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(outside.dispose);
    final requests = <(DateTime?, bool)>[];
    final views = <DateTime>[];
    final selections = <DateTime?>[];
    controller.addListener(
      () => requests.add((controller.target, controller.requestsFocus)),
    );
    await tester.pumpWidget(
      _host(
        Column(
          children: [
            Focus(focusNode: outside, child: const Text('Outside')),
            SizedBox(
              width: 350,
              child: SeedDatePicker(
                controller: controller,
                defaultValue: DateTime(2026, 3, 8),
                onViewDateChange: views.add,
                onValueChange: selections.add,
              ),
            ),
          ],
        ),
      ),
    );
    outside.requestFocus();
    await tester.pump();

    controller.navigateToDate(DateTime(2026, 4, 15, 18));
    await tester.pumpAndSettle();
    expect(find.text('April 2026'), findsOneWidget);
    expect(outside.hasPrimaryFocus, isTrue);
    expect(views, [DateTime(2026, 4)]);

    controller.focusDate(DateTime.utc(2026, 4, 16, 19));
    await tester.pumpAndSettle();
    expect(_dayNode(tester, 'April 16, 2026').hasPrimaryFocus, isTrue);
    expect(views, [DateTime(2026, 4), DateTime(2026, 4)]);

    controller.navigateToDate(DateTime(2026, 3, 8));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Semantics>(_day('March 8, 2026')).properties.selected,
      isTrue,
    );
    expect(_dayNode(tester, 'March 8, 2026').hasPrimaryFocus, isFalse);
    expect(selections, isEmpty);
    expect(requests, [
      (DateTime(2026, 4, 15), false),
      (DateTime(2026, 4, 16), true),
      (DateTime(2026, 3, 8), false),
    ]);
    expect(views, [DateTime(2026, 4), DateTime(2026, 4), DateTime(2026, 3)]);

    outside.requestFocus();
    await tester.pump();
    controller.focusDate(DateTime(2026, 4, 16));
    controller.navigateToDate(DateTime(2026, 4, 17));
    await tester.pumpAndSettle();
    expect(find.text('April 2026'), findsOneWidget);
    expect(outside.hasPrimaryFocus, isTrue);
    expect(requests.sublist(3), [
      (DateTime(2026, 4, 16), true),
      (DateTime(2026, 4, 17), false),
    ]);
    expect(views.sublist(3), [DateTime(2026, 4), DateTime(2026, 4)]);
    expect(selections, isEmpty);
  });
}
