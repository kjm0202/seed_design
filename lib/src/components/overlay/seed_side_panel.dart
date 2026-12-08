import '../../localization/seed_localizations.dart';

import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:material_ui/material_ui.dart';

import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../theme/seed_theme.dart';
import '../layout/seed_scroll_fog.dart';
import 'seed_anchored_overlay.dart';

/// Official width presets for [SeedSidePanel].
///
/// `small` = 480px, `medium` = 720px, `large` = 960px; layouts can still be
/// constrained by the available screen width.
enum SeedSidePanelSize {
  /// Narrow panel intended for compact details (480px).
  small(480.0),

  /// Standard panel width (720px).
  medium(720.0),

  /// Wide panel for complex content (960px).
  large(960.0);

  /// Creates a width preset with its fixed logical-pixel [width].
  const SeedSidePanelSize(this.width);

  /// Preferred panel width, in logical pixels.
  final double width;
}

/// Shows a slide-over SEED Side Panel from the right or left edge.
///
/// [title] and [body] are required. [titleWidget], [descriptionWidget] and
/// [footer] customize its structure; [semanticsLabel] overrides the accessible
/// name. The default [size] is medium (720px), while [width] and [maxWidth]
/// permit a custom width. [fromRight] chooses the entrance edge (true by
/// default). [barrierDismissible] controls outside taps; the route is modal.
/// [useRootNavigator], [routeSettings] and [requestFocus] are Flutter route
/// configuration rather than React SidePanel.Root props.
Future<T?> showSeedSidePanel<T>({
  required BuildContext context,
  required String title,
  String? semanticsLabel,
  Widget? titleWidget,
  String? description,
  Widget? descriptionWidget,
  required Widget body,
  EdgeInsetsGeometry? bodyPadding,
  Widget? footer,
  bool fromRight = true,
  SeedSidePanelSize size = SeedSidePanelSize.medium,
  double? width,
  double? maxWidth,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  bool? requestFocus,
}) {
  final capturedThemes = InheritedTheme.capture(
    from: context,
    to: Navigator.of(context, rootNavigator: useRootNavigator).context,
  );
  return showGeneralDialog<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    routeSettings: routeSettings,
    requestFocus: requestFocus,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: context.seedColor.bg.overlay,
    transitionDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : SeedDuration.d6,
    pageBuilder: (context, animation, secondaryAnimation) =>
        capturedThemes.wrap(
          SeedSidePanel(
            title: title,
            semanticsLabel: semanticsLabel,
            titleWidget: titleWidget,
            description: description,
            descriptionWidget: descriptionWidget,
            body: body,
            bodyPadding: bodyPadding,
            footer: footer,
            size: size,
            width: width,
            maxWidth: maxWidth,
            fromRight: fromRight,
            onClose: () => Navigator.of(context).pop(),
          ),
        ),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curve = animation.status == AnimationStatus.reverse
          ? SeedCurves.exitExpressive.flipped
          : SeedCurves.enterExpressive;
      return Align(
        alignment: fromRight ? Alignment.centerRight : Alignment.centerLeft,
        // Translate by the panel's own width, rather than the whole viewport.
        child: SlideTransition(
          position: animation
              .drive(CurveTween(curve: curve))
              .drive(
                Tween<Offset>(
                  begin: fromRight ? const Offset(1, 0) : const Offset(-1, 0),
                  end: Offset.zero,
                ),
              ),
          child: child,
        ),
      );
    },
  );
}

/// A modal SEED Side Panel with a fixed header/footer and scrolling body.
///
/// This widget provides the panel's visual structure. Route-based modality
/// and backdrop dismissal come from [showSeedSidePanel] or a trigger wrapper.
/// The preset [width] is capped to fit the available safe viewport; [maxWidth]
/// optionally limits it further. [onClose] handles the close-button action.
/// In a short viewport, overflowing header and footer content can scroll
/// within their own sections while the body retains space to scroll.
class SeedSidePanel extends StatefulWidget {
  /// Creates panel content with a fixed header, scrolling [body], and [footer].
  ///
  /// [size] defaults to medium; a positive explicit `width` overrides it.
  /// [fromRight] defaults to true and [showCloseButton] defaults to true.
  const SeedSidePanel({
    super.key,
    required this.title,
    this.semanticsLabel,
    this.titleWidget,
    this.description,
    this.descriptionWidget,
    required this.body,
    this.bodyPadding,
    this.footer,
    this.onClose,
    this.size = SeedSidePanelSize.medium,
    double? width,
    this.maxWidth,
    this.fromRight = true,
    this.showCloseButton = true,
  }) : _width = width,
       assert(width == null || width > 0),
       assert(maxWidth == null || maxWidth > 0);

  /// Required heading string; [titleWidget] can customize its rendering.
  final String title;

