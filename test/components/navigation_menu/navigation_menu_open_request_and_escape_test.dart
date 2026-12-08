import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';

const _menuRoot = SeedNavigationMenuRoot(
  value: 'menu',
  trigger: SeedNavigationMenuTrigger(child: Text('Open flyout')),
  content: SeedNavigationMenuContent(
    children: [SeedNavigationMenuItem(label: 'Choice')],
  ),
);

Widget _host(Widget body) => MaterialApp(
  theme: SeedThemeData.light(fontFamily: seedTestFontFamily).toThemeData(),
  home: Scaffold(
    body: Padding(padding: const EdgeInsets.all(40), child: body),
  ),
);

bool _triggerHasFocus() =>
    FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<SeedNavigationMenuTrigger>() !=
    null;

void main() {
  setUpAll(loadSeedTestFonts);

  testWidgets('Escape closes the foreground Dialog before the flyout', (
    tester,
  ) async {
    final changes = <String?>[];
    final dismissals = <SeedOverlayDismissReason>[];
    await tester.pumpWidget(
      _host(SeedNavigationMenu(onValueChange: changes.add, child: _menuRoot)),
    );
    await tester.tap(find.text('Open flyout'));
    await tester.pumpAndSettle();
    expect(changes, ['menu']);
    expect(find.text('Choice').hitTestable(), findsOneWidget);

    final dialog = showSeedDialog<void>(
      context: tester.element(find.byType(SeedNavigationMenu)),
      child: const SeedDialog(
        title: 'Foreground Dialog',
        content: Text('Dialog content'),
      ),
      onDismissed: dismissals.add,
    );
    await tester.pumpAndSettle();
    expect(find.text('Foreground Dialog').hitTestable(), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Foreground Dialog'), findsNothing);
    expect(dismissals, [SeedOverlayDismissReason.escapeKey]);
    expect(changes, ['menu']);
    expect(find.text('Choice').hitTestable(), findsOneWidget);
    await dialog;

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(changes, ['menu', null]);
    expect(find.text('Choice'), findsNothing);
  });

  for (final moveFocus in [true, false]) {
    testWidgets('rejected keyboard request expires when focus '
        '${moveFocus ? 'moves to an input' : 'stays on the trigger'}', (
      tester,
    ) async {
      final outside = FocusNode();
      addTearDown(outside.dispose);
      final proposals = <String?>[];
      String? value;
      late StateSetter update;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SeedNavigationMenu(
                    controlled: true,
                    value: value,
                    onValueChange: proposals.add,
                    child: _menuRoot,
                  ),
                  TextField(focusNode: outside),
                ],
              );
            },
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_triggerHasFocus(), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(proposals, ['menu']);
      expect(find.text('Choice'), findsNothing);

      if (moveFocus) {
        outside.requestFocus();
        await tester.pump();
        expect(outside.hasPrimaryFocus, isTrue);
      }
      final expectedFocus = FocusManager.instance.primaryFocus;
      update(() => value = 'menu');
      await tester.pumpAndSettle();

      expect(find.text('Choice').hitTestable(), findsOneWidget);
      expect(FocusManager.instance.primaryFocus, same(expectedFocus));
      expect(proposals, ['menu']);
    });
  }

  testWidgets('parent acceptance still moves and restores focus', (
    tester,
  ) async {
    String? value;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (_, setState) => SeedNavigationMenu(
            controlled: true,
            value: value,
            onValueChange: (next) => setState(() => value = next),
            child: _menuRoot,
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(_triggerHasFocus(), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    final focusedItem = FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<SeedNavigationMenuItem>();
    expect(focusedItem?.label, 'Choice');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Choice'), findsNothing);
    expect(_triggerHasFocus(), isTrue);
  });

  test('the radius default and explicit arguments are BorderRadius', () {
    const trigger = SeedNavigationMenuTrigger(child: Text('Open'));
    final rounded = BorderRadius.circular(12);
    final custom = SeedNavigationMenuTrigger(
      focusBorderRadius: rounded,
      child: const Text('Open'),
    );

    expect(trigger.focusBorderRadius, BorderRadius.circular(4));
    expect(custom.focusBorderRadius, rounded);
  });
}
