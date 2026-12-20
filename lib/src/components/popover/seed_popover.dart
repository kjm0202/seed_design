import 'package:flutter/rendering.dart'
    show
        BoxHitTestResult,
        ContainerBoxParentData,
        ContainerRenderObjectMixin,
        PaintingContext,
        RenderBox,
        RenderBoxContainerDefaultsMixin;

import '../../localization/seed_localizations.dart';

import 'dart:ui' show SemanticsRole;

import '../layout/seed_scroll_fog.dart';
import '../overlay/seed_anchored_overlay.dart';
import '../layout/seed_scroll_area.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../theme/seed_theme.dart';

/// Popover card container of SEED Design System.
///
/// Anchored overlay card featuring standard Header, Title, Description,
/// CloseButton (52px), Scrollable Body, and Footer/Action buttons.
///
/// This widget only renders the card. Pair it with [SeedPopoverTrigger] for
/// React-style opening, focus restoration, dismissal, and mount lifecycle;
/// [showSeedPopover] instead pushes a Flutter dialog route.
class SeedPopover extends StatelessWidget {
  /// Optional custom title widget, taking precedence over [titleText].
  final Widget? title;

  /// Convenience string title when [title] is absent.
  final String? titleText;

  /// Optional custom description widget, taking precedence over [descriptionText].
  final Widget? description;

  /// Convenience description text when [description] is absent.
  final String? descriptionText;

  /// Optional scrollable main content.
  final Widget? body;

  /// Optional footer below the body, fixed when the available height permits.
  final Widget? footer;

  /// Invoked by the optional close button; caller handles dismissal.
  final VoidCallback? onClose;

  /// Accessible dialog name, especially when the visual header is omitted.
  final String? semanticsLabel;

  /// Minimum card width in logical pixels (`320` by default), capped by
  /// [maxWidth] and the available space.
  final double minWidth;

  /// Maximum card width in logical pixels (`480` by default).
  final double maxWidth;

  /// Maximum card height in logical pixels (`600` by default).
  final double maxHeight;

  /// Whether the body can scroll separately between the header and footer.
  final bool scrollBody;

  /// Whether a scroll-edge fog appears for overflowing body content.
  final bool showScrollFog;

  /// Maximum scroll viewport height, additionally limited by the card.
  final double? bodyMaxHeight;

  /// Horizontal body padding in logical pixels. The default 24px inset
  /// contracts with the header when the card is narrower than 120px.
  final double bodyPaddingX;

  /// Whether to render the close affordance; false by default.
  final bool showCloseButton;

  /// Creates a composable popover card without showing or dismissing a route.
  const SeedPopover({
    super.key,
    this.title,
    this.titleText,
    this.description,
    this.descriptionText,
    this.body,
    this.footer,
    this.onClose,
    this.semanticsLabel,
    this.minWidth = 320.0,
    this.maxWidth = 480.0,
    this.maxHeight = 600.0,
    this.scrollBody = true,
    this.showScrollFog = true,
    this.showCloseButton = false,
    this.bodyMaxHeight,
    this.bodyPaddingX = SeedDimension.x6,
  }) : assert(bodyMaxHeight == null || bodyMaxHeight >= 0),
       assert(bodyPaddingX >= 0);

  /// The official content is `width: auto`: as wide as its text, within
  /// min/maxWidth. Flutter can't ask arbitrary widgets (a list, a LayoutBuilder)
  /// for that width, so custom content keeps [maxWidth].
  double? _fittedWidth(
    BuildContext context,
    Widget? title,
    Widget? description, {
    required bool hasCloseButton,
    required TextStyle titleStyle,
    required TextStyle descriptionStyle,
  }) {
    final base = DefaultTextStyle.of(context).style;
    double? measure(Widget? widget, TextStyle style) {
      if (widget == null) return 0;
      if (widget is! Text || widget.data == null) return null;
      final painter = TextPainter(
        text: TextSpan(text: widget.data, style: style.merge(widget.style)),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
      )..layout();
      final width = painter.maxIntrinsicWidth;
      painter.dispose();
      return width;
    }

    final titleWidth = measure(title, titleStyle);
    final descriptionWidth = measure(description, descriptionStyle);
    final bodyWidth = measure(body, base);
    final footerWidth = switch (footer) {
      SizedBox(width: final width?) => width,
      _ => measure(footer, base),
    };
    if (titleWidth == null ||
        descriptionWidth == null ||
        bodyWidth == null ||
        footerWidth == null) {
      return null;
    }
    final headerInset =
        SeedDimension.x6 + (hasCloseButton ? 52 : SeedDimension.x6);
    return math
        .max(
          math.max(titleWidth, descriptionWidth) + headerInset,
          math.max(
            bodyWidth + bodyPaddingX * 2,
            footerWidth + SeedDimension.x6 * 2,
          ),
        )
        .ceilToDouble();
  }

