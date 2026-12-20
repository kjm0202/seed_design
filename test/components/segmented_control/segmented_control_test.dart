import 'dart:ui' show CheckedState;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

Widget _host(Widget child, {TextDirection direction = TextDirection.ltr}) {
  return MaterialApp(
    theme: SeedThemeData.light().toThemeData(),
    home: Scaffold(
      body: Center(
        child: Directionality(textDirection: direction, child: child),
      ),
    ),
  );
}

SeedSideNavigation navigation({String? selectedId, VoidCallback? onParent}) =>
    SeedSideNavigation(
      selectedId: selectedId,
      groups: [
        SeedSideNavGroup(
          items: [
            SeedSideNavItem(
              id: 'parent',
              label: 'Parent',
              onTap: onParent,
              subItems: const [SeedSideNavSubItem(id: 'child', label: 'Child')],
            ),
          ],
        ),
      ],
    );

void main() {
  testWidgets('segment icons follow state and Space selects a focused radio', (
    tester,
  ) async {
    final changes = <int>[];
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 320,
          child: SeedSegmentedControl<int>(
            segments: const [
              SeedSegment(value: 0, label: 'Home', child: Icon(Icons.home)),
              SeedSegment(value: 1, label: 'Chat', child: Icon(Icons.chat)),
              SeedSegment(
                value: 2,
                label: 'Map',
                child: Icon(Icons.map),
                enabled: false,
              ),
            ],
            onValueChange: changes.add,
          ),
        ),
      ),
    );
    final targets = find.byType(SeedPressable);
    final colors = tester.element(targets.first).seedColor.fg;
    Color? iconColor(IconData icon) =>
        IconTheme.of(tester.element(find.byIcon(icon))).color;
    expect(iconColor(Icons.home), colors.neutral);
    expect(iconColor(Icons.chat), colors.neutralSubtle);
    expect(iconColor(Icons.map), colors.disabled);
    tester.widget<SeedPressable>(targets.at(1)).focusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(changes, [1]);
    expect(iconColor(Icons.home), colors.neutralSubtle);
    expect(iconColor(Icons.chat), colors.neutral);
  });

  testWidgets('a word can use the pill insets before it wraps', (tester) async {
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 300,
          child: SeedSegmentedControl<int>(
            segments: [
              SeedSegment(value: 0, label: 'A'),
              SeedSegment(value: 1, label: 'ABCD'),
              SeedSegment(value: 2, label: 'Z'),
            ],
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.text('ABCD')).height,
      tester.getSize(find.text('A')).height,
    );
    expect(tester.getSize(find.byType(SeedSegmentedControl<int>)).height, 42);
  });

  testWidgets(
    'five controlled segments expose labels and preserve repeated presses',
    (tester) async {
      final calls = <String>[];
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 288,
            child: SeedSegmentedControl<int>(
              value: 0,
              onValueChange: (next) => calls.add('select $next'),
              segments: [
                SeedSegment(
                  value: 0,
                  label: 'Marinara',
                  child: const Icon(Icons.home),
                  onPressed: () => calls.add('home'),
                ),
                const SeedSegment(value: 1, label: 'Alfredo', enabled: false),
                const SeedSegment(value: 2, label: 'Pesto', enabled: false),
                const SeedSegment(value: 3, label: 'Carbonara'),
                SeedSegment(
                  value: 4,
                  label: 'Bolognese',
                  onPressed: () => calls.add('last'),
                ),
              ],
            ),
          ),
        ),
      );
      final first = find.byType(SeedPressable).first;
      expect(tester.getSemantics(first).label, 'Marinara');
      final disabled = tester.widget<SeedPressable>(
        find.byType(SeedPressable).at(1),
      );
      expect(disabled.disabledMouseCursor, SystemMouseCursors.forbidden);
      await tester.tap(first);
      await tester.tap(find.text('Alfredo'));
      await tester.tap(find.text('Bolognese'));
      await tester.tap(find.text('Bolognese'));
      await tester.pumpAndSettle();
      expect(calls, ['home', 'select 4', 'last', 'select 4', 'last']);
      expect(
        tester.getSemantics(first).flagsCollection.isChecked,
        CheckedState.isTrue,
      );
      expect(tester.getSize(first).width, 56);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('moving focus between visible segments keeps the page offset', (
    tester,
  ) async {
    final page = ScrollController(initialScrollOffset: 30);
    addTearDown(page.dispose);
    final changes = <int>[];
    await tester.pumpWidget(
      _host(
        SizedBox(
          height: 240,
          child: ListView(
            controller: page,
            children: [
              const SizedBox(height: 120),
              SeedSegmentedControl<int>(
                segments: const [
                  SeedSegment(value: 0, label: 'Regular'),
                  SeedSegment(value: 1, label: 'Medium'),
                  SeedSegment(value: 2, label: 'Bold'),
                ],
                onValueChange: changes.add,
              ),
              const SizedBox(height: 400),
            ],
          ),
        ),
      ),
    );
    final targets = find.byType(SeedPressable);
    tester.widget<SeedPressable>(targets.first).focusNode!.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(changes, [1]);
    expect(
      tester.widget<SeedPressable>(targets.at(1)).focusNode!.hasPrimaryFocus,
      isTrue,
    );
    expect(page.offset, 30);
    await tester.tap(targets.last);
    await tester.pumpAndSettle();
    expect(changes, [1, 2]);
    expect(page.offset, 30);
  });

  testWidgets('RTL arrow wrap reveals the entire segment and focus ring', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 160,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SeedSegmentedControl<int>(
              segments: [
                SeedSegment(value: 0, label: 'A'),
                SeedSegment(value: 1, label: 'B'),
                SeedSegment(value: 2, label: 'C'),
              ],
            ),
          ),
        ),
        direction: TextDirection.rtl,
      ),
    );
    final targets = find.byType(SeedPressable);
    final viewport = tester.getRect(find.byType(SingleChildScrollView));
    expect(tester.getRect(targets.last).right, lessThan(viewport.left));
    tester.widget<SeedPressable>(targets.first).focusNode!.requestFocus();
    await tester.pump();
    for (final (key, target) in [
      (LogicalKeyboardKey.arrowRight, targets.last),
      (LogicalKeyboardKey.arrowLeft, targets.first),
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(
        tester.widget<SeedPressable>(target).focusNode!.hasPrimaryFocus,
        isTrue,
      );
      final ring = tester.getRect(target).inflate(4);
      expect(ring.left, greaterThanOrEqualTo(viewport.left));
      expect(ring.right, lessThanOrEqualTo(viewport.right));
    }
  });

  testWidgets('horizontal scroll parent fits the widest text in equal tracks', (
    tester,
  ) async {
    const long = 'Long sorting label';
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 150,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SeedSegmentedControl<int>(
              segments: [
                SeedSegment(value: 0, label: 'A'),
                SeedSegment(value: 1, label: long),
              ],
            ),
          ),
        ),
      ),
    );
    final targets = find.byType(SeedPressable);
    final width = tester.getSize(targets.first).width;
    expect(width, greaterThan(86));
    expect(tester.getSize(targets.last).width, width);
    final paragraph = tester.renderObject<RenderParagraph>(find.text(long));
    expect(paragraph.size.height, tester.getSize(find.text('A')).height);
    await tester.ensureVisible(find.text(long));
    await tester.tap(find.text(long));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(targets.last).flagsCollection.isChecked,
      CheckedState.isTrue,
    );
  });

  testWidgets('four segments share 240px evenly without scrolling', (
    tester,
  ) async {
    var selected = 0;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => SizedBox(
            width: 240,
            child: SeedSegmentedControl<int>(
              selectedValue: selected,
              onValueChanged: (next) => setState(() => selected = next),
              segments: const [
                SeedSegment(value: 0, label: 'First'),
                SeedSegment(value: 1, label: 'Second'),
                SeedSegment(value: 2, label: 'Third'),
                SeedSegment(value: 3, label: 'Fourth'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final control = find.byType(SeedSegmentedControl<int>);
    expect(tester.getSize(control).height, greaterThanOrEqualTo(42));

    final targets = find.descendant(
      of: control,
      matching: find.byType(SeedPressable),
    );
    expect(targets, findsNWidgets(4));
    final bounds = tester.getRect(control);
    final segments = [
      for (var i = 0; i < 4; i++) tester.getRect(targets.at(i)),
    ];
    expect(segments.first.left, greaterThanOrEqualTo(bounds.left));
    expect(segments.last.right, lessThanOrEqualTo(bounds.right));
    for (var i = 0; i < segments.length; i++) {
      expect(segments[i].width, 58);
      if (i > 0) expect(segments[i].topLeft, segments[i - 1].topRight);
    }

    await tester.tap(find.text('Fourth'));
    await tester.pumpAndSettle();
    expect(selected, 3);
    for (var i = 0; i < segments.length; i++) {
      expect(tester.getRect(targets.at(i)), segments[i]);
    }
    final indicator = find
        .descendant(
          of: find.byType(AnimatedPositioned),
          matching: find.byType(Container),
        )
        .first;
    expect(tester.getRect(indicator), tester.getRect(targets.last));
    expect(tester.takeException(), isNull);
  });

  testWidgets('RTL indicator follows the selected segment', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => SizedBox(
            width: 320,
            child: SeedSegmentedControl<int>(
              selectedValue: selected,
              onValueChanged: (next) => setState(() => selected = next),
              segments: const [
                SeedSegment(value: 0, label: 'First'),
                SeedSegment(value: 1, label: 'Second'),
                SeedSegment(value: 2, label: 'Third'),
              ],
            ),
          ),
        ),
        direction: TextDirection.rtl,
      ),
    );
    await tester.pumpAndSettle();

    Rect indicatorRect() => tester.getRect(
      find
          .descendant(
            of: find.byType(AnimatedPositioned),
            matching: find.byType(Container),
          )
          .first,
    );

    expect(
      indicatorRect().center.dx,
      closeTo(tester.getCenter(find.text('First')).dx, 1),
    );
    await tester.tap(find.text('Third'));
    await tester.pumpAndSettle();
    expect(selected, 2);
    expect(
      indicatorRect().center.dx,
      closeTo(tester.getCenter(find.text('Third')).dx, 1),
    );
  });

  testWidgets(
    '200% text and Korean labels increase minimum height without overflow',
    (tester) async {
      await tester.pumpWidget(
        _host(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: 240,
              child: SeedSegmentedControl<int>(
                selectedValue: 0,
                onValueChanged: (_) {},
                segments: const [
                  SeedSegment(
                    value: 0,
                    label: '선택한 알림 목록',
                    notificationCount: 99,
                  ),
                  SeedSegment(
                    value: 1,
                    label: '좋아요를 받은 내용',
                    showNotificationDot: true,
                  ),
                  SeedSegment(value: 2, label: '이름이 아주 긴 한글 항목'),
                  SeedSegment(value: 3, label: '마지막 선택지'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final root = find.byType(SeedSegmentedControl<int>);
      expect(tester.getSize(root).height, greaterThan(42));
      final segments = find.descendant(
        of: root,
        matching: find.byType(SeedPressable),
      );
      for (final segment in segments.evaluate()) {
        final elementFinder = find.byElementPredicate((e) => e == segment);
        expect(tester.getSize(elementFinder).height, greaterThan(34));
        expect(tester.getSize(elementFinder).width, 58);
      }
      expect(find.byType(SeedNotificationBadge), findsNWidgets(2));
    },
  );

  testWidgets(
    'unbounded horizontal width preserves segmented minimum geometry',
    (tester) async {
      await tester.pumpWidget(
        _host(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SeedSegmentedControl<int>(
                selectedValue: 1,
                onValueChanged: (_) {},
                segments: const [
                  SeedSegment(value: 0, label: '첫 번째'),
                  SeedSegment(value: 1, label: '두 번째'),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(SeedSegmentedControl<int>)).width,
        greaterThanOrEqualTo(180),
      );
    },
  );

  testWidgets(
    'RTL narrow control keeps first and last visible during arrow navigation',
    (tester) async {
      var selected = 0;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => SizedBox(
              width: 190,
              child: SeedSegmentedControl<int>(
                selectedValue: selected,
                onValueChanged: (next) => setState(() => selected = next),
                segments: const [
                  SeedSegment(value: 0, label: '첫째'),
                  SeedSegment(value: 1, label: '둘째'),
                  SeedSegment(value: 2, label: '셋째'),
                  SeedSegment(value: 3, label: '넷째'),
                ],
              ),
            ),
          ),
          direction: TextDirection.rtl,
        ),
      );
      await tester.pumpAndSettle();
      final viewport = tester.getRect(find.byType(SeedSegmentedControl<int>));
      expect(
        tester.getCenter(find.text('첫째')).dx,
        inInclusiveRange(viewport.left, viewport.right),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      for (var index = 1; index <= 3; index++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expect(selected, index);
      }
      expect(
        tester.getCenter(find.text('넷째')).dx,
        inInclusiveRange(viewport.left, viewport.right),
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('null-callback navigation buttons render disabled foreground', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SeedTopNavigationTextButton(text: '닫힌 메뉴', onPressed: null),
            SeedTopNavigationIconButton(
              icon: Icon(Icons.close),
              onPressed: null,
              semanticsLabel: '닫기',
            ),
            SeedTextButton(label: '작동 안 함', onPressed: null),
          ],
        ),
      ),
    );
    final disabled = tester
        .element(find.byType(SeedTextButton))
        .seedColor
        .fg
        .disabled;
    expect(tester.widget<Text>(find.text('닫힌 메뉴')).style!.color, disabled);
    expect(tester.widget<Text>(find.text('작동 안 함')).style!.color, disabled);
    final icon = find.descendant(
      of: find.byType(SeedTopNavigationIconButton),
      matching: find.byType(IconTheme),
    );
    expect(tester.widget<IconTheme>(icon.last).data.color, disabled);
  });
  group('label wrapping', () {
    testWidgets(
      'long labels wrap fully and remain selectable at phone widths and text scales',
      (tester) async {
        for (final scale in [1.0, 1.5, 2.0]) {
          String? selected;
          await tester.pumpWidget(
            MaterialApp(
              theme: SeedThemeData.light().toThemeData(),
              home: Scaffold(
                body: Center(
                  child: MediaQuery(
                    data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                    child: SizedBox(
                      width: 358,
                      child: SeedSegmentedControl<String>(
                        key: ValueKey(scale),
                        defaultValue: '1',
                        onValueChange: (value) => selected = value,
                        segments: const [
                          SeedSegment(value: '1', label: '가격 높은 순'),
                          SeedSegment(value: '2', label: '할인율 높은 순'),
                          SeedSegment(value: '3', label: '인기 많은 순'),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          for (final label in ['가격 높은 순', '할인율 높은 순', '인기 많은 순']) {
            final paragraph = tester.renderObject<RenderParagraph>(
              find.text(label),
            );
            expect(paragraph.didExceedMaxLines, false);
            expect(
              tester
                  .getRect(find.byType(SeedSegmentedControl<String>))
                  .contains(tester.getCenter(find.text(label))),
              true,
            );
          }
          await tester.tap(find.text('할인율 높은 순'));
          await tester.pumpAndSettle();
          expect(selected, '2');
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets('short segment can be tapped at the tall indicator edge', (
      tester,
    ) async {
      int? selected;
      await tester.pumpWidget(
        seedAppSized(
          SeedSegmentedControl<int>(
            segments: const [
              SeedSegment(value: 1, label: 'a\nb\nc'),
              SeedSegment(value: 2, label: 'short'),
            ],
            onValueChange: (v) => selected = v,
          ),
        ),
      );
      final indicator = tester.getRect(find.byType(AnimatedPositioned));
      final short = tester.getRect(find.byType(SeedPressable).last);
      // Three 22dp lines and 6dp of vertical padding on each side.
      expect(indicator.height, 78);
      expect(short.height, 78);
      await tester.tapAt(Offset(short.center.dx, indicator.top + 2));
      expect(selected, 2);
    });
  });

  group('RTL keyboard', () {
    testWidgets('RTL segments move in reading order', (tester) async {
      var selected = 0;
      await tester.pumpWidget(
        koreanAppCentered(
          Directionality(
            textDirection: TextDirection.rtl,
            child: StatefulBuilder(
              builder: (context, setState) => SizedBox(
                width: 280,
                child: SeedSegmentedControl<int>(
                  selectedValue: selected,
                  onValueChanged: (value) => setState(() => selected = value),
                  segments: const [
                    SeedSegment(value: 0, label: 'One'),
                    SeedSegment(value: 1, label: 'Two'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(selected, 1);
    });
  });

  group('disabled indicator', () {
    testWidgets('selected disabled segment has a disabled indicator', (
      tester,
    ) async {
      await tester.pumpWidget(
        koreanAppCentered(
          SeedSegmentedControl(
            segments: const [
              SeedSegment(value: 1, label: 'One', enabled: false),
              SeedSegment(value: 2, label: 'Two'),
            ],
            selectedValue: 1,
            onValueChanged: (_) {},
          ),
        ),
      );
      final indicator = find.descendant(
        of: find.byType(AnimatedPositioned),
        matching: find.byType(Container),
      );
      expect(
        (tester.widget<Container>(indicator).decoration! as BoxDecoration)
            .color,
        SeedThemeData.light().colorScheme.bg.disabled,
      );
    });
  });

  group('custom child height and invalid semantics', () {
    testWidgets('segment custom child determines control height', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppTopLeft(
          SizedBox(
            width: 300,
            child: SeedSegmentedControl<int>(
              segments: [
                SeedSegment(
                  value: 0,
                  child: LayoutBuilder(
                    builder: (_, _) => const SizedBox(
                      key: ValueKey('tall'),
                      height: 80,
                      child: Text('Tall'),
                    ),
                  ),
                ),
                SeedSegment(value: 1, label: 'Other'),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(const ValueKey('tall'))).height, 80);
      expect(
        tester.getSize(find.byType(SeedSegmentedControl<int>)).height,
        greaterThanOrEqualTo(100),
      );
    });

    testWidgets('segment exposes invalid status on its semantics', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        seedAppTopLeft(
          SeedSegmentedControl<int>(
            segments: [
              SeedSegment(value: 0, label: 'Invalid', invalid: true),
              SeedSegment(value: 1, label: 'Valid'),
            ],
          ),
        ),
      );
      expect(
        tester
            .getSemantics(find.text('Invalid'))
            .getSemanticsData()
            .validationResult,
        SemanticsValidationResult.invalid,
      );
      handle.dispose();
    });
  });

  group('segment appearance', () {
    testWidgets(
      'segment press fill and selected text animate through intermediate colors',
      (tester) async {
        await tester.pumpWidget(
          seedAppSized(
            SeedSegmentedControl<int>(
              segments: const [
                SeedSegment(value: 1, label: 'A'),
                SeedSegment(value: 2, label: 'B'),
              ],
            ),
          ),
        );
        final item = find.byType(SeedPressable).last;
        Color fill() {
          final size = tester.getSize(item);
          final background = find
              .descendant(
                of: item,
                matching: find.byElementPredicate((element) {
                  final widget = element.widget;
                  final box = element.renderObject;
                  return widget is DecoratedBox &&
                      widget.position == DecorationPosition.background &&
                      widget.decoration is BoxDecoration &&
                      (widget.decoration as BoxDecoration).color != null &&
                      box is RenderBox &&
                      box.hasSize &&
                      box.size == size;
                }),
              )
              .first;
          return (tester.widget<DecoratedBox>(background).decoration
                  as BoxDecoration)
              .color!;
        }

        Color label() => tester
            .renderObject<RenderParagraph>(find.text('B'))
            .text
            .style!
            .color!;
        final idle = fill();
        final unselected = label();
        final gesture = await tester.startGesture(tester.getCenter(item));
        await tester.pump(const Duration(milliseconds: 110));
        await tester.pump(const Duration(milliseconds: 75));
        final halfway = fill();
        await tester.pump(const Duration(milliseconds: 75));
        expect(halfway, isNot(idle));
        expect(halfway, isNot(fill()));
        await gesture.up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 75));
        final changing = label();
        await tester.pump(const Duration(milliseconds: 75));
        expect(changing, isNot(unselected));
        expect(changing, isNot(label()));
        expect(label(), tester.element(item).seedColor.fg.neutral);
      },
    );

    testWidgets('text-attached dot leaves the label centered in LTR and RTL', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        Widget control(bool dot) => seedAppSized(
          Directionality(
            textDirection: direction,
            child: SeedSegmentedControl<int>(
              segments: [
                SeedSegment(value: 1, label: 'A', showNotificationDot: dot),
                const SeedSegment(value: 2, label: 'B'),
              ],
            ),
          ),
        );
        await tester.pumpWidget(control(false));
        final label = tester.getRect(find.text('A'));
        await tester.pumpWidget(control(true));
        expect(tester.getRect(find.text('A')), label);
        final dot = tester.getRect(find.byType(SeedNotificationBadge));
        expect(dot.top, label.top);
        expect(dot.size, const Size.square(6));
        if (direction == TextDirection.ltr) {
          expect(dot.left, label.right + 2);
        } else {
          expect(dot.right, label.left - 2);
        }
      }
    });
  });

  group('Accessibility actions', () {
    testWidgets('segment accessibility taps select one radio option', (
      tester,
    ) async {
      final changes = <int>[];
      await tester.pumpWidget(
        seedAppSized(
          SeedSegmentedControl<int>(
            onValueChange: changes.add,
            segments: const [
              SeedSegment(value: 1, label: 'One'),
              SeedSegment(value: 2, label: 'Two'),
              SeedSegment(value: 3, label: 'Three', enabled: false),
            ],
          ),
        ),
      );

      SemanticsNode radio(
        String label, {
        required bool checked,
        bool enabled = true,
      }) {
        final node = tester.getSemantics(find.bySemanticsLabel(label));
        final flags = node.flagsCollection;
        expect(flags.isButton, isFalse);
        expect(flags.isInMutuallyExclusiveGroup, isTrue);
        expect(
          flags.isChecked,
          checked ? CheckedState.isTrue : CheckedState.isFalse,
        );
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), enabled);
        return node;
      }

      radio('One', checked: true);
      final second = radio('Two', checked: false);
      radio('Three', checked: false, enabled: false);
      second.owner!.performAction(second.id, SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect(changes, [2]);
      radio('One', checked: false);
      radio('Two', checked: true);
    });
  });

  group('Segment constraints', () {
    for (final count in [0, 1]) {
      testWidgets('rejects $count segments at the widget boundary', (
        tester,
      ) async {
        final control = SeedSegmentedControl<int>(
          segments: List.generate(count, (i) => SeedSegment(value: i)),
        );
        await tester.pumpWidget(
          _segmentedControlSegmentValidationHost(control),
        );
        expect(tester.takeException(), _argumentNamed('segments.length'));
      });
    }

    testWidgets('rejects a segments list emptied after construction', (
      tester,
    ) async {
      final segments = [
        const SeedSegment(value: 1, label: 'One'),
        const SeedSegment(value: 2, label: 'Two'),
      ];
      final child = ValueNotifier<Widget>(
        SeedSegmentedControl<int>(segments: segments),
      );
      addTearDown(child.dispose);
      await tester.pumpWidget(
        _segmentedControlSegmentValidationHost(
          ValueListenableBuilder<Widget>(
            valueListenable: child,
            builder: (context, widget, _) => widget,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final updated = SeedSegmentedControl<int>(segments: segments);
      segments.clear();
      child.value = updated;
      await tester.pump();
      expect(tester.takeException(), _argumentNamed('segments.length'));
    });
  });
}

Widget _segmentedControlSegmentValidationHost(Widget child) => MaterialApp(
  theme: SeedThemeData.light().toThemeData(),
  home: Center(child: SizedBox(width: 360, child: child)),
);

Matcher _argumentNamed(String name) =>
    isA<ArgumentError>().having((error) => error.name, 'name', name);
