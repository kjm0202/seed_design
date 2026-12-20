import 'dart:async' show Timer;
import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart'
    show DeviceGestureSettings, PointerDeviceKind;
import 'package:flutter/rendering.dart' show RenderStack;
import 'package:material_ui/material_ui.dart';

import '../../foundations/colors/seed_color_scheme.dart';
import '../../foundations/colors/seed_palette.dart';
import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../foundations/typography/seed_typography.dart';
import '../../localization/seed_localizations.dart';
import '../../theme/seed_theme.dart';
import '../badge/seed_badge.dart';
import 'seed_anchored_overlay.dart';
import 'seed_bottom_sheet.dart';
import 'seed_menu.dart';
import 'seed_sheet_drag.dart';
import 'seed_sheet_semantics.dart';

/// Shows a grouped SEED Menu Sheet using a bottom-sheet Navigator route.
///
/// [groups] supplies ordered actions and optional group labels. [title] and
/// [description] supply optional introductory text. When [cancelLabel] is
/// omitted, the close button uses the localized
/// [SeedLabel.close] resolved by [SeedLocalizations].
/// When [showCancelButton] is null or omitted, the button is hidden only if
/// the sheet can be dragged closed. An explicit bool takes precedence.
/// [closeOnSelect] defaults to true and requests dismissal before invoking the
/// item's callback. Pass false to keep the sheet open for repeated selections.
/// [labelAlign] defaults to start and [groupLabelAlignments] overrides it for
/// individual groups. [isDismissible] controls route dismissal.
/// [enableDrag] enables dragging when dismissible, and [showHandle] controls
/// the visual handle, defaulting to [enableDrag]. [semanticsLabel] names
/// the dialog independently of its visible title. [itemLabelAlignments]
/// takes precedence over group and sheet alignment. [onBackdropTap] runs after
/// any backdrop dismissal request, including taps with [isDismissible] false.
Future<T?> showSeedMenuSheet<T>({
  required BuildContext context,
  String? title,
  String? semanticsLabel,
  String? description,
  required List<SeedMenuGroupData> groups,
  String? cancelLabel,
  bool? showCancelButton,
  bool closeOnSelect = true,
  TextAlign labelAlign = TextAlign.start,
  bool isDismissible = true,
  VoidCallback? onBackdropTap,
  bool enableDrag = true,
  bool? showHandle,
  List<TextAlign>? groupLabelAlignments,
  Map<SeedMenuItemData, TextAlign>? itemLabelAlignments,
}) => showSeedBottomSheet<T>(
  context: context,
  isDismissible: isDismissible,
  onBackdropTap: onBackdropTap,
  enableDrag: enableDrag && isDismissible,
  child: SeedMenuSheet(
    title: title,
    semanticsLabel: semanticsLabel,
    description: description,
    groups: groups,
    cancelLabel: cancelLabel,
    showCancelButton: showCancelButton ?? !(enableDrag && isDismissible),
    closeOnSelect: closeOnSelect,
    labelAlign: labelAlign,
    showHandle: showHandle,
    swipeable: enableDrag,
    handleDragDismissible: isDismissible,
    groupLabelAlignments: groupLabelAlignments,
    itemLabelAlignments: itemLabelAlignments,
  ),
);

/// A grouped action sheet with scrollable menu items.
///
/// The header and close button stay fixed while space allows. They join the
/// scrollable content if they would take up the space needed by the actions.
///
/// This widget renders the sheet and relies on its overlay scope or Navigator
/// for dismissal. [swipeable] and [handleDragDismissible] are Flutter-specific
/// composition options used by [showSeedMenuSheet], not React Root props.
class SeedMenuSheet extends StatelessWidget {
  /// Creates a menu-sheet surface from ordered [groups].
  ///
  /// [showCancelButton], [closeOnSelect], [swipeable] and
  /// [handleDragDismissible] are true by default. Pass [closeOnSelect] as
  /// false to allow repeated selections in the same sheet. An omitted
  /// [cancelLabel] uses [SeedLocalizations] for the rendered close button.
  /// [showHandle] defaults to [swipeable]. Item alignment overrides group
  /// alignment, which overrides [labelAlign].
  const SeedMenuSheet({
    super.key,
    this.title,
    this.semanticsLabel,
    this.description,
    required this.groups,
    String? cancelLabel,
    this.showCancelButton = true,
    this.closeOnSelect = true,
    this.labelAlign = TextAlign.start,
    bool? showHandle,
    this.swipeable = true,
    this.handleDragDismissible = true,
    this.groupLabelAlignments,
    this.itemLabelAlignments,
    // Preserve the public named parameter and getter.
    // ignore: prefer_initializing_formals
  }) : _cancelLabel = cancelLabel,
       showHandle = showHandle ?? swipeable;