  /// Accessible dialog name when the visible title is intentionally omitted.
  /// Mirrors the React SidePanel.Content `aria-label` override.
  final String? semanticsLabel;

  /// Optional custom heading widget.
  final Widget? titleWidget;

  /// Optional supporting heading description.
  final String? description;

  /// Custom description widget taking precedence over [description].
  final Widget? descriptionWidget;

  /// Scrollable main panel content.
  final Widget body;

  /// Optional padding around [body].
  final EdgeInsetsGeometry? bodyPadding;

  /// Fixed section outside the scrollable body, above the safe area or keyboard.
  final Widget? footer;

  /// Close-button callback; caller must dismiss its owning route if needed.
  final VoidCallback? onClose;

  /// Preferred width preset, medium by default.
  final SeedSidePanelSize size;
  final double? _width;

  /// Optional positive upper bound on panel width.
  final double? maxWidth;

  /// Preferred content width, capped at 80% of the available safe width by default.
  /// Official small, medium (default), and large widths are 480, 720, and 960.
  double get width => _width ?? size.width;

  /// Whether the panel enters from the right rather than left.
  final bool fromRight;

  /// Whether the heading includes a close affordance.
  final bool showCloseButton;

  @override
  State<SeedSidePanel> createState() => _SeedSidePanelState();
}

