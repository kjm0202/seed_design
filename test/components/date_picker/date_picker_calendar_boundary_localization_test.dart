import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _host(Widget child, {Locale locale = const Locale('en', 'US')}) =>
    MaterialApp(
      locale: locale,
      supportedLocales: [locale],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: SeedThemeData.light().toThemeData(),
      home: Scaffold(
        body: Align(alignment: Alignment.topCenter, child: child),
      ),
    );

void main() {
  test('range exclusions inspect every civil day across a date-line shift', () {
    final end = DateTime(2011, 12, 31);
    final selection = SeedDateSelection(
      start: DateTime(2011, 12, 29),
      end: end,
    );
    bool skipped(DateTime date) =>
        date.year == 2011 && date.month == 12 && date.day == 30;
    expect(seedExcludeDates(skipped)(end, selection), isFalse);
    expect(
      seedExcludeDates(skipped, scope: SeedExcludeDatesScope.selection)(
        end,
        selection,
      ),
      isTrue,
    );
  });

  final skipsDecember30 = DateTime(2011, 12, 30).day != 30;

  test('date helpers compare calendar fields and format SEED keys', () {
    final local = DateTime(2024, 2, 9, 23, 59);
    final utc = DateTime.utc(2024, 2, 9);
    expect(seedCompareDates(local, utc), 0);
    expect(seedIsSameDate(local, utc), isTrue);
    expect(seedIsSameDate(null, utc), isFalse);
    expect(seedIsSameDate(local, null), isFalse);
    expect(seedIsSameDate(null, null), isFalse);
    expect(seedCompareDates(local, DateTime.utc(2024, 3)), lessThan(0));
    expect(seedCompareDates(local, DateTime.utc(2023, 12, 31)), greaterThan(0));
    expect(seedDateKey(local), '2024-02-09');
    expect(seedDateKey(DateTime.utc(7, 12, 1)), '7-12-01');
    final proposal = SeedDateSelection(dates: [utc, DateTime.utc(2024, 3)]);
    expect(seedMaxSelectionCount(1)(local, proposal), isFalse);
  });

  test('inclusive constraints preserve UTC days across a date-line shift', () {
    final friday = DateTime.utc(2011, 12, 30, 23);
    final saturday = DateTime.utc(2011, 12, 31);
    const proposal = SeedDateSelection();
    expect(seedCompareDates(friday, saturday), lessThan(0));
    expect(seedIsSameDate(friday, saturday), isFalse);
    expect(seedDateOnOrAfter(saturday)(friday, proposal), isFalse);
    expect(seedDateOnOrBefore(friday)(saturday, proposal), isFalse);
    final midnight = seedDateOnly(friday);
    expect(seedDateKey(midnight), '2011-12-30');
    expect(midnight.isUtc, skipsDecember30);
    expect(seedDateOnOrAfter(friday)(midnight, proposal), isTrue);
    expect(seedDateOnOrBefore(friday)(midnight, proposal), isTrue);
    expect(seedDateOnly(saturday), DateTime(2011, 12, 31));
  });

  testWidgets('a UTC selection and upper bound never spill into Saturday', (
    tester,
  ) async {
    final friday = DateTime.utc(2011, 12, 30, 19);
    final cells = <int, SeedDateCellInfo>{};
    await tester.pumpWidget(
      _host(
        SeedDatePicker(
          defaultValue: friday,
          today: friday,
          lastDate: friday,
          visibleRange: SeedDatePickerLayout.week,
          weekStartsOn: DateTime.friday,
          dateCellContent: (_, info) {
            cells[info.date.day] = info;
            return Text(info.label);
          },
        ),
      ),
    );
    expect(cells[30]?.selected, skipsDecember30 ? isNull : isTrue);
    expect(cells[31]!.selected, isFalse);
    expect(cells[31]!.today, isFalse);
    expect(cells[31]!.unavailable, isTrue);
    expect(cells[31]!.focusTarget, skipsDecember30);
    expect(cells.values.where((cell) => cell.focusTarget), hasLength(1));
  });

  testWidgets('a UTC range start remains distinct from the next local date', (
    tester,
  ) async {
    final friday = DateTime.utc(2011, 12, 30);
    SeedDateRange? selected;
    await tester.pumpWidget(
      _host(
        SeedDatePicker.range(
          defaultValue: SeedDateRange(start: friday),
          rangeStartReadOnly: true,
          onValueChange: (range) => selected = range,
          dateCellContent: (_, info) => Text(info.label),
        ),
      ),
    );
    await tester.tap(find.text('31'));
    await tester.pump();
    expect(seedIsSameDate(selected?.start, friday), isTrue);
    expect(selected?.end, DateTime(2011, 12, 31));
  });

  testWidgets('Page Up moves backward past an absent calendar day', (
    tester,
  ) async {
    final controller = SeedDatePickerController();
    addTearDown(controller.dispose);
    final selections = <DateTime?>[];
    await tester.pumpWidget(
      _host(
        SeedDatePicker(
          controller: controller,
          defaultViewDate: DateTime(2012, 1),
          onValueChange: selections.add,
        ),
      ),
    );
    controller.focusDate(DateTime.utc(2012, 1, 30));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(selections, [DateTime(2011, 12, skipsDecember30 ? 29 : 30)]);
  });

  testWidgets('custom cells keep a skipped date empty and select unique days', (
    tester,
  ) async {
    final days = <DateTime>[];
    final selections = <DateTime?>[];
    await tester.pumpWidget(
      _host(
        SeedDatePicker(
          defaultViewDate: DateTime(2011, 12, 1),
          onValueChange: selections.add,
          dateCellContent: (_, info) {
            days.add(info.date);
            return Text(info.label);
          },
        ),
      ),
    );
    expect(days, [
      for (var i = 1; i <= 31; i++)
        if (i != 30 || !skipsDecember30) DateTime(2011, 12, i),
    ]);
    expect(find.text('30'), skipsDecember30 ? findsNothing : findsOneWidget);
    expect(find.text('31'), findsOneWidget);
    expect(
      tester.getCenter(find.text('31')).dx,
      tester.getCenter(find.text('Sat')).dx,
    );

    await tester.tap(find.text('31'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(selections, [
      DateTime(2011, 12, 31),
      DateTime(2011, 12, skipsDecember30 ? 29 : 30),
    ]);
  });

  for (final layout in SeedDatePickerLayout.values) {
    testWidgets('$layout keeps the default cells in their weekday columns', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          SeedDatePicker(
            defaultViewDate: DateTime(2011, 12, 31),
            visibleRange: layout,
            weekStartsOn: DateTime.friday,
            firstDate: DateTime(2011, 12),
            lastDate: DateTime(2012, 1, 31),
            height: 500,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final december31 = find.bySemanticsLabel('Saturday, December 31, 2011');
      expect(december31, findsOneWidget);
      expect(
        find.bySemanticsLabel('Friday, December 30, 2011'),
        skipsDecember30 ? findsNothing : findsOneWidget,
      );
      expect(
        tester.getCenter(december31).dx,
        closeTo(tester.getCenter(find.text('Sat').first).dx, 1),
      );
      if (layout == SeedDatePickerLayout.week) {
        expect(find.bySemanticsLabel('Friday, January 6, 2012'), findsNothing);
      }
    });
  }

  testWidgets('weekday headers and date cells speak full localized names', (
    tester,
  ) async {
    for (final (locale, shortMonday, weekdays, fullDate) in [
      (
        const Locale('en', 'US'),
        'Mon',
        [
          'Monday',
          'Tuesday',
          'Wednesday',
          'Thursday',
          'Friday',
          'Saturday',
          'Sunday',
        ],
        'Monday, October 5, 2026',
      ),
      (
        const Locale('fr'),
        'lun.',
        [
          'lundi',
          'mardi',
          'mercredi',
          'jeudi',
          'vendredi',
          'samedi',
          'dimanche',
        ],
        'lundi 5 octobre 2026',
      ),
    ]) {
      await tester.pumpWidget(
        _host(
          SeedDatePicker(
            defaultValue: DateTime(2026, 10, 5),
            weekStartsOn: DateTime.monday,
          ),
          locale: locale,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(shortMonday), findsOneWidget);
      expect(find.bySemanticsLabel(shortMonday), findsNothing);
      var previousX = -1.0;
      for (final weekday in weekdays) {
        final heading = find.bySemanticsLabel(weekday);
        expect(heading, findsOneWidget);
        final x = tester.getCenter(heading).dx;
        expect(x, greaterThan(previousX));
        previousX = x;
      }
      expect(
        tester.getSemantics(find.bySemanticsLabel(fullDate)),
        isSemantics(label: fullDate, isFocusable: true, isSelected: true),
      );
    }
  });

  testWidgets('reset copy follows scoped and explicit picker translations', (
    tester,
  ) async {
    const french = Locale('fr');
    final selected = <DateTime?>[];
    var resets = 0;

    Future<void> show({Locale? locale, String? scoped, String? label}) async {
      await tester.pumpWidget(
        _host(
          SeedLocalizations(
            labels: const {},
            datePickerResetLabel: scoped,
            child: SeedLocalizations(
              labels: const {SeedLabel.cancel: 'Annuler'},
              child: SeedDatePicker(
                defaultValue: DateTime(2026, 10, 5),
                locale: locale,
                showReset: true,
                resetLabel: label,
                onValueChange: selected.add,
                onReset: () => resets++,
              ),
            ),
          ),
          locale: french,
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(scoped: 'Réinitialiser');
    expect(find.text('octobre 2026'), findsOneWidget);
    expect(find.bySemanticsLabel('Réinitialiser'), findsOneWidget);
    await show(locale: french, scoped: 'Effacer');
    expect(find.text('Effacer'), findsOneWidget);
    expect(find.text('Réinitialiser'), findsNothing);
    await show(locale: french, scoped: 'Effacer', label: 'Rétablir les dates');
    expect(find.bySemanticsLabel('Rétablir les dates'), findsOneWidget);
    expect(find.text('Effacer'), findsNothing);
    await show(locale: const Locale('ko'), scoped: 'Effacer');
    expect(find.text('2026년 10월'), findsOneWidget);
    expect(find.text('초기화'), findsOneWidget);
    expect(find.text('Effacer'), findsNothing);
    await show(
      locale: const Locale('en', 'US'),
      scoped: 'Effacer',
      label: 'Reset dates',
    );
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.bySemanticsLabel('Reset dates'), findsOneWidget);
    await tester.tap(find.text('Reset dates'));
    await tester.pump();
    expect(selected, [null]);
    expect(resets, 1);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Monday, October 5, 2026')),
      isSemantics(isSelected: false),
    );
    await show();
    expect(find.text('Reset'), findsOneWidget);
  });

  testWidgets('range and multiple constructors forward their reset copy', (
    tester,
  ) async {
    for (final (picker, label) in const [
      (
        SeedDatePicker.range(showReset: true, resetLabel: 'Reset range'),
        'Reset range',
      ),
      (
        SeedDatePicker.multiple(showReset: true, resetLabel: 'Reset dates'),
        'Reset dates',
      ),
    ]) {
      await tester.pumpWidget(_host(picker));
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('nearest reset translation follows the picker into a dialog', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        SeedLocalizations(
          labels: const {},
          datePickerResetLabel: 'Réinitialiser',
          child: SeedLocalizations(
            labels: const {},
            datePickerResetLabel: 'Effacer les dates',
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const Dialog(
                    child: SizedBox(
                      width: 340,
                      height: 400,
                      child: SeedDatePicker(showReset: true),
                    ),
                  ),
                ),
                child: const Text('Ouvrir le calendrier'),
              ),
            ),
          ),
        ),
        locale: const Locale('fr'),
      ),
    );
    await tester.tap(find.text('Ouvrir le calendrier'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Effacer les dates'), findsOneWidget);
    expect(find.text('Réinitialiser'), findsNothing);
  });
}
