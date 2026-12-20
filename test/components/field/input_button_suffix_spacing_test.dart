import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  for (final (size, gap) in [
    (SeedInputButtonSize.large, 10.0),
    (SeedInputButtonSize.medium, 8.0),
  ]) {
    testWidgets(
      '${size.name} separates the value from the clear button or icon',
      (tester) async {
        for (final clear in [false, true]) {
          await tester.pumpWidget(
            seedAppSized(
              SeedFieldButton(
                size: size,
                values: const ['value'],
                showValueChips: false,
                showClear: clear,
                prefixIcon: const Icon(Icons.star),
                prefixText: 'prefix',
                suffixIcon: const Icon(Icons.info),
              ),
            ),
          );
          final presses = tester.widgetList<SeedPressable>(
            find.byType(SeedPressable),
          );
          expect(
            presses.first.focusBorderRadius,
            size == SeedInputButtonSize.large
                ? SeedBorderRadius.r3
                : SeedBorderRadius.r2,
          );
          if (clear) {
            expect(presses.last.focusBorderRadius, SeedBorderRadius.full);
          }
          final value = tester.getRect(find.text('value'));
          expect(
            tester.getRect(find.text('prefix')).left -
                tester.getRect(find.byIcon(Icons.star)).right,
            closeTo(gap, .001),
          );
          final suffix = tester.getRect(find.byIcon(Icons.info));
          if (clear) {
            final center = tester.getCenter(find.byIcon(Icons.cancel));
            expect(center.dx - 12 - value.right, closeTo(gap, .001));
            expect(suffix.left - center.dx - 12, closeTo(gap, .001));
          } else {
            expect(suffix.left - value.right, closeTo(gap, .001));
          }
        }
      },
    );

    for (final dark in [false, true]) {
      testWidgets('${size.name} suffix gap with dark=$dark', (tester) async {
        await tester.pumpWidget(
          themedApp(
            SizedBox(
              width: 320,
              child: SeedInputButton(
                size: size,
                value: 'value',
                prefixText: 'prefix',
                suffixText: 'suffix',
                suffixIcon: const Icon(Icons.star),
                onPressed: () {},
              ),
            ),
            theme: (dark ? SeedThemeData.dark() : SeedThemeData.light())
                .toThemeData(),
          ),
        );

        final prefix = tester.getRect(find.text('prefix'));
        final value = tester.getRect(find.text('value'));
        final suffix = tester.getRect(find.text('suffix'));
        final icon = tester.getRect(find.byIcon(Icons.star));
        expect(value.left - prefix.right, closeTo(gap, 0.001));
        expect(icon.left - suffix.right, closeTo(gap, 0.001));
      });
    }
  }

  testWidgets('default suffix icon has the large gap', (tester) async {
    await tester.pumpWidget(
      seedAppSized(const SeedInputButton(value: 'value', suffixText: 'suffix')),
    );

    final suffix = tester.getRect(find.text('suffix'));
    final icon = tester.getRect(find.byIcon(Icons.keyboard_arrow_down));
    expect(icon.left - suffix.right, closeTo(10, 0.001));
  });

  testWidgets('FieldButton applies the gap to an explicit icon', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppSized(
        const SeedFieldButton(
          size: SeedInputButtonSize.medium,
          values: ['value'],
          suffixText: 'suffix',
          suffixIcon: Icon(Icons.star),
        ),
      ),
    );

    final suffix = tester.getRect(find.text('suffix'));
    final icon = tester.getRect(find.byIcon(Icons.star));
    expect(icon.left - suffix.right, closeTo(8, 0.001));
  });

  testWidgets('absent suffix icon adds no trailing gap', (tester) async {
    await tester.pumpWidget(
      seedAppSized(
        const SeedInputButton(
          value: 'value',
          suffixText: 'suffix',
          showDefaultSuffix: false,
        ),
      ),
    );

    expect(find.byIcon(Icons.keyboard_arrow_down), findsNothing);
    final button = tester.getRect(find.byType(SeedInputButton));
    final suffix = tester.getRect(find.text('suffix'));
    expect(button.right - suffix.right, closeTo(16, 0.001));
  });
}
