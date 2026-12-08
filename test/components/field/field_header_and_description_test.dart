import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

void main() {
  setUpAll(loadSeedTestFonts);

  for (final dark in [false, true]) {
    testWidgets('description icon follows the first line (dark: $dark)', (
      tester,
    ) async {
      const iconKey = Key('footer icon');
      const short = '도움말';
      const explicitLines = '첫 줄\n둘째 줄\n셋째 줄';
      const wrapped = '관심 분야를 최대 다섯 개까지 선택할 수 있습니다. 선택 항목은 언제든 수정할 수 있습니다.';

      for (final scale in [1.0, 2.0]) {
        for (final message in [short, explicitLines, wrapped]) {
          for (final error in [false, true]) {
            const icon = Icon(Icons.info_outline, key: iconKey);
            await tester.pumpWidget(
              scaledApp(
                SizedBox(
                  width: 180,
                  child: SeedField(
                    description: error ? null : message,
                    descriptionIcon: error ? null : icon,
                    errorMessage: error ? message : null,
                    errorIcon: error ? icon : null,
                    child: const SizedBox(height: 40),
                  ),
                ),
                scale: scale,
                dark: dark,
              ),
            );

            final text = find.text(message);
            if (message != short) {
              final paragraph = tester.renderObject<RenderParagraph>(text);
              expect(paragraph.size.height, greaterThan(19 * scale));
            }
            final inset =
                tester.getTopLeft(find.byKey(iconKey)).dy -
                tester.getTopLeft(text).dy;
            expect(
              inset,
              closeTo(1.5 * scale, 0.01),
              reason: '$message, scale: $scale, error: $error',
            );
          }
        }
      }
    });
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('FieldButton wraps a long indicator at text scale $scale', (
      tester,
    ) async {
      const fieldKey = Key('interest field');
      const labelText = '관심 분야';
      const long = '선택 사항 — 관심 분야를 최대 5개까지 선택할 수 있습니다';
      const longer = '$long. 선택 항목은 언제든 수정할 수 있습니다.';
      const short = '(선택)';
      var presses = 0;

      Future<void> pumpField(String indicator) async {
        await tester.pumpWidget(
          scaledApp(
            SizedBox(
              width: 320,
              child: SeedFieldButton(
                key: fieldKey,
                label: labelText,
                indicator: indicator,
                onPressed: () => presses++,
              ),
            ),
            scale: scale,
          ),
        );
        expect(tester.takeException(), isNull);
      }

      await pumpField(long);
      final field = tester.getRect(find.byKey(fieldKey));
      final indicator = tester.getRect(find.text(long));
      final trigger = find.byType(SeedInputButton);
      expect(indicator.left, greaterThanOrEqualTo(field.left));
      expect(indicator.right, lessThanOrEqualTo(field.right));
      expect(
        indicator.top,
        greaterThanOrEqualTo(tester.getBottomLeft(find.text(labelText)).dy),
      );
      expect(indicator.bottom, lessThan(tester.getTopLeft(trigger).dy));
      await tester.tap(trigger);
      expect(presses, 1);

      await pumpField(longer);
      final lines = tester.getRect(find.text(longer));
      expect(lines.right, lessThanOrEqualTo(field.right));

      await pumpField(short);
      final label = tester.getRect(find.text(labelText));
      final shortIndicator = tester.getRect(find.text(short));
      expect(lines.height, greaterThan(shortIndicator.height));
      expect(shortIndicator.left - label.right, closeTo(4 * scale, 0.01));
      expect(shortIndicator.center.dy, closeTo(label.center.dy, 0.01));
    });
  }
}
