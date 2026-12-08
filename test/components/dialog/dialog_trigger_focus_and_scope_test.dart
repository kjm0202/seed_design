import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

Widget _trigger(BuildContext context, bool open, VoidCallback toggle) =>
    TextButton(onPressed: toggle, child: const Text('Open'));

void main() {
  testWidgets('Tab wraps through the managed Dialog actions', (tester) async {
    final first = FocusNode();
    final second = FocusNode();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    await tester.pumpWidget(
      seedApp(
        SeedDialogTrigger(
          responsive: false,
          skipAnimation: true,
          triggerBuilder: _trigger,
          builder: (_) => SeedDialog(
            title: 'Dialog actions',
            showCloseButton: false,
            content: Row(
              children: [
                TextButton(
                  focusNode: first,
                  onPressed: () {},
                  child: const Text('First'),
                ),
                TextButton(
                  focusNode: second,
                  onPressed: () {},
                  child: const Text('Second'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    first.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(second.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(first.hasPrimaryFocus, isTrue);
  });

  testWidgets('scoped translations reach the Dialog close control', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedApp(
        SeedLocalizations(
          labels: const {SeedLabel.close: 'Fermer la fenêtre'},
          child: SeedLocalizations(
            labels: const {SeedLabel.cancel: 'Annuler'},
            child: SeedDialogTrigger(
              responsive: false,
              skipAnimation: true,
              triggerBuilder: _trigger,
              builder: (context) => SeedDialog(
                title: 'Scoped dialog',
                content: Text(
                  SeedLocalizations.label(context, SeedLabel.cancel),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Annuler'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Fermer la fenêtre'));
    await tester.pumpAndSettle();
    expect(find.text('Scoped dialog'), findsNothing);
  });

  for (final root in [true, false]) {
    testWidgets(
      'Dialog uses the selected Navigator when useRootNavigator=$root',
      (tester) async {
        final rootKey = GlobalKey<NavigatorState>();
        final localKey = GlobalKey<NavigatorState>();
        var shellTaps = 0;
        late NavigatorState owner;
        late ModalRoute<dynamic> route;
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: rootKey,
            theme: SeedThemeData.light().toThemeData(),
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  TextButton(
                    onPressed: () => shellTaps++,
                    child: const Text('Shell action'),
                  ),
                ],
              ),
              body: Center(
                child: SizedBox(
                  width: 500,
                  height: 360,
                  child: Navigator(
                    key: localKey,
                    onGenerateRoute: (_) => MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        body: SeedDialogTrigger(
                          useRootNavigator: root,
                          responsive: false,
                          closeOnInteractOutside: false,
                          skipAnimation: true,
                          triggerBuilder: _trigger,
                          builder: (context) {
                            owner = Navigator.of(context);
                            route = ModalRoute.of(context)!;
                            return const SeedDialog(
                              title: 'Nested dialog',
                              content: Text('Message'),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(owner, root ? rootKey.currentState : localKey.currentState);
        await tester.tapAt(tester.getCenter(find.text('Shell action')));
        await tester.pumpAndSettle();
        expect(shellTaps, root ? 0 : 1);
        expect(route.isCurrent, isTrue);
        owner.pop();
        await tester.pumpAndSettle();
        expect(find.text('Nested dialog'), findsNothing);
      },
    );
  }
}
