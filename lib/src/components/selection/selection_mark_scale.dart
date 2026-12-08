import 'package:flutter/widgets.dart';

import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/motion/seed_motion.dart';

/// A list row already scales its entire content, including selection marks.
class ListRowMarkScope extends InheritedWidget {
  /// Marks [child] as part of a list row's scaled content.
  const ListRowMarkScope({super.key, required super.child});

  @override
  bool updateShouldNotify(ListRowMarkScope oldWidget) => false;
}

/// Resolves scale where the mark is mounted, including marks passed to a row builder.
class SelectionMarkScale extends StatelessWidget {
  /// Scales [child] on press unless a list row already provides that feedback.
  const SelectionMarkScale({
    super.key,
    required this.size,
    required this.pressed,
    required this.child,
  });

  /// Unscaled dimensions used by the SEED feedback formula.
  final Size size;

  /// Whether the control is actively pressed (not just hovered).
  final bool pressed;

  /// The mark graphic, including its own state transitions.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final inRow =
        context.dependOnInheritedWidgetOfExactType<ListRowMarkScope>() != null;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return AnimatedScale(
      scale: pressed && !inRow
          ? SeedScaleCalculator.calculateScale(
              width: size.width,
              height: size.height,
              disableAnimations: reduce,
            )
          : 1,
      duration: reduce ? Duration.zero : SeedDuration.pressedScale,
      curve: SeedCurves.pressedScale,
      child: child,
    );
  }
}