  /// Optional heading centered above the groups.
  final String? title;

  /// Explicit accessible dialog name, including when no title is shown.
  final String? semanticsLabel;

  /// Optional supporting paragraph below [title].
  final String? description;

  /// Ordered groups of action rows.
  final List<SeedMenuGroupData> groups;
  final String? _cancelLabel;

  /// The supplied label, or the context-free compatibility default `닫기`.
  ///
  /// The visible and visually hidden buttons resolve [SeedLabel.close]
  /// through [SeedLocalizations] when no label was supplied.
  String get cancelLabel => _cancelLabel ?? '닫기';

  /// Whether to show the cancel action below the list.
  ///
  /// When false, the close action remains available to assistive technology
  /// and becomes visible when it receives keyboard focus.
  final bool showCancelButton;

  /// When true, requests dismissal before invoking the selected item's callback.
  ///
  /// When false, runs the callback without requesting dismissal so the user can
  /// select actions repeatedly.
  final bool closeOnSelect;

  /// Default horizontal alignment for item labels.
  ///
  /// [TextAlign.center] centers the label, description, and any leading or
  /// trailing content together within the full-width action row.
  final TextAlign labelAlign;

  /// Whether the top drag-handle indicator is visible.
  final bool showHandle;

  /// The swipeable variant uses 24px header inset; the legacy non-drawer
  /// MenuSheet uses 16px. [showSeedMenuSheet] derives this from `enableDrag`.
  final bool swipeable;

  /// Whether the swipeable handle can dismiss the containing sheet.
  final bool handleDragDismissible;

  /// Optional per-group alignment matching MenuSheetGroup.labelAlign.
  final List<TextAlign>? groupLabelAlignments;

  /// Alignment overrides keyed by the corresponding item in [groups].
  final Map<SeedMenuItemData, TextAlign>? itemLabelAlignments;

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final mediaQuery = MediaQuery.of(context);

