import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

void main() {
  testWidgets('start-aligned title keeps its inset in LTR and RTL', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    const title = 'Directional title';
    final startInsets = <TextDirection, double>{};
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: direction,
            child: const Scaffold(
              appBar: SeedTopNavigation(
                platform: SeedTopNavigationPlatform.android,
                automaticallyImplyLeading: false,
                centerTitle: false,
                titleText: title,
              ),
            ),
          ),
        ),
      );

      final bar = tester.getRect(find.byType(SeedTopNavigation));
      final label = tester.getRect(find.text(title));
      startInsets[direction] = direction == TextDirection.ltr
          ? label.left - bar.left
          : bar.right - label.right;
    }

    expect(startInsets, {TextDirection.ltr: 18.0, TextDirection.rtl: 18.0});
  });
}
