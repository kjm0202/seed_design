import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _host(
  Widget child, {
  String language = 'en',
  GlobalKey<NavigatorState>? navigatorKey,
}) => MaterialApp(
  navigatorKey: navigatorKey,
  locale: Locale(language),
  supportedLocales: [Locale(language)],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: SeedThemeData.light().toThemeData(),
  home: Scaffold(
    body: Center(child: SizedBox(width: 360, child: child)),
  ),
);

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

FixedExtentScrollController _monthWheel(WidgetTester tester) =>
    tester
            .widget<ListWheelScrollView>(find.byType(ListWheelScrollView).last)
            .controller!
        as FixedExtentScrollController;

Finder _selectionBand(Finder wheel) => find.descendant(
  of: wheel,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).borderRadius ==
            SeedBorderRadius.r2,
  ),
);

void main() {
  for (final month in [3, 5]) {
    testWidgets(
      'month $month keeps the measured body around a seven-row wheel',
      (tester) async {
        await tester.pumpWidget(
          _host(
            SeedDatePicker(
              today: DateTime(2026, month),
              weekStartsOn: DateTime.sunday,
              ariaLabels: const SeedDatePickerAriaLabels(
                yearWheel: 'Pick year',
                monthWheel: 'Pick month',
              ),
            ),
          ),
        );
        final calendar = find.byType(SeedDatePicker);
        final height = tester.getSize(calendar).height;
        await _tap(tester, month == 3 ? 'March 2026' : 'May 2026');
        final wheel = tester.widget<SeedWheelPicker>(
          find.byType(SeedWheelPicker),
        );
        expect(tester.getSize(calendar).height, height);
        expect(tester.getSize(find.byType(SeedWheelPicker)).height, 308);
        expect(wheel.scrollFogSize, 102);
        expect(wheel.columns.first.width, greaterThanOrEqualTo(120));
        expect(wheel.columns.last.width, greaterThanOrEqualTo(96));
        expect(wheel.columns.first.alignment, AlignmentDirectional.centerEnd);
        expect(wheel.columns.last.alignment, AlignmentDirectional.centerStart);
        expect(find.bySemanticsLabel('Pick year'), findsOneWidget);
        expect(find.bySemanticsLabel('Pick month'), findsOneWidget);
      },
    );
  }

  testWidgets('read-only month wheel navigates without selecting a date', (
    tester,
  ) async {
    final views = <DateTime>[];
    final selections = <DateTime?>[];
    await tester.pumpWidget(
      _host(
        SeedDatePicker(
          today: DateTime(2035, 4),
          yearRange: (start: 2024, end: 2026),
          readOnly: true,
          onViewDateChange: views.add,
          onValueChange: selections.add,
        ),
      ),
    );
    final height = tester.getSize(find.byType(SeedDatePicker)).height;
    await _tap(tester, 'December 2026');
    expect(
      tester.widget<SeedWheelPicker>(find.byType(SeedWheelPicker)).readOnly,
      isFalse,
    );
    await _tap(tester, 'November');
    expect(tester.getSize(find.byType(SeedDatePicker)).height, height);
    expect(views, isEmpty);
    await _tap(tester, 'December 2026');
    expect(views, [DateTime(2026, 11)]);
    await _tap(tester, '15');
    expect(selections, isEmpty);
  });

  testWidgets('custom wheels can navigate a read-only view immediately', (
    tester,
  ) async {
    final views = <DateTime>[];
    await tester.pumpWidget(
      _host(
        SeedDatePicker(
          readOnly: true,
          commitWheelOnClose: false,
          today: DateTime(2010),
          yearRange: (start: 2024, end: 2026),
          onViewDateChange: views.add,
          wheelBuilder: (context, props) {
            expect(props.readOnly, isFalse);
            expect(props.enabled, isTrue);
            return TextButton(
              onPressed: () => props.columns.first.onValueChange(2025),
              child: const Text('Next year'),
            );
          },
        ),
      ),
    );
    await _tap(tester, 'January 2024');
    await _tap(tester, 'Next year');
    expect(views, [DateTime(2025)]);
  });

  for (final layout in [
    SeedDatePickerLayout.month,
    SeedDatePickerLayout.week,
    SeedDatePickerLayout.twoWeeks,
  ]) {
    testWidgets('${layout.name} close only commits an edited wheel draft', (
      tester,
    ) async {
      final view = ValueNotifier(DateTime(2026, 3, 15));
      addTearDown(view.dispose);
      final views = <DateTime>[];
      Future<void> closeWheel(String title) async {
        if (layout == SeedDatePickerLayout.month) {
          await _tap(tester, title);
        } else {
          await tester.tapAt(const Offset(5, 5));
          await tester.pumpAndSettle();
        }
      }

      await tester.pumpWidget(
        _host(
          ValueListenableBuilder(
            valueListenable: view,
            builder: (_, value, _) => SeedDatePicker(
              visibleRange: layout,
              viewDate: value,
              weekStartsOn: DateTime.sunday,
              onViewDateChange: views.add,
            ),
          ),
        ),
      );

      await _tap(tester, 'March 2026');
      view.value = DateTime(2026, 5, 17);
      await tester.pumpAndSettle();
      expect(find.text('May 2026'), findsOneWidget);
      expect(_monthWheel(tester).selectedItem, 2);
      await closeWheel('May 2026');
      expect(find.byType(SeedWheelPicker), findsNothing);
      expect(views, isEmpty);

      await _tap(tester, 'May 2026');
      expect(_monthWheel(tester).selectedItem, 4);
      await _tap(tester, 'June');
      view.value = DateTime(2026, 7, 19);
      await tester.pumpAndSettle();
      expect(_monthWheel(tester).selectedItem, 5);
      expect(views, isEmpty);
      await closeWheel('July 2026');
      expect(views, [
        layout == SeedDatePickerLayout.month
            ? DateTime(2026, 6)
            : DateTime(2026, 5, 31),
      ]);
    });
  }

  testWidgets('rejected controlled draft reopens at the confirmed month', (
    tester,
  ) async {
    final views = <DateTime>[];
    await tester.pumpWidget(
      _host(
        SeedDatePicker(
          viewDate: DateTime(2026, 3),
          onViewDateChange: views.add,
        ),
      ),
    );

    await _tap(tester, 'March 2026');
    await _tap(tester, 'April');
    expect(_monthWheel(tester).selectedItem, 3);
    expect(find.text('March 2026'), findsOneWidget);
    expect(views, isEmpty);

    await _tap(tester, 'March 2026');
    expect(views, [DateTime(2026, 4)]);
    expect(find.text('March 2026'), findsOneWidget);
    await _tap(tester, 'March 2026');
    expect(_monthWheel(tester).selectedItem, 2);
    await _tap(tester, 'March 2026');
    expect(views, [DateTime(2026, 4)]);
  });

  testWidgets(
    'immediate wheel discards a rejected year before the next month change',
    (tester) async {
      final views = <DateTime>[];
      await tester.pumpWidget(
        _host(
          SeedDatePicker(
            viewDate: DateTime(2026, 10),
            firstDate: DateTime(1990),
            lastDate: DateTime(2040, 12, 31),
            commitWheelOnClose: false,
            onViewDateChange: views.add,
          ),
        ),
      );
      await _tap(tester, 'October 2026');
      final year =
          tester
                  .widget<ListWheelScrollView>(
                    find.byType(ListWheelScrollView).first,
                  )
                  .controller!
              as FixedExtentScrollController;
      year.jumpToItem(9);
      await tester.pumpAndSettle();
      _monthWheel(tester).jumpToItem(6);
      await tester.pumpAndSettle();
      expect(views, [DateTime(1999, 10), DateTime(2026, 7)]);
      expect(_monthWheel(tester).selectedItem, 9);
      await _tap(tester, 'October 2026');
      expect(views, hasLength(2));
    },
  );

  testWidgets(
    'immediate wheel combines same-frame edits then follows the parent',
    (tester) async {
      final views = <DateTime>[];
      final view = ValueNotifier(DateTime(2026, 3));
      addTearDown(view.dispose);
      late SeedDatePickerWheelRenderProps props;
      await tester.pumpWidget(
        _host(
          ValueListenableBuilder(
            valueListenable: view,
            builder: (_, value, _) => SeedDatePicker(
              viewDate: value,
              commitWheelOnClose: false,
              onViewDateChange: views.add,
              wheelBuilder: (_, wheel) {
                props = wheel;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      await _tap(tester, 'March 2026');
      props.columns.first.onValueChange(2027);
      props.columns.last.onValueChange(12);
      expect(views, [DateTime(2027, 3), DateTime(2027, 12)]);
      view.value = DateTime(2028, 5);
      await tester.pumpAndSettle();
      expect(props.columns.map((c) => c.value), [2028, 5]);
      props.columns.last.onValueChange(8);
      await tester.pumpAndSettle();
      expect(views.last, DateTime(2028, 8));
      expect(props.columns.last.value, 5);
    },
  );

  testWidgets('legacy alias can still receive every settled wheel change', (
    tester,
  ) async {
    final views = <DateTime>[];
    await tester.pumpWidget(
      _host(
        SeedDatePicker(
          today: DateTime(2026, 3),
          onViewDateChanged: views.add,
          commitWheelOnClose: false,
        ),
      ),
    );
    await _tap(tester, 'March 2026');
    await _tap(tester, 'April');
    expect(views, [DateTime(2026, 4)]);
    expect(find.text('April 2026'), findsOneWidget);
    await _tap(tester, 'May');
    expect(views, [DateTime(2026, 4), DateTime(2026, 5)]);
    await _tap(tester, 'May 2026');
    expect(views, [DateTime(2026, 4), DateTime(2026, 5)]);
  });

  for (final next in [
    SeedDatePickerLayout.twoMonths,
    SeedDatePickerLayout.continuous,
  ]) {
    testWidgets('switching month to ${next.name} discards the inline draft', (
      tester,
    ) async {
      final views = <DateTime>[];
      final layout = ValueNotifier(SeedDatePickerLayout.month);
      addTearDown(layout.dispose);
      await tester.pumpWidget(
        _host(
          ValueListenableBuilder(
            valueListenable: layout,
            builder: (_, value, _) => SeedDatePicker(
              visibleRange: value,
              height: 360,
              defaultViewDate: DateTime(2026, 3),
              onViewDateChange: views.add,
            ),
          ),
        ),
      );
      await _tap(tester, 'March 2026');
      await _tap(tester, 'April');
      layout.value = next;
      await tester.pumpAndSettle();
      expect(find.byType(SeedWheelPicker), findsNothing);
      expect(find.text('March 2026').hitTestable(), findsOneWidget);
      if (next == SeedDatePickerLayout.twoMonths) {
        expect(find.byType(GridView), findsNWidgets(2));
        expect(find.text('April 2026'), findsOneWidget);
      } else {
        expect(find.byType(CustomScrollView), findsOneWidget);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      expect(views, isEmpty);
      layout.value = SeedDatePickerLayout.month;
      await tester.pumpAndSettle();
      await _tap(tester, 'March 2026');
      expect(_monthWheel(tester).selectedItem, 2);
      expect(tester.takeException(), isNull);
    });
  }

  for (final layout in [
    SeedDatePickerLayout.week,
    SeedDatePickerLayout.twoWeeks,
  ]) {
    testWidgets(
      '${layout.name} popover uses the recipe and commits on dismissal',
      (tester) async {
        final views = <DateTime>[];
        await tester.pumpWidget(
          _host(
            SeedDatePicker(
              visibleRange: layout,
              defaultViewDate: DateTime(2026, 7, 15),
              weekStartsOn: DateTime.sunday,
              onViewDateChange: views.add,
            ),
          ),
        );
        await _tap(tester, 'July 2026');
        final wheel = find.byType(SeedWheelPicker);
        final surface = find.ancestor(
          of: wheel,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).boxShadow != null,
          ),
        );
        final clip = find.ancestor(
          of: wheel,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is ClipRRect &&
                widget.borderRadius == SeedBorderRadius.r3 &&
                widget.clipBehavior != Clip.none,
          ),
        );
        final band = _selectionBand(wheel);
        expect(tester.getSize(surface).width, 240);
        expect(
          (tester.widget<DecoratedBox>(surface).decoration as BoxDecoration)
              .boxShadow,
          const SeedShadows.light().s3,
        );
        expect(tester.getRect(clip), tester.getRect(surface));
        expect(tester.getRect(band).left, tester.getRect(surface).left);
        expect(tester.getRect(band).right, tester.getRect(surface).right);
        expect(tester.getSize(band).height, 36);

        await _tap(tester, 'August');
        await _tap(tester, 'July');
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect(wheel, findsNothing);
        expect(
          views,
          isEmpty,
          reason: 'an unchanged month preserves the current week',
        );
        expect(find.text('15'), findsOneWidget);

        await _tap(tester, 'July 2026');
        await _tap(tester, 'August');
        await _tap(tester, 'September');
        expect(views, isEmpty);
        if (layout == SeedDatePickerLayout.week) {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        } else {
          await tester.tapAt(const Offset(5, 5));
        }
        await tester.pumpAndSettle();
        expect(wheel, findsNothing);
        expect(views, [DateTime(2026, 8, 30)]);
        expect(find.text('September 2026'), findsOneWidget);
      },
    );
  }

  testWidgets('inline date wheel and standalone wheel keep their band insets', (
    tester,
  ) async {
    final wheel = find.byType(SeedWheelPicker);
    void expectInsets() {
      final surface = tester.getRect(wheel);
      final band = tester.getRect(_selectionBand(wheel));
      expect(band.left - surface.left, 16);
      expect(surface.right - band.right, 16);
    }

    await tester.pumpWidget(_host(SeedDatePicker(today: DateTime(2026, 3))));
    await _tap(tester, 'March 2026');
    expectInsets();

    await tester.pumpWidget(
      _host(
        SeedWheelPicker(
          columns: [
            SeedWheelColumn.typed<int>(items: [1, 2, 3]),
          ],
        ),
      ),
    );
    expectInsets();
  });

  testWidgets('week to month clears its popover without applying its draft', (
    tester,
  ) async {
    final views = <DateTime>[];
    final layout = ValueNotifier(SeedDatePickerLayout.week);
    addTearDown(layout.dispose);
    await tester.pumpWidget(
      _host(
        ValueListenableBuilder(
          valueListenable: layout,
          builder: (_, value, _) => SeedDatePicker(
            visibleRange: value,
            defaultViewDate: DateTime(2026, 7, 15),
            onViewDateChange: views.add,
          ),
        ),
      ),
    );
    await _tap(tester, 'July 2026');
    await _tap(tester, 'August');
    layout.value = SeedDatePickerLayout.month;
    await tester.pumpAndSettle();
    expect(find.byType(SeedWheelPicker), findsNothing);
    expect(find.byType(GridView), findsOneWidget);
    expect(views, isEmpty);
    await _tap(tester, 'July 2026');
    expect(_monthWheel(tester).selectedItem, 6);
  });

  testWidgets('removing the calendar only removes its own popover route', (
    tester,
  ) async {
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    final navigatorKey = GlobalKey<NavigatorState>();
    final views = <DateTime>[];
    late ValueChanged<int> staleChange;
    await tester.pumpWidget(
      _host(
        ValueListenableBuilder(
          valueListenable: visible,
          builder: (_, show, _) => show
              ? SeedDatePicker(
                  visibleRange: SeedDatePickerLayout.twoWeeks,
                  defaultViewDate: DateTime(2026, 7, 15),
                  onViewDateChange: views.add,
                  wheelBuilder: (_, props) {
                    staleChange = props.columns.last.onValueChange;
                    return TextButton(
                      onPressed: () => staleChange(8),
                      child: const Text('Change month'),
                    );
                  },
                )
              : const Text('Calendar removed'),
        ),
        navigatorKey: navigatorKey,
      ),
    );
    await _tap(tester, 'July 2026');
    await _tap(tester, 'Change month');
    final other = PageRouteBuilder<void>(
      opaque: false,
      pageBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    navigatorKey.currentState!.push(other);
    await tester.pumpAndSettle();

    visible.value = false;
    await tester.pumpAndSettle();
    expect(other.isCurrent, isTrue);
    expect(find.text('Change month'), findsNothing);
    staleChange(9);
    expect(views, isEmpty);
    expect(tester.takeException(), isNull);
    navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('Calendar removed'), findsOneWidget);
    expect(navigatorKey.currentState!.canPop(), isFalse);
  });

  testWidgets('removing a weekly calendar before its popover first builds', (
    tester,
  ) async {
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _host(
        ValueListenableBuilder(
          valueListenable: visible,
          builder: (_, show, _) => show
              ? SeedDatePicker(
                  visibleRange: SeedDatePickerLayout.week,
                  defaultViewDate: DateTime(2026, 7, 15),
                )
              : const Text('Calendar removed'),
        ),
        navigatorKey: navigatorKey,
      ),
    );
    await tester.tap(find.text('July 2026'));
    visible.value = false;
    await tester.pumpAndSettle();
    expect(find.byType(SeedWheelPicker), findsNothing);
    expect(find.text('Calendar removed').hitTestable(), findsOneWidget);
    expect(navigatorKey.currentState!.canPop(), isFalse);
    expect(tester.takeException(), isNull);
  });

  for (final (language, title, names, labels) in [
    ('en', 'October 2026', ('Year', 'Month'), ('2026', 'October')),
    ('ko', '2026년 10월', ('연도', '월'), ('2026년', '10월')),
    ('ja', '2026年10月', ('Year', 'Month'), ('2026年', '10月')),
  ]) {
    testWidgets('$language wheel uses the same labels for display and speech', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(SeedDatePicker(today: DateTime(2026, 10)), language: language),
      );
      await _tap(tester, title);
      expect(find.text(labels.$1), findsOneWidget);
      expect(find.text(labels.$2), findsOneWidget);
      final yearNode = tester.getSemantics(find.bySemanticsLabel(names.$1));
      final monthNode = tester.getSemantics(find.bySemanticsLabel(names.$2));
      expect(yearNode.getSemanticsData().value, labels.$1);
      expect(monthNode.getSemanticsData().value, labels.$2);
      if (language == 'en') {
        expect(monthNode.getSemanticsData().increasedValue, 'November');
        expect(monthNode.getSemanticsData().decreasedValue, 'September');
      }
      semantics.dispose();

      await tester.pumpWidget(const SizedBox.shrink());
      late List<SeedDatePickerWheelColumn> columns;
      await tester.pumpWidget(
        _host(
          SeedDatePicker(
            today: DateTime(2026, 10),
            wheelBuilder: (_, props) {
              columns = props.columns;
              return const SizedBox.shrink();
            },
          ),
          language: language,
        ),
      );
      await _tap(tester, title);
      expect(columns.map((column) => column.semanticsLabel), [
        names.$1,
        names.$2,
      ]);
      expect(
        columns.map(
          (column) => column.options
              .singleWhere((option) => option.value == column.value)
              .label,
        ),
        [labels.$1, labels.$2],
      );
    });
  }
}
