import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

void _noop() {}

void main() {
  final backButton = find.byIcon(Icons.chevron_left_rounded);

  testWidgets('the same app bar follows Scaffold drawer availability', (
    tester,
  ) async {
    const appBar = SeedTopNavigation(titleText: 'Details');
    final scaffoldKey = GlobalKey<ScaffoldState>();
    late StateSetter updateScaffold;
    var hasDrawer = false;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            updateScaffold = setState;
            return Scaffold(
              key: scaffoldKey,
              appBar: appBar,
              drawer: hasDrawer ? const Drawer(child: Text('Menu')) : null,
            );
          },
        ),
      ),
    );
    final appBarElement = tester.element(find.byType(SeedTopNavigation));
    final drawerButton = find.byType(DrawerButton);
    expect(drawerButton, findsNothing);

    updateScaffold(() => hasDrawer = true);
    await tester.pumpAndSettle();
    expect(tester.element(find.byType(SeedTopNavigation)), same(appBarElement));
    expect(drawerButton, findsOneWidget);
    await tester.tap(drawerButton);
    await tester.pumpAndSettle();
    expect(scaffoldKey.currentState!.isDrawerOpen, isTrue);
    expect(find.text('Menu').hitTestable(), findsOneWidget);

    scaffoldKey.currentState!.closeDrawer();
    await tester.pumpAndSettle();
    updateScaffold(() => hasDrawer = false);
    await tester.pumpAndSettle();
    expect(tester.element(find.byType(SeedTopNavigation)), same(appBarElement));
    expect(drawerButton, findsNothing);
    expect(backButton, findsNothing);
  });

  testWidgets('local history changes the back button only when requested', (
    tester,
  ) async {
    late ModalRoute<void> route;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            route = ModalRoute.of<void>(context)!;
            return const Scaffold(appBar: SeedTopNavigation(titleText: 'Root'));
          },
        ),
      ),
    );
    expect(backButton, findsNothing);

    final removed = <String>[];
    route.addLocalHistoryEntry(
      LocalHistoryEntry(
        impliesAppBarDismissal: false,
        onRemove: () => removed.add('non-dismissing'),
      ),
    );
    await tester.pumpAndSettle();
    expect(route.canPop, isTrue);
    expect(route.impliesAppBarDismissal, isFalse);
    expect(backButton, findsNothing);

    route.addLocalHistoryEntry(
      LocalHistoryEntry(onRemove: () => removed.add('dismissing')),
    );
    await tester.pumpAndSettle();
    expect(route.canPop, isTrue);
    expect(route.impliesAppBarDismissal, isTrue);
    expect(backButton, findsOneWidget);

    await tester.tap(backButton);
    await tester.pumpAndSettle();
    expect(removed, ['dismissing']);
    expect(route.canPop, isTrue);
    expect(route.impliesAppBarDismissal, isFalse);
    expect(backButton, findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(removed, ['dismissing', 'non-dismissing']);
    expect(find.text('Root'), findsOneWidget);
  });

  testWidgets('a drawer takes priority over back on a pushed route', (
    tester,
  ) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: navigatorKey, home: const Text('Home')),
    );
    late StateSetter updateScaffold;
    var hasDrawer = true;
    navigatorKey.currentState!.push<void>(
      MaterialPageRoute<void>(
        builder: (context) => StatefulBuilder(
          builder: (context, setState) {
            updateScaffold = setState;
            return Scaffold(
              appBar: const SeedTopNavigation(titleText: 'Details'),
              drawer: hasDrawer ? const Drawer() : null,
              endDrawer: const Drawer(),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(DrawerButton), findsOneWidget);
    expect(find.byType(EndDrawerButton), findsOneWidget);
    expect(backButton, findsNothing);

    updateScaffold(() => hasDrawer = false);
    await tester.pumpAndSettle();
    expect(find.byType(DrawerButton), findsNothing);
    expect(find.byType(EndDrawerButton), findsOneWidget);
    expect(backButton, findsOneWidget);
    await tester.tap(backButton);
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('scope notifies mounted actions of platform and tone changes', (
    tester,
  ) async {
    final scopes = <SeedTopNavigationScope>[];
    var platform = SeedTopNavigationPlatform.android;
    var tone = SeedTopNavigationButtonTone.layer;
    late StateSetter updateBar;
    final action = Builder(
      builder: (context) {
        scopes.add(SeedTopNavigationScope.maybeOf(context)!);
        return const SeedTopNavigationTextButton(
          text: 'A long navigation action',
          onPressed: _noop,
        );
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            updateBar = setState;
            return Scaffold(
              appBar: SeedTopNavigation(
                centerTitle: false,
                platform: platform,
                tone: tone,
                actions: [action],
              ),
            );
          },
        ),
      ),
    );

    final button = find.byType(SeedTopNavigationTextButton);
    final buttonElement = tester.element(button);
    expect(scopes, hasLength(1));
    expect(tester.getSize(button).width, greaterThan(96));

    updateBar(() => platform = SeedTopNavigationPlatform.cupertino);
    await tester.pumpAndSettle();
    expect(scopes, hasLength(2));
    expect(scopes[1].tone, scopes[0].tone);
    expect(tester.element(button), same(buttonElement));
    expect(tester.getSize(button).width, 96);

    updateBar(() => tone = SeedTopNavigationButtonTone.transparent);
    await tester.pumpAndSettle();
    expect(scopes, hasLength(3));
    expect(scopes[2].tone, SeedTopNavigationButtonTone.transparent);
    expect(tester.element(button), same(buttonElement));
    expect(tester.getSize(button).width, 96);
  });
}
