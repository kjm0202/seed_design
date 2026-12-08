import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

const _ms = Duration(milliseconds: 1);

Finder _paintedBox(WidgetTester tester, Finder root, Size size) => find
    .descendant(
      of: root,
      matching: find.byElementPredicate((element) {
        final widget = element.widget;
        final box = element.renderObject;
        return widget is DecoratedBox &&
            widget.position == DecorationPosition.background &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).color != null &&
            box is RenderBox &&
            box.hasSize &&
            box.size == size;
      }),
    )
    .first;

BoxDecoration _decoration(WidgetTester tester, Finder box) =>
    tester.widget<DecoratedBox>(box).decoration as BoxDecoration;

double _paintScale(WidgetTester tester, Finder target) {
  final box = tester.renderObject<RenderBox>(target);
  return (box.localToGlobal(const Offset(1, 0)) -
          box.localToGlobal(Offset.zero))
      .distance;
}

void main() {
  testWidgets(
    'selection marks scale with their row and shrink when pressed standalone',
    (tester) async {
      for (final kind in ['switch', 'radio', 'checkbox']) {
        final standalone = switch (kind) {
          'switch' => const SeedSwitchMark(),
          'radio' => SeedRadio<int>(
            value: 1,
            size: SeedRadioSize.large,
            onChanged: (_) {},
          ),
          _ => const SeedCheckbox(),
        };
        final row = switch (kind) {
          'switch' => SeedSwitchListItem(
            title: kind,
            value: false,
            onChanged: (_) {},
          ),
          'radio' => SeedRadioListItem<int>(
            title: kind,
            value: 1,
            onChanged: (_) {},
          ),
          _ => SeedListItem(titleText: kind, suffix: standalone, onTap: () {}),
        };
        final size = switch (kind) {
          'switch' => const Size(52, 32),
          'radio' => const Size.square(24),
          _ => const Size.square(20),
        };
        for (final nested in [false, true]) {
          final target = nested ? row : standalone;
          await tester.pumpWidget(seedAppSized(target));
          await tester.pumpAndSettle();
          final mark = _paintedBox(tester, find.byWidget(target), size);
          final gesture = await tester.startGesture(tester.getCenter(mark));
          await tester.pump(_ms * 110);
          await tester.pumpAndSettle();
          final scale = _paintScale(tester, mark);
          if (nested) {
            final rowScale = _paintScale(tester, find.text(kind));
            if (kind != 'checkbox') expect(rowScale, lessThan(1));
            expect(scale, closeTo(rowScale, 0.0001), reason: kind);
          } else {
            expect(scale, lessThan(1), reason: kind);
          }
          await gesture.up();
          await tester.pumpAndSettle();
        }
      }
    },
  );

  testWidgets('checkbox and radio fills interpolate through 150 ms', (
    tester,
  ) async {
    for (final radio in [false, true]) {
      Widget mark(bool checked) => radio
          ? SeedRadio<int>(
              value: 1,
              groupValue: checked ? 1 : 0,
              onChanged: (_) {},
            )
          : SeedCheckbox(checked: checked);
      final root = radio
          ? find.byType(SeedRadio<int>)
          : find.byType(SeedCheckbox);
      Color color() => _decoration(
        tester,
        _paintedBox(tester, root, const Size.square(20)),
      ).color!;
      await tester.pumpWidget(seedAppCentered(mark(false)));
      final start = color();
      await tester.pumpWidget(seedAppCentered(mark(true)));
      expect(color(), start);
      await tester.pump(_ms * 75);
      final mid = color();
      await tester.pump(_ms * 75);
      expect(mid, isNot(start));
      expect(mid, isNot(color()));
      expect(color(), tester.element(root).seedColor.bg.brandSolid);
    }
  });
}
