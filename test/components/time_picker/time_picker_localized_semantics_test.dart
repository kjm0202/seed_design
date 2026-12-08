import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  testWidgets(
    'announced hours and minutes match the localized visible digits',
    (tester) async {
      await tester.pumpWidget(
        seedAppSized(
          const SeedTimePicker(
            locale: Locale('ar', 'EG'),
            defaultValue: TimeOfDay(hour: 3, minute: 5),
          ),
        ),
      );
      for (final (name, text) in [('Hour', '٣'), ('Minute', '٠٥')]) {
        expect(find.text(text), findsOneWidget);
        expect(tester.getSemantics(find.bySemanticsLabel(name)).value, text);
      }
      expect(
        tester.getSemantics(find.bySemanticsLabel('Minute')).decreasedValue,
        '٠٠',
      );
    },
  );
}
