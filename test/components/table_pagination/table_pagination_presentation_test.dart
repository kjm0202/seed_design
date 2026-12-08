import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  for (final dark in [false, true]) {
    final theme = dark ? 'dark' : 'light';
    for (final (total, showRangeSelect, rangeDescription) in [
      (80, true, '/ 총 80개'),
      (80, false, '11-20 / 총 80개'),
      (null, true, '11-20'),
    ]) {
      testWidgets('keeps static label colors in $theme for $rangeDescription', (
        tester,
      ) async {
        final changes = <SeedTablePaginationValue>[];
        Future<void> mount({required bool disabled}) async {
          await tester.pumpWidget(
            scaledApp(
              SeedTablePagination(
                defaultPage: 2,
                totalItems: total,
                showRangeSelect: showRangeSelect,
                disabled: disabled,
                onValueChange: (value, _) => changes.add(value),
              ),
              dark: dark,
            ),
          );
          await tester.pumpAndSettle();
        }

        Color? renderedColor(Finder label) =>
            (tester.renderObject<RenderParagraph>(label).text as TextSpan)
                .style
                ?.color;

        final rowsLabel = find.text('씩 보기');
        final rangeLabel = find.text(rangeDescription);
        await mount(disabled: false);
        final neutral = tester.element(rowsLabel).seedColor.fg.neutral;
        final enabledColors = [
          renderedColor(rowsLabel),
          renderedColor(rangeLabel),
        ];
        expect(enabledColors, [neutral, neutral]);

        await mount(disabled: true);
        expect([
          renderedColor(rowsLabel),
          renderedColor(rangeLabel),
        ], enabledColors);
        final selects = find.byType(SeedSelect<int>);
        expect(
          selects,
          findsNWidgets(total != null && showRangeSelect ? 2 : 1),
        );
        for (final select in tester.widgetList<SeedSelect<int>>(selects)) {
          expect(select.enabled, isFalse);
        }

        await tester.tap(find.byIcon(Icons.chevron_left));
        await tester.tap(find.byIcon(Icons.chevron_right));
        await tester.pumpAndSettle();
        expect(changes, isEmpty);
      });
    }
  }

  for (final direction in TextDirection.values) {
    testWidgets('keeps a 16px group gap in $direction', (tester) async {
      await tester.pumpWidget(
        scaledApp(
          SizedBox(
            width: 210,
            child: Directionality(
              textDirection: direction,
              child: const SeedTablePagination(totalItems: 80, defaultPage: 2),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final selects = find.byType(SeedSelect<int>);
      expect(selects, findsNWidgets(2));
      final suffix = tester.getRect(find.text('씩 보기'));
      final rangeSelect = tester.getRect(selects.last);
      final gap = direction == TextDirection.ltr
          ? rangeSelect.left - suffix.right
          : suffix.left - rangeSelect.right;
      expect(gap, closeTo(16, 0.01));
      expect(tester.takeException(), isNull);
    });
  }

  group('Labels and text scaling', () {
    testWidgets('positions translated range and row-count slots', (
      tester,
    ) async {
      const labels = {
        SeedLabel.paginationTotal: '총 {total}개 중 {range} 표시',
        SeedLabel.rowsPerPageSuffix: '페이지당 {rowsPerPage}씩 보기',
      };
      for (final showRangeSelect in [false, true]) {
        await tester.pumpWidget(
          koreanApp(
            SeedLocalizations(
              labels: labels,
              child: SeedTablePagination(
                key: ValueKey(showRangeSelect),
                totalItems: 100,
                showRangeSelect: showRangeSelect,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        double x(String text) => tester.getCenter(find.text(text)).dx;

        expect(x('페이지당'), lessThan(x('10개')));
        expect(x('10개'), lessThan(x('씩 보기')));
        if (showRangeSelect) {
          expect(x('총 100개 중'), lessThan(x('1-10')));
          expect(x('1-10'), lessThan(x('표시')));
        } else {
          expect(find.text('총 100개 중 1-10 표시'), findsOneWidget);
        }

        await tester.tap(find.text('10개'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('25개'));
        await tester.pumpAndSettle();
        expect(x('페이지당'), lessThan(x('25개')));
        if (showRangeSelect) {
          await tester.tap(find.text('1-25'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('26-50'));
          await tester.pumpAndSettle();
          expect(x('총 100개 중'), lessThan(x('26-50')));
        }
      }
    });

    testWidgets(
      'preserves legacy translations and the layout for an unknown total',
      (tester) async {
        const labels = {
          SeedLabel.paginationTotal: '총 {total}개 중',
          SeedLabel.rowsPerPageSuffix: '페이지당',
        };
        await tester.pumpWidget(
          koreanApp(
            const SeedLocalizations(
              labels: labels,
              child: SeedTablePagination(
                totalItems: 100,
                showRangeSelect: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('1-10 총 100개 중'), findsOneWidget);
        expect(
          tester.getCenter(find.text('10개')).dx,
          lessThan(tester.getCenter(find.text('페이지당')).dx),
        );

        await tester.pumpWidget(
          koreanApp(
            const SeedLocalizations(
              labels: {
                SeedLabel.paginationTotal: '총 {total}개 중 {range}',
                SeedLabel.rowsPerPageSuffix: '페이지당 {rowsPerPage}',
              },
              child: SeedTablePagination(currentPageItemCount: 4),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('1-4'), findsOneWidget);
        expect(find.textContaining('총'), findsNothing);
        expect(find.byType(SeedSelect<int>), findsOneWidget);
        expect(
          tester.getCenter(find.text('페이지당')).dx,
          lessThan(tester.getCenter(find.text('10개')).dx),
        );
      },
    );

    testWidgets('places template slots in RTL reading order', (tester) async {
      await tester.pumpWidget(
        seedApp(
          const Directionality(
            textDirection: TextDirection.rtl,
            child: SeedLocalizations(
              labels: {
                SeedLabel.paginationTotal: 'المجموع {total} {range}',
                SeedLabel.rowsPerPageSuffix: 'لكل صفحة {rowsPerPage}',
              },
              child: SeedTablePagination(totalItems: 100),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      double x(String text) => tester.getCenter(find.text(text)).dx;
      expect(x('المجموع 100'), greaterThan(x('1-10')));
      expect(x('لكل صفحة'), greaterThan(x('10')));
    });
  });
}
