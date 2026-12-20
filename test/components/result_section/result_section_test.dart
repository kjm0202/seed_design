import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';

void main() {
  setUpAll(loadSeedTestFonts);

  testWidgets('formatted title and body inherit their section styles', (
    tester,
  ) async {
    const title = TextSpan(text: 'Done');
    const body = TextSpan(
      text: 'Order ',
      children: [
        TextSpan(
          text: '12',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: SeedThemeData.light().toThemeData(),
        home: const Scaffold(
          body: SeedResultSection(titleSpan: title, descriptionSpan: body),
        ),
      ),
    );
    final heading = tester.widget<Text>(find.text('Done'));
    final description = tester.widget<Text>(find.text('Order 12'));
    expect(heading.textSpan, title);
    expect(description.textSpan, body);
    expect(heading.style!.fontSize, greaterThan(description.style!.fontSize!));
  });

  for (final size in SeedResultSectionSize.values) {
    testWidgets(
      '$size retains empty description gap and offsets the secondary action padding',
      (tester) async {
        var taps = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: SeedThemeData.light().toThemeData(),
            home: Scaffold(
              body: SeedResultSection(
                title: 'Done',
                size: size,
                primaryActionLabel: 'OK',
                secondaryActionLabel: 'More',
                onPrimaryAction: () {},
                onSecondaryAction: () => taps++,
              ),
            ),
          ),
        );
        final actions = find.byType(SeedPressable);
        final primary = tester.getRect(actions.first);
        final secondary = tester.getRect(actions.last);
        expect(
          primary.top - tester.getRect(find.text('Done')).bottom,
          size == SeedResultSectionSize.large ? 40 : 32,
        );
        expect(secondary.top - primary.bottom, 12);
        await tester.tapAt(secondary.topCenter + const Offset(0, 2));
        expect(taps, 1);
      },
    );
  }

  testWidgets(
    'a section inside a screen gutter can use the available text width',
    (tester) async {
      const title = '주변에 등록된 매물이 없습니다';
      const description = '동네 범위를 넓혀서 검색하거나 키워드 알림을 설정해보세요.';
      const sectionKey = Key('result');
      final seed = SeedThemeData.light(fontFamily: seedTestFontFamily);

      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final width in [360.0, 400.0]) {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 640);
        await tester.pumpWidget(
          MaterialApp(
            theme: seed.toThemeData(),
            home: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(SeedDimension.x4),
                child: SeedResultSection(
                  key: sectionKey,
                  padding: EdgeInsets.symmetric(vertical: SeedDimension.x4),
                  title: title,
                  description: description,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final text = find.text(title);
        // Real Korean glyphs must fit one line when the screen has enough width.
        expect(
          tester.getSize(text).height,
          closeTo(SeedLineHeight.t8, 0.01),
          reason: 'viewport $width',
        );
        expect(tester.getRect(text).left, greaterThanOrEqualTo(16));
        expect(tester.getRect(text).right, lessThanOrEqualTo(width - 16));
        expect(tester.takeException(), isNull);
      }
    },
  );
}
