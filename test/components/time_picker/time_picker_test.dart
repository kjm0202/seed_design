import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

Widget _host(Widget child) => mui.MaterialApp(
  locale: const Locale('ko'),
  supportedLocales: const [Locale('ko')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: SeedThemeData.light().toThemeData(),
  home: mui.Scaffold(
    body: mui.Center(child: mui.SizedBox(width: 240, child: child)),
  ),
);

FixedExtentScrollController _timeWheel(WidgetTester tester, int column) {
  final wheel = tester.widget<ListWheelScrollView>(_wheelFinder(column));
  return wheel.controller! as FixedExtentScrollController;
}

// React 3.4.0's time-picker recipe end-aligns the hour column's items
// (`justify-content: flex-end`) so one-digit hours share a trailing edge with
// "10".."12", while the period and minute columns stay centered. These tests
// pin the painted geometry of the public widget. The Korean locale keeps the
// column order deterministic: period, hour, minute.

const _korean = Locale('ko');

Widget _alignmentHost(
  Widget child, {
  TextDirection textDirection = TextDirection.ltr,
}) {
  return MaterialApp(
    locale: _korean,
    supportedLocales: const [_korean],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: SeedThemeData.light(fontFamily: seedTestFontFamily).toThemeData(),
    home: Directionality(
      textDirection: textDirection,
      child: Scaffold(
        body: Center(child: SizedBox(width: 360, child: child)),
      ),
    ),
  );
}

Widget _pickerAtOneOClock() =>
    const SeedTimePicker(value: TimeOfDay(hour: 1, minute: 0), locale: _korean);

Finder _wheelFinder(int column) => find.byType(ListWheelScrollView).at(column);

/// Painted bounds of [label] inside [wheel].
///
/// A looping wheel can build the same label twice, so this picks the instance
/// closest to the wheel's vertical center instead of relying on build order.
Rect _labelRect(WidgetTester tester, Finder wheel, String label) {
  final matches = find.descendant(of: wheel, matching: find.text(label));
  expect(matches, findsWidgets, reason: 'Expected "$label" inside the wheel');
  final wheelCenterY = tester.getCenter(wheel).dy;
  Rect? nearest;
  for (var i = 0; i < matches.evaluate().length; i++) {
    final rect = tester.getRect(matches.at(i));
    if (nearest == null ||
        (rect.center.dy - wheelCenterY).abs() <
            (nearest.center.dy - wheelCenterY).abs()) {
      nearest = rect;
    }
  }
  return nearest!;
}

Widget _metricsHost(
  Widget child, {
  SeedThemeData? theme,
  TextScaler textScaler = TextScaler.noScaling,
}) => MaterialApp(
  locale: const Locale('en', 'US'),
  supportedLocales: const [Locale('en', 'US')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: (theme ?? SeedThemeData.light()).toThemeData(),
  themeAnimationDuration: Duration.zero,
  home: Scaffold(
    body: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: Center(child: child),
      ),
    ),
  ),
);

List<SeedWheelColumn> _columns(WidgetTester tester) =>
    tester.widget<SeedWheelPicker>(find.byType(SeedWheelPicker)).columns;

