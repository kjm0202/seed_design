import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

const _options = [
  SeedSelectGroup(items: [SeedSelectItem(value: 1, label: 'Option')]),
];

void main() {
  for (final readOnly in [false, true]) {
    for (final legacy in [false, true]) {
      final state = readOnly ? 'read-only' : 'disabled';
      final alignment = legacy ? 'legacy absolute' : 'directional';
      testWidgets(
        'parent controls open state of a $state select with $alignment alignment',
        (tester) async {
          final values = <List<int>>[];
          final requests = <bool>[];
          Future<void> show(bool open) async {
            await tester.pumpWidget(
              seedAppSized(
                SeedSelect<int>(
                  groups: _options,
                  placeholder: 'Choose',
                  open: open,
                  enabled: readOnly,
                  readOnly: readOnly,
                  menuAlignment: legacy
                      ? Alignment.bottomLeft
                      : AlignmentDirectional.bottomStart,
                  onValueChange: values.add,
                  onOpenChange: (open, _) => requests.add(open),
                ),
              ),
            );
            await tester.pumpAndSettle();
          }

          await show(true);
          expect(find.text('Option'), findsOneWidget);
          await tester.tap(find.text('Option'));
          await tester.pumpAndSettle();
          expect(values, isEmpty);
          await show(false);
          expect(find.text('Option'), findsNothing);
          await tester.tap(find.text('Choose'));
          await tester.pumpAndSettle();
          expect(requests, isNot(contains(true)));
          expect(find.text('Option'), findsNothing);
          await show(true);
          expect(find.text('Option'), findsOneWidget);
        },
      );
    }
  }

  testWidgets('chevron rotates half a turn with easing on open and close', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppSized(
        const SeedSelect<int>(groups: _options, placeholder: 'Choose'),
      ),
    );
    for (final open in [true, false]) {
      await tester.tap(find.text('Choose'));
      await tester.pumpAndSettle();
      final rotation = tester.widget<AnimatedRotation>(
        find.byType(AnimatedRotation),
      );
      expect(rotation.turns, open ? .5 : 0);
      expect(rotation.duration, open ? SeedDuration.d3 : SeedDuration.d2);
      expect(rotation.curve, SeedCurves.easing);
    }
  });
}
