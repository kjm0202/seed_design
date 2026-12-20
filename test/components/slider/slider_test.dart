import 'dart:collection';
import 'dart:ui' show PointerDeviceKind, Tristate;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  group('Thumb focus and accessibility', () {
    testWidgets(
      'tabbing to a range thumb reveals the track in a short scroll view',
      (tester) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        final proposals = <List<double>>[];
        await tester.pumpWidget(
          seedAppNarrow(
            SizedBox(
              height: 128,
              child: SingleChildScrollView(
                controller: scroll,
                child: Column(
                  children: [
                    const SizedBox(height: 240),
                    SeedSlider.range(
                      defaultValues: const RangeValues(20, 60),
                      onValuesChange: proposals.add,
                    ),
                    const SizedBox(height: 400),
                  ],
                ),
              ),
            ),
          ),
        );
        final view = tester.getRect(find.byType(SingleChildScrollView));
        final track = find.byType(RangeSlider);
        Future<void> tabTo(String label, {bool reverse = false}) async {
          if (reverse) {
            await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          }
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          if (reverse) {
            await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          }
          await tester.pumpAndSettle();
          expect(find.text(label), findsOneWidget);
          expect(
            tester.getTopLeft(track).dy,
            greaterThanOrEqualTo(view.top + 1),
          );
          expect(
            tester.getBottomLeft(track).dy,
            lessThanOrEqualTo(view.bottom - 1),
          );
        }

        await tabTo('20');
        // Manually scrolling away should not lock the view to the thumb.
        scroll.jumpTo(0);
        await tester.pumpAndSettle();
        expect(scroll.offset, 0);
        await tabTo('60');
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pumpAndSettle();
        await tabTo('20', reverse: true);
        final offset = scroll.offset;
        await tabTo('60');
        expect(scroll.offset, offset);
        expect(proposals, isEmpty);
      },
    );

    testWidgets('disabled click does not hide the next keyboard indicator', (
      tester,
    ) async {
      final changes = <List<double>>[];
      Widget build(bool enabled) => seedAppSized(
        SeedSlider(
          enabled: enabled,
          defaultValues: const [20],
          valueIndicatorTrigger: SeedValueIndicatorTrigger.active,
          onValuesChange: changes.add,
        ),
      );
      await tester.pumpWidget(build(false));
      final disabled = _thumbs(tester).single.getSemanticsData();
      expect(disabled.flagsCollection.isEnabled, Tristate.isFalse);
      expect(disabled.hasAction(SemanticsAction.increase), isFalse);
      await tester.tapAt(
        tester.getCenter(find.byType(Slider)),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      await tester.pumpWidget(build(true));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(find.text('20'), findsOneWidget);
    });

    for (final range in [false, true]) {
      testWidgets(
        'touch scrolling preserves thumb focus, values and errors (range=$range)',
        (tester) async {
          final changes = <List<double>>[];
          await tester.pumpWidget(
            seedAppNarrow(
              SingleChildScrollView(
                child: Column(
                  children: [
                    const SizedBox(height: 220),
                    if (range)
                      SeedSlider.range(
                        defaultValues: const RangeValues(20, 60),
                        invalid: true,
                        thumbSemanticsLabelBuilder: (i) =>
                            i == 0 ? 'Min' : 'Max',
                        semanticsValueFormatter: _indexed,
                        onValuesChange: changes.add,
                      )
                    else
                      SeedSlider(
                        defaultValues: const [20],
                        semanticsLabel: 'Min',
                        invalid: true,
                        onValuesChange: changes.add,
                      ),
                    const SizedBox(height: 900),
                  ],
                ),
              ),
            ),
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          final focus = FocusManager.instance.primaryFocus;
          expect(focus, isNotNull);
          final view = find.byType(SingleChildScrollView);
          for (final dy in [-100.0, 80.0]) {
            final previous = _thumbs(tester).map((node) => node.id).toSet();
            await tester.timedDragFrom(
              tester.getCenter(view) + const Offset(0, 120),
              Offset(0, dy),
              const Duration(milliseconds: 520),
            );
            await tester.pumpAndSettle();
            expect(FocusManager.instance.primaryFocus, same(focus));
            final nodes = _thumbs(tester);
            expect({
              for (final node in nodes) node.label: node.value,
            }, range ? {'Min': '0: 20', 'Max': '1: 60'} : {'Min': '20'});
            for (final node in nodes) {
              // Chrome needs fresh range semantics after the scroll view
              // temporarily strips the actions during a touch drag.
              if (kIsWeb) expect(previous, isNot(contains(node.id)));
              final data = node.getSemanticsData();
              // A native single slider merges its adjustable thumb into
              // the validation boundary. Range thumbs have their own.
              var boundary = node;
              while (boundary.isMergedIntoParent) {
                boundary = boundary.parent!;
              }
              expect(
                boundary.getSemanticsData().validationResult,
                SemanticsValidationResult.invalid,
              );
              expect(data.hasAction(SemanticsAction.increase), isTrue);
              expect(data.hasAction(SemanticsAction.decrease), isTrue);
            }
          }
          expect(changes, isEmpty);
          final first = _thumbs(tester)
              .singleWhere((node) => node.label == 'Min');
          _owner(tester).performAction(first.id, SemanticsAction.increase);
          await tester.pumpAndSettle();
          expect(changes.single, range ? [21, 60] : [21]);
        },
      );

      testWidgets(
        'web slider semantics stay within the control area (range=$range)',
        (tester) async {
          await tester.pumpWidget(
            seedAppNarrow(
              range
                  ? const SeedSlider.range(semanticsLabel: 'Budget')
                  : const SeedSlider(semanticsLabel: 'Budget'),
            ),
          );

          final size = tester.getSize(find.byType(SeedSlider));
          expect(_thumbs(tester), hasLength(range ? 2 : 1));
          // Portal children can be attached outside the slider's hit-test
          // subtree, so inspect the entire page for oversized overlays.
          for (final node in _semanticsNodes(tester)) {
            if (node.traversalChildIdentifier == null) continue;
            expect(node.rect.width, lessThanOrEqualTo(size.width));
            expect(node.rect.height, lessThanOrEqualTo(size.height));
          }
        },
        skip: !kIsWeb,
      );
    }

    for (final dragTrack in [false, true]) {
      testWidgets(
        'primary mouse ${dragTrack ? 'track drag' : 'thumb click'} transfers focus for arrow keys',
        (tester) async {
          final previous = FocusNode();
          addTearDown(previous.dispose);
          final changes = <List<double>>[];
          final commits = <List<double>>[];
          await tester.pumpWidget(
            seedAppSized(
              Column(
                children: [
                  TextButton(
                    autofocus: true,
                    focusNode: previous,
                    onPressed: () {},
                    child: const Text('Previous'),
                  ),
                  SeedSlider(
                    defaultValues: const [5],
                    max: 10,
                    onValuesChange: changes.add,
                    onValuesCommit: commits.add,
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(previous.hasPrimaryFocus, isTrue);
          final center = tester.getCenter(find.byType(Slider));
          final mouse = await tester.startGesture(
            dragTrack ? center - const Offset(80, 0) : center,
            kind: PointerDeviceKind.mouse,
          );
          await tester.pump();
          expect(previous.hasPrimaryFocus, isFalse);
          if (dragTrack) {
            await tester.pump(const Duration(milliseconds: 150));
            await mouse.moveTo(center);
            await tester.pump();
          }
          await mouse.up();
          await tester.pumpAndSettle();
          if (dragTrack) {
            expect(changes.first.single, lessThan(5));
            expect(commits, [
              [5],
            ]);
          } else {
            expect(changes, isEmpty);
            expect(commits, isEmpty);
          }
          changes.clear();
          commits.clear();
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
          await tester.pump();
          expect(changes, [
            [6],
            [5],
          ]);
          expect(commits, changes);
        },
      );
    }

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
            await tester.tapAt(
              tester.getCenter(
                find.byType(values.length == 1 ? Slider : RangeSlider),
              ),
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

    for (final custom in [false, true]) {
      for (final readOnly in [false, true]) {
        testWidgets(
          'range thumbs update validation (custom=$custom, readOnly=$readOnly)',
          (tester) async {
            for (final invalid in [true, false]) {
              await tester.pumpWidget(
                seedAppSized(
                  SeedSlider.range(
                    defaultValues: const RangeValues(20, 60),
                    invalid: invalid,
                    readOnly: readOnly,
                    semanticsLabel: 'Budget',
                    thumbSemanticsLabelBuilder: custom
                        ? (index) => index == 0 ? 'Minimum' : 'Maximum'
                        : null,
                    semanticsValueFormatter: custom ? _indexed : null,
                  ),
                ),
              );
              final thumbs = _thumbs(tester);
              expect(thumbs, hasLength(2));
              for (final node in thumbs) {
                final data = node.getSemanticsData();
                expect(
                  data.validationResult,
                  invalid
                      ? SemanticsValidationResult.invalid
                      : SemanticsValidationResult.none,
                );
                expect(data.flagsCollection.isEnabled, Tristate.isTrue);
                expect(data.hasAction(SemanticsAction.increase), !readOnly);
                expect(data.hasAction(SemanticsAction.decrease), !readOnly);
              }
              if (custom) {
                expect(
                  thumbs.map((node) => node.label),
                  unorderedEquals(['Minimum', 'Maximum']),
                );
                expect(
                  thumbs.map((node) => node.value),
                  unorderedEquals(['0: 20', '1: 60']),
                );
              } else {
                expect(find.bySemanticsLabel('Budget'), findsOneWidget);
              }
            }
          },
        );
      }
    }

    testWidgets('inactive error text leaves description and valid semantics', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppSized(
          const SeedSlider(
            invalid: false,
            errorMessage: 'Wrong',
            description: 'Hint',
            defaultValues: [30, 70],
          ),
        ),
      );
      expect(find.text('Hint'), findsOneWidget);
      expect(find.text('Wrong'), findsNothing);
      for (final thumb in _thumbs(tester)) {
        expect(
          thumb.getSemanticsData().validationResult,
          SemanticsValidationResult.none,
        );
      }
    });

    testWidgets(
      'keyboard ring follows focus independently of hidden indicators',
      (tester) async {
        await tester.pumpWidget(
          seedAppSized(
            const SeedSlider(defaultValues: [20, 80], hideValueIndicator: true),
            width: 420,
          ),
        );
        final finder = find.byType(RangeSlider);
        for (final x in [90.0, 330.0]) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          final pattern = paints;
          if (x == 330) pattern.circle(x: 90, radius: 10);
          expect(
            finder,
            pattern..circle(
              x: x,
              radius: 13,
              strokeWidth: 2,
              style: PaintingStyle.stroke,
            ),
          );
        }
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
        // Pointer values are proportional to the full root width.
        [512, 1500],
        [552, 1500],
        [592, 1500],
        [632, 1500],
        [672, 1500],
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
      await tester.tapAt(tester.getCenter(find.byType(Slider)));
      expect(changes.last, [60]);
      allowed[0] = 80;
      await tester.pumpWidget(slider(0, 100));
      await tester.tapAt(tester.getCenter(find.byType(Slider)));
      expect(changes.last, [40]);
      await tester.pumpWidget(slider(10, 30));
      await tester.tapAt(tester.getCenter(find.byType(Slider)));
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
        expect(overall.bottom - control.bottom, closeTo(2 + 18 * scale, 0.01));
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
              slider,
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
    for (final (name, slider, radius) in const [
      ('single', SeedSlider(values: [0], tipRadius: 0), 0.0),
      (
        'range',
        SeedSlider.range(values: RangeValues(0, 100), tipRadius: 1),
        1.0,
      ),
      (
        'range adapter',
        SeedRangeSlider(values: RangeValues(0, 100), tipRadius: 3),
        3.0,
      ),
    ]) {
      testWidgets('$name tip radius preserves the arrow anchor', (
        tester,
      ) async {
        await tester.pumpWidget(seedAppSized(slider));
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();

        final track = tester.getRect(find.bySubtype<SeedSlider>());
        _expectIndicatorAnchor(
          tester,
          track.centerLeft + const Offset(10, 0),
          label: '0',
          tipRadius: radius,
        );
      });
    }

    testWidgets(
      'hidden bubbles skip label callbacks and fade the last visible label',
      (tester) async {
        final calls = <int>[];
        Widget host(bool hidden) => seedAppSized(
          SeedSlider(
            values: const [20, 80],
            hideValueIndicator: hidden,
            getValueIndicatorLabel: (value, index) {
              calls.add(index);
              return hidden ? 'hidden' : 'visible $index';
            },
          ),
        );
        await tester.pumpWidget(host(true));
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(calls, isEmpty);
        await tester.pumpWidget(host(false));
        await tester.pumpAndSettle();
        expect(calls, isNotEmpty);
        expect(calls, everyElement(0));
        final body = find.text('visible 0');
        final rect = tester.getRect(body);
        calls.clear();
        await tester.pumpWidget(host(true));
        await tester.pump(const Duration(milliseconds: 60));
        expect(tester.getRect(body), rect);
        await tester.pumpAndSettle();
        expect(body, findsNothing);
        expect(calls, isEmpty);
      },
    );

    testWidgets(
      'custom bubble uses natural size, keeps its arrow and leaves semantics to the thumb',
      (tester) async {
        final calls = <int>[];
        const key = ValueKey('custom bubble');
        Widget host({required bool hidden, required double width}) =>
            seedAppSized(
              SeedSlider.range(
                values: const RangeValues(0, 100),
                hideValueIndicator: hidden,
                semanticsValueFormatter: _indexed,
                getValueIndicatorLabel: (_, _) =>
                    throw StateError('unexpected string fallback'),
                valueIndicatorBuilder: (context, value, index) {
                  calls.add(index);
                  return SizedBox(
                    key: key,
                    width: width,
                    height: 54,
                    child: Semantics(
                      label: 'visual only',
                      child: Text('thumb $index\n${value.toInt()}'),
                    ),
                  );
                },
              ),
            );
        await tester.pumpWidget(host(hidden: false, width: 120));
        final track = tester.getRect(find.byType(RangeSlider));
        final end = track.centerRight - const Offset(10, 0);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: track.topLeft - const Offset(10, 0));
        await mouse.moveTo(end);
        await tester.pumpAndSettle();
        expect(calls, isNotEmpty);
        expect(calls, everyElement(1));
        final content = find.byKey(key);
        final rect = tester.getRect(content);
        expect(rect.size, const Size(120, 54));
        expect(rect.right, track.right - 8);
        expect(rect.bottom, end.dy - 26);
        _expectIndicatorAnchor(tester, end, label: 'thumb 1\n100');
        expect(_thumbs(tester).map((node) => node.value), contains('1: 100'));
        expect(find.bySemanticsLabel(RegExp('visual only')), findsNothing);
        await tester.pumpWidget(host(hidden: false, width: 600));
        await tester.pumpAndSettle();
        expect(tester.getSize(content).width, track.width - 16);
        _expectIndicatorAnchor(tester, end, label: 'thumb 1\n100');
        calls.clear();
        await tester.pumpWidget(host(hidden: true, width: 80));
        await tester.pump(const Duration(milliseconds: 60));
        expect(tester.getSize(content).width, track.width - 16);
        await tester.pumpAndSettle();
        expect(content, findsNothing);
        expect(calls, isEmpty);
        await mouse.removePointer();
      },
    );

    testWidgets(
      'keyboard and hover show separate indexed multiline labels in RTL',
      (tester) async {
        await tester.pumpWidget(
          seedAppSized(
            Directionality(
              textDirection: TextDirection.rtl,
              child: SeedSlider(
                defaultValues: const [0, 100],
                valueIndicatorTrigger: SeedValueIndicatorTrigger.hover,
                getValueIndicatorLabel: (v, i) => 'thumb $i\n${v.toInt()}',
              ),
            ),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        final rect = tester.getRect(find.byType(RangeSlider));
        final start = rect.centerRight - const Offset(10, 0);
        _expectIndicatorAnchor(tester, start, label: 'thumb 0\n0');
        expect(
          tester.getSize(find.text('thumb 0\n0')).height,
          greaterThanOrEqualTo(36),
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: rect.topLeft - const Offset(10, 0));
        await mouse.moveTo(rect.centerLeft + const Offset(10, 0));
        await tester.pumpAndSettle();
        expect(find.text('thumb 0\n0'), findsOneWidget);
        expect(find.text('thumb 1\n100'), findsOneWidget);
        await mouse.removePointer();
      },
    );

    testWidgets('mouse focus hides active indicator until keyboard input', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppSized(
          const SeedSlider(
            defaultValues: [50],
            valueIndicatorTrigger: SeedValueIndicatorTrigger.active,
          ),
        ),
      );
      final center = tester.getCenter(find.byType(Slider));
      final mouse = await tester.startGesture(
        center,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(find.text('50'), findsOneWidget);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(find.text('50'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text('51'), findsOneWidget);
    });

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

    for (final range in [false, true]) {
      testWidgets(
        'a hover event after touch release keeps the indicator hidden (range=$range)',
        (tester) async {
          await tester.pumpWidget(
            seedAppSized(
              range
                  ? SeedSlider.range(defaultValues: const RangeValues(20, 50))
                  : SeedSlider(defaultValues: const [50]),
            ),
          );
          final thumb = tester.getCenter(
            range ? find.byType(RangeSlider) : find.byType(Slider),
          );
          final touch = await tester.startGesture(thumb);
          await tester.pumpAndSettle();
          expect(find.text('50'), findsOneWidget);
          await touch.up();
          // Chrome can send a hover from the same touch position after up.
          await tester.sendEventToBinding(
            PointerHoverEvent(kind: PointerDeviceKind.touch, position: thumb),
          );
          await tester.pumpAndSettle();
          expect(find.text('50'), findsNothing);
        },
      );
    }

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
      var buildScaleCalls = 0;
      final scaler = _IndicatorTextScaler.duringBuild(() => buildScaleCalls++);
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
      expect(buildScaleCalls, 0);
      final rect = tester.getRect(find.byType(RangeSlider));
      final drag = await tester.startGesture(
        Offset(rect.left + rect.width * .2, rect.center.dy),
      );
      await drag.moveBy(const Offset(30, 0));
      await tester.pump();
      for (var i = 0; i < 4; i++) {
        await drag.moveBy(const Offset(10, 0));
        await tester.pump();
        expect(buildScaleCalls, 0);
      }
      await drag.up();
      await tester.pumpAndSettle();
      expect(changes, hasLength(greaterThanOrEqualTo(4)));
      expect(find.textContaining('label-'), findsNothing);
    });

    testWidgets('visible indicator keeps its position and width during fade', (
      tester,
    ) async {
      var buildScaleCalls = 0;
      final scaler = _IndicatorTextScaler.duringBuild(() => buildScaleCalls++);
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
      // Calibrate against one layout since Flutter scales both the paragraph
      // and its text span. Rendering the Text itself happens after build.
      final label = tester.widget<Text>(visibleLabel);
      var oneMeasurement = 0;
      final painter = TextPainter(
        text: TextSpan(text: label.data, style: label.style),
        textDirection: Directionality.of(tester.element(visibleLabel)),
        textScaler: _IndicatorTextScaler(() => oneMeasurement++),
        maxLines: 1,
      )..layout();
      addTearDown(painter.dispose);
      expect(originalRect.width, painter.width);
      expect(oneMeasurement, greaterThan(0));
      expect(buildScaleCalls, oneMeasurement);

      await tester.pumpWidget(slider(hidden: true));
      await tester.pump(const Duration(milliseconds: 60));
      expect(tester.getRect(visibleLabel), originalRect);
      expect(buildScaleCalls, oneMeasurement);
      await tester.pumpAndSettle();
      expect(visibleLabel, findsNothing);
      expect(buildScaleCalls, oneMeasurement);
      await mouse.removePointer();
    });
  });
}

SemanticsOwner _owner(WidgetTester tester) =>
    tester.binding.renderViews.single.owner!.semanticsOwner!;

List<SemanticsNode> _thumbs(WidgetTester tester) =>
    _semanticsNodes(tester)
        .where((node) => node.flagsCollection.isSlider)
        .toList();

List<SemanticsNode> _semanticsNodes(WidgetTester tester) {
  final nodes = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    nodes.add(node);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(_owner(tester).rootSemanticsNode!);
  return nodes;
}

String _indexed(double value, int index) => '$index: ${value.toInt()}';

void _expectIndicatorAnchor(
  WidgetTester tester,
  Offset thumb, {
  required String label,
  double tipRadius = 2,
}) {
  expect(find.text(label), findsOneWidget);
  final arrowFinder = find.descendant(
    of: find.bySubtype<SeedSlider>(),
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

  // The quadratic curve peaks half a radius above the box's bottom.
  final tip = Offset(thumb.dx, thumbTop - 6 - tipRadius / 2) - arrow.topLeft;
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
  const _IndicatorTextScaler(this._onScale);

  _IndicatorTextScaler.duringBuild(VoidCallback onScale)
    : this(() {
        if (WidgetsBinding.instance.buildOwner!.debugBuilding) onScale();
      });

  final VoidCallback _onScale;

  @override
  double scale(double fontSize) {
    // Only the SEED indicator uses t3 here. Material's RangeSlider also
    // queries the scaler during build, but at a different font size.
    if (fontSize == SeedFontSize.t3) _onScale();
    return fontSize;
  }

  @override
  double get textScaleFactor => 1;
}
