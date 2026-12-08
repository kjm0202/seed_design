import 'package:material_ui/material_ui.dart';

import '../../foundations/dimensions/seed_dimension.dart';
import '../../theme/seed_theme.dart';
import '../../foundations/feedback/seed_choice_group.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../localization/seed_localizations.dart';
import '../badge/seed_notification_badge.dart';
import '../layout/seed_divider.dart';

/// Item definition for [SeedBottomNavigation].
class SeedBottomNavigationItem {
  /// Icon displayed when this destination is not selected.
  final Widget icon;

  /// Icon shown for the selected destination; falls back to [icon].
  final Widget? activeIcon;

  /// Visible, accessible destination name, scaled by the system text setting.
  final String label;

  /// Unread count displayed in a notification badge, when supplied.
  final int? notificationCount;

  /// Shows a notification dot without requiring a positive count.
  final bool showNotificationDot;

  /// Whether this destination can be focused and selected; defaults to true.
  final bool enabled;

  /// Override for localized notification information read by screen readers.
  final String? notificationSemanticsLabel;

  /// Defines a destination with an [icon], [label], and optional notifications.
  ///
  /// [activeIcon] replaces [icon] when selected. [notificationCount] and
  /// [showNotificationDot] control the badge; [enabled] defaults to true.
  /// [notificationSemanticsLabel] overrides the localized badge announcement.
  const SeedBottomNavigationItem({
    required this.icon,
    this.activeIcon,
    required this.label,
    this.notificationCount,
    this.showNotificationDot = false,
    this.enabled = true,
    this.notificationSemanticsLabel,
  });

  String? _notificationValue(BuildContext context) {
    final count = notificationCount;
    if (count != null && count > 0) {
      return notificationSemanticsLabel ??
          SeedLocalizations.unreadNotifications(context, count);
    }
    if (showNotificationDot && (count == null || count == 0)) {
      return notificationSemanticsLabel ??
          SeedLocalizations.label(context, SeedLabel.newNotification);
    }
    return null;
  }
}

/// Bottom Navigation Bar component of SEED Design System.
///
/// Fixed at the bottom of the root screen providing navigation across up to 5 tabs,
/// with notification badge support and safe-area insets.
class SeedBottomNavigation extends StatelessWidget {
  /// Root destinations, limited to two through five items.
  final List<SeedBottomNavigationItem> items;

  /// Zero-based selected destination, controlled by the parent.
  final int currentIndex;

  /// Invoked with the tapped destination's zero-based index.
  final ValueChanged<int> onTap;

  /// Background override; defaults to the SEED layer surface color.
  final Color? backgroundColor;

  /// Displays [items] in a safe-area-aware bottom bar.
  ///
  /// The parent supplies [currentIndex] and handles [onTap] to update it.
  /// The bar requires two to five items, checked in debug builds when the
  /// widget builds. It keeps icons and labels in one row of destinations. The
  /// row grows to fit enlarged labels, which can wrap up to two lines.
  /// [backgroundColor] overrides the default SEED surface.
  /// An optional `key` identifies this widget within Flutter's element tree.
  const SeedBottomNavigation({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.backgroundColor,
  });

  @override
  /// Builds the bottom navigation destinations and their selection semantics.
  Widget build(BuildContext context) {
    assert(
      items.length >= 2 && items.length <= 5,
      'Items length must be between 2 and 5.',
    );
    final colors = context.seedColor;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;

    return SeedChoiceGroup(
      selectedIndex: currentIndex,
      enabled: items.map((item) => item.enabled).toList(),
      onSelected: onTap,
      builder: (context, nodes) => Container(
        color: backgroundColor ?? colors.bg.layerDefault,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SeedDivider(
                thickness: isIOS
                    ? 1 / MediaQuery.devicePixelRatioOf(context)
                    : 1,
              ),
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isIOS ? double.infinity : 480,
                  ),
                  child: Table(
                    // Size the row from its tallest label and give every
                    // destination a full-height touch target.
                    defaultVerticalAlignment:
                        TableCellVerticalAlignment.intrinsicHeight,
                    children: [
                      TableRow(
                        children: [
                          for (final (index, item) in items.indexed)
                            _buildDestination(
                              context,
                              item,
                              index,
                              nodes[index],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDestination(
    BuildContext context,
    SeedBottomNavigationItem item,
    int index,
    FocusNode focusNode,
  ) {
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final selected = index == currentIndex;
    final color = !item.enabled
        ? colors.fg.disabled
        : selected
        ? colors.fg.neutral
        : colors.fg.neutralMuted;
    final style = (selected ? typography.t1Bold : typography.t1Medium).copyWith(
      color: color,
    );
    final icon = selected ? (item.activeIcon ?? item.icon) : item.icon;
    final scaler = MediaQuery.textScalerOf(context);
    final fontSize =
        style.fontSize ?? DefaultTextStyle.of(context).style.fontSize ?? 14;
    final scaledUp = scaler.scale(fontSize) > fontSize;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: SeedPressable(
        enabled: item.enabled,
        selected: selected,
        focusNode: focusNode,
        semanticsLabel: item.label,
        semanticsValue: item._notificationValue(context),
        enableScale: false,
        onTap: () => onTap(index),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: SeedDimension.x1),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SeedNotificationBadgePositioner(
                badge: SeedNotificationBadge(
                  count: item.notificationCount,
                  showDot: item.showNotificationDot,
                ),
                child: IconTheme(
                  data: IconThemeData(color: color, size: 24),
                  child: icon,
                ),
              ),
              const SizedBox(height: SeedDimension.x0_5),
              Text(
                item.label,
                style: style,
                textAlign: TextAlign.center,
                textScaler: scaler,
                maxLines: scaledUp ? 2 : 1,
                overflow: scaledUp ? TextOverflow.ellipsis : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
