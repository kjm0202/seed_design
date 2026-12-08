import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

FixedExtentScrollController _wheelController(WidgetTester tester) =>
    tester
            .widget<ListWheelScrollView>(find.byType(ListWheelScrollView))
            .controller!
        as FixedExtentScrollController;

void main() {
  for (final byValue in [false, true]) {
    testWidgets(
      'smooth ${byValue ? 'value' : 'index'} changes keep the latest target and stay silent',
      (tester) async {
        const options = ['A', 'B', 'C', 'D', 'E', 'F'];
        const smooth = SeedWheelPickerValueChangeBehavior.smooth;
        final changes = <Object>[];
        final crossings = <int>[];
        var index = 0;
        late StateSetter update;
        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return SeedWheelPicker(
                  columns: [
                    if (byValue)
                      SeedWheelColumn.value(
                        items: options,
                        value: options[index],
                        valueChangeBehavior: smooth,
                        onValueChange: (value, details) => changes.add(value),
                        onIndexChange: (index, value) => crossings.add(index),
                      )
                    else
                      SeedWheelColumn.typed(
                        items: options,
                        index: index,
                        valueChangeBehavior: smooth,
                        onChanged: changes.add,
                        onStepChanged: (index, delta) =>
                            changes.add((index, delta)),
                        onIndexChanged: crossings.add,
                      ),
                  ],
                );
              },
            ),
          ),
        );

        final wheel = _wheelController(tester);
        expect(wheel.offset, 0);
        update(() => index = 4);
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 25));
        expect(_wheelController(tester), same(wheel));
        expect(wheel.offset, allOf(greaterThan(0), lessThan(176)));

        // A second external update arrives while the first is still moving.
        update(() => index = 1);
        await tester.pumpAndSettle();
        expect(wheel.offset, 44);

        update(() => index = 5);
        await tester.pumpAndSettle();
        expect(wheel.offset, 220);
        expect(changes, isEmpty);
        expect(crossings, isEmpty);

        await tester.tap(find.text('E').hitTestable());
        await tester.pumpAndSettle();
        expect(wheel.offset, 220);
        expect(changes, byValue ? ['E'] : [(4, -1), 4]);
        expect(crossings, [4]);
      },
    );
  }

  testWidgets('default, reduced motion and resized wheels jump', (
    tester,
  ) async {
    final changes = <int>[];
    var index = 0;
    var count = 6;
    var reducedMotion = false;
    var behavior = SeedWheelPickerValueChangeBehavior.auto;
    late StateSetter update;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(disableAnimations: reducedMotion),
              child: SeedWheelPicker(
                readOnly: true,
                columns: [
                  SeedWheelColumn.typed(
                    items: List<int>.generate(count, (i) => i),
                    index: index,
                    valueChangeBehavior: behavior,
                    onChanged: changes.add,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );

    update(() => index = 4);
    await tester.pump();
    expect(_wheelController(tester).offset, 176);

    update(() {
      behavior = SeedWheelPickerValueChangeBehavior.smooth;
      index = 0;
    });
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 25));
    expect(
      _wheelController(tester).offset,
      allOf(greaterThan(0), lessThan(176)),
    );
    await tester.pumpAndSettle();
    expect(_wheelController(tester).offset, 0);

    update(() {
      index = 4;
      reducedMotion = true;
    });
    await tester.pump();
    expect(_wheelController(tester).offset, 176);

    update(() {
      index = 2;
      count = 3;
      reducedMotion = false;
    });
    await tester.pump();
    expect(_wheelController(tester).offset, 88);
    expect(changes, isEmpty);
  });

  testWidgets('parent updates during a drag animate after release', (
    tester,
  ) async {
    var index = 0;
    late StateSetter update;
    final changes = <int>[];
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return SeedWheelPicker(
              columns: [
                SeedWheelColumn.typed(
                  items: const ['A', 'B', 'C', 'D', 'E'],
                  index: index,
                  itemExtent: 64,
                  valueChangeBehavior:
                      SeedWheelPickerValueChangeBehavior.smooth,
                  onChanged: changes.add,
                  onIndexChanged: changes.add,
                ),
              ],
            );
          },
        ),
      ),
    );
    final wheel = _wheelController(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ListWheelScrollView)),
    );
    await gesture.moveBy(const Offset(0, -19));
    await tester.pump(const Duration(milliseconds: 150));
    await gesture.moveBy(const Offset(0, -8));
    await tester.pump(const Duration(milliseconds: 150));
    update(() => index = 4);
    await tester.pump();
    expect(wheel.selectedItem, 0);
    await gesture.up();
    var sawIntermediateOffset = false;
    for (var frame = 0; frame < 50 && wheel.offset != 256; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      sawIntermediateOffset |= wheel.offset > 64 && wheel.offset < 256;
    }
    await tester.pumpAndSettle();
    expect(sawIntermediateOffset, isTrue);
    expect(wheel.offset, 256);
    expect(changes, isEmpty);
  });

  testWidgets('a touch can interrupt a silent looping update', (tester) async {
    final changes = <int>[];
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
                  items: const ['A', 'B', 'C', 'D', 'E'],
                  index: index,
                  loop: true,
                  valueChangeBehavior:
                      SeedWheelPickerValueChangeBehavior.smooth,
                  onChanged: changes.add,
                  onIndexChanged: changes.add,
                ),
              ],
            );
          },
        ),
      ),
    );
    final wheel = _wheelController(tester);
    update(() => index = 4);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 25));
    expect(wheel.offset, allOf(greaterThan(-44), lessThan(0)));

    // A touch holds the animation. Lifting without a drag keeps the parent value.
    final touch = await tester.startGesture(
      tester.getCenter(find.byType(ListWheelScrollView)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await touch.cancel();
    await tester.pumpAndSettle();
    expect(wheel.offset, -44);
    expect(changes, isEmpty);
  });
}
