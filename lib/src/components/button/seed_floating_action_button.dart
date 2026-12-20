import 'package:material_ui/material_ui.dart';

import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../theme/seed_theme.dart';
import '../../foundations/motion/seed_motion.dart';
import '../overlay/seed_menu.dart';
import '../overlay/seed_anchored_overlay.dart';

/// Floating Action Button component of SEED Design System.
///
/// Prominently displays the screen's primary action floating above content.
class SeedFloatingActionButton extends StatelessWidget {
  /// Primary icon; uses 24 px in compact mode and 16 px with a label.
  final Widget icon;

  /// Optional text displayed by the extended button.
  final String? label;

  /// Optional formatted caption. Overrides the visible [label], which remains
  /// the accessible name unless [semanticsLabel] is given. Without either
  /// string the span's plain text supplies the accessible name.
  final InlineSpan? labelSpan;

  /// Explicit accessible name, defaulting to [label] when provided.
  final String? semanticsLabel;

  /// Activation callback; null disables the action.
  final VoidCallback? onPressed;

  /// Whether the label is eligible to appear; null allows any supplied caption.
  final bool? extended;

  /// Optional scroll source. With exactly one position, increasing the offset
  /// hides the label and decreasing it or returning to the start shows it.
  /// With zero or multiple positions, scrolling leaves visibility unchanged.
  /// The caller owns and disposes the controller.
  final ScrollController? scrollController;

  /// Menu sections for the [SeedFloatingActionButton.menu] constructor.
  final List<SeedMenuGroupData>? menuGroups;

  /// Optional external controller for a menu-trigger floating button.
  final SeedOverlayController? menuController;

  /// Brand fill when true; neutral fill when false (default true).
  final bool isBrand;

  /// Flutter Hero transition tag; null disables Hero wrapping.
  final Object? heroTag;

  /// Optional Flutter Material tooltip.
  final String? tooltip;

  /// Creates a floating action, icon-only unless [label] or [labelSpan] is supplied.
  ///
  /// [extended] overrides the initial label visibility and [scrollController]
  /// collapses the label while scrolling down.
  const SeedFloatingActionButton({
    super.key,
    this.heroTag,
    this.tooltip,
    this.semanticsLabel,
    required this.icon,
    this.label,
    this.labelSpan,
    required this.onPressed,
    this.isBrand = true,
    this.extended,
    this.scrollController,
  }) : menuGroups = null,
       menuController = null;

  /// Creates a floating action with a required [label].
  /// Label visibility still follows [extended] and [scrollController].
  const SeedFloatingActionButton.extended({
    super.key,
    this.heroTag,
    this.tooltip,
    this.semanticsLabel,
    required this.icon,
    required String this.label,
    this.labelSpan,
    required this.onPressed,
    this.isBrand = true,
    this.extended,
    this.scrollController,
  }) : menuGroups = null,
       menuController = null;

  /// Creates a menu-trigger floating button from [groups].
  ///
  /// The menu opens above the button; [menuController] can manage its overlay.
  /// This variant uses brand styling and does not accept [onPressed].
  const SeedFloatingActionButton.menu({
    super.key,
    this.heroTag,
    this.tooltip,
    required this.icon,
    required String this.label,
    this.labelSpan,
    required List<SeedMenuGroupData> groups,
    this.semanticsLabel,
    this.extended,
    this.scrollController,
    this.menuController,
  }) : menuGroups = groups,
       onPressed = null,
       isBrand = true;

  @override
  Widget build(BuildContext context) {
    Widget content = _buildContent(context);
    if (tooltip != null) content = Tooltip(message: tooltip!, child: content);
    if (heroTag != null) content = Hero(tag: heroTag!, child: content);
    return content;
  }

