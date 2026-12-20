import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

Widget _host(Widget child, {bool dark = false, bool rtl = false}) =>
    MaterialApp(
      theme: (dark ? SeedThemeData.dark() : SeedThemeData.light())
          .toThemeData(),
      home: Scaffold(
        body: Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(width: 350, child: child),
          ),
        ),
      ),
    );

Finder _day(DateTime date) {
  final label = DateFormat.yMMMMEEEEd('en_US').format(date);
  return find.byWidgetPredicate(
    (widget) => widget is Semantics && widget.properties.label == label,
  );
}

FocusNode _node(WidgetTester tester, DateTime date) => tester
    .widgetList<Focus>(
      find.ancestor(of: _day(date), matching: find.byType(Focus)),
    )
    .firstWhere((focus) => focus.onKeyEvent != null && focus.focusNode != null)
    .focusNode!;

Finder _circle(DateTime date, Color color) => find.descendant(
  of: _day(date),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).shape == BoxShape.circle &&
        (widget.decoration as BoxDecoration).color == color,
  ),
);

void main() {
  testWidgets('header icons keep wheel and navigation actions on the buttons', (
    tester,
  ) async {
    final views = <DateTime>[];
    await tester.pumpWidget(
      _host(
        SeedDatePicker.range(
          defaultViewDate: DateTime(2026, 6),
          onViewDateChange: views.add,
          headerIcon: GestureDetector(
            onTap: () => fail('The decorative icon intercepted the tap'),
            child: const Icon(Icons.close, semanticLabel: 'Decoration'),
          ),
          leftIcon: const Icon(Icons.remove),
          rightIcon: const Icon(Icons.add),
          wheelBuilder: (_, _) => const Text('Custom wheel'),
        ),
      ),
    );
    final trigger = find.byIcon(Icons.close);
    final rotation = find.ancestor(
      of: trigger,
      matching: find.byType(RotatedBox),
    );
    expect(tester.widget<RotatedBox>(rotation).quarterTurns, 0);
    expect(find.bySemanticsLabel('Decoration'), findsNothing);
    expect(tester.getSize(trigger), const Size.square(20));
    await tester.tapAt(tester.getCenter(trigger));
    await tester.pumpAndSettle();
    expect(find.text('Custom wheel'), findsOneWidget);
    expect(tester.widget<RotatedBox>(rotation).quarterTurns, 2);
    await tester.tapAt(tester.getCenter(find.byIcon(Icons.add)));
    await tester.pumpAndSettle();
    expect(views, isEmpty);
    await tester.tapAt(tester.getCenter(trigger));
    await tester.pumpAndSettle();
    expect(tester.widget<RotatedBox>(rotation).quarterTurns, 0);
    await tester.tapAt(tester.getCenter(find.byIcon(Icons.remove)));
    await tester.pumpAndSettle();
    expect(views, [DateTime(2026, 5)]);
  });

  testWidgets('RTL uses physical icons from the active header or calendar', (
    tester,
  ) async {
    final views = <DateTime>[];
    for (final twoMonths in [false, true]) {
      await tester.pumpWidget(
        _host(
          twoMonths
              ? SeedDatePicker.multiple(
                  key: const ValueKey('calendar'),
                  visibleRange: SeedDatePickerLayout.twoMonths,
                  defaultViewDate: DateTime(2026, 6),
                  onViewDateChange: views.add,
                  leftIcon: const Icon(Icons.remove),
                  rightIcon: const Icon(Icons.add),
                  headerIcon: const Icon(Icons.close),
                  calendarLeftIcon: const Icon(Icons.chevron_left),
                  calendarRightIcon: const Icon(Icons.chevron_right),
                )
              : SeedDatePicker(
                  defaultViewDate: DateTime(2026, 6),
                  onViewDateChange: views.add,
                  leftIcon: const Icon(Icons.chevron_left),
                  rightIcon: const Icon(Icons.chevron_right),
                  calendarLeftIcon: const Icon(Icons.remove),
                  calendarRightIcon: const Icon(Icons.add),
                ),
          rtl: true,
        ),
      );
      expect(find.byIcon(Icons.add), findsNothing);
      expect(find.byIcon(Icons.remove), findsNothing);
      expect(find.byIcon(Icons.close), findsNothing);
      for (final (label, glyph) in [
        ('Previous month', Icons.chevron_right),
        ('Next month', Icons.chevron_left),
      ]) {
        final icon = find.descendant(
          of: find.byTooltip(label),
          matching: find.byIcon(glyph),
        );
        expect(Directionality.of(tester.element(icon)), TextDirection.ltr);
        await tester.tapAt(tester.getCenter(icon));
        await tester.pumpAndSettle();
      }
      expect(views, [DateTime(2026, 5), DateTime(2026, 6)]);
      views.clear();
    }
  });

  testWidgets('week navigation reaches the final partial week', (tester) async {
    final views = <DateTime>[];
    await tester.pumpWidget(
      _host(
        SeedDatePicker(
          visibleRange: SeedDatePickerLayout.week,
          weekStartsOn: DateTime.sunday,
          defaultViewDate: DateTime(2026, 12, 26),
          yearRange: (start: 2026, end: 2026),
          onViewDateChange: views.add,
        ),
      ),
    );
    await tester.tap(find.byTooltip('Next week'));
    await tester.pumpAndSettle();
    expect(_day(DateTime(2026, 12, 31)), findsOneWidget);
    expect(views, [DateTime(2026, 12, 27)]);
  });

  for (final layout in [
    SeedDatePickerLayout.week,
    SeedDatePickerLayout.twoWeeks,
  ]) {
    testWidgets(
      '${layout.name} clamps today to the last day before grouping weeks',
      (tester) async {
        await tester.pumpWidget(
          _host(
            SeedDatePicker(
              visibleRange: layout,
              weekStartsOn: DateTime.sunday,
              today: DateTime(2026, 1, 15),
              yearRange: (start: 2025, end: 2025),
            ),
          ),
        );
        expect(_day(DateTime(2025, 12, 28)), findsOneWidget);
        expect(_day(DateTime(2025, 12, 31)), findsOneWidget);
      },
    );
    testWidgets(
      '${layout.name} regroups the stored week start when weekdays change',
      (tester) async {
        final views = <DateTime>[];
        Widget calendar(int weekday) => _host(
          SeedDatePicker(
            visibleRange: layout,
            defaultViewDate: DateTime(2024, 1, 10),
            weekStartsOn: weekday,
            onViewDateChange: views.add,
          ),
        );
        await tester.pumpWidget(calendar(DateTime.sunday));
        expect(_day(DateTime(2024, 1, 1)), findsNothing);
        for (var i = 0; i < 2; i++) {
          await tester.pumpWidget(calendar(DateTime.monday));
          expect(_day(DateTime(2024, 1, 1)), findsOneWidget);
          await tester.pumpWidget(calendar(DateTime.sunday));
          expect(_day(DateTime(2024, 1, 1)), findsNothing);
          expect(_day(DateTime(2024, 1, 7)), findsOneWidget);
        }
        expect(views, isEmpty);
      },
    );
  }

  testWidgets(
    'narrowing the uncontrolled view reports its corrected month once',
    (tester) async {
      final views = <DateTime>[];
      Widget calendar(int end) => _host(
        SeedDatePicker(
          today: DateTime(2026, 6, 15),
          yearRange: (start: 2025, end: end),
          onViewDateChange: views.add,
        ),
      );
      await tester.pumpWidget(calendar(2026));
      await tester.pumpWidget(calendar(2025));
      await tester.pumpWidget(calendar(2025));
      await tester.pumpAndSettle();
      expect(find.text('December 2025'), findsOneWidget);
      expect(views, [DateTime(2025, 12)]);
    },
  );

  testWidgets(
    'default year bounds block navigation and adjacent month selection',
    (tester) async {
      final views = <DateTime>[];
      final selections = <DateTime?>[];
      await tester.pumpWidget(
        _host(
          SeedDatePicker(
            visibleRange: SeedDatePickerLayout.twoMonths,
            today: DateTime(2026, 6, 15),
            defaultViewDate: DateTime(2126, 12),
            onViewDateChange: views.add,
            onValueChange: selections.add,
          ),
        ),
      );
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      await tester.tap(_day(DateTime(2127, 1, 5)));
      expect(views, isEmpty);
      expect(selections, isEmpty);
    },
  );

  testWidgets('a newly out-of-range month blocks multiple deselection', (
    tester,
  ) async {
    final values = <List<DateTime>>[];
    Widget calendar(int end) => _host(
      SeedDatePicker.multiple(
        visibleRange: SeedDatePickerLayout.twoMonths,
        defaultViewDate: DateTime(2026, 12),
        yearRange: (start: 2026, end: end),
        onValueChange: values.add,
      ),
    );
    final day = DateTime(2027, 1, 5);
    await tester.pumpWidget(calendar(2027));
    await tester.tap(_day(day));
    await tester.pumpAndSettle();
    await tester.pumpWidget(calendar(2026));
    await tester.tap(_day(day));
    await tester.pumpAndSettle();
    expect(values.single, [day]);
    expect(
      tester.getSemantics(_day(day)),
      isSemantics(isSelected: true, isEnabled: false),
    );
  });

  testWidgets('constraints can compare a proposal with the prior selection', (
    tester,
  ) async {
    final values = <DateTime?>[];
    await tester.pumpWidget(
      _host(
        SeedDatePicker(
          defaultValue: DateTime(2026, 5, 1),
          constraints: [
            (day, selection) =>
                day.difference(selection.previous!.date!).inDays.abs() <= 7,
          ],
          onValueChange: values.add,
        ),
      ),
    );
    for (final day in [12, 7, 12]) {
      await tester.tap(_day(DateTime(2026, 5, day)));
      await tester.pumpAndSettle();
    }
    expect(values, [DateTime(2026, 5, 7), DateTime(2026, 5, 12)]);
  });

  testWidgets(
    'replacement content spans the column over a top-aligned range circle',
    (tester) async {
      final start = DateTime(2026, 11, 15);
      const key = ValueKey('replacement');
      await tester.pumpWidget(
        _host(
          SeedDatePicker.range(
            defaultValue: SeedDateRange(
              start: start,
              end: DateTime(2026, 11, 18),
            ),
            dateCellContent: (_, info) => info.date == start
                ? const SizedBox(key: key, width: double.infinity, height: 64)
                : Text(info.label),
          ),
        ),
      );
      final colors = tester.element(find.byType(SeedDatePicker)).seedColor;
      final circle = _circle(start, colors.bg.neutralSolid);
      final top = tester.getTopLeft(_day(start)).dy;
      expect(tester.getSize(find.byKey(key)), const Size(50, 64));
      expect(tester.getSize(circle), const Size.square(42));
      expect(tester.getTopLeft(circle).dy, top + 3);
      expect(tester.getTopLeft(find.byKey(key)).dy, top + 3);
    },
  );

  testWidgets('calendar announces its month, today and fixed range start', (
    tester,
  ) async {
    final start = DateTime(2026, 9, 10);
    final today = DateTime(2026, 9, 15);
    await tester.pumpWidget(
      _host(
        SeedDatePicker.range(
          today: today,
          defaultValue: SeedDateRange(start: start),
          rangeStartReadOnly: true,
          ariaLabels: const SeedDatePickerAriaLabels(
            nextMonth: 'Later',
            readOnlyRangeStart: 'Fixed start',
          ),
        ),
      ),
    );
    final root = find.bySemanticsLabel('Select date');
    expect(
      tester.getSemantics(root),
      isSemantics(isLiveRegion: true, value: 'September 2026'),
    );
    expect(tester.getSemantics(_day(start)).value, 'Fixed start');
    expect(tester.getSemantics(_day(today)).value, 'Today');
    final title = tester.widget<Text>(find.text('September 2026'));
    expect(title.maxLines, 1);
    expect(title.overflow, TextOverflow.ellipsis);
    await tester.tap(find.byTooltip('Later'));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(root).value, 'October 2026');
  });

  group('Selecting the current day', () {
    setUpAll(loadSeedTestFonts);
    testWidgets('DatePicker does not report reselecting the same date', (
      tester,
    ) async {
      var changes = 0;
      await tester.pumpWidget(
        fontApp(
          SizedBox(
            width: 360,
            height: 600,
            child: SingleChildScrollView(
              child: SeedDatePicker(
                defaultValue: DateTime(2026, 11, 10),
                today: DateTime(2026, 11, 2),
                onValueChange: (_) => changes++,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('10'));
      await tester.pump();
      expect(changes, 0);
      await tester.tap(find.text('11'));
      await tester.pump();
      expect(changes, 1);
    });
  });

  for (final custom in [false, true]) {
    testWidgets(
      'an open weekly wheel refreshes bounds and locale (custom=$custom)',
      (tester) async {
        late SeedDatePickerWheelRenderProps props;
        Widget picker(Locale locale, DateTime lastDate) => _host(
          SeedDatePicker(
            locale: locale,
            visibleRange: SeedDatePickerLayout.week,
            weekStartsOn: DateTime.sunday,
            defaultViewDate: DateTime(2026, 11, 20),
            firstDate: DateTime(2026),
            lastDate: lastDate,
            wheelBuilder: custom
                ? (_, value) {
                    props = value;
                    return const Text('Custom wheel');
                  }
                : null,
          ),
        );

        await tester.pumpWidget(
          picker(const Locale('ko'), DateTime(2030, 12, 31)),
        );
        await tester.tap(find.text('2026년 11월'));
        await tester.pumpAndSettle();
        if (custom) {
          expect(props.columns.last.options.last.label, '12월');
          expect(props.columns.last.value, 11);
        } else {
          expect(find.text('11월'), findsWidgets);
        }

        await tester.pumpWidget(
          picker(const Locale('en', 'US'), DateTime(2030, 12, 31)),
        );
        await tester.pumpAndSettle();
        if (custom) {
          expect(props.columns.last.options.last.label, 'December');
          expect(props.columns.last.value, 11);
        } else {
          expect(find.text('November'), findsWidgets);
          expect(find.text('11월'), findsNothing);
        }

        await tester.pumpWidget(
          picker(const Locale('en', 'US'), DateTime(2026, 6, 30)),
        );
        await tester.pumpAndSettle();
        if (custom) {
          expect(find.text('Custom wheel'), findsOneWidget);
          expect(props.columns.first.options.map((item) => item.value), [2026]);
          expect(props.columns.last.options.map((item) => item.value), [
            1,
            2,
            3,
            4,
            5,
            6,
          ]);
          expect(props.columns.last.options.last.label, 'June');
          expect(props.columns.last.value, 6);
          expect(props.columns.last.loop, isFalse);
        } else {
          final wheel = tester.widget<SeedWheelPicker>(
            find.byType(SeedWheelPicker),
          );
          expect(wheel.columns.first.itemCount, 1);
          expect(wheel.columns.last.itemCount, 6);
          expect(wheel.columns.last.index, 5);
          expect(wheel.columns.last.semanticValue(5), 'June');
          expect(wheel.columns.last.loop, isFalse);
          expect(find.text('June'), findsWidgets);
          expect(find.text('11월'), findsNothing);
        }
      },
    );
  }

  for (final dark in [false, true]) {
    testWidgets('today and range interior use muted foreground (dark=$dark)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          SeedDatePicker.range(
            today: DateTime(2026, 11, 20),
            defaultValue: SeedDateRange(
              start: DateTime(2026, 11, 11),
              end: DateTime(2026, 11, 16),
            ),
          ),
          dark: dark,
        ),
      );
      final colors = tester.element(find.byType(SeedDatePicker)).seedColor;
      for (final day in [14, 20, 22]) {
        final label = tester.widget<Text>(
          find.descendant(
            of: _day(DateTime(2026, 11, day)),
            matching: find.text('$day'),
          ),
        );
        expect(
          label.style!.color,
          colors.fg.neutralMuted,
          reason: 'November $day',
        );
      }
    });
  }

  for (final rtl in [false, true]) {
    testWidgets('header label has 4px padding on both sides (rtl=$rtl)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(SeedDatePicker(today: DateTime(2026, 11, 20)), rtl: rtl),
      );
      final title = find.text('November 2026');
      final row = find.ancestor(of: title, matching: find.byType(Row)).first;
      final header = find
          .ancestor(of: title, matching: find.byType(SeedPressable))
          .first;
      expect(tester.getTopLeft(row).dx - tester.getTopLeft(header).dx, 4);
      expect(tester.getTopRight(header).dx - tester.getTopRight(row).dx, 4);
    });
  }

  testWidgets('supplement starts 3px below the 42px selection circle', (
    tester,
  ) async {
    final selected = DateTime(2026, 11, 15);
    const supplement = ValueKey('supplement');
    await tester.pumpWidget(
      _host(
        SeedDatePicker(
          defaultValue: selected,
          dateCellSupplement: (_, info) => info.date == selected
              ? const SizedBox(key: supplement, width: 20, height: 12)
              : const SizedBox.shrink(),
        ),
      ),
    );
    final colors = tester.element(find.byType(SeedDatePicker)).seedColor;
    final circle = _circle(selected, colors.bg.neutralSolid);
    expect(tester.getSize(circle).shortestSide, 42);
    expect(
      tester.getTopLeft(find.byKey(supplement)).dy -
          tester.getBottomLeft(circle).dy,
      3,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'paging replaces retired day nodes and preserves selection and focus',
    (tester) async {
      final controller = SeedDatePickerController();
      addTearDown(controller.dispose);
      final initial = DateTime(2020, 1, 15);
      await tester.pumpWidget(
        _host(SeedDatePicker(controller: controller, defaultValue: initial)),
      );
      final retired = <FocusNode>[];
      bool disposed(FocusNode node) {
        void listener() {}
        try {
          node.addListener(listener);
          node.removeListener(listener);
          return false;
        } on FlutterError {
          return true;
        }
      }

      for (var month = 1; month <= 120; month++) {
        retired.add(_node(tester, DateTime(2020, month, 15)));
        await tester.tap(find.byTooltip('Next month'));
        await tester.pumpAndSettle();
      }
      expect(retired.where(disposed), hasLength(120));
      controller.focusDate(initial);
      await tester.pumpAndSettle();
      expect(_node(tester, initial), isNot(same(retired.first)));
      expect(_node(tester, initial).hasPrimaryFocus, isTrue);
      expect(
        tester.widget<Semantics>(_day(initial)).properties.selected,
        isTrue,
      );
    },
  );

  testWidgets('day semantics expose button role, availability and selection', (
    tester,
  ) async {
    final enabledDay = DateTime(2026, 11, 23);
    final unavailableDay = DateTime(2026, 11, 22);
    final selected = <DateTime?>[];
    await tester.pumpWidget(
      _host(
        SeedDatePicker(
          today: enabledDay,
          selectableDayPredicate: (date) => date != unavailableDay,
          onValueChange: selected.add,
        ),
      ),
    );
    expect(
      tester.getSemantics(_day(enabledDay)),
      isSemantics(isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(_day(unavailableDay)),
      isSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
        hasTapAction: false,
      ),
    );
    await tester.tap(_day(unavailableDay));
    await tester.pumpAndSettle();
    expect(selected, isEmpty);
    final button = tester.getSemantics(_day(enabledDay));
    button.owner!.performAction(button.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(selected, [enabledDay]);
    expect(
      tester.getSemantics(_day(enabledDay)),
      isSemantics(isButton: true, isSelected: true),
    );
  });

  testWidgets('Tab clears the focused flag on the day just left', (
    tester,
  ) async {
    final after = FocusNode();
    addTearDown(after.dispose);
    final day = DateTime(2026, 11, 21);
    await tester.pumpWidget(
      _host(
        Column(
          children: [
            SeedDatePicker(today: day),
            TextButton(
              focusNode: after,
              onPressed: () {},
              child: const Text('After'),
            ),
          ],
        ),
      ),
    );
    _node(tester, day).requestFocus();
    await tester.pump();
    expect(tester.getSemantics(_day(day)), isSemantics(isFocused: true));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(after.hasPrimaryFocus, isTrue);
    expect(tester.getSemantics(_day(day)), isSemantics(isFocused: false));
  });

  for (final yearFirst in [false, true]) {
    testWidgets(
      'custom wheel merges two same-frame changes (yearFirst=$yearFirst)',
      (tester) async {
        final views = <DateTime>[];
        final selections = <DateTime?>[];
        await tester.pumpWidget(
          _host(
            SeedDatePicker(
              defaultViewDate: DateTime(2026, 6),
              onViewDateChange: views.add,
              onValueChange: selections.add,
              wheelBuilder: (_, props) => TextButton(
                onPressed: () {
                  final [year, month] = props.columns;
                  if (yearFirst) {
                    year.onValueChange(2027);
                    month.onValueChange(12);
                  } else {
                    month.onValueChange(12);
                    year.onValueChange(2027);
                  }
                },
                child: Text(
                  'Draft ${props.columns.first.value}/${props.columns.last.value}',
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('June 2026'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Draft 2026/6'));
        await tester.pumpAndSettle();
        expect(find.text('Draft 2027/12'), findsOneWidget);
        expect(views, isEmpty);
        await tester.tap(find.text('June 2026'));
        await tester.pumpAndSettle();
        expect(find.text('December 2027'), findsOneWidget);
        expect(views, [DateTime(2027, 12)]);
        expect(selections, isEmpty);
      },
    );
  }

  for (final layout in [
    SeedDatePickerLayout.week,
    SeedDatePickerLayout.twoWeeks,
  ]) {
    testWidgets('RTL ${layout.name} glyphs and actions agree', (tester) async {
      final views = <DateTime>[];
      await tester.pumpWidget(
        _host(
          SeedDatePicker(
            visibleRange: layout,
            weekStartsOn: DateTime.sunday,
            today: DateTime(2026, 7, 12),
            onViewDateChange: views.add,
          ),
          rtl: true,
        ),
      );
      final suffix = layout == SeedDatePickerLayout.week ? 'week' : 'two weeks';
      for (final (label, pointsRight) in [
        ('Previous $suffix', true),
        ('Next $suffix', false),
      ]) {
        final button = find.byTooltip(label);
        final icon = find.descendant(of: button, matching: find.byType(Icon));
        final glyph = find.descendant(
          of: icon,
          matching: find.byType(RichText),
        );
        final scale = tester
            .renderObject<RenderBox>(glyph)
            .getTransformTo(tester.renderObject<RenderBox>(icon))
            .entry(0, 0);
        expect(
          (tester.widget<Icon>(icon).icon == Icons.chevron_right) !=
              (scale < 0),
          pointsRight,
        );
        await tester.tap(button);
        await tester.pumpAndSettle();
      }
      final step = layout == SeedDatePickerLayout.week ? 7 : 14;
      expect(views, [DateTime(2026, 7, 12 - step), DateTime(2026, 7, 12)]);
    });
  }

  testWidgets('settled same-month focus schedules its own frame', (
    tester,
  ) async {
    final controller = SeedDatePickerController();
    addTearDown(controller.dispose);
    final selections = <DateTime?>[];
    final day = DateTime(2026, 7, 30);
    await tester.pumpWidget(
      _host(
        SeedDatePicker(
          controller: controller,
          defaultViewDate: DateTime(2026, 7),
          onValueChange: selections.add,
        ),
      ),
    );
    await tester.pumpAndSettle();
    controller.focusDate(day);
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
    expect(_node(tester, day).hasPrimaryFocus, isTrue);
    expect(selections, isEmpty);
  });

  test('both native DateTime endpoints count without overflow', () {
    final first = DateTime.fromMillisecondsSinceEpoch(
      -8640000000000000,
      isUtc: true,
    );
    final last = DateTime.fromMillisecondsSinceEpoch(
      8640000000000000,
      isUtc: true,
    );
    final proposal = SeedDateSelection(start: first, end: last);
    expect(seedCalendarDayCount(first, last), 200000001);
    expect(seedRangeDayCountAtMost(30)(last, proposal), isFalse);
    expect(seedRangeDayCountAtMost(200000001)(last, proposal), isTrue);
    expect(seedRangeDayCountAtLeast(200000001)(last, proposal), isTrue);
  });

  testWidgets('pointer down paints a circle over the interior range band', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        SeedDatePicker.range(
          defaultValue: SeedDateRange(
            start: DateTime(2026, 2, 11),
            end: DateTime(2026, 2, 16),
          ),
        ),
      ),
    );
    final color = tester
        .element(find.byType(SeedDatePicker))
        .seedColor
        .bg
        .transparentPressed;
    for (final day in [18, 14]) {
      final date = DateTime(2026, 2, day);
      final circle = _circle(date, color);
      expect(circle, findsNothing);
      final gesture = await tester.startGesture(tester.getCenter(_day(date)));
      await tester.pump(const Duration(milliseconds: 150));
      expect(circle, findsOneWidget, reason: 'February $day');
      // BoxShape.circle uses the shorter side of its decoration bounds.
      expect(tester.getSize(circle).shortestSide, 42);
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(circle, findsNothing);
    }
  });

  testWidgets(
    'initial and replacement controllers replay only the latest target',
    (tester) async {
      final original = SeedDatePickerController()
        ..focusDate(DateTime(2030, 3, 3))
        ..navigateToDate(DateTime(2031, 5, 12));
      final replacement = SeedDatePickerController()
        ..focusDate(DateTime(2031, 6, 12));
      addTearDown(original.dispose);
      addTearDown(replacement.dispose);
      final views = <DateTime>[];
      final selections = <DateTime?>[];
      Widget picker(SeedDatePickerController controller) => _host(
        SeedDatePicker(
          controller: controller,
          defaultViewDate: DateTime(2026, 1),
          onViewDateChange: views.add,
          onValueChange: selections.add,
        ),
      );

      await tester.pumpWidget(picker(original));
      await tester.pumpAndSettle();
      expect(find.text('May 2031'), findsOneWidget);
      expect(_node(tester, DateTime(2031, 5, 12)).hasPrimaryFocus, isFalse);
      await tester.pumpWidget(picker(replacement));
      await tester.pumpAndSettle();
      expect(_node(tester, DateTime(2031, 6, 12)).hasPrimaryFocus, isTrue);
      await tester.pumpWidget(picker(replacement));
      original.navigateToDate(DateTime(2031, 7));
      await tester.pumpAndSettle();
      expect(views, [DateTime(2031, 5), DateTime(2031, 6)]);
      expect(selections, isEmpty);
    },
  );

  for (final accept in [false, true]) {
    testWidgets(
      'controlled view keeps ownership of a queued focus (accept=$accept)',
      (tester) async {
        final controller = SeedDatePickerController()
          ..focusDate(DateTime(2031, 5, 12));
        addTearDown(controller.dispose);
        final views = <DateTime>[];
        var view = DateTime(2026, 1);
        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                return SeedDatePicker(
                  controller: controller,
                  viewDate: view,
                  onViewDateChange: (date) {
                    views.add(date);
                    if (accept) setState(() => view = date);
                  },
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(views, [DateTime(2031, 5)]);
        if (accept) {
          expect(_node(tester, DateTime(2031, 5, 12)).hasPrimaryFocus, isTrue);
        } else {
          expect(find.text('January 2026'), findsOneWidget);
          expect(find.text('May 2031'), findsNothing);
        }
      },
    );
  }

  for (final (key, boundary) in [
    (LogicalKeyboardKey.pageDown, 30),
    (LogicalKeyboardKey.pageUp, 5),
  ]) {
    testWidgets('${key.keyLabel} clamps focus to November $boundary', (
      tester,
    ) async {
      final selections = <DateTime?>[];
      final views = <DateTime>[];
      final origin = DateTime(2026, 11, 20);
      await tester.pumpWidget(
        _host(
          SeedDatePicker(
            today: origin,
            firstDate: DateTime(2026, 11, 5),
            lastDate: DateTime(2026, 11, 30),
            onViewDateChange: views.add,
            onValueChange: selections.add,
          ),
        ),
      );
      _node(tester, origin).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      final target = DateTime(2026, 11, boundary);
      expect(_node(tester, target).hasPrimaryFocus, isTrue);
      expect(views, isEmpty);
      expect(selections, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(selections, [target]);
    });
  }
}
