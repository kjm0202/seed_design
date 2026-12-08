import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

void main() {
  for (final width in [390.0, 800.0]) {
    testWidgets('AppScreen lists both navigation examples at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const StackflowSpaApp());
      await tester.pumpAndSettle();

      final appScreen = find
          .ancestor(
            of: find.text('@stackflow/plugin-basic-ui'),
            matching: find.byType(ClipRRect),
          )
          .first;
      final rows = tester.widgetList<SeedListItem>(
        find.descendant(of: appScreen, matching: find.byType(SeedListItem)),
      );
      expect(
        rows
            .map((row) => row.titleText)
            .skipWhile((title) => title != '@stackflow/plugin-basic-ui')
            .take(5),
        [
          '@stackflow/plugin-basic-ui',
          '중복 pop 가드',
          '스와이프백 키보드',
          'animate: false 밀림 버그',
          '홈 다시 push (깊이: 0)',
        ],
      );

      for (final (title, path) in [
        ('중복 pop 가드', '/pop-test'),
        ('animate: false 밀림 버그', '/animate-false-test'),
      ]) {
        final row = find.text(title);
        expect(row, findsOneWidget);
        await Scrollable.ensureVisible(tester.element(row), alignment: 0.45);
        await tester.pumpAndSettle();
        await tester.tap(row);
        await tester.pumpAndSettle();

        final topNavigation = find.byType(SeedTopNavigation);
        expect(topNavigation, findsOneWidget);
        expect(
          ModalRoute.of(tester.element(topNavigation))?.settings.name,
          path,
        );
        expect(find.text('구현되지 않은 예제입니다.'), findsNothing);

        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(row, findsOneWidget);
      }
    });
  }
}