    final surface = Align(
      alignment: Alignment.bottomCenter,
      widthFactor: 1,
      heightFactor: 1,
      child: SafeArea(
        top: false,
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) => ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 480,
              maxHeight: SeedSheetPositioner.maxHeightOf(context, constraints),
            ),
            child: SizedBox(
              width: double.infinity,
              child: Material(
                color: colors.bg.layerFloating,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(SeedRadius.r5),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        swipeable ? 24 : 16,
                        16,
                        16 + mediaQuery.padding.bottom,
                      ),
                      // The close button grows over the last row on focus. Keep the
                      // whole action list before it in both traversal directions.
                      child: FocusTraversalGroup(
                        child: LayoutBuilder(builder: _buildContent),
                      ),
                    ),
                    if (!showCancelButton)
                      PositionedDirectional(
                        start: 0,
                        end: 0,
                        top: 0,
                        bottom: mediaQuery.padding.bottom,
                        child: _SeedMenuSheetHiddenClose(
                          label:
                              _cancelLabel ??
                              SeedLocalizations.label(context, SeedLabel.close),
                          onClose: () => _close(
                            context,
                            SeedOverlayDismissReason.closeButton,
                          ),
                        ),
                      ),
                    if (showHandle)
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: _SeedMenuSheetHandle(
                            swipeable: swipeable,
                            dismissible: handleDragDismissible,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final label = semanticsLabel ?? webSheetText(title);
    final hint = webSheetText(description);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.dialog,
      namesRoute: label != null,
      label: label,
      hint: hint,
      // Legacy Content uses Dialog, even inside a drawer-capable trigger.
      // Claim vertical gestures before that ancestor, after the inner list.
      child:
          !swipeable &&
              context.findAncestorWidgetOfExactType<SeedSheetDragDismiss>() !=
                  null
          ? GestureDetector(
              excludeFromSemantics: true,
              onVerticalDragStart: (_) {},
              child: surface,
            )
          : surface,
    );
  }

  static const _rowMinHeight = 52.0;
  static const _headerSpacing = 16.0;
  static const _descriptionSpacing = 4.0;
  static const _cancelSpacing = 10.0;
  static const _cancelPadding = EdgeInsets.symmetric(
    horizontal: 20,
    vertical: 14,
  );

  Widget _buildContent(BuildContext context, BoxConstraints constraints) {
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final titleStyle = typography.t6Bold.copyWith(color: colors.fg.neutral);
    final descriptionStyle = typography.t4Regular.copyWith(
      color: colors.fg.neutralMuted,
    );
    final cancelStyle = typography.t5Medium.copyWith(color: colors.fg.neutral);
    final cancelText = showCancelButton
        ? _cancelLabel ?? SeedLocalizations.label(context, SeedLabel.close)
        : null;

    final hasHeader = title != null || description != null;
    final listSpace = groups.isEmpty ? 0.0 : _rowMinHeight;
    final fixedSpace = constraints.maxHeight - listSpace;
    final width = constraints.maxWidth;

    // Only measure the optional fixed text. Laying out the actions a second
    // time would be expensive for a long menu.
    final cancelHeight = cancelText == null
        ? 0.0
        : _cancelSpacing +
              math.max(
                _rowMinHeight,
                _textHeight(
                      context,
                      cancelText,
                      cancelStyle,
                      math.max(0, width - _cancelPadding.horizontal),
                    ) +
                    _cancelPadding.vertical,
              );
    final scrollCancel = cancelText != null && cancelHeight > fixedSpace;
    final headerHeight = hasHeader && !scrollCancel
        ? _headerSpacing +
              _textHeight(context, title, titleStyle, width) +
              (title != null && description != null ? _descriptionSpacing : 0) +
              _textHeight(context, description, descriptionStyle, width)
        : 0.0;
    final scrollHeader =
        hasHeader && (scrollCancel || headerHeight + cancelHeight > fixedSpace);

    final header = hasHeader
        ? Padding(
            padding: const EdgeInsets.only(bottom: _headerSpacing),
            child: Column(
              children: [
                if (title != null)
                  Semantics(
                    header: true,
                    child: Text(
                      title!,
                      style: titleStyle,
                      textAlign: TextAlign.center,
                    ),
                  ),
                if (description != null) ...[
                  if (title != null)
                    const SizedBox(height: _descriptionSpacing),
                  Text(
                    description!,
                    style: descriptionStyle,
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          )
        : null;
    final cancel = cancelText == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: _cancelSpacing),
            child: SeedPressable(
              focusBorderRadius: SeedBorderRadius.r3,
              onTap: () =>
                  _close(context, SeedOverlayDismissReason.closeButton),
              builder: (context, engaged) => Container(
                decoration: BoxDecoration(
                  color: engaged
                      ? colors.bg.neutralWeakPressed
                      : colors.bg.neutralWeak,
                  borderRadius: SeedBorderRadius.r3,
                ),
                constraints: const BoxConstraints(minHeight: _rowMinHeight),
                padding: _cancelPadding,
                alignment: Alignment.center,
                child: Text(cancelText, style: cancelStyle),
              ),
            ),
          );

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header != null && !scrollHeader) header,
        Flexible(
          key: const ValueKey('menu-sheet-scroll-body'),
          child: SeedSheetDragDismiss.scrollBody(
            enabled: swipeable,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (header != null && scrollHeader) header,
                for (var g = 0; g < groups.length; g++) ...[
                  if (g > 0) const SizedBox(height: 10),
                  ..._buildGroup(context, groups[g], g, colors, typography),
                ],
                if (cancel != null && scrollCancel) cancel,
              ],
            ),
          ),
        ),
        if (cancel != null && !scrollCancel) cancel,
      ],
    );
    // Drawer suppresses the synthetic click after a Web touch drag. Keep
    // native tap tolerance and any tighter platform setting.
    if (!kIsWeb || !swipeable) return content;
    final media = MediaQuery.of(context);
    if ((media.gestureSettings.touchSlop ?? double.infinity) <= 10) {
      return content;
    }
    return MediaQuery(
      data: media.copyWith(
        gestureSettings: const DeviceGestureSettings(touchSlop: 10),
      ),
      child: content,
    );
  }

  List<Widget> _buildGroup(
    BuildContext context,
    SeedMenuGroupData group,
    int index,
    SeedColorScheme colors,
    SeedTypography typography,
  ) {
    final alignments = groupLabelAlignments;
    final align = alignments != null && index < alignments.length
        ? alignments[index]
        : labelAlign;
    final occurrences = Map<SeedMenuItemData, int>.identity();
    return [
      if (group.label != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
          child: Text(
            group.label!,
            style: typography.t3Bold.copyWith(color: colors.fg.neutralSubtle),
          ),
        ),
      Material(
        key: ValueKey(index),
        color: colors.bg.neutralWeak,
        borderRadius: SeedBorderRadius.r4,
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, item) in group.items.indexed)
              _buildSheetItem(
                context,
                item,
                colors,
                typography,
                itemLabelAlignments?[item] ?? align,
                first: index == 0,
                key: ValueKey((
                  ObjectKey(item),
                  occurrences.update(
                    item,
                    (count) => count + 1,
                    ifAbsent: () => 0,
                  ),
                )),
                showDivider: index < group.items.length - 1,
              ),
          ],
        ),
      ),
    ];
  }

  static double _textHeight(
    BuildContext context,
    String? text,
    TextStyle style,
    double width,
  ) {
    if (text == null) return 0;
    final defaults = DefaultTextStyle.of(context);
    final media = MediaQuery.of(context);
    var effectiveStyle = defaults.style
        .merge(style)
        .copyWith(
          height: media.lineHeightScaleFactorOverride,
          letterSpacing: media.letterSpacingOverride,
          wordSpacing: media.wordSpacingOverride,
        );
    if (media.boldText) {
      effectiveStyle = effectiveStyle.copyWith(fontWeight: FontWeight.bold);
    }
    final overflow = effectiveStyle.overflow ?? defaults.overflow;
    final painter =
        TextPainter(
          text: TextSpan(text: text, style: effectiveStyle),
          textDirection: Directionality.of(context),
          textScaler: media.textScaler,
          locale: Localizations.maybeLocaleOf(context),
          maxLines: defaults.maxLines,
          ellipsis: overflow == TextOverflow.ellipsis ? '…' : null,
          textWidthBasis: defaults.textWidthBasis,
          textHeightBehavior:
              defaults.textHeightBehavior ??
              DefaultTextHeightBehavior.maybeOf(context),
        )..layout(
          maxWidth: defaults.softWrap || overflow == TextOverflow.ellipsis
              ? width
              : double.infinity,
        );
    final height = painter.height;
    painter.dispose();
    return height;
  }

  Widget _buildSheetItem(
    BuildContext context,
    SeedMenuItemData item,
    SeedColorScheme colors,
    SeedTypography typography,
    TextAlign itemLabelAlign, {
    required LocalKey key,
    required bool first,
    required bool showDivider,
  }) {
    final centered = itemLabelAlign == TextAlign.center;
    Color labelColor;
    if (!item.enabled) {
      labelColor = colors.fg.disabled;
    } else if (item.isDestructive) {
      labelColor = colors.fg.critical;
    } else {
      labelColor = colors.fg.neutral;
    }

    return SeedPressable(
      key: key,
      enabled: item.enabled,
      enableScale: false,
      focusRingInside: true,
      focusBorderRadius: BorderRadius.vertical(
        top: first ? const Radius.circular(SeedRadius.r4) : Radius.zero,
        bottom: showDivider
            ? Radius.zero
            : const Radius.circular(SeedRadius.r4),
      ),
      onTap: () {
        if (closeOnSelect) _close(context, SeedOverlayDismissReason.action);
        item.onTap?.call();
      },
      builder: (context, engaged) => Container(
        constraints: const BoxConstraints(minHeight: _rowMinHeight),
        color: engaged ? colors.bg.neutralWeakPressed : colors.bg.neutralWeak,
        foregroundDecoration: showDivider
            ? BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: colors.stroke.neutralMuted),
                ),
              )
            : null,
        child: SeedContentScale(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: SeedDimension.x4,
              vertical: SeedDimension.x3_5,
            ),
            child: Row(
              mainAxisAlignment: centered
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: [
                if (item.prefixIcon != null) ...[
                  IconTheme(
                    data: IconThemeData(size: 22, color: labelColor),
                    child: item.prefixIcon!,
                  ),
                  const SizedBox(width: SeedDimension.x3_5),
                ],
                Flexible(
                  fit: centered ? FlexFit.loose : FlexFit.tight,
                  child: Column(
                    crossAxisAlignment: centered
                        ? CrossAxisAlignment.center
                        : CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.label,
                        textAlign: itemLabelAlign,
                        style: typography.t5Regular.copyWith(
                          color: labelColor,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      if (item.description != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.description!,
                          textAlign: itemLabelAlign,
                          style: typography.t3Medium.copyWith(
                            color: item.enabled
                                ? colors.fg.neutralSubtle
                                : colors.fg.disabled,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (item.badge != null)
                  SeedBadge(
                    label: item.badge!,
                    tone: item.isDestructive
                        ? SeedBadgeTone.critical
                        : SeedBadgeTone.neutral,
                  ),
                if (item.suffixIcon != null) ...[
                  const SizedBox(width: SeedDimension.x3_5),
                  IconTheme(
                    data: IconThemeData(size: 18, color: labelColor),
                    child: item.suffixIcon!,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SeedMenuSheetHiddenClose extends StatefulWidget {
  const _SeedMenuSheetHiddenClose({required this.label, required this.onClose});

  final String label;
  final VoidCallback onClose;

  @override
  State<_SeedMenuSheetHiddenClose> createState() =>
      _SeedMenuSheetHiddenCloseState();
}

class _SeedMenuSheetHiddenCloseState extends State<_SeedMenuSheetHiddenClose> {
  final _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _focusNode,
    builder: (context, _) {
      final focused = _focusNode.hasFocus;
      return Align(
        alignment: AlignmentDirectional.bottomStart,
        child: Padding(
          padding: focused ? const EdgeInsets.all(8) : EdgeInsets.zero,
          child: SeedPressable(
            focusNode: _focusNode,
            behavior: HitTestBehavior.deferToChild,
            enableScale: false,
            focusRingInside: true,
            semanticsLabel: widget.label,
            onTap: widget.onClose,
            child: focused
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.seedColor.bg.neutralWeak,
                      borderRadius: SeedBorderRadius.r1,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Text(
                        widget.label,
                        style: context.seedTypography.t5Medium.copyWith(
                          color: context.seedColor.fg.neutral,
                        ),
                      ),
                    ),
                  )
                : const SizedBox(width: 1, height: 1),
          ),
        ),
      );
    },
  );
}

/// The React swipeable sheet recognises a drag on the handle itself, including
/// a short, fast swipe. Flutter's enclosing ModalBottomSheetRoute uses a
/// different fling threshold, so this touch target applies the Drawer
/// release rules to handle gestures while the route keeps handling body drags.
class _SeedMenuSheetHandle extends StatefulWidget {
  const _SeedMenuSheetHandle({
    required this.swipeable,
    required this.dismissible,
  });

  final bool swipeable;
  final bool dismissible;

  @override
  State<_SeedMenuSheetHandle> createState() => _SeedMenuSheetHandleState();
}

class _SeedMenuSheetHandleState extends State<_SeedMenuSheetHandle> {
  int? _pointer;
  Offset? _start;
  Duration? _startTime;
  PointerDeviceKind? _kind;
  bool _moved = false;
  bool _dismissScheduled = false;
  bool _hovered = false;
  Timer? _opening;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      _opening = Timer(
        const Duration(milliseconds: 500),
        () => _opening = null,
      );
    }
  }

  @override
  void dispose() {
    _opening?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(_SeedMenuSheetHandle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.swipeable || (oldWidget.dismissible && !widget.dismissible)) {
      _clearPointer();
    }
    if (!widget.swipeable) _hovered = false;
  }

  void _clearPointer() {
    _pointer = null;
    _start = null;
    _startTime = null;
    _kind = null;
    _moved = false;
  }

  void _resetPointer() => setState(_clearPointer);

  void _pointerDown(PointerDownEvent event) {
    if (_pointer != null) return;
    setState(() => _pointer = event.pointer);
    // A managed trigger already has one drag owner (including controlled
    // requests that leave the route open). Standalone pages and the Navigator
    // helper retain the short-swipe fallback for coalesced events.
    if (!widget.dismissible || SeedOverlayScope.maybeOf(context) != null) {
      return;
    }
    _start = event.position;
    _startTime = event.timeStamp;
    _kind = event.kind;
    _moved = false;
  }

  void _pointerMove(PointerMoveEvent event) {
    // Keep the original press across opening, but require a real move
    // after the guard expires. A late up alone must not close the sheet.
    if (event.pointer != _pointer || _start == null || _opening != null) return;
    final threshold = _kind == PointerDeviceKind.touch ? 10.0 : 2.0;
    if ((event.position - _start!).distance > threshold) _moved = true;
  }

  void _pointerUp(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    if (_start == null || _startTime == null || !widget.dismissible) {
      _resetPointer();
      return;
    }
    final dy = event.position.dy - _start!.dy;
    final elapsedMicros = (event.timeStamp - _startTime!).inMicroseconds;
    final shouldDismiss =
        _moved &&
        dy > 0 &&
        !SeedSheetDragDismiss.isDragBlocked(context, event.pointer) &&
        _shouldDismissDrag(dy, elapsedMicros);
    _resetPointer();
    if (!shouldDismiss || _dismissScheduled) return;

    // The surrounding bottom-sheet route recognises body swipes separately.
    // Defer dismissal to avoid popping its parent if the route already popped.
    _dismissScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _dismissScheduled = false;
      if (mounted &&
          widget.swipeable &&
          widget.dismissible &&
          ModalRoute.of(context)?.isCurrent == true) {
        _close(context, SeedOverlayDismissReason.drag);
      }
    });
    // A pointer-up alone need not trigger another frame on Flutter Web.
    // Schedule one so the guarded close runs even without a concurrent fling.
    WidgetsBinding.instance.scheduleFrame();
  }

  bool _shouldDismissDrag(double dy, int elapsedMicros) {
    // React Drawer useDrawer.ts: velocity > 0.4 CSS px/ms, or distance >=
    // 25% of the actual visible sheet height. Using pointer event timestamps
    // matches rapid browser mouse/touch sequences that Flutter's fling tracker
    // may coalesce into one or fewer samples.
    final height = context
        .findAncestorRenderObjectOfType<RenderStack>()
        ?.size
        .height;
    final longEnough = height != null && dy >= height * .25;
    // React useDrawer.ts computes abs(distance) / timeTaken without a zero
    // guard. A down/up pair in the same millisecond therefore has +Infinity
    // velocity for a nonzero drag and crosses its 0.4 CSS px/ms threshold.
    // Flutter may report such input with identical PointerEvent timestamps;
    // reject a true slow drag only when elapsed time is positive and measured.
    final fastEnough =
        elapsedMicros == 0 ||
        (elapsedMicros > 0 && dy * 1000000 / elapsedMicros > 400);
    return longEnough || fastEnough;
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.seedIsDark;
    final active = _hovered || _pointer != null;
    final visual = SizedBox(
      width: 44,
      // The official handle touch area is 44x44 centered on the bar at y=8.
      // The part inside the sheet spans y=0..30.
      height: widget.swipeable ? 30 : 10,
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : SeedDuration.colorTransition,
            curve: SeedCurves.easing,
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: active
                  ? (dark ? SeedPalette.gray500Dark : SeedPalette.gray500Light)
                  : (dark ? SeedPalette.gray400Dark : SeedPalette.gray400Light),
              borderRadius: SeedBorderRadius.full,
            ),
          ),
        ),
      ),
    );
    if (!widget.swipeable) return visual;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _pointerDown,
        onPointerMove: _pointerMove,
        onPointerUp: _pointerUp,
        onPointerCancel: (event) {
          if (event.pointer == _pointer) _resetPointer();
        },
        child: visual,
      ),
    );
  }
}

void _close(BuildContext context, SeedOverlayDismissReason reason) {
  final scope = SeedOverlayScope.maybeOf(context);
  if (scope != null) {
    scope.close(reason);
    return;
  }
  final route = ModalRoute.of(context);
  if (route is ModalBottomSheetRoute && !route.isCurrent) {
    // A non-modal sibling may leave this menu accessible below it.
    if (route.isActive && route.animation?.status != AnimationStatus.reverse) {
      route.navigator?.removeRoute(route);
    }
    return;
  }
  Navigator.of(context).pop();
}
