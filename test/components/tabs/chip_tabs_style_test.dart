import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  for (final variant in [
    SeedTabsVariant.chipSolid,
    SeedTabsVariant.chipOutline,
  ]) {
    for (final direction in TextDirection.values) {
      testWidgets('$variant short list starts at the $direction inset', (
        tester,
      ) async {
        await tester.pumpWidget(
          seedAppSized(
            Directionality(
              textDirection: direction,
              child: SeedTabsView(
                variant: variant,
                chipListPadding: const EdgeInsetsDirectional.only(
                  start: 20,
                  end: 8,
                ),
                items: const [SeedTabItem(label: 'A')],
                children: const [SizedBox(width: 50, height: 30)],
              ),
            ),
          ),
        );
        final view = tester.getRect(find.byType(SeedTabsView));
        final trigger = tester.getRect(find.widgetWithText(SeedPressable, 'A'));
        expect(
          direction == TextDirection.ltr
              ? trigger.left - view.left
              : view.right - trigger.right,
          20,
        );
      });
    }
    testWidgets(
      '$variant uses a pill focus ring and six pixels before the dot',
      (tester) async {
        await tester.pumpWidget(
          scaledApp(
            SeedTabs(
              items: const [SeedTabItem(label: 'A', showNotificationDot: true)],
              selectedIndex: 0,
              variant: variant,
              onTabSelected: (_) {},
            ),
          ),
        );
        final label = tester.getRect(find.text('A'));
        final dot = tester.getRect(find.byType(SeedNotificationBadge));
        expect(dot.left - label.right, closeTo(6, .01));
        final trigger = tester.widget<SeedPressable>(
          find.widgetWithText(SeedPressable, 'A'),
        );
        expect(trigger.focusBorderRadius, SeedBorderRadius.full);
      },
    );
  }

  testWidgets('zero chip counts reserve no space unless a dot is requested', (
    tester,
  ) async {
    await tester.pumpWidget(
      scaledApp(
        SeedTabs(
          items: const [
            SeedTabItem(label: 'Label'),
            SeedTabItem(label: 'Label', notificationCount: 0),
            SeedTabItem(
              label: 'Label',
              notificationCount: 0,
              showNotificationDot: true,
            ),
          ],
          selectedIndex: 0,
          variant: SeedTabsVariant.chipSolid,
          onTabSelected: (_) {},
        ),
      ),
    );
    final tabs = find.widgetWithText(SeedPressable, 'Label');
    final width = tester.getSize(tabs.at(0)).width;
    expect(tester.getSize(tabs.at(1)).width, width);
    expect(tester.getSize(tabs.at(2)).width, width + 12);
  });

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
