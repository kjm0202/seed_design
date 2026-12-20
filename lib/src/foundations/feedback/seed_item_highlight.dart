import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../motion/seed_motion.dart';

/// Flutter does not expose CSS's primary pointer media query. Prefer the
/// initiating pointer through release when known, falling back to mouse
/// availability for callers without a local pointer observation.
Duration seedItemHighlightDuration(
  BuildContext context, {
  PointerDeviceKind? pointerKind,
  bool changesShape = true,
}) {
  if (changesShape && MediaQuery.disableAnimationsOf(context)) {
    return Duration.zero;
  }
  final finePointer = switch (pointerKind) {
    PointerDeviceKind.touch ||
    PointerDeviceKind.stylus ||
    PointerDeviceKind.invertedStylus => false,
    PointerDeviceKind.mouse || PointerDeviceKind.trackpad => true,
    _ => RendererBinding.instance.mouseTracker.mouseIsConnected,
  };
  return finePointer ? Duration.zero : SeedDuration.colorTransition;
}
