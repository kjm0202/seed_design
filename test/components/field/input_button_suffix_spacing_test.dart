import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  for (final (size, gap) in [
    (SeedInputButtonSize.large, 10.0),
    (SeedInputButtonSize.medium, 8.0),
  ]) {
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
