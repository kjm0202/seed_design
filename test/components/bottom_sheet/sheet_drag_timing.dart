import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show AnimatedContainer;
import 'package:seed_design/seed_design.dart' show SeedBottomSheet;

Finder get handle => find.descendant(
  of: find.byType(SeedBottomSheet),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is AnimatedContainer && widget.constraints?.maxWidth == 36,
  ),
);

// Settling the animation can leave the web drawer's 500 ms timer active.
Future<void> pumpPastWebDragLock(WidgetTester tester) async {
  if (kIsWeb) await tester.pump(const Duration(milliseconds: 500));
}
