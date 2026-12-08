import 'dart:collection';
import 'dart:ui' show PointerDeviceKind, Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  group('Thumb focus and accessibility', () {
    testWidgets('range jump keys follow the actual focused thumb after hover', (
      tester,
    ) async {
      final changes = <List<double>>[];
      final commits = <List<double>>[];
      await tester.pumpWidget(
        seedAppSized(
          SeedSlider.range(
            defaultValues: const RangeValues(20, 60),
            onValuesChange: changes.add,
            onValuesCommit: commits.add,
          ),
          width: 420,
        ),
      );
      final range = find.byType(RangeSlider);
      final focusNodes = tester
          .widgetList<FocusableActionDetector>(
            find.descendant(
              of: range,
              matching: find.byType(FocusableActionDetector),
            ),
          )
          .map((detector) => detector.focusNode!)
          .toList();
      expect(focusNodes, hasLength(2));
      for (final node in focusNodes) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(node.hasPrimaryFocus, isTrue);
      }

      final rect = tester.getRect(range);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      final start = Offset(rect.left + rect.width * .2, rect.center.dy);
      await mouse.addPointer(location: rect.topLeft - const Offset(10, 0));
      await mouse.moveTo(start);
      await tester.pump();
      expect(focusNodes.last.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await tester.pumpAndSettle();
      expect(changes, [
        [20, 70],
      ]);
      expect(commits, changes);
      expect(find.text('70'), findsOneWidget);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(changes.last, [20, 60]);
      expect(commits, changes);
      await mouse.removePointer();
    });

    for (final formatted in [false, true]) {
      testWidgets(
        'range accessibility increase and decrease commit once (indexed=$formatted)',
        (tester) async {
          final events = <(String, List<double>)>[];
          await tester.pumpWidget(
            seedAppSized(
              SeedSlider.range(
                defaultValues: const RangeValues(20, 60),
                semanticsValueFormatter: formatted ? _indexed : null,
                onValuesChange: (values) => events.add(('change', values)),
                onValuesCommit: (values) => events.add(('commit', values)),
              ),
            ),
          );
          final end = _thumbs(
            tester,
          ).singleWhere((node) => node.value == (formatted ? '1: 60' : '60'));
          _owner(tester).performAction(end.id, SemanticsAction.increase);
          await tester.pump();
          expect(end.value, formatted ? '1: 61' : '61');
          _owner(tester).performAction(end.id, SemanticsAction.decrease);
          await tester.pumpAndSettle();
          expect(end.value, formatted ? '1: 60' : '60');
          expect(events.map((event) => event.$1), [
            'change',
            'commit',
            'change',
            'commit',
          ]);
          expect(events.map((event) => event.$2), [
            [20, 61],
            [20, 61],
            [20, 60],
            [20, 60],
          ]);
          expect(() => events.last.$2[0] = 0, throwsUnsupportedError);
        },
      );
    }

    testWidgets(
      'controlled indexed thumbs commit the proposal and keep parent values',
      (tester) async {
        final changes = <List<double>>[];
        final commits = <List<double>>[];
        await tester.pumpWidget(
          seedAppSized(
            SeedRangeSlider(
              values: const RangeValues(20, 100),
              semanticsValueFormatter: _indexed,
              onValuesChange: changes.add,
              onValuesCommit: commits.add,
            ),
          ),
        );
        final end = _thumbs(tester)
            .singleWhere((node) => node.value == '1: 100');
        _owner(tester).performAction(end.id, SemanticsAction.increase);
        expect(commits, isEmpty);
        _owner(tester).performAction(end.id, SemanticsAction.decrease);
        await tester.pumpAndSettle();
        expect(changes, [
          [20, 99],
        ]);
        expect(commits, changes);
        expect(end.value, '1: 100');
      },
    );

    testWidgets(
      'all read-only slider thumbs retain values and focus without actions',
      (tester) async {
        for (final values in [
          [30.0],
          [30.0, 70.0],
        ]) {
          for (final formatted in [false, true]) {
            final changes = <List<double>>[];
            final commits = <List<double>>[];
            await tester.pumpWidget(
              seedAppSized(
                SeedSlider(
                  key: UniqueKey(),
                  defaultValues: values,
                  readOnly: true,
                  semanticsLabel: 'Budget',
                  semanticsValueFormatter: formatted ? _indexed : null,
                  onValuesChange: changes.add,
                  onValuesCommit: commits.add,
                ),
              ),
            );
            final thumbs = _thumbs(tester);
            final labels = [
              for (var i = 0; i < values.length; i++)
                formatted ? _indexed(values[i], i) : '${values[i].toInt()}',
            ];
            expect(thumbs.map((node) => node.value), unorderedEquals(labels));
            if (values.length == 1) {
              expect(thumbs.single.label, contains('Budget'));
            } else {
              expect(find.bySemanticsLabel('Budget'), findsOneWidget);
            }
            for (final node in thumbs) {
              final data = node.getSemanticsData();
              expect(data.flagsCollection.isEnabled, Tristate.isTrue);
              expect(data.flagsCollection.isReadOnly, isTrue);
              expect(data.flagsCollection.isFocused, Tristate.isFalse);
              expect(data.hasAction(SemanticsAction.increase), isFalse);
              expect(data.hasAction(SemanticsAction.decrease), isFalse);
            }
            for (final label in labels) {
              await tester.sendKeyEvent(LogicalKeyboardKey.tab);
              await tester.pump();
              final focused = _thumbs(tester).singleWhere(
                (node) => node.flagsCollection.isFocused == Tristate.isTrue,
              );
              expect(focused.value, label);
            }
            await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
            await tester.tap(
              find.byType(values.length == 1 ? Slider : RangeSlider),
            );
            await tester.pumpAndSettle();
            expect(
              _thumbs(tester).map((node) => node.value),
              unorderedEquals(labels),
            );
            expect(changes, isEmpty);
            expect(commits, isEmpty);
          }
        }
      },
    );

    testWidgets(
      'overlapping range thumbs keep distinct formatter indices and semantic actions',
      (tester) async {
        final changes = <List<double>>[];
        await tester.pumpWidget(
          seedAppSized(
            SeedSlider(
              defaultValues: const [20, 20],
              onValuesChange: changes.add,
              semanticsValueFormatter: (v, i) => '$i: ${v.toInt()}',
            ),
          ),
        );
        final owner = tester.binding.renderViews.single.owner!.semanticsOwner!;
        final thumbs = <SemanticsNode>[];
        void collect(SemanticsNode n) {
          if (n.getSemanticsData().flagsCollection.isSlider) thumbs.add(n);
          n.visitChildren((c) {
            collect(c);
            return true;
          });
        }

        collect(owner.rootSemanticsNode!);
        expect(thumbs.map((n) => n.value), unorderedEquals(['0: 20', '1: 20']));
        final end = thumbs.singleWhere((n) => n.value == '1: 20');
        expect(end.increasedValue, '1: 21');
        expect(end.decreasedValue, '1: 20');
        owner.performAction(end.id, SemanticsAction.increase);
        await tester.pumpAndSettle();
        expect(changes, [
          [20, 21],
        ]);
        expect(end.value, '1: 21');
      },
    );

    testWidgets('slider invalid propagates validation semantics', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        seedApp(
          const SeedSlider(invalid: true, semanticsLabel: 'invalid slider'),
        ),
      );
      final node = tester.getSemantics(find.byType(Slider));
      expect(
        node.getSemanticsData().validationResult,
        SemanticsValidationResult.invalid,
      );
      semantics.dispose();
    });
  });

  group('Range thumb dragging', () {
    testWidgets('indexed range drag reuses normalized allowed values', (
      tester,
    ) async {
      const count = 2001;
      final allowed = _CountingList(
        List.generate(count, (index) => (count - 1 - index).toDouble()),
      );
      final changes = <List<double>>[];
      final commits = <List<double>>[];
      final formatted = <int>{};
      await tester.pumpWidget(
        seedAppSized(
          SeedSlider.range(
            defaultValues: const RangeValues(400, 1500),
            max: 2000,
            allowedValues: allowed,
            onValuesChange: changes.add,
            onValuesCommit: commits.add,
            semanticsValueFormatter: (value, index) {
              formatted.add(index);
              return _indexed(value, index);
            },
          ),
          width: 500,
        ),
      );
      expect(allowed.reads, count);
      final rect = tester.getRect(find.byType(RangeSlider));
      final drag = await tester.startGesture(
        Offset(rect.left + rect.width * .2, rect.center.dy),
      );
      await tester.pump();
      await drag.moveBy(const Offset(28, 0));
      await tester.pump();
      allowed.reads = 0;
      for (var i = 0; i < 4; i++) {
        await drag.moveBy(const Offset(10, 0));
        expect(allowed.reads, 0, reason: 'drag input $i');
        await tester.pump();
        expect(allowed.reads, 0, reason: 'drag build $i');
      }
      await drag.up();
      await tester.pumpAndSettle();
      expect(changes, [
        [375, 1500],
        [492, 1500],
        [533, 1500],
        [575, 1500],
        [617, 1500],
        [658, 1500],
      ]);
      expect(commits, [changes.last]);
      expect(formatted, {0, 1});
    });

    testWidgets('allowed value updates preserve input-order pointer ties', (
      tester,
    ) async {
      final allowed = [60.0, 40.0, 100.0, 0.0];
      final changes = <List<double>>[];
      Widget slider(double min, double max) => seedAppSized(
        SeedSlider(
          values: const [20],
          min: min,
          max: max,
          allowedValues: allowed,
          onValuesChange: changes.add,
        ),
      );
      await tester.pumpWidget(slider(0, 100));
      await tester.tap(find.byType(Slider));
      expect(changes.last, [60]);
      allowed[0] = 80;
      await tester.pumpWidget(slider(0, 100));
      await tester.tap(find.byType(Slider));
      expect(changes.last, [40]);
      await tester.pumpWidget(slider(10, 30));
      await tester.tap(find.byType(Slider));
      expect(changes, [
        [60],
        [40],
      ]);
    });
  });

  group('Track markers and ticks', () {
    testWidgets('min/max markers align to the track edges by default', (
      tester,
    ) async {
      await tester.pumpWidget(
        koreanAppTopLeft(
          SeedSlider(
            values: const [5],
            min: 0,
            max: 10,
            markers: const [
              SeedSliderMarker(0, '별로'),
              SeedSliderMarker(10, '최고'),
            ],
            onValuesChange: (_) {},
          ),
        ),
      );
      final slider = tester.getRect(find.byType(SeedSlider));
      final start = tester.getRect(find.text('별로'));
      final end = tester.getRect(find.text('최고'));
      expect(start.left, greaterThanOrEqualTo(slider.left - 0.5));
      expect(end.right, lessThanOrEqualTo(slider.right + 0.5));
      expect(
        const SeedSliderMarker(5, 'mid').resolveAlign(0, 10),
        SeedSliderMarkerAlign.center,
      );
      expect(
        const SeedSliderMarker(
          0,
          'x',
          align: SeedSliderMarkerAlign.center,
        ).resolveAlign(0, 10),
        SeedSliderMarkerAlign.center,
      );
    });

    testWidgets('a stepped range slider draws no Material step dots', (
      tester,
    ) async {
      await tester.pumpWidget(
        koreanAppTopLeft(
          SeedSlider.range(
            values: const RangeValues(200000, 500000),
            min: 0,
            max: 1000000,
            step: 50000,
            onValuesChange: (_) {},
          ),
        ),
      );
      final theme = SliderTheme.of(tester.element(find.byType(RangeSlider)));
      expect(
        theme.rangeTickMarkShape,
        isNot(isA<RoundRangeSliderTickMarkShape>()),
      );
      expect(find.byType(RangeSlider), paintsExactlyCountTimes(#drawCircle, 2));
    });

    testWidgets('slider markers anchor to track positions in RTL', (
      tester,
    ) async {
      for (final align in SeedSliderMarkerAlign.values) {
        await tester.pumpWidget(
          seedApp(
            Directionality(
              textDirection: TextDirection.rtl,
              child: SizedBox(
                width: 300,
                child: SeedSlider(
                  markers: [SeedSliderMarker(25, 'marker', align: align)],
                ),
              ),
            ),
          ),
        );
        final bounds = tester.getRect(find.text('marker'));
        final origin = tester.getTopLeft(find.byType(SeedSlider));
        final expected = origin.dx + 10 + .75 * (300 - 20);
        final anchor = switch (align) {
          SeedSliderMarkerAlign.start => bounds.right,
          SeedSliderMarkerAlign.center => bounds.center.dx,
          SeedSliderMarkerAlign.end => bounds.left,
        };
        expect(anchor, closeTo(expected, .01));
      }
    });

    testWidgets('marker row height follows the scaled t3 line height', (
      tester,
    ) async {
      for (final scale in [1.0, 2.0]) {
        await tester.pumpWidget(
          scaledApp(
            const SizedBox(
              width: 240,
              child: SeedSlider(markers: [SeedSliderMarker(50, 'Middle')]),
            ),
            scale: scale,
          ),
        );
        final control = tester.getRect(find.byType(Slider));
        final overall = tester.getRect(find.byType(SeedSlider));
        final marker = tester.getRect(find.text('Middle'));
        expect(overall.bottom - control.bottom, closeTo(18 * scale, 0.01));
        expect(marker.top, greaterThanOrEqualTo(control.bottom - 0.01));
        expect(marker.bottom, lessThanOrEqualTo(overall.bottom + 0.01));
      }
    });

    for (final range in [false, true]) {
      final slider = find.byType(range ? RangeSlider : Slider);

      testWidgets('disabled ticks keep the token color (range=$range)', (
        tester,
      ) async {
        for (final brightness in Brightness.values) {
          final theme = brightness == Brightness.light
              ? SeedThemeData.light()
              : SeedThemeData.dark();
          for (final weight in SeedSliderTickWeight.values) {
            await tester.pumpWidget(
              MaterialApp(
                theme: theme.toThemeData(),
                home: Scaffold(
                  body: SeedSlider(
                    defaultValues: range ? const [30, 70] : const [30],
                    enabled: false,
                    ticks: const [25],
                    tickWeight: weight,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(slider, findsOneWidget);
            expect(
              find.descendant(
                of: find.byType(SeedSlider),
                matching: find.byType(CustomPaint),
              ),
              paints..line(
                color: brightness == Brightness.light
                    ? const Color(0xFFFFFFFF)
                    : const Color(0xFF16171B),
                strokeWidth: weight == SeedSliderTickWeight.thin ? 1 : 4,
              ),
            );
          }
        }
      });
    }
  });

  group('Value indicator', () {
    testWidgets('indicator renders the official indicator text', (
      tester,
    ) async {
      await tester.pumpWidget(
        koreanAppTopLeft(
          SeedSlider.range(
            values: const RangeValues(2, 5),
            min: 0,
            max: 10,
            fieldLabel: '예산 범위',
            indicator: '선택',
            onValuesChange: (_) {},
          ),
        ),
      );
      expect(find.text('선택'), findsOneWidget);
    });

    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets(
        'scalar indicator anchors to the hovered thumb at ${scale}x',
        (tester) async {
          await tester.pumpWidget(
            seedAppSized(
              MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: SeedSlider(defaultValues: const [50]),
              ),
            ),
          );
          final slider = tester.getRect(find.byType(Slider));
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await mouse.addPointer(
            location: slider.topCenter - const Offset(0, 20),
          );
          await mouse.moveTo(slider.center);
          await tester.pumpAndSettle();

          _expectIndicatorAnchor(tester, slider.center, label: '50');

          await mouse.removePointer();
          await tester.pumpAndSettle();
        },
      );

      testWidgets('range indicator anchors to the dragged thumb at ${scale}x', (
        tester,
      ) async {
        final changes = <List<double>>[];
        await tester.pumpWidget(
          seedAppSized(
            MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: SeedSlider.range(
                values: const RangeValues(30, 70),
                onValuesChange: changes.add,
              ),
            ),
          ),
        );
        final slider = tester.getRect(find.byType(RangeSlider));
        final thumb = Offset(
          slider.left + 10 + (slider.width - 20) * .7,
          slider.center.dy,
        );
        final touch = await tester.startGesture(thumb);
        await touch.moveBy(const Offset(30, 0));
        await tester.pumpAndSettle();

        expect(changes, isNotEmpty);
        _expectIndicatorAnchor(tester, thumb, label: '70');

        await touch.up();
        await tester.pumpAndSettle();
      });
    }

    testWidgets('hidden range indicators skip text measurement during a drag', (
      tester,
    ) async {
      var measurements = 0;
      final scaler = _IndicatorTextScaler(() => measurements++);
      final changes = <List<double>>[];
      await tester.pumpWidget(
        seedAppSized(
          MediaQuery(
            data: MediaQueryData(textScaler: scaler),
            child: SeedSlider.range(
              defaultValues: const RangeValues(20, 70),
              hideValueIndicator: true,
              valueFormatter: (value) => 'label-${value.toInt()}',
              onValuesChange: changes.add,
            ),
          ),
          width: 400,
        ),
      );
      expect(measurements, 0);
      final rect = tester.getRect(find.byType(RangeSlider));
      final drag = await tester.startGesture(
        Offset(rect.left + rect.width * .2, rect.center.dy),
      );
      await drag.moveBy(const Offset(30, 0));
      await tester.pump();
      for (var i = 0; i < 4; i++) {
        await drag.moveBy(const Offset(10, 0));
        await tester.pump();
        expect(measurements, 0);
      }
      await drag.up();
      await tester.pumpAndSettle();
      expect(changes, hasLength(greaterThanOrEqualTo(4)));
      expect(find.textContaining('label-'), findsNothing);
    });

    testWidgets('visible indicator keeps its position and width during fade', (
      tester,
    ) async {
      var measurements = 0;
      final scaler = _IndicatorTextScaler(() => measurements++);
      Widget slider({required bool hidden}) => seedAppSized(
        MediaQuery(
          data: MediaQueryData(textScaler: scaler),
          child: SeedSlider.range(
            values: const RangeValues(20, 70),
            hideValueIndicator: hidden,
            valueFormatter: (value) => 'label-${value.toInt()}',
          ),
        ),
        width: 400,
      );
      await tester.pumpWidget(slider(hidden: false));
      final rect = tester.getRect(find.byType(RangeSlider));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: rect.topLeft - const Offset(10, 0));
      await mouse.moveTo(Offset(rect.left + rect.width * .2, rect.center.dy));
      await tester.pumpAndSettle();
      final visibleLabel = find.text('label-20');
      expect(visibleLabel, findsOneWidget);
      final originalRect = tester.getRect(visibleLabel);
      expect(measurements, 1);

      await tester.pumpWidget(slider(hidden: true));
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.getRect(visibleLabel), originalRect);
      expect(measurements, 1);
      await tester.pumpAndSettle();
      expect(visibleLabel, findsNothing);
      expect(measurements, 1);
      await mouse.removePointer();
    });
  });
}

