import 'dart:ui' show Tristate;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

void main() {
  group('Initial values and list validation', () {
    testWidgets('const list inputs accept a single value or a range', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppSized(const SeedSlider(defaultValues: [17])),
      );
      expect(tester.widget<Slider>(find.byType(Slider)).value, 17);
      await tester.pumpWidget(seedAppSized(const SeedSlider(values: [20, 60])));
      expect(
        tester.widget<RangeSlider>(find.byType(RangeSlider)).values,
        const RangeValues(20, 60),
      );
      await tester.pumpWidget(
        seedAppSized(const SeedSlider(values: [1, 2, 3])),
      );
      expect(tester.takeException(), isAssertionError);
    });

    testWidgets('validates both const list entry points', (tester) async {
      for (final (widget, initial) in [
        (const SeedSlider(values: [25]), [25]),
        (const SeedSlider(defaultValues: [25]), [25]),
        (const SeedSlider(values: [25, 75]), [25, 75]),
        (const SeedSlider(defaultValues: [25, 75]), [25, 75]),
        (const SeedSlider(values: []), [50]),
        (const SeedSlider(defaultValues: []), [50]),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(seedAppSized(widget));
        if (initial.length == 1) {
          expect(
            tester.widget<Slider>(find.byType(Slider)).value,
            initial.single,
          );
        } else {
          expect(
            tester.widget<RangeSlider>(find.byType(RangeSlider)).values,
            RangeValues(initial.first.toDouble(), initial.last.toDouble()),
          );
        }
      }
      for (final widget in [
        const SeedSlider(values: [10, 20, 30]),
        const SeedSlider(defaultValues: [10, 20, 30]),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(seedAppSized(widget));
        expect(tester.takeException(), isAssertionError);
      }
    });
  });

  group('Keyboard input', () {
    if (!kIsWeb) setUpAll(loadSeedTestFonts);
    Future<List<double>> commits(
      WidgetTester tester, {
      int jumpMultiplier = 10,
    }) async {
      final commits = <double>[];
      await tester.pumpWidget(
        fontApp(
          SizedBox(
            width: 300,
            child: SeedSlider(
              defaultValues: const [50],
              jumpMultiplier: jumpMultiplier,
              onValuesCommit: (values) => commits.add(values.single),
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      return commits;
    }

    testWidgets(
      'page jump sorts crossed thumbs and the next key follows focus',
      (tester) async {
        final events = <(String, List<double>)>[];
        await tester.pumpWidget(
          seedAppSized(
            SeedSlider(
              defaultValues: const [40, 45],
              minStepsBetweenThumbs: 5,
              onValuesCommit: (values) => events.add(('commit', values)),
              onValuesChange: (values) => events.add(('change', values)),
            ),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
        await tester.pumpAndSettle();
        expect(_thumb(tester, '50').flagsCollection.isFocused, Tristate.isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(events.map((event) => event.$1), [
          'commit',
          'change',
          'commit',
          'change',
        ]);
        expect(events.map((event) => event.$2), [
          [45, 50],
          [45, 50],
          [45, 51],
          [45, 51],
        ]);
      },
    );

    testWidgets('keyboard endpoints snap and follow allowed input order', (
      tester,
    ) async {
      final commits = <List<double>>[];
      await tester.pumpWidget(
        seedAppSized(
          SeedSlider(
            defaultValues: const [6],
            max: 10,
            step: 3,
            onValuesCommit: commits.add,
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(commits.single, [9]);
      await tester.pumpWidget(
        seedAppSized(
          SeedSlider(
            values: const [10],
            allowedValues: const [20, 10, 30, 15],
            onValuesCommit: commits.add,
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      expect(commits, [
        [9],
        [20],
        [15],
      ]);
    });

    testWidgets(
      'off-grid defaults stay visible and negative ties round up on input',
      (tester) async {
        await tester.pumpWidget(
          seedAppSized(const SeedSlider(defaultValues: [23], step: 10)),
        );
        expect(_thumb(tester, '23').value, '23');
        expect(tester.widget<Slider>(find.byType(Slider)).value, 23);
        final changes = <List<double>>[];
        await tester.pumpWidget(
          seedAppSized(
            SeedSlider(
              min: -9.75,
              max: 10.25,
              step: 0.5,
              values: const [-9.75],
              onValuesChange: changes.add,
            ),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
        expect(changes.single, [-4.7]);
      },
    );

    testWidgets('supports the official keyboard keys', (tester) async {
      final log = await commits(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      expect(log.last, 60);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      expect(log.last, 50);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(log.last, 60);
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      expect(log.last, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      expect(log.last, 100);
    });

    testWidgets('jumpMultiplier changes the page step', (tester) async {
      final log = await commits(tester, jumpMultiplier: 5);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      expect(log.last, 55);
    });

    testWidgets('slider default step supports keyboard decrement', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedApp(const SeedSlider(min: 0, max: 10, defaultValue: 5)),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(tester.widget<Slider>(find.byType(Slider)).value, 4);
    });

    for (final range in [false, true]) {
      testWidgets('RTL arrow direction and Shift step (range=$range)', (
        tester,
      ) async {
        final commits = <List<double>>[];
        for (final (key, direction) in [
          (LogicalKeyboardKey.arrowUp, -1),
          (LogicalKeyboardKey.arrowRight, -1),
          (LogicalKeyboardKey.arrowDown, 1),
          (LogicalKeyboardKey.arrowLeft, 1),
        ]) {
          for (final shift in [false, true]) {
            await tester.pumpWidget(
              seedAppSized(
                Directionality(
                  textDirection: TextDirection.rtl,
                  child: SeedSlider(
                    key: UniqueKey(),
                    defaultValues: range ? const [50, 80] : const [50],
                    onValuesCommit: commits.add,
                  ),
                ),
              ),
            );
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pump();
            if (shift) {
              await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
            }
            await tester.sendKeyEvent(key);
            if (shift) {
              await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
            }
            await tester.pump();
            final expected = 50 + direction * (shift ? 10 : 1);
            expect(commits.last, range ? [expected, 80] : [expected]);
          }
        }
        expect(commits, hasLength(8));
      });

      for (final legacy in [false, true]) {
        testWidgets(
          'boundary keys commit changed values only (range=$range legacy=$legacy)',
          (tester) async {
            final commits = <List<double>>[];
            final changes = <List<double>>[];
            await tester.pumpWidget(
              seedAppSized(
                range
                    ? SeedSlider.range(
                        defaultValues: const RangeValues(0, 80),
                        onValuesChange: changes.add,
                        onValuesCommit: legacy ? null : commits.add,
                        onChangeEnd: legacy
                            ? (v) => commits.add([v.start, v.end])
                            : null,
                      )
                    : SeedSlider(
                        defaultValues: const [0],
                        onValuesChange: changes.add,
                        onValuesCommit: legacy ? null : commits.add,
                        onChangeEnd: legacy ? (v) => commits.add([v]) : null,
                      ),
              ),
            );
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pump();
            await tester.sendKeyEvent(LogicalKeyboardKey.home);
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
            await tester.pump();
            expect(changes, isEmpty);
            expect(commits, isEmpty);
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
            await tester.pump();
            await tester.sendKeyEvent(LogicalKeyboardKey.home);
            await tester.pump();
            expect(
              changes,
              range
                  ? [
                      [1, 80],
                      [0, 80],
                    ]
                  : [
                      [1],
                      [0],
                    ],
            );
            expect(commits, changes);
          },
        );
      }
    }
  });

  group('Pointer interactions and commits', () {
    for (final active in [false, true]) {
      testWidgets(
        'shrinking a controlled list cancels the range press (active=$active)',
        (tester) async {
          final values = <double>[20, 80];
          final changes = <List<double>>[], commits = <List<double>>[];
          Widget host() => seedAppSized(
            SeedSlider(
              values: values,
              onValuesChange: changes.add,
              onValuesCommit: commits.add,
            ),
          );
          await tester.pumpWidget(host());
          final range = find.byType(RangeSlider);
          final touch = await tester.startGesture(
            _at(tester, range, active ? 80 : 65),
          );
          if (active) {
            await touch.moveTo(_at(tester, range, 90));
            expect(changes.single, [20, 90]);
          }
          values.removeLast();
          await tester.pumpWidget(host());
          await tester.pump(const Duration(milliseconds: 200));
          final single = find.byType(Slider);
          await touch.moveTo(_at(tester, single, 50));
          await touch.up();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(changes, hasLength(active ? 1 : 0));
          expect(commits, isEmpty);
          await tester.tapAt(_at(tester, single, 70));
          await tester.pumpAndSettle();
          expect(commits.single, [70]);
        },
      );
    }

    testWidgets(
      'small horizontal movement starts immediately outside a scrollable',
      (tester) async {
        final changes = <List<double>>[];
        await tester.pumpWidget(
          seedAppSized(
            SeedSlider(defaultValues: const [20], onValuesChange: changes.add),
          ),
        );
        final touch = await tester.startGesture(
          tester.getCenter(find.byType(Slider)),
        );
        await touch.moveBy(const Offset(3, 0));
        expect(changes.single, [51]);
        await touch.up();
        await tester.pumpAndSettle();
      },
    );

    Future<(ScrollController, List<List<double>>, List<List<double>>)>
    pumpScrollableSlider(WidgetTester tester) async {
      final changes = <List<double>>[], commits = <List<double>>[];
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        seedAppSized(
          ListView(
            controller: scroll,
            children: [
              SeedSlider(
                defaultValues: const [20],
                onValuesChange: changes.add,
                onValuesCommit: commits.add,
              ),
              const SizedBox(height: 1500),
            ],
          ),
        ),
      );
      return (scroll, changes, commits);
    }

    for (final held in [false, true]) {
      testWidgets(
        'vertical scroll after horizontal jitter stops track input (held=$held)',
        (tester) async {
          final (scroll, changes, commits) = await pumpScrollableSlider(tester);
          final touch = await tester.startGesture(
            tester.getCenter(find.byType(Slider)),
          );
          await touch.moveBy(const Offset(2, 0));
          expect(changes, isEmpty);
          if (held) {
            await tester.pump(const Duration(milliseconds: 160));
            expect(changes.single, [50]);
          }
          await touch.moveBy(const Offset(0, -30));
          await touch.moveBy(const Offset(35, -60));
          await tester.pump(const Duration(milliseconds: 200));
          await touch.up();
          await tester.pumpAndSettle();
          expect(scroll.offset, greaterThan(0));
          expect(
            changes,
            held
                ? [
                    [50],
                  ]
                : isEmpty,
          );
          expect(commits, changes);
        },
      );
    }

    testWidgets('vertical scrolling over the track makes no proposal', (
      tester,
    ) async {
      final (scroll, changes, commits) = await pumpScrollableSlider(tester);
      await tester.dragFrom(
        tester.getCenter(find.byType(Slider)),
        const Offset(0, -90),
      );
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(0));
      expect(changes, isEmpty);
      expect(commits, isEmpty);
    });

    testWidgets('minimum gap constrains the accessibility preview and action', (
      tester,
    ) async {
      final changes = <List<double>>[], commits = <List<double>>[];
      await tester.pumpWidget(
        seedAppSized(
          SeedSlider(
            defaultValues: const [50, 80],
            step: 5,
            minStepsBetweenThumbs: 6,
            onValuesChange: changes.add,
            onValuesCommit: commits.add,
          ),
        ),
      );
      final thumb = _thumb(tester, '50');
      expect(thumb.getSemanticsData().increasedValue, '50');
      expect(thumb.getSemanticsData().decreasedValue, '45');
      _owner(tester).performAction(thumb.id, SemanticsAction.increase);
      await tester.pump();
      expect(changes, isEmpty);
      expect(commits, isEmpty);
      _owner(tester).performAction(thumb.id, SemanticsAction.decrease);
      await tester.pump();
      expect(changes.single, [45, 80]);
      expect(commits, changes);
    });

    for (final rtl in [false, true]) {
      testWidgets(
        'drag rejects short gaps and keeps the crossed thumb (rtl=$rtl)',
        (tester) async {
          final changes = <List<double>>[], commits = <List<double>>[];
          await tester.pumpWidget(
            seedAppSized(
              Directionality(
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                child: SeedSlider(
                  defaultValues: const [20, 80],
                  step: 5,
                  minStepsBetweenThumbs: 2,
                  onValuesChange: changes.add,
                  onValuesCommit: commits.add,
                ),
              ),
            ),
          );
          Offset at(double v) =>
              _at(tester, find.byType(RangeSlider), rtl ? 100 - v : v);
          final drag = await tester.startGesture(at(20));
          await drag.moveTo(at(75));
          await tester.pump();
          expect(changes, isEmpty);
          await drag.moveTo(at(90));
          await tester.pump();
          await drag.moveTo(at(95));
          await tester.pump();
          expect(changes, [
            [80, 90],
            [80, 95],
          ]);
          expect(commits, isEmpty);
          await drag.up();
          await tester.pumpAndSettle();
          expect(commits, [changes.last]);
        },
      );
    }

    testWidgets('marker press honors delay, click, drag and cancellation', (
      tester,
    ) async {
      final changes = <List<double>>[], commits = <List<double>>[];
      await tester.pumpWidget(
        seedAppSized(
          SeedSlider(
            defaultValues: const [20],
            markers: const [SeedSliderMarker(50, 'middle')],
            dragStartDelayInMilliseconds: 300,
            onValuesChange: changes.add,
            onValuesCommit: commits.add,
          ),
        ),
      );
      final center = tester.getCenter(find.text('middle'));
      final press = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 299));
      expect(changes, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(changes.single, [50]);
      expect(commits, isEmpty);
      await press.moveTo(_at(tester, find.byType(Slider), 80));
      await press.up();
      await tester.pumpAndSettle();
      expect(commits.single, [80]);
      final cancel = await tester.startGesture(center);
      await cancel.cancel();
      await tester.pump(const Duration(milliseconds: 350));
      expect(changes, [
        [50],
        [80],
      ]);
      await tester.tapAt(center);
      await tester.pumpAndSettle();
      expect(commits, [
        [80],
        [50],
      ]);
    });

    for (final range in [false, true]) {
      final slider = find.byType(range ? RangeSlider : Slider);

      testWidgets('changed drag commits once after returning (range=$range)', (
        tester,
      ) async {
        final changes = <List<double>>[];
        final commits = <List<double>>[];
        await tester.pumpWidget(
          seedAppSized(
            SeedSlider(
              defaultValues: range ? const [50, 95] : const [50],
              onValuesChange: changes.add,
              onValuesCommit: commits.add,
            ),
            width: 420,
          ),
        );
        final origin = _at(tester, slider, 50);
        final gesture = await tester.startGesture(origin);
        await gesture.moveBy(const Offset(25, 0));
        await tester.pump();
        await gesture.moveBy(const Offset(55, 0));
        await tester.pump();
        expect(changes.last.first, greaterThan(50));
        await gesture.moveTo(origin);
        await tester.pump();
        expect(changes.last, range ? [50, 95] : [50]);
        expect(commits, isEmpty);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(commits, [changes.last]);
        await tester.tapAt(origin);
        await tester.pumpAndSettle();
        expect(commits, hasLength(1));
      });

      for (final cancel in [false, true]) {
        for (final started in [false, true]) {
          testWidgets(
            'first touch survives second release (range=$range cancel=$cancel started=$started)',
            (tester) async {
              final changes = <List<double>>[];
              final commits = <List<double>>[];
              await tester.pumpWidget(
                seedAppSized(
                  SeedSlider(
                    defaultValues: range ? const [10, 100] : const [10],
                    allowedValues: const [0, 10, 30, 60, 100],
                    onValuesChange: changes.add,
                    onValuesCommit: commits.add,
                  ),
                  width: 420,
                ),
              );
              final first = await tester.startGesture(_at(tester, slider, 10));
              if (started) {
                await first.moveTo(_at(tester, slider, 20));
                await tester.pump();
              }
              final second = await tester.startGesture(_at(tester, slider, 40));
              if (cancel) {
                await second.cancel();
              } else {
                await second.up();
              }
              await tester.pump();
              expect(commits, isEmpty);
              await first.moveTo(_at(tester, slider, range ? 60 : 100));
              await tester.pump();
              expect(changes.last, range ? [60, 100] : [100]);
              expect(commits, isEmpty);
              await first.up();
              await tester.pumpAndSettle();
              expect(commits, [changes.last]);
            },
          );
        }

        for (final readOnly in [false, true]) {
          testWidgets(
            'lock during drag cleans up (range=$range readOnly=$readOnly cancel=$cancel)',
            (tester) async {
              final locked = ValueNotifier(false);
              addTearDown(locked.dispose);
              final changes = <List<double>>[];
              final commits = <List<double>>[];
              await tester.pumpWidget(
                seedAppSized(
                  ValueListenableBuilder<bool>(
                    valueListenable: locked,
                    builder: (_, isLocked, _) => SeedSlider(
                      defaultValues: range ? const [20, 80] : const [20],
                      enabled: !isLocked || readOnly,
                      readOnly: isLocked && readOnly,
                      valueIndicatorTrigger: SeedValueIndicatorTrigger.active,
                      onValuesChange: changes.add,
                      onValuesCommit: commits.add,
                    ),
                  ),
                  width: 420,
                ),
              );
              final gesture = await tester.startGesture(
                _at(tester, slider, 20),
              );
              await gesture.moveTo(_at(tester, slider, 34));
              await tester.pumpAndSettle();
              expect(changes.last, range ? [34, 80] : [34]);
              expect(find.text('34'), findsOneWidget);
              locked.value = true;
              await tester.pump();
              await gesture.moveTo(_at(tester, slider, 50));
              await tester.pump();
              expect(changes.last, range ? [34, 80] : [34]);
              expect(commits, isEmpty);
              if (cancel) {
                await gesture.cancel();
              } else {
                await gesture.up();
              }
              await tester.pump();
              locked.value = false;
              await tester.pumpAndSettle();
              expect(find.text('34'), findsNothing);
              expect(commits, [changes.last]);
              final next = await tester.startGesture(_at(tester, slider, 34));
              await next.moveTo(_at(tester, slider, 50));
              await tester.pump();
              await next.up();
              await tester.pumpAndSettle();
              expect(
                commits,
                range
                    ? [
                        [34, 80],
                        [50, 80],
                      ]
                    : [
                        [34],
                        [50],
                      ],
              );
            },
          );
        }
      }
    }

    for (final label in [false, true]) {
      testWidgets('form error preserves a drag (label=$label)', (tester) async {
        final changes = <List<double>>[];
        final commits = <List<double>>[];
        final slider = find.byType(Slider);
        await tester.pumpWidget(
          seedAppSized(
            Form(
              child: SeedFormField<List<double>>(
                initialValue: const [20],
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (values) => values!.first > 40 ? 'Over limit' : null,
                builder: (field) => SeedSlider(
                  values: field.value,
                  fieldLabel: label ? 'Level' : null,
                  invalid: field.hasError,
                  errorMessage: field.errorText,
                  onValuesChange: (values) {
                    changes.add(values);
                    field.didChange(values);
                  },
                  onValuesCommit: commits.add,
                ),
              ),
            ),
            width: 420,
          ),
        );
        final gesture = await tester.startGesture(_at(tester, slider, 20));
        await gesture.moveTo(_at(tester, slider, 55));
        await tester.pump();
        expect(find.text('Over limit'), findsOneWidget);
        expect(changes.last, [55]);
        await gesture.moveTo(_at(tester, slider, 80));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
        expect(changes.last, [80]);
        expect(commits, [
          [80],
        ]);
      });
    }
  });

  group('Accessibility values and commits', () {
    testWidgets(
      'slider explicit step and range accessibility use matching increments',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(
          seedApp(const SeedSlider(min: 0, max: 10, defaultValue: 4, step: 2)),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(tester.widget<Slider>(find.byType(Slider)).value, 6);
        final node = tester.getSemantics(find.byType(Slider));
        tester.binding.performSemanticsAction(
          SemanticsActionEvent(
            nodeId: actionNode(node, SemanticsAction.decrease)!.id,
            viewId: tester.view.viewId,
            type: SemanticsAction.decrease,
          ),
        );
        await tester.pump();
        expect(tester.widget<Slider>(find.byType(Slider)).value, 4);
        await tester.pumpWidget(
          seedApp(
            const SeedSlider.range(
              min: 0,
              max: 10,
              defaultValues: RangeValues(3, 7),
            ),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        expect(
          tester.widget<RangeSlider>(find.byType(RangeSlider)).values,
          const RangeValues(2, 7),
        );
        semantics.dispose();
      },
    );

    for (final (range, indexed, allowed) in [
      (false, false, false),
      (false, false, true),
      (true, false, false),
      (true, false, true),
      (true, true, true),
    ]) {
      testWidgets(
        'semantics predicts its proposal (range=$range indexed=$indexed allowed=$allowed)',
        (tester) async {
          final changes = <List<double>>[];
          final commits = <List<double>>[];
          String format(double value) =>
              indexed ? '0: ${value.toInt()}' : '${value.toInt()}';
          await tester.pumpWidget(
            seedAppSized(
              SeedSlider(
                defaultValues: range ? const [10, 100] : const [10],
                allowedValues: allowed ? const [0, 10, 40, 100] : null,
                semanticsValueFormatter: indexed
                    ? (value, index) => '$index: ${value.toInt()}'
                    : null,
                onValuesChange: changes.add,
                onValuesCommit: commits.add,
              ),
            ),
          );
          final start = _thumb(tester, format(10));
          final next = allowed ? 40.0 : 11.0;
          expect(start.getSemanticsData().increasedValue, format(next));
          expect(
            start.getSemanticsData().decreasedValue,
            format(allowed ? 0 : 9),
          );
          _owner(tester).performAction(start.id, SemanticsAction.increase);
          await tester.pump();
          final changed = _thumb(tester, format(next));
          expect(changed.getSemanticsData().decreasedValue, format(10));
          _owner(tester).performAction(changed.id, SemanticsAction.decrease);
          await tester.pumpAndSettle();
          expect(_thumb(tester, format(10)).value, format(10));
          expect(
            changes,
            range
                ? [
                    [next, 100],
                    [10, 100],
                  ]
                : [
                    [next],
                    [10],
                  ],
          );
          expect(commits, changes);
        },
      );
    }

    for (final field in [false, true]) {
      testWidgets('common name stays separate from its value (field=$field)', (
        tester,
      ) async {
        await tester.pumpWidget(
          seedAppSized(
            SeedSlider(
              defaultValues: const [25],
              fieldLabel: field ? 'Price' : null,
              semanticsLabel: field ? null : 'Price',
            ),
          ),
        );
        final thumb = _thumb(tester, '25');
        final original = thumb.label;
        _owner(tester).performAction(thumb.id, SemanticsAction.increase);
        await tester.pump();
        expect(original, 'Price');
        expect(_thumb(tester, '26').label, 'Price');
      });
    }
  });

  group('Allowed values', () {
    if (!kIsWeb) setUpAll(loadSeedTestFonts);

    testWidgets('Slider arrow keys step through allowed values', (
      tester,
    ) async {
      final changes = <List<double>>[];
      final commits = <List<double>>[];
      await tester.pumpWidget(
        fontApp(
          SizedBox(
            width: 300,
            child: SeedSlider(
              defaultValues: const [50],
              allowedValues: const [0, 50, 100],
              onValuesChange: changes.add,
              onValuesCommit: commits.add,
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(changes, [
        [100.0],
      ]);
      expect(commits, [
        [100.0],
      ]);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(changes.last, [50.0]);
      expect(commits.last, [50.0]);
    });

    testWidgets('Slider pointer tap on allowed values snaps to the nearest', (
      tester,
    ) async {
      final changes = <List<double>>[];
      await tester.pumpWidget(
        fontApp(
          SizedBox(
            width: 300,
            child: SeedSlider(
              defaultValues: const [0],
              allowedValues: const [0, 10, 100],
              onValuesChange: changes.add,
            ),
          ),
        ),
      );
      final rect = tester.getRect(find.byType(SeedSlider));
      await tester.tapAt(Offset(rect.right - 30, rect.center.dy));
      await tester.pump();
      expect(changes, [
        [100.0],
      ]);
    });

    testWidgets('Slider keeps the step precision in values', (tester) async {
      final changes = <List<double>>[];
      await tester.pumpWidget(
        fontApp(
          SizedBox(
            width: 300,
            child: SeedSlider(
              min: 0,
              max: 1,
              step: 0.1,
              defaultValues: const [0.2],
              onValuesChange: changes.add,
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(changes, [
        [0.3],
      ]);
    });
  });

  group('Range thumb gap', () {
    testWidgets('range slider step and minimum thumb gap constrain commits', (
      tester,
    ) async {
      RangeValues? value, committed;
      await tester.pumpWidget(
        koreanApp(
          SeedSlider.range(
            defaultValues: const RangeValues(20, 60),
            step: 10,
            minStepsBetweenThumbs: 2,
            onChanged: (next) => value = next,
            onChangeEnd: (next) => committed = next,
          ),
        ),
      );
      final slider = tester.widget<RangeSlider>(find.byType(RangeSlider));
      slider.onChanged!(const RangeValues(55, 60));
      expect(value, isNull);
      expect(committed, isNull);
      slider.onChanged!(const RangeValues(40, 60));
      await tester.pump();
      expect(value, const RangeValues(40, 60));
      expect(committed, value);
    });

    testWidgets('allowed values ignore the thumb gap like React', (
      tester,
    ) async {
      final changes = <List<double>>[];
      await tester.pumpWidget(
        fontApp(
          SizedBox(
            width: 300,
            child: SeedSlider.range(
              defaultValues: const RangeValues(0, 50),
              step: 10,
              allowedValues: const [0, 45, 50],
              minStepsBetweenThumbs: 1,
              jumpMultiplier: 1,
              onValuesChange: changes.add,
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
      await tester.pump();
      expect(changes, [
        [45.0, 50.0],
      ]);

      final slider = tester.widget<RangeSlider>(find.byType(RangeSlider));
      slider.onChanged!(const RangeValues(50, 50));
      await tester.pump();
      expect(changes.last, [50.0, 50.0]);
    });
  });

  group('Step and allowed-value edge cases', () {
    Widget host(Widget child) => MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      home: Scaffold(
        body: Center(child: SizedBox(width: 300, child: child)),
      ),
    );

    testWidgets('allowed values advance from the closest value by keyboard', (
      tester,
    ) async {
      final changes = <List<double>>[];
      await tester.pumpWidget(
        host(
          SeedSlider(
            values: const [6],
            allowedValues: const [0, 10, 100],
            onValuesChange: changes.add,
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(changes, [
        [100.0],
      ]);
    });

    testWidgets('slider reports decimal value without rounding to one place', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(SeedSlider(values: [0.25], min: 0, max: 1, step: 0.01)),
      );
      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.semanticFormatterCallback!(0.25), '0.25');
    });

    testWidgets('empty allowed values keep normal step keyboard behavior', (
      tester,
    ) async {
      final changes = <List<double>>[];
      await tester.pumpWidget(
        host(
          SeedSlider(
            defaultValues: const [4],
            min: 0,
            max: 10,
            step: 2,
            allowedValues: const [],
            onValuesChange: changes.add,
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(changes, [
        [6.0],
      ]);
    });

    testWidgets('nonintegral step range advances by keyboard and semantics', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final changes = <List<double>>[];
      await tester.pumpWidget(
        host(
          SeedSlider(
            defaultValues: const [0],
            min: 0,
            max: 90,
            step: 20,
            onValuesChange: changes.add,
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(changes.last, [20.0]);
      final node = tester.getSemantics(find.byType(Slider));
      SemanticsNode? adjustable;
      node.visitChildren((child) {
        if (child.getSemanticsData().hasAction(SemanticsAction.increase)) {
          adjustable = child;
        }
        return true;
      });
      expect(adjustable, isNotNull);
      tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
        adjustable!.id,
        SemanticsAction.increase,
      );
      await tester.pump();
      expect(changes.last, [40.0]);
      semantics.dispose();
    });

    testWidgets('range pointer preserves the unchanged off-grid thumb', (
      tester,
    ) async {
      final changes = <List<double>>[];
      await tester.pumpWidget(
        host(
          SeedSlider(
            values: const [6, 100],
            allowedValues: const [0, 10, 100],
            onValuesChange: changes.add,
          ),
        ),
      );
      final rect = tester.getRect(find.byType(RangeSlider));
      final gesture = await tester.startGesture(
        Offset(rect.right - 10, rect.center.dy),
      );
      await gesture.moveTo(Offset(rect.left + 38, rect.center.dy));
      await gesture.up();
      await tester.pump();
      expect(changes, isNotEmpty);
      expect(changes.last, [6.0, 10.0]);
    });

    testWidgets('range semantics preserves the unchanged off-grid thumb', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final changes = <List<double>>[];
      await tester.pumpWidget(
        host(
          SeedSlider(
            values: const [6, 100],
            allowedValues: const [0, 10, 100],
            onValuesChange: changes.add,
          ),
        ),
      );
      final node = tester.getSemantics(find.byType(RangeSlider));
      SemanticsNode? endThumb;
      void findEnd(SemanticsNode current) {
        if (current.getSemanticsData().value == '100') endThumb = current;
        current.visitChildren((child) {
          findEnd(child);
          return true;
        });
      }

      findEnd(node);
      expect(endThumb, isNotNull);
      tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
        endThumb!.id,
        SemanticsAction.decrease,
      );
      await tester.pump();
      expect(changes.last, [6.0, 10.0]);
      semantics.dispose();
    });
  });

  group('Numeric precision and range normalization', () {
    for (final (span, count) in [
      (32.0, 0x1fffffffffffff),
      // Recomputing this count from the step gives 1000000015.0000001.
      (100.0, 1000000015),
    ]) {
      testWidgets('explicit divisions preserve all $count intervals', (
        tester,
      ) async {
        await tester.pumpWidget(
          seedAppSized(
            SeedSlider(max: span, divisions: count, defaultValues: const [0]),
          ),
        );
        expect(tester.widget<Slider>(find.byType(Slider)).divisions, count);
      });
    }

    testWidgets(
      'native-sized steps, offsets and division counts preserve values',
      (tester) async {
        final slider = find.byType(Slider);
        for (final (widget, expected, divisions) in [
          (const SeedSlider(step: 1e-18), 50.0, null),
          (const SeedSlider(step: 1e-308), 50.0, null),
          (const SeedSlider(step: .1), 50.0, 1000),
          (const SeedSlider(step: 5, divisions: 4), 50.0, 20),
          (
            const SeedSlider(divisions: 4, allowedValues: [0, 50, 100]),
            50.0,
            null,
          ),
          (const SeedSlider(max: double.minPositive, divisions: 4), 0.0, null),
          (const SeedSlider(max: 1e20, defaultValues: [5e19]), 5e19, null),
          (
            const SeedSlider(min: 1e20, max: 2e20, defaultValues: [1.5e20]),
            1.5e20,
            null,
          ),
          if (!kIsWeb)
            (
              SeedSlider(
                min: -8,
                max: 24,
                divisions: int.parse('0x7fffffffffffffff'),
              ),
              8.0,
              null,
            ),
          (
            const SeedSlider(min: -8, max: 24, divisions: 0x20000000000000),
            8.0,
            null,
          ),
          // A step spanning 2^53 intervals exceeds Material's safe count.
          (
            const SeedSlider(min: -8, max: 24, step: 32 / 0x20000000000000),
            8.0,
            null,
          ),
        ]) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(seedAppSized(widget));
          expect(tester.takeException(), isNull);
          expect(tester.widget<Slider>(slider).value, expected);
          expect(tester.widget<Slider>(slider).divisions, divisions);
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          seedAppSized(const SeedSlider(max: 1e20, defaultValues: [5e19])),
        );
        expect(
          _thumb(tester, '50000000000000000000').value,
          '50000000000000000000',
        );
      },
    );

    testWidgets(
      'fine decimal step keeps its grid in the initial value and jump',
      (tester) async {
        const step = 0.0000012345678901234567;
        final commits = <List<double>>[];
        final finder = find.byType(Slider);
        await tester.pumpWidget(seedAppNarrow(const SeedSlider(step: step)));
        expect(tester.widget<Slider>(finder).value, closeTo(50, step / 2));
        await tester.pumpWidget(
          seedAppNarrow(
            SeedSlider(
              key: UniqueKey(),
              max: 0.00001,
              step: step,
              jumpMultiplier: 2,
              onValuesCommit: commits.add,
            ),
          ),
        );

        expect(tester.widget<Slider>(finder).value, closeTo(4 * step, 1e-21));
        await tester.sendKeyEvent(
          LogicalKeyboardKey.tab,
          physicalKey: PhysicalKeyboardKey.tab,
        );
        await tester.sendKeyEvent(
          LogicalKeyboardKey.pageUp,
          physicalKey: PhysicalKeyboardKey.pageUp,
        );
        await tester.pump();
        expect(commits.single.single, closeTo(6 * step, 1e-21));
      },
    );

    testWidgets(
      'scientific steps and large finite step indices preserve values',
      (tester) async {
        for (final (step, max, initial, expected) in [
          (1e-8, 1e-6, 1.7e-8, 2e-8),
          (1e-22, 1e-20, 2.7e-22, 3e-22),
          (1e-22, 100.0, 50.25, 50.25),
        ]) {
          await tester.pumpWidget(
            seedAppNarrow(
              SeedSlider(
                key: UniqueKey(),
                max: max,
                step: step,
                defaultValues: [initial],
              ),
            ),
          );
          final slider = tester.widget<Slider>(find.byType(Slider));
          expect(slider.value, initial);
          // Explicit defaults stay off-grid until a user adjustment.
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.pump();
          expect(
            tester.widget<Slider>(find.byType(Slider)).value,
            closeTo(expected + step, expected * 1e-15),
          );
        }
        expect(tester.widget<Slider>(find.byType(Slider)).divisions, isNull);
      },
    );

    testWidgets('overflowing step indices allow controlled pointer proposals', (
      tester,
    ) async {
      final changes = <List<double>>[];
      final commits = <List<double>>[];
      await tester.pumpWidget(
        seedAppNarrow(
          SeedSlider(
            values: const [1],
            step: 1e-310,
            onValuesChange: changes.add,
            onValuesCommit: commits.add,
          ),
        ),
      );
      final finder = find.byType(Slider);
      expect(tester.widget<Slider>(finder).divisions, isNull);
      expect(tester.widget<Slider>(finder).value, 1);
      await tester.tapAt(tester.getCenter(finder));
      await tester.pump();
      expect(changes.last.single, closeTo(50, 1e-9));
      expect(commits.single, changes.last);
      expect(tester.widget<Slider>(finder).value, 1);
    });

    testWidgets(
      'subnormal steps preserve a usable midpoint and keyboard increment',
      (tester) async {
        const step = 1e-310;
        final changes = <List<double>>[];
        await tester.pumpWidget(seedAppNarrow(const SeedSlider(step: step)));
        final finder = find.byType(Slider);
        expect(tester.widget<Slider>(finder).value, 50);
        await tester.pumpWidget(
          seedAppNarrow(
            SeedSlider(
              key: UniqueKey(),
              // Exercise the scalar seed accepted by the 2.2.0 constructor.
              // ignore: deprecated_member_use
              defaultValue: 0,
              step: step,
              onValuesChange: changes.add,
            ),
          ),
        );
        await tester.sendKeyEvent(
          LogicalKeyboardKey.tab,
          physicalKey: PhysicalKeyboardKey.tab,
        );
        await tester.sendKeyEvent(
          LogicalKeyboardKey.arrowRight,
          physicalKey: PhysicalKeyboardKey.arrowRight,
        );
        await tester.pump();
        expect(changes.single, [step]);
        expect(tester.widget<Slider>(finder).value, step);
      },
    );

    testWidgets(
      'range inputs and legacy adapters display ascending endpoints',
      (tester) async {
        final input = [80.0, 20.0];
        final changes = <List<double>>[];
        final finder = find.byType(RangeSlider);
        for (final slider in [
          SeedSlider(values: input, onValuesChange: changes.add),
          SeedSlider(defaultValues: const [80, 20]),
          const SeedSlider.range(values: RangeValues(80, 20)),
          const SeedRangeSlider(defaultValues: RangeValues(80, 20)),
        ]) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(seedAppNarrow(slider));
          expect(
            tester.widget<RangeSlider>(finder).values,
            const RangeValues(20, 80),
          );
        }

        await tester.pumpWidget(
          seedAppNarrow(SeedSlider(values: input, onValuesChange: changes.add)),
        );
        final rect = tester.getRect(finder);
        final gesture = await tester.startGesture(
          Offset(rect.left + 66, rect.center.dy),
        );
        await gesture.moveBy(const Offset(28, 0));
        await gesture.up();
        await tester.pump();
        expect(changes.last.first, allOf(greaterThan(20), lessThan(80)));
        expect(changes.last.last, 80);
        expect(
          tester.widget<RangeSlider>(finder).values,
          const RangeValues(20, 80),
        );
        expect(input, [80, 20]);
      },
    );

    testWidgets('overflowing range step indices still permit a thumb drag', (
      tester,
    ) async {
      final changes = <List<double>>[];
      final commits = <List<double>>[];
      await tester.pumpWidget(
        seedAppNarrow(
          SeedSlider(
            defaultValues: const [20, 80],
            step: 1e-310,
            onValuesChange: changes.add,
            onValuesCommit: commits.add,
          ),
        ),
      );
      final finder = find.byType(RangeSlider);
      expect(tester.widget<RangeSlider>(finder).divisions, isNull);
      final rect = tester.getRect(finder);
      final gesture = await tester.startGesture(
        Offset(rect.left + 66, rect.center.dy),
      );
      await gesture.moveBy(const Offset(28, 0));
      await gesture.up();
      await tester.pump();
      expect(changes.last.first, allOf(greaterThan(20), lessThan(80)));
      expect(changes.last.last, 80);
      expect(commits.single, changes.last);
      expect(
        tester.widget<RangeSlider>(finder).values,
        RangeValues(changes.last.first, 80),
      );
    });

    testWidgets(
      'empty defaults use the same snapped midpoint as omitted defaults',
      (tester) async {
        final finder = find.byType(Slider);
        await tester.pumpWidget(
          seedAppNarrow(const SeedSlider(min: 10, max: 90, step: 30)),
        );
        final midpoint = tester.widget<Slider>(finder).value;
        await tester.pumpWidget(
          seedAppNarrow(
            SeedSlider(
              key: UniqueKey(),
              defaultValues: const [],
              min: 10,
              max: 90,
              step: 30,
            ),
          ),
        );
        expect(midpoint, 40);
        expect(tester.widget<Slider>(finder).value, midpoint);
        await tester.sendKeyEvent(
          LogicalKeyboardKey.tab,
          physicalKey: PhysicalKeyboardKey.tab,
        );
        await tester.sendKeyEvent(
          LogicalKeyboardKey.arrowRight,
          physicalKey: PhysicalKeyboardKey.arrowRight,
        );
        await tester.pump();
        expect(tester.widget<Slider>(finder).value, 70);
      },
    );

    testWidgets(
      'empty controlled values keep the current midpoint across updates',
      (tester) async {
        final changes = <List<double>>[];
        Future<void> pump(List<double> values, {double step = 1}) =>
            tester.pumpWidget(
              seedAppNarrow(
                SeedSlider(
                  values: values,
                  defaultValues: const [20, 80],
                  step: step,
                  onValuesChange: changes.add,
                ),
              ),
            );

        await pump(const [80, 20]);
        expect(
          tester.widget<RangeSlider>(find.byType(RangeSlider)).values,
          const RangeValues(20, 80),
        );
        await pump(const []);
        final finder = find.byType(Slider);
        expect(tester.widget<Slider>(finder).value, 50);
        await pump(const [], step: 30);
        expect(tester.widget<Slider>(finder).value, 60);
        await tester.sendKeyEvent(
          LogicalKeyboardKey.tab,
          physicalKey: PhysicalKeyboardKey.tab,
        );
        await tester.sendKeyEvent(
          LogicalKeyboardKey.arrowLeft,
          physicalKey: PhysicalKeyboardKey.arrowLeft,
        );
        await tester.pump();
        expect(changes.single, [30]);
        expect(tester.widget<Slider>(finder).value, 60);
      },
    );
  });
}

SemanticsOwner _owner(WidgetTester tester) =>
    tester.binding.renderViews.single.owner!.semanticsOwner!;

SemanticsNode _thumb(WidgetTester tester, String value) {
  final matches = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    if (node.flagsCollection.isSlider && node.value == value) matches.add(node);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(_owner(tester).rootSemanticsNode!);
  return matches.single;
}

Offset _at(WidgetTester tester, Finder finder, double value) {
  final rect = tester.getRect(finder);
  return Offset(rect.left + rect.width * value / 100, rect.center.dy);
}

SemanticsNode? actionNode(SemanticsNode node, SemanticsAction action) {
  if (node.getSemanticsData().hasAction(action)) return node;
  SemanticsNode? found;
  node.visitChildren((child) {
    found = actionNode(child, action);
    return found == null;
  });
  return found;
}