void main() {
  group('Minute rounding', () {
    setUpAll(loadSeedTestFonts);
    for (final (input, step, output) in [
      (const TimeOfDay(hour: 10, minute: 5), 10, const ['AM', '10', '10']),
      (const TimeOfDay(hour: 10, minute: 45), 30, const ['AM', '11', '00']),
      (const TimeOfDay(hour: 23, minute: 45), 30, const ['AM', '12', '00']),
    ]) {
      testWidgets(
        'TimePicker rounds ${input.hour}:${input.minute} ties up at step $step',
        (tester) async {
          await tester.pumpWidget(
            fontApp(
              SizedBox(
                width: 320,
                child: SeedTimePicker(defaultValue: input, minuteStep: step),
              ),
            ),
          );
          await tester.pump();
          final selected = [
            for (final label in ['AM/PM', 'Hour', 'Minute'])
              tester.getSemantics(find.bySemanticsLabel(label)).value,
          ];
          expect(selected, output);
        },
      );
    }
  });

  group('default and controlled values', () {
    testWidgets(
      'TimePicker defaultValue/initialTime seed three wheel columns; dynamic step count',
      (tester) async {
        await tester.pumpWidget(
          _host(
            const SeedTimePicker(
              initialTime: mui.TimeOfDay(hour: 13, minute: 10),
              minuteStep: 10,
            ),
          ),
        );
        final wheel = tester.widget<SeedWheelPicker>(
          find.byType(SeedWheelPicker),
        );
        expect(wheel.columns.map((c) => c.itemCount).toList(), [2, 12, 6]);
        expect(wheel.columns.map((c) => c.initialIndex).toList(), [1, 1, 1]);
        await tester.pumpWidget(
          _host(
            const SeedTimePicker(
              defaultValue: mui.TimeOfDay(hour: 13, minute: 10),
              minuteStep: 15,
            ),
          ),
        );
        final next = tester.widget<SeedWheelPicker>(
          find.byType(SeedWheelPicker),
        );
        expect(next.columns.map((c) => c.itemCount).toList(), [2, 12, 4]);
      },
    );

    testWidgets(
      'uncontrolled initialTime is a one-time seed, not an external controlled update',
      (tester) async {
        await tester.pumpWidget(
          _host(
            const SeedTimePicker(
              initialTime: mui.TimeOfDay(hour: 11, minute: 20),
              minuteStep: 10,
            ),
          ),
        );
        final old = tester.widget<SeedWheelPicker>(
          find.byType(SeedWheelPicker),
        );
        expect(old.columns.map((c) => c.initialIndex).toList(), [0, 11, 2]);
        await tester.pumpWidget(
          _host(
            const SeedTimePicker(
              initialTime: mui.TimeOfDay(hour: 7, minute: 40),
              minuteStep: 10,
            ),
          ),
        );
        final updated = tester.widget<SeedWheelPicker>(
          find.byType(SeedWheelPicker),
        );
        expect(updated.columns.map((c) => c.initialIndex).toList(), [0, 11, 2]);
      },
    );

    testWidgets(
      'controlled TimePicker value updates selected indexes without changing wheel item counts',
      (tester) async {
        await tester.pumpWidget(
          _host(
            const SeedTimePicker(
              value: mui.TimeOfDay(hour: 13, minute: 10),
              minuteStep: 10,
            ),
          ),
        );
        await tester.pumpWidget(
          _host(
            const SeedTimePicker(
              value: mui.TimeOfDay(hour: 15, minute: 20),
              minuteStep: 10,
            ),
          ),
        );
        final wheel = tester.widget<SeedWheelPicker>(
          find.byType(SeedWheelPicker),
        );
        expect(wheel.columns.map((c) => c.itemCount).toList(), [2, 12, 6]);
        expect(wheel.columns.map((c) => c.index).toList(), [1, 3, 2]);
      },
    );
  });

  group('label alignment', () {
    setUpAll(loadSeedTestFonts);

    for (final dark in [false, true]) {
      for (final height in [220.0, 280.0]) {
        testWidgets(
          'time labels center in each wheel (dark=$dark, height=$height)',
          (tester) async {
            TimeOfDay? selected;
            final theme = dark
                ? SeedThemeData.dark(fontFamily: seedTestFontFamily)
                : SeedThemeData.light(fontFamily: seedTestFontFamily);
            await tester.pumpWidget(
              MaterialApp(
                theme: theme.toThemeData(),
                home: Scaffold(
                  body: Center(
                    child: SizedBox(
                      width: 320,
                      child: SeedTimePicker(
                        height: height,
                        locale: const Locale('ko', 'KR'),
                        onChanged: (value) => selected = value,
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            void expectCentered(List<String> labels) {
              final wheels = find.byType(ListWheelScrollView);
              for (var i = 0; i < labels.length; i++) {
                final label = find.descendant(
                  of: wheels.at(i),
                  matching: find.text(labels[i]),
                );
                // With intrinsically sized columns the RenderParagraph's
                // selection boxes can describe only part of a composed label.
                // Measure the painted Text widget's layout center instead.
                final center = tester.getCenter(label);
                final wheelCenter = tester.getCenter(wheels.at(i));
                expect(
                  center.dx,
                  closeTo(wheelCenter.dx, 0.5),
                  reason: '${labels[i]} horizontal',
                );
                expect(
                  center.dy,
                  closeTo(wheelCenter.dy, 0.5),
                  reason: '${labels[i]} vertical',
                );
                expect(
                  center.dy,
                  closeTo(
                    tester.getCenter(find.byType(SeedTimePicker)).dy,
                    0.5,
                  ),
                );
              }
            }

            expectCentered(['오전', '12', '00']);
            for (final (column, index) in [(0, 1), (1, 10), (2, 3)]) {
              final wheel = tester.widget<ListWheelScrollView>(
                find.byType(ListWheelScrollView).at(column),
              );
              (wheel.controller! as FixedExtentScrollController).jumpToItem(
                index,
              );
              await tester.pumpAndSettle();
            }
            expectCentered(['오후', '10', '15']);
            expect(selected, const TimeOfDay(hour: 22, minute: 15));
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets('hour labels share their trailing edge in LTR', (tester) async {
      await tester.pumpWidget(_alignmentHost(_pickerAtOneOClock()));
      await tester.pumpAndSettle();

      final hourWheel = _wheelFinder(1);
      final one = _labelRect(tester, hourWheel, '1');
      final twelve = _labelRect(tester, hourWheel, '12');

      expect(one.right, closeTo(twelve.right, 0.5));
      expect(one.left, greaterThan(twelve.left + 1));
    });

    testWidgets('hour labels share their trailing (left) edge in RTL', (
      tester,
    ) async {
      await tester.pumpWidget(
        _alignmentHost(_pickerAtOneOClock(), textDirection: TextDirection.rtl),
      );
      await tester.pumpAndSettle();

      final hourWheel = _wheelFinder(1);
      final one = _labelRect(tester, hourWheel, '1');
      final twelve = _labelRect(tester, hourWheel, '12');

      expect(one.left, closeTo(twelve.left, 0.5));
      expect(one.right, lessThan(twelve.right - 1));
    });

    testWidgets('period and minute labels stay centered in their columns', (
      tester,
    ) async {
      await tester.pumpWidget(_alignmentHost(_pickerAtOneOClock()));
      await tester.pumpAndSettle();

      final periodWheel = _wheelFinder(0);
      final minuteWheel = _wheelFinder(2);
      expect(
        _labelRect(tester, periodWheel, '오전').center.dx,
        closeTo(tester.getCenter(periodWheel).dx, 0.5),
      );
      expect(
        _labelRect(tester, minuteWheel, '00').center.dx,
        closeTo(tester.getCenter(minuteWheel).dx, 0.5),
      );
      expect(tester.takeException(), isNull);
    });
  });

  // The hour column relies on the wheel placing even custom-built items by the
  // column alignment, as React's full-width item row does with
  // `justify-content`.
  group('Wheel picker custom item alignment', () {
    setUpAll(loadSeedTestFonts);

    const columnWidth = 120.0;
    const itemWidth = 40.0;
    const itemKey = Key('custom-wheel-item');

    Future<(Rect, Rect)> pumpColumn(
      WidgetTester tester,
      AlignmentGeometry alignment,
      TextDirection textDirection,
    ) async {
      await tester.pumpWidget(
        _alignmentHost(
          Align(
            alignment: AlignmentDirectional.topStart,
            child: SeedWheelPicker(
              columns: [
                SeedWheelColumn.typed<int>(
                  items: const [1],
                  width: columnWidth,
                  alignment: alignment,
                  itemBuilder: (context, item, isSelected) => SizedBox(
                    key: itemKey,
                    width: itemWidth,
                    child: Text('$item'),
                  ),
                ),
              ],
            ),
          ),
          textDirection: textDirection,
        ),
      );
      await tester.pumpAndSettle();
      return (
        tester.getRect(find.byType(ListWheelScrollView)),
        tester.getRect(find.byKey(itemKey)),
      );
    }

    for (final direction in TextDirection.values) {
      testWidgets('centerEnd puts the item at the end edge ($direction)', (
        tester,
      ) async {
        final (wheel, item) = await pumpColumn(
          tester,
          AlignmentDirectional.centerEnd,
          direction,
        );
        expect(wheel.width, closeTo(columnWidth, 0.01));
        expect(item.width, closeTo(itemWidth, 0.01));
        if (direction == TextDirection.ltr) {
          expect(item.right, closeTo(wheel.right, 0.5));
        } else {
          expect(item.left, closeTo(wheel.left, 0.5));
        }
      });

      testWidgets('centerStart puts the item at the start edge ($direction)', (
        tester,
      ) async {
        final (wheel, item) = await pumpColumn(
          tester,
          AlignmentDirectional.centerStart,
          direction,
        );
        if (direction == TextDirection.ltr) {
          expect(item.left, closeTo(wheel.left, 0.5));
        } else {
          expect(item.right, closeTo(wheel.right, 0.5));
        }
      });
    }

    testWidgets('center keeps the item centered', (tester) async {
      final (wheel, item) = await pumpColumn(
        tester,
        Alignment.center,
        TextDirection.ltr,
      );
      expect(item.width, closeTo(itemWidth, 0.01));
      expect(item.center.dx, closeTo(wheel.center.dx, 0.5));
    });
  });

  group('AM/PM', () {
    testWidgets(
      'time picker keeps rounded AMPM when moving hour from 11 to 12',
      (tester) async {
        TimeOfDay? changed;
        await tester.pumpWidget(
          seedApp(
            SeedTimePicker(
              initialTime: const TimeOfDay(hour: 11, minute: 0),
              locale: const Locale('en', 'US'),
              onChanged: (d) => changed = d,
            ),
          ),
        );
        final wheel = tester.widget<ListWheelScrollView>(
          find.byType(ListWheelScrollView).first,
        );
        final controller = wheel.controller as FixedExtentScrollController;
        controller.animateToItem(
          12,
          duration: const Duration(milliseconds: 50),
          curve: Curves.linear,
        );
        await tester.pumpAndSettle();
        expect(changed, const TimeOfDay(hour: 12, minute: 0));
        final pickers = tester
            .widgetList<ListWheelScrollView>(find.byType(ListWheelScrollView))
            .toList();
        expect(
          (pickers[2].controller as FixedExtentScrollController).selectedItem,
          1,
        );
      },
    );
  });

  group('step and value sync', () {
    testWidgets(
      'controlled wheel proposals use the accepted time in one frame',
      (tester) async {
        final proposals = <TimeOfDay>[];
        Future<void> pump(TimeOfDay value) => tester.pumpWidget(
          _host(SeedTimePicker(value: value, onValueChange: proposals.add)),
        );

        await pump(const TimeOfDay(hour: 9, minute: 0));
        _timeWheel(tester, 0).jumpToItem(1);
        _timeWheel(tester, 1).jumpToItem(10);
        expect(proposals, const [
          TimeOfDay(hour: 21, minute: 0),
          TimeOfDay(hour: 10, minute: 0),
        ]);
        await tester.pumpAndSettle();
        expect(_timeWheel(tester, 0).selectedItem, 0);
        expect(_timeWheel(tester, 1).selectedItem, 9);

        await pump(proposals.last);
        await tester.pumpAndSettle();
        proposals.clear();
        _timeWheel(tester, 2).jumpToItem(1);
        _timeWheel(tester, 0).jumpToItem(1);
        _timeWheel(tester, 1).jumpToItem(11);
        expect(proposals, const [
          TimeOfDay(hour: 10, minute: 5),
          TimeOfDay(hour: 22, minute: 0),
          TimeOfDay(hour: 11, minute: 0),
        ]);
      },
    );

    for (final controlled in [false, true]) {
      testWidgets(
        'minuteStep rounds for display and restores the selection (controlled=$controlled)',
        (tester) async {
          const original = TimeOfDay(hour: 9, minute: 43);
          final changes = <TimeOfDay>[];
          Future<void> pump(int step) async {
            await tester.pumpWidget(
              _host(
                SeedTimePicker(
                  value: controlled ? original : null,
                  defaultValue: original,
                  minuteStep: step,
                  onValueChange: changes.add,
                ),
              ),
            );
            await tester.pumpAndSettle();
          }

          await pump(1);
          expect(_timeWheel(tester, 2).selectedItem, 43);
          await pump(15);
          expect(_timeWheel(tester, 2).selectedItem, 3);
          await pump(1);
          expect(_timeWheel(tester, 2).selectedItem, 43);
          expect(changes, isEmpty);
        },
      );
    }

    testWidgets('releasing control keeps the last parent time across steps', (
      tester,
    ) async {
      final changes = <TimeOfDay>[];
      Future<void> pump(int step, {TimeOfDay? value}) async {
        await tester.pumpWidget(
          _host(
            SeedTimePicker(
              value: value,
              defaultValue: const TimeOfDay(hour: 1, minute: 12),
              minuteStep: step,
              onValueChange: changes.add,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pump(15, value: const TimeOfDay(hour: 9, minute: 43));
      await pump(15);
      expect(_timeWheel(tester, 1).selectedItem, 9);
      expect(_timeWheel(tester, 2).selectedItem, 3);
      await pump(1);
      expect(_timeWheel(tester, 2).selectedItem, 43);
      expect(changes, isEmpty);
    });

    testWidgets('minuteStep can cross midnight without changing stored time', (
      tester,
    ) async {
      const original = TimeOfDay(hour: 23, minute: 58);
      final changes = <TimeOfDay>[];
      Future<void> pump(int step) async {
        await tester.pumpWidget(
          _host(
            SeedTimePicker(
              defaultValue: original,
              minuteStep: step,
              onValueChange: changes.add,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      List<int> positions() => [
        for (var column = 0; column < 3; column++)
          _timeWheel(tester, column).selectedItem,
      ];

      await pump(1);
      expect(positions(), [1, 11, 58]);
      await pump(15);
      expect(positions(), [0, 0, 0]);
      await pump(1);
      expect(positions(), [1, 11, 58]);
      expect(changes, isEmpty);

      await pump(15);
      _timeWheel(tester, 1).jumpToItem(1);
      _timeWheel(tester, 2).jumpToItem(1);
      expect(changes, const [
        TimeOfDay(hour: 1, minute: 0),
        TimeOfDay(hour: 1, minute: 15),
      ]);
      await pump(1);
      expect(positions(), [0, 1, 15]);
      expect(changes, hasLength(2));
    });

    testWidgets(
      'changing time step rebuilds wheel selection and reports valid minutes',
      (tester) async {
        TimeOfDay? changed;
        int step = 1;
        await tester.pumpWidget(
          koreanAppCentered(
            StatefulBuilder(
              builder: (context, setState) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () => setState(() => step = 15),
                    child: const Text('Step'),
                  ),
                  SeedTimePicker(
                    initialTime: const TimeOfDay(hour: 9, minute: 43),
                    minuteStep: step,
                    onChanged: (v) => changed = v,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.tap(find.text('Step'));
        await tester.pumpAndSettle();
        final picker = tester.widget<SeedWheelPicker>(
          find.byType(SeedWheelPicker),
        );
        expect(picker.columns.last.itemCount, 4);
        expect(picker.columns.last.initialIndex, 3);
        await tester.drag(
          find.byType(ListWheelScrollView).last,
          const Offset(0, 120),
        );
        await tester.pumpAndSettle();
        expect(changed, isNotNull);
        expect(changed!.minute % 15, 0);
        expect(changed!.minute, isNot(45));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('updating value resynchronizes all three wheel positions', (
      tester,
    ) async {
      var value = const TimeOfDay(hour: 9, minute: 5);
      late StateSetter updateParent;
      final notifications = <TimeOfDay>[];
      await tester.pumpWidget(
        koreanAppCentered(
          SizedBox(
            width: 280,
            child: StatefulBuilder(
              builder: (context, setState) {
                updateParent = setState;
                return SeedTimePicker(
                  value: value,
                  minuteStep: 10,
                  onChanged: notifications.add,
                );
              },
            ),
          ),
        ),
      );

      List<int> positions() => tester
          .widgetList<ListWheelScrollView>(find.byType(ListWheelScrollView))
          .map(
            (wheel) =>
                (wheel.controller! as FixedExtentScrollController).selectedItem,
          )
          .toList();

      await tester.pumpAndSettle();
      expect(positions(), [0, 9, 1]); // 오전 9시 10분, 5분은 React처럼 올림.

      updateParent(() => value = const TimeOfDay(hour: 15, minute: 54));
      await tester.pumpAndSettle();
      expect(positions(), [1, 3, 5]); // 오후 3시 50분.
      expect(
        notifications,
        isEmpty,
      ); // External input updates are not user edits.
      expect(tester.takeException(), isNull);
    });
  });

  group('validation', () {
    testWidgets('invalid minute steps fail immediately', (tester) async {
      await tester.pumpWidget(
        koreanAppCentered(const SeedTimePicker(minuteStep: 0)),
      );
      expect(tester.takeException(), isArgumentError);
    });
  });

  group('locale column order', () {
    Widget pickerHost(Widget child) => MaterialApp(
      locale: const Locale('en', 'US'),
      supportedLocales: const [Locale('en', 'US')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: SeedThemeData.light().toThemeData(),
      home: Scaffold(
        body: Center(child: SizedBox(width: 720, child: child)),
      ),
    );

    testWidgets('British 12-hour columns place period after minutes', (
      tester,
    ) async {
      await tester.pumpWidget(
        pickerHost(
          const SeedTimePicker(
            locale: Locale('en', 'GB'),
            value: TimeOfDay(hour: 15, minute: 5),
          ),
        ),
      );
      final picker = tester.widget<SeedWheelPicker>(
        find.byType(SeedWheelPicker),
      );
      expect(picker.columns.map((column) => column.itemCount).toList(), [
        12,
        12,
        2,
      ]);
    });
  });

  group('hour wheel navigation', () {
    testWidgets('Home and End select hours 1 and 12 with AM/PM rollover', (
      tester,
    ) async {
      final changes = <TimeOfDay>[];
      await tester.pumpWidget(
        seedAppSized(
          SeedTimePicker(
            locale: const Locale('en'),
            defaultValue: const TimeOfDay(hour: 11, minute: 5),
            onValueChange: changes.add,
          ),
        ),
      );
      await tester.tap(find.text('11'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      for (final (key, hour, label) in [
        (LogicalKeyboardKey.end, 12, '12'),
        (LogicalKeyboardKey.home, 13, '1'),
        (LogicalKeyboardKey.end, 12, '12'),
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(changes.last, TimeOfDay(hour: hour, minute: 5));
        expect(tester.getSemantics(find.bySemanticsLabel('Hour')).value, label);
      }
    });

    testWidgets(
      'settling after a full day of hour wheel travel emits no change',
      (tester) async {
        final changes = <TimeOfDay>[];
        await tester.pumpWidget(
          seedAppSized(
            SeedTimePicker(
              locale: const Locale('en'),
              defaultValue: const TimeOfDay(hour: 2, minute: 5),
              onValueChange: changes.add,
            ),
          ),
        );
        for (final delta in [24, -24, 12]) {
          final controller = _timeWheel(tester, 0);
          controller.jumpToItem(controller.selectedItem + delta);
          await tester.pumpAndSettle();
          if (delta.abs() == 24) expect(changes, isEmpty);
        }
        expect(changes, [const TimeOfDay(hour: 14, minute: 5)]);
      },
    );
  });

  group('wheel width measurements', () {
    testWidgets('reuses time wheel widths and releases the painter', (
      tester,
    ) async {
      final measuringPainters = <TextPainter>{};
      var created = 0;
      void trackPainter(ObjectEvent event) {
        final object = event.object;
        if (object is! TextPainter) return;
        if (event is ObjectCreated &&
            StackTrace.current.toString().contains('/seed_time_picker.dart:')) {
          created++;
          measuringPainters.add(object);
        } else if (event is ObjectDisposed) {
          measuringPainters.remove(object);
        }
      }

      final allocations = FlutterMemoryAllocations.instance;
      allocations.addListener(trackPainter);
      addTearDown(() => allocations.removeListener(trackPainter));

      final theme = SeedThemeData.light();
      final style = theme.typography.t10Medium;
      final largerTheme = theme.copyWith(
        typography: theme.typography.copyWith(
          t10Medium: style.copyWith(fontSize: style.fontSize! * 1.5),
        ),
      );
      Future<List<double?>> pump({
        int hour = 9,
        int minuteStep = 1,
        Locale locale = const Locale('en'),
        SeedThemeData? pickerTheme,
        TextScaler textScaler = TextScaler.noScaling,
      }) async {
        await tester.pumpWidget(
          _metricsHost(
            SeedTimePicker(
              locale: locale,
              minuteStep: minuteStep,
              value: TimeOfDay(hour: hour, minute: 5),
            ),
            theme: pickerTheme ?? theme,
            textScaler: textScaler,
          ),
        );
        await tester.pumpAndSettle();
        return _columns(tester).map((column) => column.width).toList();
      }

      final initial = await pump();
      expect(_columns(tester).map((column) => column.itemCount), [12, 60, 2]);
      expect(created, 1);
      expect(measuringPainters, isEmpty);
      for (final hour in [9, 10, 15]) {
        expect(await pump(hour: hour), initial);
      }
      expect(created, 1, reason: 'Parent and value changes reuse the widths');

      expect(await pump(textScaler: TextScaler.linear(2)), initial);
      expect(created, 1, reason: 'The wheel uses the static typography scale');

      final larger = await pump(pickerTheme: largerTheme);
      expect(larger.first, greaterThan(initial.first!));
      expect(
        tester.getSize(find.byType(ListWheelScrollView).first).width,
        closeTo(larger.first!, 0.1),
      );
      expect(created, 2);
      await pump(pickerTheme: largerTheme, minuteStep: 15);
      expect(_columns(tester)[1].itemCount, 4);
      expect(created, 3);
      await pump(
        locale: const Locale('ko'),
        pickerTheme: largerTheme,
        minuteStep: 15,
      );
      expect(_columns(tester).first.semanticValue(0), '오전');
      expect(created, 4);

      await tester.binding.handleSystemMessage(<String, dynamic>{
        'type': 'fontsChange',
      });
      await tester.pumpAndSettle();
      expect(
        created,
        5,
        reason: 'Updated system fonts can change glyph widths',
      );
      expect(measuringPainters, isEmpty);
    });
  });
}
