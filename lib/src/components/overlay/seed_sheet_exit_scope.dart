import 'package:material_ui/material_ui.dart';

/// Internal close-completion owner for successive routes of one logical sheet.
class SeedSheetExitScope extends StatefulWidget {
  /// Associates pushes from [child] with one logical sheet.
  const SeedSheetExitScope({
    super.key,
    required this.onClosed,
    required this.child,
  });

  /// Called when the last route layer for this owner has been removed.
  final VoidCallback onClosed;

  /// Contains the context used to show the sheet.
  final Widget child;

  /// Tracks the newly pushed [route] with the nearest logical owner.
  static void track(BuildContext context, TransitionRoute<Object?> route) {
    context.findAncestorStateOfType<_SeedSheetExitScopeState>()?._track(route);
  }

  @override
  State<SeedSheetExitScope> createState() => _SeedSheetExitScopeState();
}

class _SeedSheetExitScopeState extends State<SeedSheetExitScope> {
  int _routesAwaitingRemoval = 0;

  Future<void> _track(TransitionRoute<Object?> route) async {
    _routesAwaitingRemoval++;
    // TransitionRoute.completed waits for the Navigator's overlay entries to
    // unmount. A new push supersedes the pending close. If it exits faster,
    // the owner's old layer still has to come off screen before notification.
    await route.completed;
    _routesAwaitingRemoval--;
    if (mounted && _routesAwaitingRemoval == 0) widget.onClosed();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
