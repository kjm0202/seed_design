import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/services.dart'
    show HardwareKeyboard, LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

/// Reveals keyboard stops above a scroll viewport's bottom fade.
/// Place inside the scrollable, outside any nested scroll views.
class ScrollFocusReveal extends StatefulWidget {
  /// Keeps the focused part of [child] clear of the [bottom] inset.
  const ScrollFocusReveal({
    super.key,
    required this.bottom,
    required this.child,
  });

  /// Height of the fade inside the scroll viewport.
  final double bottom;

  /// Content of the scrollable.
  final Widget child;

  @override
  State<ScrollFocusReveal> createState() => _ScrollFocusRevealState();
}

class _ScrollFocusRevealState extends State<ScrollFocusReveal> {
  final _bodyFocus = FocusNode(canRequestFocus: false);

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_revealBodyControl);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_revealBodyControl);
    _bodyFocus.dispose();
    super.dispose();
  }

  // Tab can leave controls under the bottom fade, or below the body when
  // returning from a fixed footer. Move only the enclosing viewport.
  void _revealBodyControl() {
    if (!_bodyFocus.hasFocus ||
        !HardwareKeyboard.instance.isLogicalKeyPressed(
          LogicalKeyboardKey.tab,
        )) {
      return;
    }
    final position = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (position == null || !position.hasViewportDimension) return;
    final viewport = RenderAbstractViewport.maybeOf(context.findRenderObject());
    if (viewport == null || !viewport.attached) return;

    // Range thumbs use empty focus nodes. Use the track's painted size.
    var target = primaryFocus?.context?.findRenderObject();
    final empty = target is RenderBox && target.hasSize && target.size.isEmpty;
    while (target is RenderBox && target.hasSize && target.size.isEmpty) {
      target = target.parent;
    }
    if (target is! RenderBox || !target.attached || !target.hasSize) return;
    final bounds = target.paintBounds.inflate(empty ? 1 : 0);
    if (bounds.height > position.viewportDimension) return;
    final height = math.min(
      bounds.height + widget.bottom,
      position.viewportDimension,
    );
    viewport.showOnScreen(
      descendant: target,
      rect: Rect.fromLTWH(bounds.left, bounds.top, bounds.width, height),
    );
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _bodyFocus,
    includeSemantics: false,
    child: widget.child,
  );
}
