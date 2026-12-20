import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' as mui;

/// A Flutter equivalent of Stackflow's push(activity, params).
typedef SpaNavigate = void Function(String activity, {Object? arguments});

/// Activities that draw their surface in a modal route above the host page.
const spaModalActivities = {
  'ActivityTabsInBottomSheet',
  'ActivityBottomSheet',
  'ActivityBottomSheetInputFocus',
  'ActivityBottomSheetTextField',
  'ActivityBottomSheetKeyboardPlayground',
  'ActivityNestedBottomSheet',
  'ActivityMenuSheet',
  'ActivityMenuSheetSimple',
  'ActivitySwipeableMenuSheet',
  'ActivitySidePanel',
  'ActivityResponsiveSidePanel',
  'ActivityAlertDialog',
  'ActivityAlertDialogStackflow',
  'ActivityResponsiveDialog',
  'ActivityBottomSheetModalTest',
  'ActivityCategorySheet',
  'ActivityWheelPicker',
};

/// Activity pages are built by feature groups. Return null for unknown names.
typedef SpaActivityBuilder = Widget? Function(
  String activity,
  BuildContext context, {
  required SpaNavigate navigate,
  required VoidCallback goBack,
  Object? arguments,
});

/// Stackflow renders the app bar after the content. Keep that order even
/// when the body's first visible control scrolls above the bar.
Widget spaActivityScaffold({
  required PreferredSizeWidget appBar,
  required Widget body,
  Color? backgroundColor,
}) => FocusTraversalGroup(
  policy: OrderedTraversalPolicy(),
  child: mui.Scaffold(
    backgroundColor: backgroundColor,
    appBar: PreferredSize(
      preferredSize: appBar.preferredSize,
      child: FocusTraversalOrder(
        order: const NumericFocusOrder(2),
        child: FocusTraversalGroup(child: appBar),
      ),
    ),
    body: FocusTraversalOrder(
      order: const NumericFocusOrder(1),
      child: FocusTraversalGroup(child: body),
    ),
  ),
);

/// Marks activities that own their actual top bar and content insets.
class SpaOwnScaffold extends StatelessWidget {
  const SpaOwnScaffold({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      mui.Material(type: mui.MaterialType.transparency, child: child);
}

/// Left/right system insets for the body of a [SpaOwnScaffold] page.
///
/// The shared SPA shell wraps every generated page body in the same
/// horizontal-only [SafeArea]; pages that own their Scaffold apply it here so
/// side cutouts or a foldable's status column do not cover their content.
Widget spaSideSafeArea(Widget child) =>
    SafeArea(top: false, bottom: false, child: child);

/// Keep the first and last controls mounted when Tab wraps at a pinned bar.
/// The middle sections can still unmount to exercise state restoration.
class SpaDemoScrollView extends StatelessWidget {
  const SpaDemoScrollView({
    super.key,
    required this.padding,
    required this.sections,
    this.trailing = const [],
    this.pinnedBottom = 0,
  });

  final EdgeInsetsGeometry padding;
  final List<Widget> sections;
  final List<Widget> trailing;
  final double pinnedBottom;

  @override
  Widget build(BuildContext context) => FocusTraversalGroup(
    policy: WidgetOrderTraversalPolicy(),
    child: CustomScrollView(
      slivers: [
        SliverPadding(
          padding: padding,
          sliver: SliverMainAxisGroup(
            slivers: [
              if (sections.isNotEmpty)
                SliverToBoxAdapter(child: sections.first),
              if (sections.length > 2)
                // A kept-alive section can have no screen rectangle when
                // outside the viewport. Order sections by their original index.
                FocusTraversalGroup(
                  policy: OrderedTraversalPolicy(),
                  child: SliverList.builder(
                    itemCount: sections.length - 2,
                    itemBuilder: (context, index) => FocusTraversalOrder(
                      order: NumericFocusOrder(index.toDouble()),
                      child: FocusTraversalGroup(child: sections[index + 1]),
                    ),
                  ),
                ),
              if (sections.length > 1) SliverToBoxAdapter(child: sections.last),
              if (trailing.isNotEmpty) SliverList.list(children: trailing),
            ],
          ),
        ),
      ],
    ),
  );
}
