import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

bool _cardHasFocus(WidgetTester tester, String title) =>
    Focus.of(tester.element(find.text(title))).hasPrimaryFocus;

void main() {
  testWidgets('keyed radio cards navigate in their new vertical order', (
    tester,
  ) async {
    final changes = <Object?>[];
    var order = ['A', 'B', 'C', 'D', 'E'];
    late StateSetter rebuild;
    await tester.pumpWidget(
      seedApp(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return SeedSelectBoxGroup.radio(
              defaultValue: 'B',
              onValueChange: changes.add,
              children: [
                for (final title in order)
                  SeedSelectBox(
                    key: ValueKey(title),
                    value: title,
                    title: title,
                    enabled: title != 'D' && title != 'E',
                  ),
              ],
            );
          },
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(_cardHasFocus(tester, 'B'), isTrue);
    final focusedNode = FocusManager.instance.primaryFocus;

    rebuild(() => order = ['D', 'C', 'B', 'A', 'E']);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus, same(focusedNode));
    for (var index = 1; index < order.length; index++) {
      expect(
        tester.getTopLeft(find.text(order[index])).dy,
        greaterThan(tester.getTopLeft(find.text(order[index - 1])).dy),
      );
    }

    final expectedChanges = <String>[];
    for (final (key, target) in [
      (LogicalKeyboardKey.arrowDown, 'A'),
      (LogicalKeyboardKey.arrowDown, 'C'),
      (LogicalKeyboardKey.arrowUp, 'A'),
      (LogicalKeyboardKey.home, 'C'),
      (LogicalKeyboardKey.end, 'A'),
      (LogicalKeyboardKey.arrowLeft, 'B'),
      (LogicalKeyboardKey.arrowRight, 'A'),
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expectedChanges.add(target);
      expect(changes, expectedChanges, reason: key.keyLabel);
      expect(_cardHasFocus(tester, target), isTrue, reason: key.keyLabel);
    }
  });

  testWidgets('wrapped cards use reordered RTL grid order for focus', (
    tester,
  ) async {
    final changes = <Object?>[];
    final cards = {
      for (final title in ['A', 'B', 'C', 'D'])
        title: Padding(
          key: ValueKey(title),
          padding: EdgeInsets.zero,
          child: SeedSelectBox(
            value: title,
            title: title,
            enabled: title != 'D',
          ),
        ),
    };
    var order = ['A', 'B', 'C', 'D'];
    late StateSetter rebuild;
    await tester.pumpWidget(
      seedApp(
        Directionality(
          textDirection: TextDirection.rtl,
          child: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return SeedSelectBoxGroup.radio(
                columns: 2,
                readOnly: true,
                onValueChange: changes.add,
                children: [for (final title in order) cards[title]!],
              );
            },
          ),
        ),
      ),
    );

    rebuild(() => order = ['D', 'C', 'B', 'A']);
    await tester.pumpAndSettle();
    final b = tester.getTopLeft(find.byKey(const ValueKey('B')));
    final c = tester.getTopLeft(find.byKey(const ValueKey('C')));
    expect(b.dx, greaterThan(c.dx));
    expect(b.dy, greaterThan(c.dy));

    for (final (key, target) in [
      (LogicalKeyboardKey.tab, 'C'),
      (LogicalKeyboardKey.arrowLeft, 'B'),
      (LogicalKeyboardKey.arrowRight, 'C'),
      (LogicalKeyboardKey.end, 'A'),
      (LogicalKeyboardKey.home, 'C'),
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(_cardHasFocus(tester, target), isTrue, reason: key.keyLabel);
    }
    expect(changes, isEmpty);
  });

  testWidgets('legacy group types work from the main package import', (
    tester,
  ) async {
    // ignore: deprecated_member_use, deprecated_member_use_from_same_package
    final coordinator = SeedSelectBoxFocusCoordinator()..selectedValue = 'A';
    final changes = <Object?>[];
    // ignore: deprecated_member_use, deprecated_member_use_from_same_package
    SeedSelectBoxGroupScope? inheritedScope;
    await tester.pumpWidget(
      seedApp(
        Focus(
          focusNode: coordinator.root,
          onKeyEvent: coordinator.onKey,
          // ignore: deprecated_member_use, deprecated_member_use_from_same_package
          child: SeedSelectBoxGroupScope(
            defaultLayout: SeedSelectBoxLayout.horizontal,
            isRadioGroup: true,
            selectedValue: 'A',
            enabled: true,
            readOnly: false,
            onSelect: changes.add,
            focusCoordinator: coordinator,
            child: Builder(
              builder: (context) {
                // ignore: deprecated_member_use, deprecated_member_use_from_same_package
                inheritedScope = SeedSelectBoxGroupScope.maybeOf(context);
                return const Column(
                  children: [
                    SeedSelectBox(title: 'A', value: 'A'),
                    SeedSelectBox(title: 'B', value: 'B'),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    expect(inheritedScope?.focusCoordinator, same(coordinator));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(_cardHasFocus(tester, 'A'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(_cardHasFocus(tester, 'B'), isTrue);
    expect(changes, ['B']);
    await tester.pumpWidget(const SizedBox.shrink());
    coordinator.dispose();
  });
}
