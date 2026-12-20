import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

void main() {
  testWidgets('Tab skips the decorative checkbox icon', (tester) async {
    final checkbox = FocusNode();
    final next = FocusNode();
    addTearDown(checkbox.dispose);
    addTearDown(next.dispose);
    await tester.pumpWidget(
      seedAppCentered(
        Column(
          children: [
            SeedCheckbox(
              semanticsLabel: 'Terms',
              focusNode: checkbox,
              uncheckedIcon: const Focus(child: Icon(Icons.add)),
            ),
            // The 44px hit target extends beyond the standalone mark.
            const SizedBox(height: 16),
            SeedButton(label: 'Next', focusNode: next, onPressed: () {}),
          ],
        ),
      ),
    );
    checkbox.requestFocus();
    await tester.pump();
    expect(checkbox.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(next.hasPrimaryFocus, isTrue);
    expect(
      Focus.of(tester.element(find.byIcon(Icons.add))).canRequestFocus,
      isFalse,
    );
  });

  testWidgets('checkbox icons follow state and mixed takes priority', (
    tester,
  ) async {
    Widget host({bool mixed = false}) => seedAppCentered(
      SeedCheckbox(
        semanticsLabel: 'Terms',
        enabled: !mixed,
        indeterminate: mixed,
        uncheckedIcon: const Icon(Icons.add, semanticLabel: 'Decoration'),
        checkedIcon: const Icon(Icons.star),
        indeterminateIcon: const Icon(Icons.remove),
      ),
    );
    await tester.pumpWidget(host());
    expect(find.bySemanticsLabel('Terms'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Decoration')), findsNothing);
    expect(tester.getSize(find.byIcon(Icons.add)), const Size.square(12));
    await tester.tapAt(tester.getCenter(find.byIcon(Icons.add)));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.add), findsNothing);
    expect(find.byIcon(Icons.star), findsOneWidget);
    await tester.pumpWidget(host(mixed: true));
    await tester.pumpAndSettle();
    final mixed = find.byIcon(Icons.remove);
    expect(find.byIcon(Icons.star), findsNothing);
    expect(tester.getSize(mixed), const Size.square(12));
    final context = tester.element(mixed);
    expect(IconTheme.of(context).color, context.seedColor.fg.disabled);
    expect(tester.getSize(find.byType(SeedCheckmark)), const Size.square(20));
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.star), findsOneWidget);
  });

  testWidgets('ghost marks retain the default check for omitted slots', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppCentered(
        const SeedCheckmark(
          value: false,
          variant: SeedCheckboxVariant.ghost,
          size: SeedCheckboxSize.large,
          checkedIcon: Icon(Icons.star),
        ),
      ),
    );
    expect(tester.widget<Icon>(find.byIcon(Icons.check_rounded)).size, 18);
    expect(find.byIcon(Icons.star), findsNothing);
  });

  testWidgets('bare group rows keep their own hits near the gap', (
    tester,
  ) async {
    final calls = <int>[];
    await tester.pumpWidget(
      seedAppSized(
        SeedCheckboxGroup(
          children: [
            for (var i = 0; i < 2; i++)
              SeedCheckbox(onCheckedChange: (_) => calls.add(i)),
          ],
        ),
        width: 160,
      ),
    );
    final rows = find.byType(SeedCheckbox);
    final first = tester.getRect(rows.first);
    final second = tester.getRect(rows.last);
    expect(first.height, 32);
    expect(second.center.dy - first.center.dy, 36);
    await tester.tapAt(first.bottomCenter - const Offset(0, 1));
    await tester.pump();
    await tester.tapAt(second.topCenter + const Offset(0, 1));
    expect(calls, [0, 1]);
  });

  testWidgets('custom text inherits disabled style and ghost checks fade', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppCentered(
        const SeedCheckbox(enabled: false, customLabel: Text('Terms')),
      ),
    );
    final label = tester.element(find.text('Terms'));
    expect(DefaultTextStyle.of(label).style.color, label.seedColor.fg.disabled);
    await tester.pumpWidget(
      seedAppCentered(const SeedCheckbox(variant: SeedCheckboxVariant.ghost)),
    );
    Color? color() =>
        tester.widget<Icon>(find.byIcon(Icons.check_rounded)).color;
    final start = color();
    await tester.tap(find.byType(SeedCheckbox));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    final mid = color();
    await tester.pump(const Duration(milliseconds: 75));
    expect(mid, isNot(start));
    expect(mid, isNot(color()));
  });

  group('Keyboard activation', () {
    setUpAll(loadSeedTestFonts);
    testWidgets('Space toggles a checkbox and Enter does not', (tester) async {
      var value = false;
      await tester.pumpWidget(
        fontApp(
          StatefulBuilder(
            builder: (context, setState) => SeedCheckbox(
              label: 'Terms',
              value: value,
              onChanged: (next) => setState(() => value = next ?? false),
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(value, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(value, isTrue);
    });
  });

  group('tristate', () {
    testWidgets('tristate checkbox exposes mixed state', (tester) async {
      await tester.pumpWidget(
        koreanAppCentered(
          SeedCheckbox(
            value: null,
            tristate: true,
            label: '일부',
            onChanged: (_) {},
          ),
        ),
      );
      expect(
        tester.getSemantics(find.byType(SeedCheckbox)),
        matchesSemantics(
          label: '일부',
          hasCheckedState: true,
          isCheckStateMixed: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
    });
  });

  group('semantics and target', () {
    testWidgets('checkbox exposes checked state and has a minimum target', (
      tester,
    ) async {
      var changes = 0;
      await tester.pumpWidget(
        themedApp(
          Padding(
            padding: const EdgeInsets.all(24),
            child: SeedCheckbox(value: true, onChanged: (_) => changes++),
          ),
        ),
      );
      // The mark keeps its 20px width while its hit area extends to 44px.
      expect(tester.getSize(find.byType(SeedCheckbox)).shortestSide, 20);
      await tester.tapAt(
        tester.getCenter(find.byType(SeedCheckbox)) + const Offset(20, 0),
      );
      expect(changes, 1);
      expect(
        tester.getSemantics(
          find.descendant(
            of: find.byType(SeedCheckbox),
            matching: find.byType(SeedPressable),
          ),
        ),
        matchesSemantics(
          hasCheckedState: true,
          isChecked: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
    });
  });

  group('hover', () {
    testWidgets(
      'hover changes checkmark color without applying physical press scale',
      (tester) async {
        await tester.pumpWidget(
          koreanApp(
            Center(
              child: SeedCheckbox(
                value: false,
                onChanged: (_) {},
                label: 'Check',
              ),
            ),
          ),
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(0, 0));
        await mouse.moveTo(tester.getCenter(find.text('Check')));
        await tester.pumpAndSettle();
        expect(
          tester.widget<SeedCheckmark>(find.byType(SeedCheckmark)).pressed,
          isTrue,
        );
        expect(
          tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
          1,
        );
        await mouse.removePointer();
      },
    );
  });

  group('checkmark border', () {
    for (final dark in [false, true]) {
      testWidgets('square stroke depends on selection in dark=$dark', (
        tester,
      ) async {
        final marks = [
          for (final variant in SeedCheckboxVariant.values)
            for (final size in SeedCheckboxSize.values)
              for (final tone in SeedControlTone.values)
                for (final enabled in [false, true])
                  for (final pressed in [false, true])
                    for (final value in [false, true, null])
                      SeedCheckmark(
                        value: value,
                        variant: variant,
                        size: size,
                        tone: tone,
                        enabled: enabled,
                        pressed: pressed,
                      ),
        ];
        await tester.pumpWidget(scaledApp(Wrap(children: marks), dark: dark));

        final failures = <String>[];
        for (final mark in marks) {
          final surface = find
              .descendant(
                of: find.byWidget(mark),
                matching: find.byType(DecoratedBox),
              )
              .first;
          final decoration =
              tester.widget<DecoratedBox>(surface).decoration as BoxDecoration;
          final width = decoration.border?.top.width ?? 0;
          final expected =
              mark.variant == SeedCheckboxVariant.square && mark.value == false
              ? 1
              : 0;
          expect(tester.getSize(surface), Size.square(mark.size.markSize));
          if (width != expected) {
            failures.add(
              '${mark.variant.name}/${mark.size.name}/${mark.tone.name} '
              'enabled=${mark.enabled} pressed=${mark.pressed} '
              'value=${mark.value}: expected $expected, got $width',
            );
          }
        }
        expect(failures, isEmpty, reason: failures.join('\n'));
      });
    }
  });

  group('label alignment', () {
    for (final customLabel in <Widget>[
      const SizedBox(width: 160),
      const Spacer(),
      const _ExpandedLabel(),
    ]) {
      testWidgets(
        'accepts a custom label built with ${customLabel.runtimeType}',
        (tester) async {
          await tester.pumpWidget(
            seedAppSized(SeedCheckbox(customLabel: customLabel), width: 120),
          );

          expect(tester.takeException(), isNull);
          expect(tester.getSize(find.byWidget(customLabel)).width, 92);
        },
      );
    }

    const longLabel =
        '새로운 메시지가 도착할 때마다 푸시 알림을 받을 수 있습니다. 언제든지 변경할 수 있어요. '
        '이 문장은 두 줄 이상으로 줄바꿈되어야 합니다.';
    group('Checkbox / Radio: recipe align-items flex-start', () {
      testWidgets('a wrapped checkbox label keeps the mark on its first line', (
        tester,
      ) async {
        await tester.pumpWidget(
          koreanAppTopLeft(
            SeedCheckbox(value: false, onChanged: (_) {}, label: longLabel),
          ),
        );
        final label = tester.getRect(find.text(longLabel));
        final root = tester.getRect(find.byType(SeedCheckbox));
        final mark = tester.getRect(find.byType(SeedControlFocusRing).first);
        expect(label.height, greaterThan(40), reason: 'label must wrap');
        // (32 - 20) / 2 = 6px from the root top, not centered on the label.
        expect(mark.top - root.top, moreOrLessEquals(6, epsilon: 0.5));
        expect(mark.center.dy, lessThan(label.center.dy - 8));
      });

      testWidgets('a wrapped radio label keeps the mark on its first line', (
        tester,
      ) async {
        await tester.pumpWidget(
          koreanAppTopLeft(
            SeedRadioGroup<String>(
              value: 'a',
              child: const SeedRadio<String>(value: 'a', label: longLabel),
            ),
          ),
        );
        final label = tester.getRect(find.text(longLabel));
        final root = tester.getRect(find.byType(SeedRadio<String>));
        final mark = tester.getRect(find.byType(SeedControlFocusRing).first);
        expect(label.height, greaterThan(40));
        expect(mark.top - root.top, moreOrLessEquals(6, epsilon: 0.5));
      });

      testWidgets('a single-line label is still centered within 32px', (
        tester,
      ) async {
        await tester.pumpWidget(
          koreanAppTopLeft(
            SeedCheckbox(value: true, onChanged: (_) {}, label: '사과'),
          ),
        );
        final root = tester.getRect(find.byType(SeedCheckbox));
        final mark = tester.getRect(find.byType(SeedControlFocusRing).first);
        final label = tester.getRect(find.text('사과'));
        expect(root.height, 32);
        expect(mark.center.dy, moreOrLessEquals(root.center.dy, epsilon: 0.5));
        expect(label.center.dy, moreOrLessEquals(root.center.dy, epsilon: 1));
      });
    });
  });

  group('checkbox group', () {
    Widget host(Widget child, {double width = 320}) => MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      home: Scaffold(
        body: Center(
          child: SizedBox(width: width, child: child),
        ),
      ),
    );

    group('CheckboxGroup', () {
      const firstChild = ValueKey('first child');
      const secondChild = ValueKey('second child');
      const groupChildren = [
        SizedBox(key: firstChild, width: 40, height: 20),
        Expanded(child: SizedBox(key: secondChild, width: 60, height: 30)),
      ];

      testWidgets('supports IntrinsicWidth with a flex child', (tester) async {
        await tester.pumpWidget(
          seedAppCentered(
            const SizedBox(
              height: 100,
              child: IntrinsicWidth(
                child: SeedCheckboxGroup(children: groupChildren),
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        final first = tester.getRect(find.byKey(firstChild));
        final second = tester.getRect(find.byKey(secondChild));
        expect(first.size, const Size(60, 20));
        expect(second.size, const Size(60, 76));
        expect(second.top - first.bottom, 4);
      });

      testWidgets('supports IntrinsicHeight with a flex child', (tester) async {
        await tester.pumpWidget(
          seedAppCentered(
            const IntrinsicHeight(
              child: SeedCheckboxGroup(children: groupChildren),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        final group = tester.getSize(find.byType(SeedCheckboxGroup));
        final first = tester.getRect(find.byKey(firstChild));
        final second = tester.getRect(find.byKey(secondChild));
        expect(group.height, 54);
        expect(first.size, Size(group.width, 20));
        expect(second.size, Size(group.width, 30));
        expect(second.top - first.bottom, 4);
      });

      for (final direction in TextDirection.values) {
        testWidgets('bounded group accepts a trailing row tap in $direction', (
          tester,
        ) async {
          final changes = <bool>[];
          const first = ValueKey('first');
          await tester.pumpWidget(
            host(
              Directionality(
                textDirection: direction,
                child: SeedCheckboxGroup(
                  children: [
                    SeedCheckbox(
                      key: first,
                      label: 'One',
                      onCheckedChange: changes.add,
                    ),
                    const SeedCheckbox(label: 'Another longer choice'),
                  ],
                ),
              ),
              width: 300,
            ),
          );

          final group = tester.getRect(find.byType(SeedCheckboxGroup));
          final row = tester.getRect(find.byKey(first));
          final trailingX = direction == TextDirection.ltr
              ? group.right - 8
              : group.left + 8;
          await tester.tapAt(Offset(trailingX, row.center.dy));
          await tester.pumpAndSettle();
          expect(changes, [
            true,
          ], reason: 'row ${row.width} / group ${group.width}');
          expect(row.width, group.width);
        });
      }

      testWidgets('fills loose bounded width and keeps the 4px gap', (
        tester,
      ) async {
        await tester.pumpWidget(
          seedAppCentered(
            const SeedCheckboxGroup(
              children: [
                SeedCheckbox(label: 'Email'),
                SeedCheckbox(label: 'SMS'),
                SeedCheckbox(label: 'Phone call'),
              ],
            ),
          ),
        );
        final boxes = find.byType(SeedCheckbox);
        final first = tester.getRect(boxes.at(0));
        final second = tester.getRect(boxes.at(1));
        final third = tester.getRect(boxes.at(2));
        expect(first.width, tester.getSize(find.byType(Scaffold)).width);
        expect(second.top - first.bottom, 4);
        expect(third.top - second.bottom, 4);
        expect(second.left, first.left);
        expect(third.left, first.left);
        expect(second.right, first.right);
        expect(third.right, first.right);
      });

      testWidgets('keeps finite row sizes in an unbounded horizontal layout', (
        tester,
      ) async {
        await tester.pumpWidget(
          seedAppCentered(
            const Row(
              children: [
                SeedCheckboxGroup(
                  children: [
                    SeedCheckbox(label: 'One'),
                    SeedCheckbox(label: 'Another longer choice'),
                  ],
                ),
              ],
            ),
          ),
        );
        final boxes = find.byType(SeedCheckbox);
        final first = tester.getRect(boxes.at(0));
        final second = tester.getRect(boxes.at(1));
        expect(first.width, lessThan(second.width));
        expect(first.left, second.left);
        expect(second.top - first.bottom, 4);
      });
    });
  });
}

class _ExpandedLabel extends StatelessWidget {
  const _ExpandedLabel();

  @override
  Widget build(BuildContext context) => const Expanded(child: SizedBox());
}
