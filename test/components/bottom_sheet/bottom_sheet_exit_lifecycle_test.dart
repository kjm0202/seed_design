import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design/src/components/overlay/seed_sheet_exit_scope.dart';

import '../../support/seed_test_host.dart';

void main() {
  testWidgets('reopen drops the obsolete completion for the same sheet', (
    tester,
  ) async {
    final sheet = _SheetRoutes();
    await sheet.mount(tester);
    sheet.open('primary', 1);
    await tester.pumpAndSettle();

    sheet.close('primary', 1);
    await tester.pump();
    expect(sheet.results, ['primary/1:1']);
    expect(sheet.isMounted('primary', 1), isTrue);
    expect(sheet.exits, isEmpty);

    sheet.open('primary', 2);
    await tester.pumpAndSettle();
    expect(sheet.isMounted('primary', 1), isFalse);
    expect(sheet.isMounted('primary', 2), isTrue);
    expect(sheet.exits, isEmpty);

    sheet.close('primary', 2);
    await tester.pump();
    expect(sheet.results, ['primary/1:1', 'primary/2:2']);
    expect(sheet.isMounted('primary', 2), isTrue);
    expect(sheet.exits, isEmpty);
    await tester.pumpAndSettle();
    expect(sheet.exits, ['primary:[]']);
  });

  testWidgets('a zero-duration reopen waits for the old layer to leave', (
    tester,
  ) async {
    final sheet = _SheetRoutes();
    await sheet.mount(tester);
    sheet.open('primary', 1);
    await tester.pumpAndSettle();

    sheet.close('primary', 1);
    await tester.pump();
    sheet.open('primary', 2, skipAnimation: true);
    await tester.pump();
    sheet.close('primary', 2);
    await tester.pump();
    await tester.pump();
    expect(sheet.results, ['primary/1:1', 'primary/2:2']);
    expect(sheet.isMounted('primary', 1), isTrue);
    expect(sheet.isMounted('primary', 2), isFalse);
    expect(sheet.exits, isEmpty);
    await tester.pumpAndSettle();
    expect(sheet.exits, ['primary:[]']);
  });

  testWidgets('close, reopen, close reports only the final removal', (
    tester,
  ) async {
    final sheet = _SheetRoutes();
    await sheet.mount(tester);
    sheet.open('primary', 1);
    await tester.pumpAndSettle();

    sheet.close('primary', 1);
    await tester.pump();
    sheet.open('primary', 2);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(sheet.isMounted('primary', 1), isTrue);
    expect(sheet.isMounted('primary', 2), isTrue);
    sheet.close('primary', 2);
    await tester.pump();
    expect(sheet.results, ['primary/1:1', 'primary/2:2']);
    expect(sheet.exits, isEmpty);
    await tester.pumpAndSettle();
    expect(sheet.exits, ['primary:[]']);
  });

  testWidgets('a different logical sheet keeps its own completion', (
    tester,
  ) async {
    final sheet = _SheetRoutes();
    await sheet.mount(tester);
    sheet.open('primary', 1);
    await tester.pumpAndSettle();

    sheet.close('primary', 1);
    await tester.pump();
    sheet.open('secondary', 2);
    await tester.pumpAndSettle();
    expect(sheet.isMounted('secondary', 2), isTrue);
    expect(sheet.exits, ['primary:[]']);

    sheet.close('secondary', 2, remove: true);
    await tester.pumpAndSettle();
    expect(sheet.results, ['primary/1:1', 'secondary/2:2']);
    expect(sheet.exits, ['primary:[]', 'secondary:[]']);
  });
}

class _SheetRoutes {
  final _launchers = <String, BuildContext>{};
  final _routes = <String, ModalRoute<int>>{};
  final results = <String>[];
  final exits = <String>[];

  Future<void> mount(WidgetTester tester) => tester.pumpWidget(
    fontApp(
      Column(
        children: [
          for (final name in ['primary', 'secondary'])
            SeedSheetExitScope(
              onClosed: () {
                final stillMounted = [
                  for (final entry in _routes.entries)
                    if (entry.key.startsWith('$name/') &&
                        entry.value.overlayEntries.any(
                          (entry) => entry.mounted,
                        ))
                      entry.key,
                ];
                exits.add('$name:$stillMounted');
              },
              child: Builder(
                builder: (context) {
                  _launchers[name] = context;
                  return const SizedBox.shrink();
                },
              ),
            ),
        ],
      ),
    ),
  );

  void open(String name, int version, {bool skipAnimation = false}) {
    final label = '$name/$version';
    showSeedBottomSheet<int>(
      context: _launchers[name]!,
      routeSettings: RouteSettings(name: label),
      skipAnimation: skipAnimation,
      builder: (context) {
        _routes[label] = ModalRoute.of<int>(context)!;
        return SeedBottomSheet(
          title: label,
          content: const SizedBox(height: 200),
        );
      },
    ).then((result) => results.add('$label:$result'));
  }

  bool isMounted(String name, int version) =>
      _routes['$name/$version']!.overlayEntries.any((entry) => entry.mounted);

  void close(String name, int version, {bool remove = false}) {
    final route = _routes['$name/$version']!;
    if (remove) {
      route.navigator!.removeRoute(route, version);
    } else {
      expect(route.isCurrent, isTrue);
      route.navigator!.pop(version);
    }
  }
}
