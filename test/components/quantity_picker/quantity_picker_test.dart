import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

void main() {
  group('Width across the value range', () {
    setUpAll(loadSeedTestFonts);
    testWidgets('QuantityPicker starts at min and keeps its width', (
      tester,
    ) async {
      await tester.pumpWidget(
        fontApp(const SeedQuantityPicker(min: 0, max: 100)),
      );
      expect(find.text('0'), findsOneWidget);
      final uncontrolled = tester.getSize(find.byType(Row).first).width;
      await tester.pumpWidget(
        fontApp(const SeedQuantityPicker(min: 0, max: 100, value: 100)),
      );
      expect(tester.getSize(find.byType(Row).first).width, uncontrolled);
    });
  });

  final increase = find.byIcon(Icons.add_rounded);
  final decrease = find.byIcon(Icons.remove_rounded);

  group('read-only and step limits', () {
    testWidgets('read-only quantity picker cannot activate either button', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppCentered(const SeedQuantityPicker(value: 3, onChanged: null)),
      );
      final buttons = tester
          .widgetList<SeedPressable>(find.byType(SeedPressable))
          .toList();
      expect(buttons, hasLength(2));
      expect(buttons.every((button) => !button.enabled), isTrue);
    });

    testWidgets('quantity picker limits and step prevent invalid changes', (
      tester,
    ) async {
      final changes = <int>[];
      await tester.pumpWidget(
        seedAppCentered(
          SeedQuantityPicker(
            value: 1,
            min: 1,
            max: 5,
            step: 2,
            onChanged: changes.add,
          ),
        ),
      );
      var buttons = tester
          .widgetList<SeedPressable>(find.byType(SeedPressable))
          .toList();
      expect(buttons.first.enabled, isFalse);
      expect(buttons.last.enabled, isTrue);
      await tester.tap(increase);
      expect(changes, [3]);

      expect(
        () => SeedQuantityPicker(value: 3, step: 0, onChanged: changes.add),
        throwsAssertionError,
      );
    });
  });

  group('uncontrolled', () {
    testWidgets('uncontrolled quantity updates without an external callback', (
      tester,
    ) async {
      await tester.pumpWidget(
        koreanApp(const SeedQuantityPicker(defaultValue: 3)),
      );
      await tester.tap(find.bySemanticsLabel('수량 늘리기'));
      await tester.pump();
      expect(find.text('4'), findsOneWidget);
    });
  });

  group('repeated taps before a rebuild', () {
    testWidgets('rapid increments reach max before the next build', (
      tester,
    ) async {
      final changes = <int>[];
      await tester.pumpWidget(
        koreanApp(
          SeedQuantityPicker(
            defaultValue: 1,
            max: 3,
            onValueChange: changes.add,
          ),
        ),
      );

      await tester.tap(increase);
      await tester.tap(increase);
      await tester.tap(increase);
      expect(changes, [2, 3]);
      await tester.pump();
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('rapid decrements use the latest value and stop at min', (
      tester,
    ) async {
      final changes = <int>[];
      await tester.pumpWidget(
        koreanApp(
          SeedQuantityPicker(defaultValue: 3, onValueChange: changes.add),
        ),
      );

      await tester.tap(decrease);
      await tester.tap(decrease);
      await tester.tap(decrease);
      expect(changes, [2, 1]);
      await tester.pump();
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('controlled taps keep using the supplied value', (
      tester,
    ) async {
      final changes = <int>[];
      await tester.pumpWidget(
        koreanApp(
          SeedQuantityPicker(value: 1, onChanged: changes.add, hasError: false),
        ),
      );

      await tester.tap(increase);
      await tester.tap(increase);
      expect(changes, [2, 2]);
      await tester.pump();
      expect(find.text('1'), findsOneWidget);
    });
  });

  group('remove and loading', () {
    testWidgets('quantity removable and independent loading guard actions', (
      tester,
    ) async {
      var removes = 0;
      final changes = <int>[];
      await tester.pumpWidget(
        koreanAppNarrow(
          SeedQuantityPicker(
            value: 1,
            onChanged: changes.add,
            removable: true,
            onRemove: () => removes++,
            incrementLoading: true,
          ),
        ),
      );
      await tester.tap(find.bySemanticsLabel('상품 삭제'));
      await tester.pump();
      expect(removes, 1);
      expect(changes, isEmpty);
      expect(find.byType(SeedProgressCircle), findsOneWidget);
    });

    testWidgets('a painted remove action needs the current minimum', (
      tester,
    ) async {
      final changes = <int>[];
      var removals = 0;
      await tester.pumpWidget(
        koreanApp(
          SeedQuantityPicker(
            defaultValue: 2,
            onValueChange: changes.add,
            removable: true,
            onRemove: () => removals++,
          ),
        ),
      );

      await tester.tap(decrease);
      await tester.tap(decrease);
      expect(changes, [1]);
      expect(removals, 0);
      await tester.pump();
      final remove = find.bySemanticsLabel('상품 삭제');
      await tester.tap(remove);
      expect(removals, 1);

      await tester.tap(increase);
      await tester.tap(remove);
      expect(removals, 1);
      expect(changes, [1, 2]);
      await tester.pump();
      expect(find.text('2'), findsOneWidget);
    });
  });

  group('button press feedback', () {
    for (final size in SeedQuantityPickerSize.values) {
      for (final dark in [false, true]) {
        for (final direction in TextDirection.values) {
          testWidgets('rounds both $size buttons ($dark, $direction)', (
            tester,
          ) async {
            Widget picker({required bool enabled}) => scaledApp(
              Directionality(
                textDirection: direction,
                child: SeedQuantityPicker(
                  value: 3,
                  size: size,
                  enabled: enabled,
                  onValueChange: (_) {},
                ),
              ),
              dark: dark,
            );
            await tester.pumpWidget(picker(enabled: true));
            final expectedRadius = BorderRadius.circular(
              size == SeedQuantityPickerSize.large ? 12 : 8,
            );
            for (final icon in [Icons.remove_rounded, Icons.add_rounded]) {
              final button = find.ancestor(
                of: find.byIcon(icon),
                matching: find.byType(SeedPressable),
              );
              final surface = find.descendant(
                of: button,
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is Container && widget.decoration is BoxDecoration,
                ),
              );
              BoxDecoration decoration() =>
                  tester.widget<Container>(surface).decoration!
                      as BoxDecoration;
              final colors = tester.element(surface).seedColor;

              expect(decoration().color, colors.bg.transparent);
              final pointer = await tester.startGesture(
                tester.getCenter(button),
              );
              await tester.pump(const Duration(milliseconds: 120));
              final pressedDecoration = decoration();
              await pointer.cancel();
              await tester.pumpAndSettle();
              expect(pressedDecoration.color, colors.bg.transparentPressed);
              expect(pressedDecoration.borderRadius, expectedRadius);
              expect(decoration().borderRadius, expectedRadius);
              expect(decoration().color, colors.bg.transparent);

              await tester.pumpWidget(picker(enabled: false));
              final disabledPointer = await tester.startGesture(
                tester.getCenter(button),
              );
              await tester.pump(const Duration(milliseconds: 120));
              await disabledPointer.cancel();
              expect(decoration().color, colors.bg.transparent);
              expect(decoration().borderRadius, expectedRadius);
              await tester.pumpWidget(picker(enabled: true));
            }
          });
        }
      }
    }
  });

  group('changed bounds and controlled value', () {
    testWidgets('raising min preserves quantity until the next increase', (
      tester,
    ) async {
      final changes = <int>[];
      var removals = 0;
      Widget picker(int min) => seedAppSized(
        SeedQuantityPicker(
          key: const ValueKey('quantity'),
          min: min,
          max: 9,
          removable: true,
          onRemove: () => removals++,
          onValueChange: changes.add,
        ),
      );
      await tester.pumpWidget(picker(1));
      await tester.tap(increase);
      await tester.pump();
      await tester.tap(increase);
      await tester.pump();
      expect(find.text('3'), findsOneWidget);
      expect(changes, [2, 3]);

      await tester.pumpWidget(picker(5));
      expect(changes, [2, 3]);
      expect(find.text('3'), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      await tester.tap(decrease);
      expect(changes, [2, 3]);
      expect(removals, 0);

      await tester.tap(increase);
      await tester.pump();
      expect(changes, [2, 3, 5]);
      expect(find.text('5'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.delete_outline));
      expect(removals, 1);
      expect(changes, [2, 3, 5]);
    });
    testWidgets(
      'lowering max preserves the edited value until the next decrease',
      (tester) async {
        final changes = <int>[];
        Widget picker(int max, {int defaultValue = 2}) => seedAppSized(
          SeedQuantityPicker(
            key: const ValueKey('quantity'),
            max: max,
            defaultValue: defaultValue,
            onValueChange: changes.add,
          ),
        );
        await tester.pumpWidget(picker(9));
        expect(find.text('2'), findsOneWidget);
        await tester.tap(increase);
        await tester.pump();

        await tester.pumpWidget(picker(1, defaultValue: 1));
        expect(changes, [3]);
        expect(find.text('3'), findsOneWidget);
        await tester.tap(increase);
        expect(changes, [3]);

        await tester.pumpWidget(picker(9, defaultValue: 8));
        expect(find.text('3'), findsOneWidget);
        await tester.pumpWidget(picker(1, defaultValue: 1));
        await tester.tap(decrease);
        await tester.pump();
        expect(changes, [3, 1]);
        expect(find.text('1'), findsOneWidget);
      },
    );
    testWidgets('controlled quantity proposes without replacing parent value', (
      tester,
    ) async {
      final changes = <int>[];
      Widget picker(int min) => seedAppSized(
        SeedQuantityPicker(
          key: const ValueKey('controlled'),
          value: 3,
          min: min,
          max: 5,
          onValueChange: changes.add,
        ),
      );
      await tester.pumpWidget(picker(1));
      await tester.pumpWidget(picker(2));
      expect(find.text('3'), findsOneWidget);
      expect(changes, isEmpty);
      await tester.tap(increase);
      await tester.pump();
      expect(changes, [4]);
      expect(find.text('3'), findsOneWidget);
    });
  });

  group('large steps', () {
    testWidgets('a large portable step clamps in the tapped direction', (
      tester,
    ) async {
      final changes = <int>[];
      await tester.pumpWidget(
        koreanApp(
          SeedQuantityPicker(
            min: -9,
            max: 9,
            value: 1,
            step: 9007199254740991,
            onValueChange: changes.add,
          ),
        ),
      );

      await tester.tap(increase);
      await tester.tap(decrease);
      expect(changes, [9, -9]);
    });

    testWidgets('native overflow clamps to the requested bound', (
      tester,
    ) async {
      // Parse the native-only value so this test file also compiles for the web.
      final maxInt = int.parse('9223372036854775807');
      final changes = <int>[];
      Widget picker(int min, int max, int value) => koreanApp(
        SeedQuantityPicker(
          min: min,
          max: max,
          value: value,
          step: maxInt,
          onValueChange: changes.add,
        ),
      );

      await tester.pumpWidget(picker(0, 9, 1));
      await tester.tap(increase);
      await tester.pumpWidget(picker(-9, 0, -2));
      await tester.tap(decrease);
      expect(changes, [9, -9]);
    }, skip: kIsWeb);

    testWidgets('native steps can cross zero within very wide bounds', (
      tester,
    ) async {
      final maxInt = int.parse('9223372036854775807');
      final minInt = -maxInt - 1;
      final changes = <int>[];
      Widget picker(int value) => koreanApp(
        SeedQuantityPicker(
          min: minInt,
          max: maxInt,
          value: value,
          step: maxInt,
          onValueChange: changes.add,
        ),
      );

      await tester.pumpWidget(picker(-2));
      await tester.tap(increase);
      await tester.pumpWidget(picker(2));
      await tester.tap(decrease);
      expect(changes, [maxInt - 2, 2 - maxInt]);
    }, skip: kIsWeb);
  });

  group('bound validation', () {
    testWidgets('rejects a minimum greater than the maximum', (tester) async {
      Widget create() => SeedQuantityPicker(min: 2, max: 1);
      if (_assertsEnabled) {
        expect(create, throwsAssertionError);
      } else {
        await tester.pumpWidget(_host(create()));
        expect(tester.takeException(), _argumentNamed('min'));
      }
    });
  });
}

Widget _host(Widget child) => MaterialApp(
  theme: SeedThemeData.light().toThemeData(),
  home: Center(child: SizedBox(width: 360, child: child)),
);

bool get _assertsEnabled {
  var enabled = false;
  assert(enabled = true);
  return enabled;
}

Matcher _argumentNamed(String name) =>
    isA<ArgumentError>().having((error) => error.name, 'name', name);
