import 'package:flutter/widgets.dart';
import 'package:seed_design/seed_design.dart';

import 'spa_history.dart';
import 'spa_types.dart';

/// Shared by ActivityHome, ActivitySwipeableTabs and ActivityListButtonItem.
/// A Flutter Step can also be restored by a deep link or browser Forward.
mixin AlertDialogStep<T extends StatefulWidget> on State<T> {
  static const _key = 'alert-dialog';
  Route<dynamic>? _dialog;
  bool _showing = false;
  bool _closing = false;
  SpaNavigate? _navigate;
  bool _keepOpenOnPush = false;

  void bindAlertDialogStep({
    SpaNavigate? navigate,
    bool keepOpenOnPush = false,
  }) {
    _navigate = navigate;
    _keepOpenOnPush = keepOpenOnPush;
    final history = SpaHistoryDelegate.maybeOf(context);
    if (history == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !history.isActiveActivity(context)) return;
      if (history.isStepOpen(_key)) {
        if (!_showing && !_closing) _present(history);
      } else {
        _closing = false;
        final route = _dialog;
        if (route != null && route.isActive) {
          route.navigator?.removeRoute(route);
        }
      }
    });
  }

  void openAlertDialogStep() {
    final history = SpaHistoryDelegate.maybeOf(context);
    _closing = false;
    history?.pushStep(_key);
    if (!_showing) _present(history);
  }

  Future<void> _present(SpaHistoryDelegate? history) async {
    _showing = true;
    final navigate = _navigate;
    final list = navigate == null;
    final push = await showSeedDialog<bool>(
      context: context,
      barrierDismissible: false,
      child: Builder(
        builder: (dialogContext) {
          _dialog = ModalRoute.of(dialogContext);
          return SeedAlertDialog(
            title: list ? 'consectetur' : '제목',
            description: list
                ? 'Veniam qui nulla minim sit ad Lorem fugiat consequat ad consequat velit ullamco proident id.'
                : 'Lorem ipsum dolor sit amet consectetur adipisicing elit.',
            footer: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SeedButton(
                  label: list ? '닫기' : '확인',
                  variant: SeedButtonVariant.neutralSolid,
                  onPressed: () => Navigator.pop(dialogContext, false),
                ),
                if (navigate != null) ...[
                  const SizedBox(height: 8),
                  SeedButton(
                    label: 'ActivityChipButton',
                    variant: SeedButtonVariant.neutralSolid,
                    onPressed: () {
                      // SwipeableTabs keeps the Step under the child. Home
                      // explicitly pops it before starting a new Activity.
                      if (_keepOpenOnPush) {
                        navigate('ActivityChipButton');
                      } else {
                        Navigator.pop(dialogContext, true);
                      }
                    },
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
    _showing = false;
    _dialog = null;
    if (!mounted || (history != null && !history.isActiveActivity(context))) {
      return;
    }
    void pushChild() {
      if (mounted) navigate?.call('ActivityChipButton');
    }

    if (history != null && history.isStepOpen(_key)) {
      _closing = true;
      history.popStep(_key, then: push == true ? pushChild : null);
    } else if (push == true) {
      pushChild();
    }
  }
}
