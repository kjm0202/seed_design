import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

void main() {
  setUpAll(() async {
    final font = FontLoader('WantedSans')
      ..addFont(rootBundle.load('assets/fonts/WantedSansVariable.ttf'));
    await font.load();
  });

  testWidgets('/responsive-dialog actions at 970×443 and 2× text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(970, 443);
    tester.platformDispatcher.defaultRouteNameTestValue = '/404';
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(const StackflowSpaApp());
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    final result = navigator.pushNamed('/responsive-dialog');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final dialog = find.byType(SeedDialog);
    expect(dialog, findsOneWidget);
    final card = tester.getRect(
      find.descendant(of: dialog, matching: find.byType(Material)).first,
    );
    Future<void> reveal(Finder target) async {
      for (var i = 0; i < 8 && target.hitTestable().evaluate().isEmpty; i++) {
        await tester.dragFrom(
          Offset(card.left + 8, card.bottom - 24),
          const Offset(0, -80),
        );
        await tester.pumpAndSettle();
      }
      expect(target.hitTestable(), findsOneWidget);
    }

    final large = find.text('Large');
    await reveal(large);
    await tester.tap(large);
    await tester.pumpAndSettle();
    expect(tester.widget<SeedDialog>(dialog).size, SeedDialogSize.large);
    final confirm = find.widgetWithText(SeedButton, '확인');
    await reveal(confirm);
    expect(find.widgetWithText(SeedButton, '취소').hitTestable(), findsOneWidget);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    await result;
    expect(dialog, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
