import 'dart:ui' show PointerDeviceKind, Tristate;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

Tristate _focusOf(WidgetTester tester, String label) => tester
    .getSemantics(find.bySemanticsLabel(label))
    .getSemanticsData()
    .flagsCollection
    .isFocused;

void main() {
  testWidgets('keeps a scaled four-digit page on one line', (tester) async {
    await tester.runAsync(loadSeedTestFonts);
    final pages = <int>[];
    final pagination = SeedPagination(
      defaultPage: 1000,
      totalPages: 1001,
      onPageChanged: pages.add,
    );
    final pageText = find.text('1000');
    final pageButton = find.bySemanticsLabel('1000페이지');

    for (final scale in [1.0, 2.0]) {
      await tester.pumpWidget(
        scaledApp(SizedBox(width: 320, child: pagination), scale: scale),
      );
      await tester.pumpAndSettle();
      final paragraph = tester.renderObject<RenderParagraph>(pageText);
      final boxes = paragraph.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: 4),
      );

      expect(boxes.map((box) => box.top).toSet(), hasLength(1));
      expect(boxes.every((box) => box.bottom <= paragraph.size.height), isTrue);
      expect(paragraph.didExceedMaxLines, scale == 2);
      expect(tester.getSize(pageButton), const Size(40, 40));
    }
    expect(
      tester.renderObject<RenderParagraph>(pageText).overflow,
      TextOverflow.ellipsis,
    );

    final nextPage = find.bySemanticsLabel('1001페이지');
    await tester.tap(nextPage);
    expect(pages, [1001]);
  });

  testWidgets('keeps the clicked page focused when ellipses change', (
    tester,
  ) async {
    final pages = <int>[];
    await tester.pumpWidget(
      seedAppSized(
        SeedPagination(
          defaultPage: 3,
          totalPages: 100,
          pageLabelBuilder: (page) => 'Page $page',
          onPageChanged: pages.add,
        ),
        width: 390,
      ),
    );
    expect(find.byIcon(Icons.more_horiz), findsOneWidget);

    await tester.tap(find.text('4'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.more_horiz), findsNWidgets(2));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(pages, [4]);
    expect(_focusOf(tester, 'Page 4'), Tristate.isTrue);
  });

  testWidgets('keeps focus when the responsive page window changes', (
    tester,
  ) async {
    const pagination = SeedPagination(defaultPage: 5, totalPages: 100);
    await tester.pumpWidget(seedAppSized(pagination, width: 800));
    expect(find.text('100'), findsOneWidget);
    await tester.tap(find.text('5'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(_focusOf(tester, 'Page 5'), Tristate.isTrue);

    await tester.pumpWidget(seedAppSized(pagination, width: 390));
    await tester.pumpAndSettle();

    expect(find.text('100'), findsNothing);
    expect(_focusOf(tester, 'Page 5'), Tristate.isTrue);
  });

  testWidgets('keeps focus across the horizontal scroll threshold', (
    tester,
  ) async {
    const pagination = SeedPagination(defaultPage: 5, totalPages: 100);
    await tester.pumpWidget(seedAppSized(pagination, width: 120));
    await tester.tap(find.text('5'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(_focusOf(tester, 'Page 5'), Tristate.isTrue);

    for (final width in [110.0, 120.0]) {
      await tester.pumpWidget(seedAppSized(pagination, width: width));
      await tester.pumpAndSettle();

      expect(
        find.byType(SingleChildScrollView),
        width == 110 ? findsOneWidget : findsNothing,
      );
      expect(_focusOf(tester, 'Page 5'), Tristate.isTrue);
    }
  });

  group('Rapid page changes', () {
    testWidgets(
      'repeated Next taps before the next frame stop at the last page',
      (tester) async {
        final pages = <int>[];
        final changes = <SeedPageChange>[];
        await tester.pumpWidget(
          koreanAppCentered(
            SeedPagination(
              totalPages: 3,
              defaultPage: 2,
              onPageChanged: pages.add,
              onPageChange: changes.add,
            ),
          ),
        );

        final next = find.byIcon(Icons.chevron_right);
        await tester.tap(next);
        await tester.tap(next);
        await tester.pumpAndSettle();
        expect(pages, [3]);
        expect(changes.single.previousPage, 2);
        expect(changes.single.page, 3);
        expect(changes.single.reason, SeedPageChangeReason.next);
        final selected = tester.getSemantics(find.bySemanticsLabel('3페이지'));
        expect(
          selected.getSemanticsData().flagsCollection.isSelected,
          Tristate.isTrue,
        );
      },
    );
  });
}
