import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:material_ui/material_ui.dart';

import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../theme/seed_theme.dart';
import '../layout/seed_avatar.dart';
import 'avatar_stack_size_scope.dart';

/// Marks a wrapped avatar as responsible for clipping its own artwork.
///
/// Use this around a [Builder] or custom wrapper in [SeedAvatarStack.children]
/// to keep the badge visible and tappable outside the artwork circle.
/// The cell still uses the stack diameter.
class SeedAvatarStackItem extends StatelessWidget {
  /// Creates a stack cell without an extra circular clip.
  const SeedAvatarStackItem({super.key, required this.child});

  /// The wrapped avatar.
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// Avatar Stack component of SEED Design System.
///
/// Renders an overlapping horizontal stack of avatars with official negative gaps
/// and layer background separator strokes.
class SeedAvatarStack extends StatelessWidget {
  /// Items rendered in order, overlapping from start to end.
  ///
  /// [SeedAvatar] items use their own diameter or inherit it via
  /// [SeedAvatar.inheritSize]. Other widgets fill a square cell of [size].
  final List<Widget> children;

  /// Determines the inherited avatar diameter, cell size, overlap, and ring width.
  final SeedAvatarSize size;

  /// Limits displayed items. Null shows all [children].
  /// Zero and negative values hide every item and show the overflow badge
  /// when [children] is non-empty.
  final int? maxVisible;

  /// Custom badge for hidden entries; null displays their count as +N.
  final Widget? overflowBadge;

  /// Ring color separating overlapping avatars; null uses the layer background.
  final Color? strokeColor;

  /// Creates an overlapping avatar row with optional overflow count.
  const SeedAvatarStack({
    super.key,
    required this.children,
    this.size = SeedAvatarSize.size48,
    this.maxVisible,
    this.overflowBadge,
    this.strokeColor,
  });

  // Keep circular clipping for arbitrary content. An avatar under a gesture
  // or semantics wrapper already clips its artwork independently of its badge.
  static bool _wrapsAvatar(Widget? child) => switch (child) {
    SeedAvatar() || SeedAvatarStackItem() => true,
    InkResponse() => _wrapsAvatar(child.child),
    GestureDetector() => _wrapsAvatar(child.child),
    SeedPressable() => _wrapsAvatar(child.child),
    Focus() => _wrapsAvatar(child.child),
    ProxyWidget() => _wrapsAvatar(child.child),
    SingleChildRenderObjectWidget() => _wrapsAvatar(child.child),
    _ => false,
  };

  double get _gap {
    switch (size.dimension.toInt()) {
      case 20:
        return -5.0;
      case 24:
        return -6.0;
      case 36:
        return -8.0;
      case 42:
        return -10.0;
      case 48:
        return -12.0;
      case 56:
        return -13.0;
      case 64:
        return -16.0;
      case 80:
        return -20.0;
      case 96:
        return -24.0;
      case 108:
        return -27.0;
      default:
        return -(size.dimension * 0.25);
    }
  }

  double get _strokeWidth {
    switch (size.dimension.toInt()) {
      case 20:
      case 24:
        return 1.0;
      case 36:
      case 42:
      case 48:
        return 2.0;
      case 56:
      case 64:
        return 3.0;
      case 80:
        return 4.0;
      case 96:
      case 108:
        return 5.0;
      default:
        return 2.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final diameter = size.dimension;
    if (children.isEmpty) return SizedBox(width: 0, height: diameter);

    final visibleCount =
        maxVisible?.clamp(0, children.length) ?? children.length;
    final remaining = children.length - visibleCount;
    final colors = context.seedColor;
    final ring = BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(
        color: strokeColor ?? colors.bg.layerDefault,
        width: _strokeWidth,
        strokeAlign: BorderSide.strokeAlignOutside,
      ),
    );
    return AvatarStackSizeScope(
      size: size,
      child: OverflowBox(
        // Keep a single run, even when the parent is narrower than the stack.
        minWidth: 0,
        maxWidth: double.infinity,
        alignment: AlignmentDirectional.centerStart,
        fit: OverflowBoxFit.deferToChild,
        child: Wrap(
          spacing: _gap,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final item in children.take(visibleCount))
              DecoratedBox(
                // Match this wrapper on reorder without reusing a GlobalKey.
                key: item.key == null ? null : ValueKey(item.key),
                decoration: ring,
                child: item is SeedAvatar
                    ? item
                    : SizedBox.square(
                        dimension: diameter,
                        child: _wrapsAvatar(item)
                            ? item
                            : ClipOval(child: item),
                      ),
              ),
            if (remaining > 0)
              Container(
                width: diameter,
                height: diameter,
                decoration: ring.copyWith(color: colors.bg.neutralWeak),
                alignment: Alignment.center,
                child:
                    overflowBadge ??
                    Text(
                      '+$remaining',
                      style: context.seedTypography.t2Bold.copyWith(
                        color: colors.fg.neutral,
                      ),
                    ),
              ),
          ],
        ),
      ),
    );
  }
}