SemanticsOwner _owner(WidgetTester tester) =>
    tester.binding.renderViews.single.owner!.semanticsOwner!;

List<SemanticsNode> _thumbs(WidgetTester tester) {
  final thumbs = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    if (node.flagsCollection.isSlider) thumbs.add(node);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(_owner(tester).rootSemanticsNode!);
  return thumbs;
}

String _indexed(double value, int index) => '$index: ${value.toInt()}';

void _expectIndicatorAnchor(
  WidgetTester tester,
  Offset thumb, {
  required String label,
}) {
  expect(find.text(label), findsOneWidget);
  final arrowFinder = find.descendant(
    of: find.byType(SeedSlider),
    matching: find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.size == const Size(8, 6),
    ),
  );
  final arrow = tester.getRect(arrowFinder);
  final thumbTop = thumb.dy - 10;
  // The CSS recipe offsets the bubble body by 12 dp from the nominal thumb
  // edge; the arrow's 6 dp box extends toward the thumb.
  expect(
    thumbTop - arrow.top,
    closeTo(12, 0.001),
    reason: 'thumb top: $thumbTop, arrow: $arrow',
  );
  expect(thumbTop - arrow.bottom, closeTo(6, 0.001));
  expect(arrow.center.dx, closeTo(thumb.dx, 0.001));

  // The rounded tip ends 7 dp above the nominal thumb edge.
  final tip = Offset(thumb.dx, thumbTop - 7) - arrow.topLeft;
  expect(
    arrowFinder,
    paints..path(
      includes: [tip - const Offset(0, 0.1)],
      excludes: [tip + const Offset(0, 0.1)],
    ),
  );
}

class _CountingList extends ListBase<double> {
  _CountingList(this._values);

  final List<double> _values;
  int reads = 0;

  @override
  int get length => _values.length;

  @override
  set length(int value) => _values.length = value;

  @override
  double operator [](int index) {
    reads++;
    return _values[index];
  }

  @override
  void operator []=(int index, double value) => _values[index] = value;
}

class _IndicatorTextScaler extends TextScaler {
  const _IndicatorTextScaler(this._onMeasure);

  final VoidCallback _onMeasure;

  @override
  double scale(double fontSize) {
    final stack = StackTrace.current.toString();
    if (stack.contains('_SeedSliderValueIndicatorState.build') &&
        stack.contains('TextStyle.getParagraphStyle')) {
      _onMeasure();
    }
    return fontSize;
  }

  @override
  double get textScaleFactor => 1;
}
