import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

final _wheel = find.byType(ListWheelScrollView);

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

FixedExtentScrollController _scroll(WidgetTester tester) =>
    tester.widget<ListWheelScrollView>(_wheel).controller!
        as FixedExtentScrollController;

String _selectedValue(WidgetTester tester) => tester
    .getSemantics(find.bySemanticsLabel('Choice'))
    .getSemanticsData()
    .value;

class _ReportedScrollEvent extends PointerScrollEvent {
  const _ReportedScrollEvent(Offset position, Offset delta, this.onRespond)
    : super(
        kind: PointerDeviceKind.mouse,
        position: position,
        scrollDelta: delta,
      );

  final ValueChanged<bool> onRespond;

  @override
  void respond({required bool allowPlatformDefault}) {
    onRespond(allowPlatformDefault);
  }
}

Future<bool?> _sendWheel(WidgetTester tester, Offset at, Offset delta) async {
  bool? allowedPlatformDefault;
  final event = _ReportedScrollEvent(at, delta, (allowed) {
    allowedPlatformDefault = allowed;
  });
  await tester.sendEventToBinding(event);
  await tester.pumpAndSettle();
  return allowedPlatformDefault;
}

void main() {
  testWidgets('substep drag settles at the latest controlled index', (
    tester,
  ) async {
    final commits = <int>[];
    final steps = <(int, int)>[];
    final visited = <int>[];
    var index = 0;
    late StateSetter update;

    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SeedWheelPicker(
              columns: [
                SeedWheelColumn.typed(
                  items: const ['A', 'B', 'C', 'D'],
                  index: index,
                  itemExtent: 64,
                  semanticsLabel: 'Choice',
                  onChanged: commits.add,
                  onStepChanged: (index, delta) => steps.add((index, delta)),
                  onIndexChanged: visited.add,
                ),
              ],
            );
          },
        ),
      ),
    );

    final gesture = await tester.startGesture(tester.getCenter(_wheel));
    await gesture.moveBy(const Offset(0, -19));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.moveBy(const Offset(0, -8));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_scroll(tester).position.isScrollingNotifier.value, isTrue);
    expect(_scroll(tester).offset, greaterThan(0));
    expect(_scroll(tester).selectedItem, 0);

    for (final requested in [2, 3]) {
      update(() => index = requested);
      await tester.pump(const Duration(milliseconds: 100));
      expect(_scroll(tester).selectedItem, 0);
      expect(_selectedValue(tester), 'A');
    }

    await gesture.up();
    await tester.pumpAndSettle();
    expect(_scroll(tester).selectedItem, 3);
    expect(_scroll(tester).offset, 192);
    expect(_selectedValue(tester), 'D');
    expect(commits, isEmpty);
    expect(steps, isEmpty);
    expect(visited, isEmpty);
  });

  for (final sameList in [true, false]) {
    testWidgets('typed wheel handles a shrinking list (same: $sameList)', (
      tester,
    ) async {
      final commits = <int>[];
      var items = ['A', 'B', 'C'];
      Widget wheel() => _host(
        SeedWheelPicker(
          columns: [
            SeedWheelColumn.typed(
              items: items,
              onChanged: commits.add,
              semanticsLabel: 'Choice',
            ),
          ],
        ),
      );

      await tester.pumpWidget(wheel());
      _scroll(tester).jumpToItem(2);
      await tester.pumpAndSettle();
      expect(_selectedValue(tester), 'C');
      expect(commits, [2]);

      if (sameList) {
        items.removeLast();
      } else {
        items = ['A', 'B'];
      }
      await tester.pumpWidget(wheel());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_selectedValue(tester), 'A');
      expect(_scroll(tester).selectedItem, 0);
      expect(commits, [2]);

      _scroll(tester).jumpToItem(1);
      await tester.pumpAndSettle();
      expect(_selectedValue(tester), 'B');
      expect(commits, [2, 1]);

      if (sameList) {
        items.clear();
      } else {
        items = [];
      }
      await tester.pumpWidget(wheel());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_selectedValue(tester), isEmpty);
      expect(commits, [2, 1]);

      if (sameList) {
        items.add('D');
      } else {
        items = ['D'];
      }
      await tester.pumpWidget(wheel());
      await tester.pumpAndSettle();
      expect(_selectedValue(tester), 'D');
      expect(_scroll(tester).selectedItem, 0);
      expect(commits, [2, 1]);
    });
  }

  testWidgets('editable wheel contains vertical signals at both edges', (
    tester,
  ) async {
    final outer = ScrollController(initialScrollOffset: 160);
    addTearDown(outer.dispose);
    final commits = <int>[];
    await tester.pumpWidget(
      _host(
        SingleChildScrollView(
          controller: outer,
          child: Column(
            children: [
              const SizedBox(height: 220),
              SeedWheelPicker(
                columns: [
                  SeedWheelColumn.typed(
                    items: const ['A', 'B', 'C', 'D', 'E'],
                    onChanged: commits.add,
                  ),
                ],
              ),
              const SizedBox(height: 800),
            ],
          ),
        ),
      ),
    );

    final center = tester.getCenter(_wheel);
    expect(await _sendWheel(tester, center, const Offset(0, -70)), isFalse);
    expect(outer.offset, 160);
    expect(_scroll(tester).selectedItem, 0);
    expect(commits, isEmpty);

    await _sendWheel(tester, center, const Offset(0, 176));
    expect(outer.offset, 160);
    expect(_scroll(tester).selectedItem, 4);
    expect(commits, [4]);

    expect(await _sendWheel(tester, center, const Offset(0, 70)), isFalse);
    expect(outer.offset, 160);
    expect(_scroll(tester).selectedItem, 4);
    expect(commits, [4]);

    expect(await _sendWheel(tester, center, const Offset(70, 0)), isTrue);
    expect(outer.offset, 160);
    expect(_scroll(tester).selectedItem, 4);
  });

  for (final readOnly in [true, false]) {
    testWidgets('inert wheel keeps parent scrolling (readOnly: $readOnly)', (
      tester,
    ) async {
      final outer = ScrollController();
      addTearDown(outer.dispose);
      final commits = <int>[];
      await tester.pumpWidget(
        _host(
          SingleChildScrollView(
            controller: outer,
            child: Column(
              children: [
                SeedWheelPicker(
                  enabled: readOnly,
                  columns: [
                    SeedWheelColumn.typed(
                      items: const ['A', 'B', 'C'],
                      readOnly: readOnly,
                      onChanged: commits.add,
                    ),
                  ],
                ),
                const SizedBox(height: 1000),
              ],
            ),
          ),
        ),
      );

      await _sendWheel(tester, tester.getCenter(_wheel), const Offset(0, 44));
      expect(outer.offset, 44);
      expect(_scroll(tester).selectedItem, 0);
      expect(commits, isEmpty);
    });
  }

  testWidgets('mouse cursor tracks primary press, release and cancellation', (
    tester,
  ) async {
    var editable = true;
    late StateSetter update;
    await tester.pumpWidget(
      _host(
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return SeedWheelPicker(
                columns: [
                  SeedWheelColumn.typed(
                    items: const ['A', 'B', 'C', 'D'],
                    initialIndex: 1,
                    readOnly: !editable,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    const device = 7;
    final mouse = TestGesture(
      dispatcher: tester.sendEventToBinding,
      kind: PointerDeviceKind.mouse,
      device: device,
    );
    final center = tester.getCenter(_wheel);
    MouseCursor? cursor() =>
        tester.binding.mouseTracker.debugDeviceActiveCursor(device);

    await mouse.addPointer(location: center);
    await tester.pump();
    expect(cursor(), SystemMouseCursors.grab);

    await mouse.down(center);
    await tester.pump();
    expect(cursor(), SystemMouseCursors.grabbing);
    await mouse.moveBy(const Offset(0, -35));
    await tester.pump();
    expect(cursor(), SystemMouseCursors.grabbing);

    await mouse.up();
    await tester.pump();
    expect(cursor(), SystemMouseCursors.grab);
    await tester.pumpAndSettle();

    await mouse.down(center);
    await tester.pump();
    expect(cursor(), SystemMouseCursors.grabbing);
    await mouse.cancel();
    await tester.pumpAndSettle();
    expect(cursor(), SystemMouseCursors.grab);

    await mouse.down(center);
    await tester.pump();
    update(() => editable = false);
    await tester.pumpAndSettle();
    expect(cursor(), SystemMouseCursors.basic);
    update(() => editable = true);
    await tester.pumpAndSettle();
    expect(cursor(), SystemMouseCursors.grab);

    await mouse.up();
    await mouse.removePointer();
  });
}
