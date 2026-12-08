import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  testWidgets(
    'positioner applies its anchor insets and honors the badge\'s own size',
    (tester) async {
      for (final (parent, child) in [
        (SeedNotificationBadgeSize.small, SeedNotificationBadgeSize.large),
        (SeedNotificationBadgeSize.large, SeedNotificationBadgeSize.small),
        (SeedNotificationBadgeSize.small, null),
      ]) {
        await tester.pumpWidget(
          koreanAppCentered(
            SeedNotificationBadgePositioner(
              size: parent,
              badge: SeedNotificationBadge(size: child, count: 3),
              child: const SizedBox.square(dimension: 40),
            ),
          ),
        );
        final anchor = tester.getRect(
          find.byType(SeedNotificationBadgePositioner),
        );
        final badge = tester.getRect(find.byType(SeedNotificationBadge));
        final smallPosition = parent == SeedNotificationBadgeSize.small;
        expect(badge.left, anchor.right - (smallPosition ? 7 : 8));
        expect(badge.bottom, anchor.top + (smallPosition ? 7 : 14));
        if ((child ?? parent) == SeedNotificationBadgeSize.large) {
          expect(find.text('3'), findsOneWidget);
          expect(badge.height, 18);
        } else {
          expect(find.text('3'), findsNothing);
          expect(badge.size, const Size.square(6));
        }
      }
    },
  );
}
