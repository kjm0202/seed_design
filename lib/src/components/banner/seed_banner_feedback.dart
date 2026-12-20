import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/gradient/seed_gradient.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../theme/seed_theme.dart';

/// The callout and page banner recipes both use CSS linear-gradient(88deg).
LinearGradient seedMagicBackground({
  required bool pressed,
  required bool isDark,
}) {
  final glow = pressed
      ? SeedGradients.glowMagicPressed(isDark: isDark)
      : SeedGradients.glowMagic(isDark: isDark);
  return LinearGradient(
    colors: glow.colors,
    stops: glow.stops,
    transform: const GradientRotation(-2 * math.pi / 180),
  );
}

/// Paint inside the press transform so keyboard activation scales the outline
/// together with the target. Foreground decoration leaves layout unchanged.
Widget seedBannerFocusRing(
  BuildContext context, {
  required BorderRadius radius,
  required bool inside,
  required Widget child,
}) {
  final focused = SeedInteractionState.maybeOf(context)?.focusVisible ?? false;
  final color = context.seedColor.stroke.focusRing;
  return AnimatedContainer(
    duration: MediaQuery.maybeDisableAnimationsOf(context) == true
        ? Duration.zero
        : SeedDuration.d3,
    curve: SeedCurves.easing,
    foregroundDecoration: BoxDecoration(
      borderRadius: radius,
      border: Border.all(
        color: focused ? color : color.withValues(alpha: 0),
        width: 2,
        strokeAlign: inside ? BorderSide.strokeAlignInside : 3,
      ),
    ),
    child: child,
  );
}