  Widget _buildContent(BuildContext context) {
    if (menuGroups != null) {
      return SeedMenuTrigger(
        controller: menuController,
        side: SeedOverlaySide.top,
        align: SeedOverlayAlign.end,
        triggerBuilder: (context, open, toggle) => Semantics(
          expanded: open,
          child: SeedFloatingActionButton(
            icon: icon,
            label: label,
            labelSpan: labelSpan,
            semanticsLabel: semanticsLabel,
            onPressed: toggle,
            extended: extended,
            scrollController: scrollController,
          ),
        ),
        builder: (_) => SeedMenu(groups: menuGroups!),
      );
    }
    return _SeedFabVisibility(
      extended: (label != null || labelSpan != null) && (extended ?? true),
      controller: scrollController,
      builder: (context, showLabel) {
        final label = this.label ?? labelSpan?.toPlainText();
        final colors = context.seedColor;
        final shadows = context.seedShadows;

        final Color bgColor = isBrand
            ? colors.bg.brandSolid
            : colors.bg.neutralSolid;
        final Color fgColor = isBrand
            ? colors.fg.onBrandSolid
            : colors.fg.onNeutralSolid;
        final captionStyle = context.seedTypography.t5Bold.copyWith(
          color: fgColor,
        );

        return SeedPressable(
          focusBorderRadius: SeedBorderRadius.full,
          semanticsLabel: semanticsLabel ?? label,
          onTap: onPressed,
          builder: (context, isPressed) => AnimatedContainer(
            duration: SeedDuration.colorTransition,
            curve: SeedCurves.easing,
            decoration: BoxDecoration(
              color: isPressed
                  ? (isBrand
                        ? colors.bg.brandSolidPressed
                        : colors.bg.neutralSolidPressed)
                  : bgColor,
              borderRadius: SeedBorderRadius.full,
              boxShadow: shadows.s3,
            ),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: showLabel && label != null ? 1.0 : 0.0),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : SeedDuration.d4,
              curve: SeedCurves.easing,
              child: label == null
                  ? null
                  : labelSpan != null
                  ? Text.rich(
                      labelSpan!,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.clip,
                      style: captionStyle,
                    )
                  : Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.clip,
                      style: captionStyle,
                    ),
              builder: (context, expanded, caption) {
                final iconSize = 24 - 8 * expanded;
                return Container(
                  constraints: BoxConstraints(minHeight: 56 - 8 * expanded),
                  padding: EdgeInsets.symmetric(
                    horizontal:
                        SeedDimension.x4 +
                        (SeedDimension.x4_5 - SeedDimension.x4) * expanded,
                    vertical: SeedDimension.x3 * expanded,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox.square(
                        dimension: iconSize,
                        child: IconTheme(
                          data: IconThemeData(color: fgColor, size: iconSize),
                          child: icon,
                        ),
                      ),
                      if (caption != null) ...[
                        SizedBox(width: SeedDimension.x1 * expanded),
                        Flexible(
                          child: ClipRect(
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              widthFactor: expanded,
                              heightFactor: expanded,
                              child: Opacity(opacity: expanded, child: caption),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _SeedFabVisibility extends StatefulWidget {
  const _SeedFabVisibility({
    required this.extended,
    this.controller,
    required this.builder,
  });
  final bool extended;
  final ScrollController? controller;
  final Widget Function(BuildContext, bool) builder;
  @override
  State<_SeedFabVisibility> createState() => _SeedFabVisibilityState();
}

class _SeedFabVisibilityState extends State<_SeedFabVisibility> {
  bool _visible = true;
  ScrollPosition? _position;
  late double _lastPixels;

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_scroll);
    _setBaseline(_singlePosition);
    _syncAfterLayout(refreshBaseline: true);
  }

  ScrollPosition? get _singlePosition {
    final positions = widget.controller?.positions;
    if (positions == null || positions.length != 1) return null;
    final position = positions.first;
    return position.hasPixels ? position : null;
  }

  void _setBaseline(ScrollPosition? position) {
    _position = position;
    if (position != null) _lastPixels = position.pixels;
  }

  void _syncAfterLayout({required bool refreshBaseline}) {
    final controller = widget.controller;
    if (controller == null) return;
    // A sibling Scrollable may attach or restore its offset later in this frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(controller, widget.controller)) return;
      final position = _singlePosition;
      if (refreshBaseline || !identical(position, _position)) {
        _setBaseline(position);
      }
    });
  }

  void _scroll() {
    final position = _singlePosition;
    if (position == null || !identical(position.context, _position?.context)) {
      _setBaseline(position);
      return;
    }
    // Flutter can replace a position while retaining the same scrollable and
    // absorbing its offset, for example after a scroll configuration change.
    _position = position;

    final pixels = position.pixels;
    final delta = pixels - _lastPixels;
    if (delta.abs() < 2) return;
    _lastPixels = pixels;
    final visible = pixels <= 0 || delta < 0;
    if (!widget.extended) {
      _visible = visible;
    } else if (visible != _visible) {
      setState(() => _visible = visible);
    }
  }

  @override
  void didUpdateWidget(_SeedFabVisibility oldWidget) {
    super.didUpdateWidget(oldWidget);
    final controllerChanged = !identical(
      oldWidget.controller,
      widget.controller,
    );
    if (controllerChanged) {
      oldWidget.controller?.removeListener(_scroll);
      widget.controller?.addListener(_scroll);
      _setBaseline(_singlePosition);
      _visible = true;
    }
    _syncAfterLayout(refreshBaseline: controllerChanged);
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_scroll);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, widget.extended && _visible);
}