  // React labels the dialog by the rendered Title only. A [titleText]
  // hidden behind a custom [title] must not name it.
  String? get _accessibleName {
    if (semanticsLabel?.isNotEmpty ?? false) return semanticsLabel;
    if (title case Text(data: final text?) when text.isNotEmpty) return text;
    if (title == null && (titleText?.isNotEmpty ?? false)) return titleText;
    return null;
  }

  // Flutter exposes a dialog description through its semantics hint. Like the
  // title, only the rendered description should contribute to the semantics.
  String? get _accessibleDescription {
    if (description case Text(data: final text?) when text.isNotEmpty) {
      return text;
    }
    if (description == null && (descriptionText?.isNotEmpty ?? false)) {
      return descriptionText;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => Semantics(
    role: SemanticsRole.dialog,
    explicitChildNodes: true,
    // Flutter Web's route-role bridge only transfers the label to aria-label
    // when the same semantics node explicitly names its route.
    namesRoute: _accessibleName != null,
    label: _accessibleName,
    hint: _accessibleDescription,
    child: _buildSurface(context),
  );

  Widget _buildSurface(BuildContext context) {
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final shadows = context.seedShadows;
    final scope = SeedOverlayScope.maybeOf(context);
    final onClose =
        this.onClose ??
        (showCloseButton && scope != null
            ? () => scope.close(SeedOverlayDismissReason.closeButton)
            : null);

    final titleStyle = typography.t7Bold.copyWith(color: colors.fg.neutral);
    final descriptionStyle = typography.t4Regular.copyWith(
      color: colors.fg.neutralMuted,
    );
    final titleWidget = title ?? (titleText == null ? null : Text(titleText!));
    final descriptionWidget =
        description ??
        (descriptionText == null ? null : Text(descriptionText!));

    final hasHeader =
        titleWidget != null || descriptionWidget != null || onClose != null;
    final effectiveMinWidth = math.min(minWidth, maxWidth);
    final fitted = effectiveMinWidth == maxWidth
        ? null
        : _fittedWidth(
            context,
            titleWidget,
            descriptionWidget,
            hasCloseButton: onClose != null,
            titleStyle: titleStyle,
            descriptionStyle: descriptionStyle,
          );
    Widget headerSection(double inset, bool stackClose) => hasHeader
        ? Padding(
            // The end inset reserves the 22px icon and its official 6px gap.
            padding: EdgeInsetsDirectional.fromSTEB(
              inset,
              stackClose ? 64 : SeedDimension.x6,
              onClose != null && !stackClose ? 52 : inset,
              SeedDimension.x4,
            ),
            child: ConstrainedBox(
              // A close button without text still needs its own room.
              constraints: BoxConstraints(
                minHeight: titleWidget == null && descriptionWidget == null
                    ? 25
                    : 0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (titleWidget != null)
                    DefaultTextStyle.merge(
                      style: titleStyle,
                      child: titleWidget,
                    ),
                  if (titleWidget != null && descriptionWidget != null)
                    const SizedBox(height: SeedDimension.x1_5),
                  if (descriptionWidget != null)
                    DefaultTextStyle.merge(
                      style: descriptionStyle,
                      child: descriptionWidget,
                    ),
                ],
              ),
            ),
          )
        : const SizedBox.shrink();
    Widget bodySection(double inset) => body == null
        ? const SizedBox.shrink()
        : Padding(
            padding: EdgeInsets.symmetric(
              horizontal: bodyPaddingX == SeedDimension.x6
                  ? inset
                  : bodyPaddingX,
            ),
            child: scrollBody
                ? ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: bodyMaxHeight ?? double.infinity,
                    ),
                    child: SeedScrollArea(
                      focusableWhenScrollable: true,
                      placements: showScrollFog
                          ? const {SeedScrollFogPlacement.bottom}
                          : const {},
                      fogOnlyWhenScrollable: true,
                      fogSize: SeedDimension.x12,
                      showScrolledDivider: hasHeader,
                      child: body!,
                    ),
                  )
                : body!,
          );
    Widget footerSection(double inset) => footer == null
        ? const SizedBox.shrink()
        : Padding(
            padding: EdgeInsets.fromLTRB(
              inset,
              SeedDimension.x4,
              inset,
              SeedDimension.x6,
            ),
            child: footer,
          );
    return Container(
      constraints: BoxConstraints(
        minWidth: effectiveMinWidth,
        maxWidth: fitted == null
            ? maxWidth
            : fitted.clamp(effectiveMinWidth, maxWidth).toDouble(),
        maxHeight: maxHeight,
      ),
      decoration: BoxDecoration(
        color: colors.bg.layerFloating,
        borderRadius: SeedBorderRadius.r5,
        boxShadow: shadows.s3,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              // Horizontal placements can have less room than the two
              // standard insets. Keep text and actions inside their hit
              // bounds, including footers that cannot report intrinsic sizes.
              final width = constraints.maxWidth;
              final inset = math.min(SeedDimension.x6, width / 5);
              final actionInset = ((width - 72) / 2).clamp(
                0.0,
                SeedDimension.x6,
              );
              final stackClose =
                  onClose != null &&
                  width < 120 &&
                  (titleWidget != null || descriptionWidget != null);
              return SingleChildScrollView(
                primary: false,
                child: _PopoverSections(
                  viewportHeight: constraints.maxHeight,
                  minBodyHeight: body == null
                      ? 0
                      : MediaQuery.textScalerOf(context)
                            .scale(typography.t4Regular.fontSize!),
                  children: [
                    headerSection(inset, stackClose),
                    bodySection(inset),
                    footerSection(actionInset),
                  ],
                ),
              );
            },
          ),
          if (onClose != null)
            // The icon sits at top 27 / end 24; the 52px target extends 15px
            // around the 22px icon, as in React.
            PositionedDirectional(
              top: 12,
              end: 9,
              child: SeedPressable(
                semanticsLabel: SeedLocalizations.label(
                  context,
                  SeedLabel.close,
                ),
                focusBorderRadius: SeedBorderRadius.r3,
                onTap: onClose,
                builder: (context, isPressed) => AnimatedContainer(
                  duration: SeedDuration.colorTransition,
                  curve: SeedCurves.easing,
                  width: 52.0,
                  height: 52.0,
                  decoration: BoxDecoration(
                    color: isPressed
                        ? colors.bg.transparentPressed
                        : colors.bg.transparent,
                    borderRadius: SeedBorderRadius.r3,
                  ),
                  child: Center(
                    child: Icon(
                      Icons.close_rounded,
                      size: 22.0,
                      color: colors.fg.neutralSubtle,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// Measure the fixed sections before granting the body its scroll viewport.
// If there is too little room for a body line, let the whole card scroll so
// every section remains reachable.
class _PopoverSections extends MultiChildRenderObjectWidget {
  const _PopoverSections({
    required this.viewportHeight,
    required this.minBodyHeight,
    required super.children,
  });

  final double viewportHeight;
  final double minBodyHeight;

  @override
  _RenderPopoverSections createRenderObject(BuildContext context) =>
      _RenderPopoverSections(viewportHeight, minBodyHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPopoverSections renderObject,
  ) {
    renderObject.update(viewportHeight, minBodyHeight);
  }
}

class _PopoverSectionParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderPopoverSections extends RenderBox
    with
        ContainerRenderObjectMixin<
          RenderBox,
          ContainerBoxParentData<RenderBox>
        >,
        RenderBoxContainerDefaultsMixin<
          RenderBox,
          ContainerBoxParentData<RenderBox>
        > {
  _RenderPopoverSections(this._viewportHeight, this._minBodyHeight);

  double _viewportHeight;
  double _minBodyHeight;

  void update(double viewportHeight, double minBodyHeight) {
    if (_viewportHeight == viewportHeight && _minBodyHeight == minBodyHeight) {
      return;
    }
    _viewportHeight = viewportHeight;
    _minBodyHeight = minBodyHeight;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PopoverSectionParentData) {
      child.parentData = _PopoverSectionParentData();
    }
  }

  @override
  void performLayout() {
    final header = firstChild!;
    final body = childAfter(header)!;
    final footer = childAfter(body)!;
    final width = constraints.maxWidth;
    final slotConstraints = BoxConstraints.tightFor(width: width);
    header.layout(slotConstraints, parentUsesSize: true);
    footer.layout(slotConstraints, parentUsesSize: true);
    final available = _viewportHeight - header.size.height - footer.size.height;
    body.layout(
      slotConstraints.copyWith(
        maxHeight: available >= _minBodyHeight ? available : _viewportHeight,
      ),
      parentUsesSize: true,
    );

    var top = 0.0;
    for (final slot in [header, body, footer]) {
      (slot.parentData! as _PopoverSectionParentData).offset = Offset(0, top);
      top += slot.size.height;
    }
    size = constraints.constrain(Size(width, top));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// Shows popover content in a Flutter modal dialog route at [anchorRect].
///
/// [anchorRect] uses global coordinates; [builder] constructs the route's
/// content. The transparent barrier dismisses by tap when
/// [barrierDismissible] is true (the default). The returned future completes
/// with the dialog route's result. For React's non-modal Popover focus and
/// mounting behavior, use [SeedPopoverTrigger] instead.
Future<T?> showSeedPopover<T>({
  required BuildContext context,
  required Rect anchorRect,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  var side = SeedOverlaySide.bottom;
  return showDialog<T>(
    context: context,
    // Anchor rectangles use global coordinates. Apply safe-area bounds in the
    // layout delegate instead of offsetting the dialog's coordinate origin.
    useSafeArea: false,
    barrierDismissible: barrierDismissible,
    barrierColor: Colors.transparent,
    builder: (dialogContext) {
      final mediaQuery = MediaQuery.of(dialogContext);
      const overflowPadding = 16.0;
      final overlay =
          Navigator.of(dialogContext).overlay!.context.findRenderObject()!
              as RenderBox;
      final localAnchor =
          overlay.globalToLocal(anchorRect.topLeft) & anchorRect.size;

      return StatefulBuilder(
        builder: (context, setState) => CustomSingleChildLayout(
          delegate: _SeedPopoverPositionDelegate(
            onResolved: (resolved) {
              if (side == resolved) return;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted && side != resolved) {
                  setState(() => side = resolved);
                }
              });
            },
            anchor: localAnchor,
            insets: EdgeInsets.fromLTRB(
              math.max(mediaQuery.padding.left, mediaQuery.viewInsets.left) +
                  overflowPadding,
              math.max(mediaQuery.padding.top, mediaQuery.viewInsets.top) +
                  overflowPadding,
              math.max(mediaQuery.padding.right, mediaQuery.viewInsets.right) +
                  overflowPadding,
              math.max(
                    mediaQuery.padding.bottom,
                    mediaQuery.viewInsets.bottom,
                  ) +
                  overflowPadding,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: SeedOverlayScope(
              side: side,
              isPopover: true,
              close: (_) {
                if (dialogContext.mounted &&
                    ModalRoute.of(dialogContext)?.isCurrent == true) {
                  Navigator.of(dialogContext).pop();
                }
              },
              child: Builder(builder: builder),
            ),
          ),
        ),
      );
    },
  );
}

class _SeedPopoverPositionDelegate extends SingleChildLayoutDelegate {
  const _SeedPopoverPositionDelegate({
    required this.anchor,
    required this.insets,
    required this.onResolved,
  });

  final ValueChanged<SeedOverlaySide> onResolved;
  final Rect anchor;
  final EdgeInsets insets;
  static const _gutter = 8.0;

  Rect _bounds(Size size) => Rect.fromLTRB(
    math.min(insets.left, size.width),
    math.min(insets.top, size.height),
    math.max(math.min(insets.left, size.width), size.width - insets.right),
    math.max(math.min(insets.top, size.height), size.height - insets.bottom),
  );

  double _spaceBelow(Rect bounds) =>
      (bounds.bottom - anchor.bottom - _gutter).clamp(0.0, bounds.height);
  double _spaceAbove(Rect bounds) =>
      (anchor.top - _gutter - bounds.top).clamp(0.0, bounds.height);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final bounds = _bounds(constraints.biggest);
    return BoxConstraints.loose(
      Size(bounds.width, math.max(_spaceBelow(bounds), _spaceAbove(bounds))),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final bounds = _bounds(size);
    final below = _spaceBelow(bounds);
    final above = _spaceAbove(bounds);
    final placeBelow = childSize.height <= below || below >= above;
    onResolved(placeBelow ? SeedOverlaySide.bottom : SeedOverlaySide.top);
    return Offset(
      (anchor.center.dx - childSize.width / 2).clamp(
        bounds.left,
        bounds.right - childSize.width,
      ),
      (placeBelow
              ? anchor.bottom + _gutter
              : anchor.top - _gutter - childSize.height)
          .clamp(bounds.top, bounds.bottom - childSize.height),
    );
  }

  @override
  bool shouldRelayout(_SeedPopoverPositionDelegate oldDelegate) =>
      anchor != oldDelegate.anchor || insets != oldDelegate.insets;
}

/// Lifecycle-managed non-modal popover, corresponding to React Popover.Root.
///
/// Unlike the generic `SeedAnchoredOverlay`, this trigger matches React
/// Popover's `lazyMount: false` and `unmountOnExit: false` defaults: content is
/// inserted even before its first opening and stays mounted while closed.
/// [open] overrides [controller]; without either, [defaultOpen] initializes
/// local state. [onOpenChange] reports proposed state changes with a reason.
/// Open popovers focus their content by default and return focus on supported
/// close actions. Escape closes the topmost nested popover; focus leaving
/// the trigger and content closes it when [closeOnFocusOut] is enabled.
///
/// With [autoFocus] disabled, Tab still enters the surface before its controls.
/// Shift+Tab from the surface returns to the opening button when available.
/// Forward traversal continues after the entire trigger group.
class SeedPopoverTrigger extends StatefulWidget {
  /// Creates a popover with an independently built trigger and card.
  ///
  /// [triggerBuilder] receives `(context, isOpen, toggle)`; [builder] runs in
  /// the floating content context. [slide] shifts content inside viewport
  /// bounds and [flip] may choose the opposite side.
  const SeedPopoverTrigger({
    super.key,
    required this.triggerBuilder,
    required this.builder,
    this.anchor,
    this.controller,
    this.open,
    this.defaultOpen = false,
    SeedOverlayOpenChanged? onOpenChange,
    @Deprecated('Use onOpenChange instead.')
    SeedOverlayOpenChanged? onOpenChanged,
    this.side = SeedOverlaySide.bottom,
    this.align = SeedOverlayAlign.center,
    this.gutter = 8,
    this.flip = true,
    this.slide = true,
    this.flipFallbackSides,
    this.flipFallbackPlacements,
    this.overflowPadding = 16,
    this.lazyMount = false,
    this.unmountOnExit = false,
    this.autoFocus = true,
    this.closeOnInteractOutside = true,
    bool? closeOnFocusOut,
    this.sharedFocusNode,
    this.maxWidth = 480,
    this.maxHeight = 600,
  }) : closeOnFocusOut = closeOnFocusOut ?? closeOnInteractOutside,
       onOpenChanged = onOpenChange ?? onOpenChanged,
       assert(onOpenChange == null || onOpenChanged == null);

  /// Creates the trigger from context, open state, and a toggle callback.
  ///
  /// For independent controls, return a root
  /// `Semantics(explicitChildNodes: true, child: ...)` to avoid merging actions.
  final Widget Function(BuildContext, bool, VoidCallback) triggerBuilder;

  /// Creates floating popover content; commonly a [SeedPopover].
  final WidgetBuilder builder;

  /// Optional separate anchor widget for placement.
  final Widget? anchor;

  /// External visibility controller when [open] is null.
  final SeedOverlayController? controller;

  /// Parent-controlled visibility; the parent must accept callbacks and rebuild.
  final bool? open;

  /// Initial visibility and position/focus/dismiss/mounting policies.
  ///
  /// [defaultOpen] defaults to false. [flip], [slide], [autoFocus], and
  /// [closeOnInteractOutside] default to true; [lazyMount] and [unmountOnExit]
  /// both default to false. [closeOnFocusOut] defaults to the value of
  /// [closeOnInteractOutside], mirroring React's outside-interaction policy.
  final bool defaultOpen,
      flip,
      slide,
      lazyMount,
      unmountOnExit,
      autoFocus,
      closeOnInteractOutside,
      closeOnFocusOut;

  /// Caller-owned external focus subtree included in the popover boundary.
  /// Pair with [SeedOverlayScope.tapGroup] for shared pointer handling.
  final FocusNode? sharedFocusNode;

  /// Deprecated Flutter compatibility name for [onOpenChange].
  @Deprecated('Use onOpenChange instead.')
  final SeedOverlayOpenChanged? onOpenChanged;

  /// Receives proposed open changes with [SeedOverlayDismissReason].
  SeedOverlayOpenChanged? get onOpenChange => onOpenChanged;

  /// Distance between the anchor and the card in logical pixels.
  final double gutter;

  /// Extra clearance from each safe-area edge, in logical pixels.
  final double overflowPadding;

  /// Ordered alternatives to the preferred side when [flip] is enabled.
  /// Null uses the opposite side.
  final List<SeedOverlaySide>? flipFallbackSides;

  /// Ordered side/alignment pairs. Takes precedence over [flipFallbackSides].
  final List<SeedOverlayPlacement>? flipFallbackPlacements;

  /// Preferred side of [anchor] or the trigger.
  final SeedOverlaySide side;

  /// Cross-axis alignment of the popover.
  final SeedOverlayAlign align;

  /// Maximum floating card width and height, in logical pixels.
  final double maxWidth, maxHeight;

  @override
  State<SeedPopoverTrigger> createState() => _SeedPopoverTriggerState();
}

class _SeedPopoverTriggerState extends State<SeedPopoverTrigger> {
  final SeedOverlayController _localController = SeedOverlayController();

  @override
  void initState() {
    super.initState();
    if (widget.controller == null &&
        widget.open == null &&
        widget.defaultOpen) {
      _localController.open();
    }
  }

  @override
  void dispose() {
    _localController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SeedPopoverAnchoredOverlay(
    triggerBuilder: (context, open, toggle) => Builder(
      builder: (inside) => SeedPopoverAnchoredOverlay.describeTrigger(
        open,
        widget.triggerBuilder(inside, open, toggle),
      ),
    ),
    overlayBuilder: widget.builder,
    anchor: widget.anchor,
    controller: widget.controller ?? _localController,
    open: widget.open,
    defaultOpen: widget.defaultOpen,
    onOpenChange: widget.onOpenChange,
    side: widget.side,
    gap: widget.gutter,
    align: widget.align,
    flip: widget.flip,
    flipFallbackSides: widget.flipFallbackSides,
    flipFallbackPlacements: widget.flipFallbackPlacements,
    overflowPadding: widget.overflowPadding,
    shift: widget.slide,
    lazyMount: widget.lazyMount,
    unmountOnExit: widget.unmountOnExit,
    maxWidth: widget.maxWidth,
    maxHeight: widget.maxHeight,
    autoFocus: widget.autoFocus,
    enterCurve: SeedCurves.enter,
    // The controller plays backward on exit, unlike the CSS exit keyframes.
    exitCurve: const FlippedCurve(SeedCurves.exit),
    closeOnInteractOutside: widget.closeOnInteractOutside,
    closeOnFocusOut: widget.closeOnFocusOut,
    sharedFocusNode: widget.sharedFocusNode,
  );
}