class _SeedSidePanelState extends State<SeedSidePanel> {
  final ScrollController _scrollController = ScrollController();
  bool _scrolled = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateScrolled);
  }

  void _updateScrolled() {
    final scrolled =
        _scrollController.hasClients && _scrollController.offset > 0;
    if (_scrolled != scrolled) setState(() => _scrolled = scrolled);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _handleClose(BuildContext context, SeedOverlayDismissReason reason) {
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      SeedOverlayScope.maybeOf(context)?.close(reason);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final mediaQuery = MediaQuery.of(context);
    final insets = mediaQuery.padding;
    // The official SidePanelContent snippet omits Header entirely if its
    // title, description, and close button are all absent. Keeping the empty
    // header would otherwise reserve its 70px minimum height above the body.
    final showHeader =
        widget.titleWidget != null ||
        widget.title.isNotEmpty ||
        widget.descriptionWidget != null ||
        (widget.description?.isNotEmpty ?? false) ||
        widget.showCloseButton;

    return Semantics(
      container: true,
      explicitChildNodes: true,
      scopesRoute: true,
      namesRoute: true,
      role: SemanticsRole.dialog,
      label: widget.semanticsLabel ?? widget.title,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth = math.min(
            constraints.maxWidth,
            mediaQuery.size.width,
          );
          final safeWidth = math.max(0.0, availableWidth - insets.horizontal);
          final rawCap = safeWidth * 0.8;
          final effectiveCap = widget.maxWidth != null
              ? math.min(widget.maxWidth!, safeWidth)
              : rawCap;
          final contentWidth = math.min(widget.width, effectiveCap);
          final edgeInset = widget.fromRight ? insets.right : insets.left;
          final resolvedBodyPadding =
              widget.bodyPadding?.resolve(Directionality.of(context)) ??
              const EdgeInsets.fromLTRB(24, 0, 24, 48);

          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if ((widget.fromRight && velocity > 300) ||
                  (!widget.fromRight && velocity < -300)) {
                _handleClose(context, SeedOverlayDismissReason.drag);
              }
            },
            child: SizedBox(
              width: contentWidth + edgeInset,
              height: double.infinity,
              child: Material(
                color: colors.bg.layerFloating,
                child: DefaultTextStyle(
                  style: typography.t5Regular.copyWith(
                    color: colors.fg.neutral,
                  ),
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: widget.fromRight ? 0 : edgeInset,
                      right: widget.fromRight ? edgeInset : 0,
                      top: insets.top,
                      bottom: math.max(
                        insets.bottom,
                        mediaQuery.viewInsets.bottom,
                      ),
                    ),
                    child: CustomMultiChildLayout(
                      delegate: _SidePanelLayout(),
                      children: [
                        if (showHeader)
                          LayoutId(
                            id: _SidePanelSection.header,
                            child: Stack(
                              children: [
                                SingleChildScrollView(
                                  primary: false,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minHeight: _sidePanelHeaderMinHeight,
                                    ),
                                    child: Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        24,
                                        24,
                                        !widget.showCloseButton ? 24 : 52,
                                        16,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          if (widget.titleWidget != null ||
                                              widget.title.isNotEmpty)
                                            DefaultTextStyle(
                                              style: typography.t8Bold.copyWith(
                                                color: colors.fg.neutral,
                                              ),
                                              child:
                                                  widget.titleWidget ??
                                                  Text(
                                                    widget.title,
                                                    style: typography.t8Bold
                                                        .copyWith(
                                                          color:
                                                              colors.fg.neutral,
                                                        ),
                                                  ),
                                            ),
                                          if (widget.descriptionWidget !=
                                                  null ||
                                              (widget.description?.isNotEmpty ??
                                                  false)) ...[
                                            // CSS flex gap exists only between
                                            // rendered header elements.
                                            if (widget.titleWidget != null ||
                                                widget.title.isNotEmpty)
                                              const SizedBox(height: 6),
                                            DefaultTextStyle(
                                              style: typography.t5Regular
                                                  .copyWith(
                                                    color:
                                                        colors.fg.neutralMuted,
                                                  ),
                                              child:
                                                  widget.descriptionWidget ??
                                                  Text(
                                                    widget.description!,
                                                    style: typography.t5Regular
                                                        .copyWith(
                                                          color: colors
                                                              .fg
                                                              .neutralMuted,
                                                        ),
                                                  ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                if (widget.showCloseButton)
                                  Positioned(
                                    // The 52px target extends 15px around the 22px icon.
                                    top: 13,
                                    right: 9,
                                    child: SeedPressable(
                                      semanticsLabel: SeedLocalizations.label(
                                        context,
                                        SeedLabel.close,
                                      ),
                                      onTap: () => _handleClose(
                                        context,
                                        SeedOverlayDismissReason.closeButton,
                                      ),
                                      builder: (context, pressed) =>
                                          AnimatedContainer(
                                            width: 52,
                                            height: 52,
                                            duration:
                                                mediaQuery.disableAnimations
                                                ? Duration.zero
                                                : SeedDuration.colorTransition,
                                            curve: SeedCurves.easing,
                                            decoration: BoxDecoration(
                                              color: pressed
                                                  ? colors.bg.transparentPressed
                                                  : colors.bg.transparent,
                                              borderRadius: SeedBorderRadius.r3,
                                            ),
                                            child: Center(
                                              child: Icon(
                                                Icons.close,
                                                size: 22,
                                                color: colors.fg.neutralSubtle,
                                              ),
                                            ),
                                          ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        LayoutId(
                          id: _SidePanelSection.body,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              SingleChildScrollView(
                                controller: _scrollController,
                                padding: resolvedBodyPadding,
                                child: widget.body,
                              ),
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                child: IgnorePointer(
                                  child: AnimatedContainer(
                                    key: const ValueKey(
                                      'seed-side-panel-scroll-divider',
                                    ),
                                    height: 1,
                                    duration: mediaQuery.disableAnimations
                                        ? Duration.zero
                                        : SeedDuration.colorTransition,
                                    curve: SeedCurves.easing,
                                    color: _scrolled
                                        ? colors.stroke.neutralMuted
                                        : Colors.transparent,
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                child: SeedScrollFog(
                                  placement: SeedScrollFogPlacement.bottom,
                                  size: 48,
                                  color: colors.bg.layerFloating,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (widget.footer != null)
                          LayoutId(
                            id: _SidePanelSection.footer,
                            child: SingleChildScrollView(
                              primary: false,
                              padding: const EdgeInsets.fromLTRB(
                                24,
                                16,
                                24,
                                24,
                              ),
                              child: widget.footer,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

enum _SidePanelSection { header, body, footer }

const _sidePanelHeaderMinHeight = 70.0;

class _SidePanelLayout extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    // Leave room for a body control and the bottom scroll fog. Cap the
    // reservations at a third of the available height in very short panels.
    final minBodyHeight = math.min(96.0, size.height / 3);
    final hasHeader = hasChild(_SidePanelSection.header);
    final minHeaderHeight = hasHeader
        ? math.min(_sidePanelHeaderMinHeight, size.height / 3)
        : 0.0;
    final slotConstraints = BoxConstraints.tightFor(width: size.width);

    var footerTop = size.height;
    if (hasChild(_SidePanelSection.footer)) {
      final footerSize = layoutChild(
        _SidePanelSection.footer,
        slotConstraints.copyWith(
          maxHeight: size.height - minBodyHeight - minHeaderHeight,
        ),
      );
      footerTop -= footerSize.height;
      positionChild(_SidePanelSection.footer, Offset(0, footerTop));
    }

    var headerHeight = 0.0;
    if (hasHeader) {
      headerHeight = layoutChild(
        _SidePanelSection.header,
        slotConstraints.copyWith(maxHeight: footerTop - minBodyHeight),
      ).height;
      positionChild(_SidePanelSection.header, Offset.zero);
    }

    layoutChild(
      _SidePanelSection.body,
      BoxConstraints.tightFor(
        width: size.width,
        height: footerTop - headerHeight,
      ),
    );
    positionChild(_SidePanelSection.body, Offset(0, headerHeight));
  }

  @override
  bool shouldRelayout(_SidePanelLayout oldDelegate) => false;
}
