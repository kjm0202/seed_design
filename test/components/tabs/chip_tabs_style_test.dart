import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  for (final (size, minimum) in [
    (SeedTabsSize.small, 32.0),
    (SeedTabsSize.medium, 36.0),
    (SeedTabsSize.large, 40.0),
  ]) {
    testWidgets(
      '$size chip tabs grow beyond their minimum height for large text',
      (tester) async {
        final tabs = SeedTabs(
          items: const [SeedTabItem(label: 'A')],
          selectedIndex: 0,
          size: size,
          variant: SeedTabsVariant.chipOutline,
          onTabSelected: (_) {},
        );
        await tester.pumpWidget(scaledApp(tabs));
        expect(tester.getSize(find.byType(SeedTabs)).height, minimum);
        await tester.pumpWidget(scaledApp(tabs, scale: 4));
        await tester.pumpAndSettle();
        final height = tester.getSize(find.byType(SeedTabs)).height;
        expect(height, greaterThan(minimum));
        expect(
          height,
          greaterThanOrEqualTo(tester.getSize(find.text('A')).height),
        );
      },
    );
  }

  testWidgets('outline chip tabs use neutralWeak only when unselected', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      await tester.pumpWidget(
        scaledApp(
          SeedTabs(
            items: const [
              SeedTabItem(label: 'A'),
              SeedTabItem(label: 'B'),
            ],
            selectedIndex: 0,
            variant: SeedTabsVariant.chipOutline,
            onTabSelected: (_) {},
          ),
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();
      Color border(String label) {
        final surface = tester.widget<DecoratedBox>(
          find
              .ancestor(
                of: find.text(label),
                matching: find.byType(DecoratedBox),
              )
              .first,
        );
        return ((surface.decoration as BoxDecoration).border! as Border)
            .top
            .color;
      }

      expect(
        border('B'),
        tester.element(find.text('B')).seedColor.stroke.neutralWeak,
      );
      expect(border('A'), Colors.transparent);
    }
  });
}
