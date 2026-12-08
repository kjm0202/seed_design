import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void _ignoreSelection(int _) {}

SeedSideNavigation navigation({String? selectedId, VoidCallback? onParent}) =>
    SeedSideNavigation(
      selectedId: selectedId,
      groups: [
        SeedSideNavGroup(
          items: [
            SeedSideNavItem(
              id: 'parent',
              label: 'Parent',
              onTap: onParent,
              subItems: const [SeedSideNavSubItem(id: 'child', label: 'Child')],
            ),
          ],
        ),
      ],
    );

void main() {
  testWidgets('bottom navigation accepts two destinations in a const call', (
    tester,
  ) async {
    const navigation = SeedBottomNavigation(
      currentIndex: 0,
      onTap: _ignoreSelection,
      items: [
        SeedBottomNavigationItem(icon: Icon(Icons.home), label: 'Home'),
        SeedBottomNavigationItem(icon: Icon(Icons.search), label: 'Search'),
      ],
    );

    await tester.pumpWidget(seedAppCentered(navigation));

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final count in [1, 6]) {
    testWidgets('bottom navigation rejects $count destinations at build', (
      tester,
    ) async {
      final navigation = SeedBottomNavigation(
        currentIndex: 0,
        onTap: _ignoreSelection,
        items: List.filled(
          count,
          const SeedBottomNavigationItem(icon: Icon(Icons.home), label: 'Home'),
        ),
      );

      await tester.pumpWidget(seedAppCentered(navigation));

      expect(
        tester.takeException(),
        isA<AssertionError>().having(
          (error) => error.message,
          'message',
          'Items length must be between 2 and 5.',
        ),
      );
    });
  }

  testWidgets(
    'bottom navigation skips disabled tabs and reads notification state',
    (tester) async {
      final changes = <int>[];
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        koreanAppCentered(
          SeedBottomNavigation(
            currentIndex: 0,
            onTap: changes.add,
            items: const [
              SeedBottomNavigationItem(icon: Icon(Icons.home), label: 'Home'),
              SeedBottomNavigationItem(
                icon: Icon(Icons.lock),
                label: 'Locked',
                enabled: false,
              ),
              SeedBottomNavigationItem(
                icon: Icon(Icons.chat),
                label: 'Chat',
                notificationCount: 120,
              ),
              SeedBottomNavigationItem(
                icon: Icon(Icons.notifications),
                label: 'News',
                showNotificationDot: true,
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('Locked'));
      expect(changes, isEmpty);
      final locked = tester.getSemantics(find.bySemanticsLabel('Locked'));
      expect(
        locked,
        matchesSemantics(
          label: 'Locked',
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
          hasSelectedState: true,
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Chat')).value,
        '읽지 않은 알림 120개',
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('News')).value,
        '새 알림 있음',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(changes, [2]);
      semantics.dispose();
    },
  );

  testWidgets(
    'five narrow destinations grow and retain one full tap target each',
    (tester) async {
      final changes = <int>[];
      final navigation = SeedBottomNavigation(
        currentIndex: 0,
        onTap: changes.add,
        items: const [
          SeedBottomNavigationItem(icon: Icon(Icons.home), label: 'Home'),
          SeedBottomNavigationItem(
            icon: Icon(Icons.search),
            label: 'Find local chats',
            notificationCount: 12,
          ),
          SeedBottomNavigationItem(icon: Icon(Icons.mail), label: 'Mail'),
          SeedBottomNavigationItem(icon: Icon(Icons.person), label: 'Me'),
          SeedBottomNavigationItem(
            icon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      );

      Future<void> showAt(double scale) => tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: const [Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: Center(
              child: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: SizedBox(width: 320, child: navigation),
              ),
            ),
          ),
        ),
      );

      final bar = find.byType(SeedBottomNavigation);
      final shortLabel = find.text('Me');
      final longLabel = find.text('Find local chats');
      final badge = find.text('12');
      await showAt(1);
      final baseBar = tester.getSize(bar);
      final baseLabel = tester.getSize(shortLabel);
      final baseBadge = tester.getSize(badge);
      expect(baseBar, const Size(320, 57));

      await showAt(2);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(bar).height, greaterThan(baseBar.height));
      expect(tester.getSize(shortLabel).height, greaterThan(baseLabel.height));
      expect(
        tester.getSize(longLabel).height,
        greaterThan(tester.getSize(shortLabel).height),
      );
      expect(tester.getSize(badge), baseBadge);
      final barRect = tester.getRect(bar);
      expect(tester.getRect(longLabel).bottom, lessThan(barRect.bottom));
      final destination = tester.getSemantics(
        find.bySemanticsLabel('Find local chats'),
      );
      expect(destination.rect.width, 64);
      expect(destination.rect.height, barRect.height - 1);
      await tester.tapAt(Offset(barRect.left + 3.5 * 64, barRect.bottom - 2));
      expect(changes, [3]);
    },
  );
}
