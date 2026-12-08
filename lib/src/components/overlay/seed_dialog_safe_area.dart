import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Centers a dialog on the viewport while clearing either vertical safe inset.
class SeedDialogSafeArea extends StatelessWidget {
  /// Insets the route or an inline dialog surface.
  const SeedDialogSafeArea({super.key, required this.child});

  /// The dialog contents laid out inside the safe area.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    return SafeArea(
      // With an IME open, leave the space above it available to the card.
      minimum: viewInsets.vertical == 0
          ? EdgeInsets.symmetric(
              vertical: math.max(padding.top, padding.bottom),
            )
          : EdgeInsets.zero,
      child: child,
    );
  }
}
