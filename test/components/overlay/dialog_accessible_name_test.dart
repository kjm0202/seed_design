import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Future<SemanticsData> _pumpDialog(WidgetTester tester, Widget dialog) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: dialog)));
  await tester.pumpAndSettle();
  final data = find.semantics
      .byPredicate((node) {
        final role = node.getSemanticsData().role;
        return role == SemanticsRole.dialog ||
            role == SemanticsRole.alertDialog;
      })
      .evaluate()
      .single
      .getSemanticsData();
  expect(
    data.role,
    dialog is SeedAlertDialog
        ? SemanticsRole.alertDialog
        : SemanticsRole.dialog,
  );
  expect(data.flagsCollection.scopesRoute, isTrue);
  return data;
}

void _expectName(SemanticsData dialog, String name, String description) {
  expect(dialog.label, kIsWeb ? name : '');
  expect(dialog.flagsCollection.namesRoute, kIsWeb && name.isNotEmpty);
  expect(dialog.hint, kIsWeb ? description : '');
}

void main() {
  for (final alert in [false, true]) {
    final type = alert ? 'SeedAlertDialog' : 'SeedDialog';
    Widget build(String title, {Widget? header}) => alert
        ? SeedAlertDialog(
            title: title,
            header: header,
            description: 'Details',
            confirmText: 'Continue',
          )
        : SeedDialog(
            title: title,
            header: header,
            description: 'Details',
            content: const Text('Body'),
          );

    testWidgets(
      '$type keeps the route name separate from the heading and description',
      (tester) async {
        for (final title in ['First', 'Updated']) {
          final dialog = await _pumpDialog(tester, build(title));
          _expectName(dialog, title, 'Details');
          final heading = tester
              .getSemantics(find.text(title))
              .getSemanticsData();
          expect(heading.label, title);
          expect(heading.flagsCollection.namesRoute, !kIsWeb);
          if (!alert) expect(heading.flagsCollection.isHeader, isTrue);
          if (alert) expect(heading.headingLevel, 2);
          expect(find.semantics.byLabel('Details'), findsOne);
          if (alert) expect(find.semantics.byLabel('Continue'), findsOne);
        }
      },
    );

    testWidgets('$type uses only the rendered header and supporting text', (
      tester,
    ) async {
      final description = alert ? 'Details' : '';
      for (final (header, name) in <(Widget, String)>[
        (const Text('Replacement'), 'Replacement'),
        (const Text('Short', semanticsLabel: 'Full name'), 'Full name'),
        (const SizedBox.shrink(), ''),
      ]) {
        final dialog = await _pumpDialog(
          tester,
          build('Hidden', header: header),
        );
        _expectName(dialog, name, description);
        expect(find.semantics.byLabel('Hidden'), findsNothing);
        expect(
          find.semantics.byLabel('Details'),
          alert ? findsOne : findsNothing,
        );
      }
    });

    testWidgets('$type ignores whitespace when naming the web route', (
      tester,
    ) async {
      _expectName(await _pumpDialog(tester, build('  ')), '', 'Details');
    });
  }

  testWidgets('SeedDialog never uses a description as the title', (
    tester,
  ) async {
    final dialog = await _pumpDialog(
      tester,
      const SeedDialog(description: 'Details', content: Text('Body')),
    );
    _expectName(dialog, '', 'Details');
    expect(find.semantics.byLabel('Details'), findsOne);
  });
}
