import 'package:flutter/widgets.dart';

import '../layout/seed_avatar.dart';

/// Internal size default for avatars rendered in a stack.
class AvatarStackSizeScope extends InheritedWidget {
  /// Supplies [size] to avatars created with [SeedAvatar.inheritSize].
  const AvatarStackSizeScope({
    super.key,
    required this.size,
    required super.child,
  });

  /// Default diameter preset for descendants.
  final SeedAvatarSize size;

  /// Returns the nearest stack size, if any.
  static SeedAvatarSize? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AvatarStackSizeScope>()?.size;

  @override
  bool updateShouldNotify(AvatarStackSizeScope oldWidget) =>
      size != oldWidget.size;
}
