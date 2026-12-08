import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:flutter/rendering.dart'
    show BoxHitTestResult, BoxParentData, PaintingContext, RenderBox;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart' show SemanticsRole;

import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/feedback/seed_control.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../foundations/typography/seed_typography.dart' show SeedFontSize;
import '../../theme/seed_theme.dart';
import '../layout/seed_divider.dart';
import '../selection/seed_radio.dart';
import '../selection/seed_switch.dart';
import '../selection/selection_mark_scale.dart';

/// Vertical alignment for prefix and suffix in [SeedListItem].
/// [SeedListItemAlign.center] centers row content and
/// [SeedListItemAlign.top] aligns it at the top.
enum SeedListItemAlign {
  /// Center items vertically.
  center,

  /// Align items to the top.
  top,
}

/// List Item component of SEED Design System.
///
/// Features prefix slot (avatar/icon), title, detail (subtitle),
/// suffix slot (chevron, switch, badge), highlighted state,
/// and pressed feedback with margin/radius motion.
class SeedListItem extends StatelessWidget {
  /// Custom title widget, mutually exclusive with [titleText].
  /// Descendant text inherits the title style and can override it.
  final Widget? title;

  /// Plain title rendered with SEED typography when [title] is null.
  final String? titleText;

  /// Custom supporting content, taking precedence over [detailText].
  /// Descendant text inherits the detail style and can override it.
  final Widget? detail;

  /// Optional supporting text below the title.
  final String? detailText;

  /// Leading avatar, icon, or widget at the beginning of the row.
  final Widget? prefix;

  /// Trailing icon, badge, or control at the end of the row.
  final Widget? suffix;

  /// Optional trailing text before [suffix]. Wraps when space is limited.
  /// Uses the subtle neutral foreground even when the row is disabled.
  final String? suffixText;

  /// Vertical alignment of row parts; defaults to [SeedListItemAlign.center].
  final SeedListItemAlign align;

  /// Highlights the row with a themed brand background when true.
  final bool highlighted;

  /// Controls tap and pressed feedback, and disabled text color.
  final bool enabled;

  /// Null follows the enclosing [SeedList]; React lists have no divider by default.
  final bool? showDivider;

  /// Optional checked accessibility state for checkbox-like rows.
  final bool? checked;

  /// Optional toggled accessibility state for switch-like rows.
  final bool? toggled;

  /// Called on row activation when [enabled] is true.
  final VoidCallback? onTap;

  /// URI exposed to accessibility services for a navigable link row. The
  /// title and detail supply the link name. The caller opens the destination
  /// in [onTap].
  final Uri? linkUrl;

  /// Internal row padding; defaults to 16 horizontal and 12 vertical pixels.
  final EdgeInsetsGeometry padding;

  final bool _radioContent;

  final bool? _mixed;

  /// Creates an interactive or informational list item.
  ///
  /// Passing both [title] and [titleText] is invalid. [showDivider] can
  /// override an enclosing [SeedList.showDividers].
  const SeedListItem({
    super.key,
    this.title,
    this.titleText,
    this.detail,
    this.detailText,
    this.prefix,
    this.suffix,
    this.suffixText,
    this.align = SeedListItemAlign.center,
    this.highlighted = false,
    this.enabled = true,
    this.showDivider,
    this.checked,
    this.toggled,
    this.onTap,
    this.linkUrl,
    this.padding = const EdgeInsets.symmetric(
      horizontal: SeedDimension.x4,
      vertical: SeedDimension.x3,
    ),
  }) : _radioContent = false,
       _mixed = null,
       assert(
         title == null || titleText == null,
         'Cannot provide both title and titleText',
       );

  // SeedRadio owns the selection semantics and interaction in this composition.
  const SeedListItem._radioContent({
    required this.titleText,
    required this.detailText,
    required this.prefix,
    required this.enabled,
    required this.showDivider,
  }) : _radioContent = true,
       title = null,
       detail = null,
       suffix = null,
       suffixText = null,
       highlighted = false,
       align = SeedListItemAlign.center,
       checked = null,
       _mixed = null,
       toggled = null,
       onTap = null,
       linkUrl = null,
       padding = const EdgeInsets.symmetric(
         horizontal: SeedDimension.x4,
         vertical: SeedDimension.x3,
       );

  const SeedListItem._checkContent({
    required bool indeterminate,
    required this.checked,
    required this.titleText,
    required this.detailText,
    required this.prefix,
    required this.enabled,
    required this.showDivider,
    required this.onTap,
    required this.suffix,
  }) : _radioContent = false,
       _mixed = indeterminate ? true : null,
       title = null,
       detail = null,
       suffixText = null,
       align = SeedListItemAlign.center,
       highlighted = false,
       toggled = null,
       linkUrl = null,
       padding = const EdgeInsets.symmetric(
         horizontal: SeedDimension.x4,
         vertical: SeedDimension.x3,
       );

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final list = _SeedListDividers.maybeOf(context);
    final parentInteraction = onTap == null
        ? SeedInteractionState.maybeOf(context)
        : null;
    final hasControl =
        onTap != null || checked != null || toggled != null || linkUrl != null;
    final titleStyle = typography.t5Regular.copyWith(
      color: enabled ? colors.fg.neutral : colors.fg.disabled,
    );
    final detailStyle = typography.t3Regular.copyWith(
      color: enabled ? colors.fg.neutralSubtle : colors.fg.disabled,
    );
    final titleWidget = title == null
        ? Text(titleText ?? '', style: titleStyle)
        : DefaultTextStyle.merge(style: titleStyle, child: title!);
    final detailWidget = detail != null
        ? DefaultTextStyle.merge(style: detailStyle, child: detail!)
        : detailText != null
        ? Text(detailText!, style: detailStyle)
        : null;

    // Link adornments have their own semantics so they cannot absorb the name.
    Widget accessory(Widget child) =>
        linkUrl == null ? child : Semantics(container: true, child: child);

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        titleWidget,
        if (detailWidget != null) ...[
          const SizedBox(height: SeedDimension.x0_5),
          detailWidget,
        ],
      ],
    );
    final trailing = suffix == null
        ? null
        : IconTheme(
            data: IconThemeData(
              size: 18,
              color: enabled ? colors.fg.neutralSubtle : colors.fg.disabled,
            ),
            child: accessory(suffix!),
          );
    final titleReserve = suffixText == null
        ? 0.0
        : 2 *
              MediaQuery.textScalerOf(context)
                  .scale(titleStyle.fontSize ?? SeedFontSize.t5);
    final row = ListRowMarkScope(
      child: Row(
        crossAxisAlignment: align == SeedListItemAlign.center
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          if (prefix != null) ...[
            IconTheme(
              data: IconThemeData(
                size: 22,
                color: enabled ? colors.fg.neutral : colors.fg.disabled,
              ),
              child: accessory(prefix!),
            ),
            const SizedBox(width: SeedDimension.x3),
          ],
          Expanded(
            child: _ListItemTextLayout(
              align: align,
              titleReserve: titleReserve,
              body: body,
              text: suffixText == null
                  ? null
                  : accessory(
                      Text(
                        suffixText!,
                        softWrap: true,
                        style: titleStyle.copyWith(
                          color: colors.fg.neutralSubtle,
                        ),
                      ),
                    ),
              trailing: trailing,
            ),
          ),
        ],
      ),
    );

    Widget surface(bool pressed) {
      final engaged =
          enabled &&
          (pressed ||
              parentInteraction?.pressed == true ||
              parentInteraction?.hovered == true);
      final idleColor = highlighted
          ? colors.bg.brandWeak
          : colors.bg.transparent;
      final pressedColor = highlighted
          ? colors.bg.brandWeakPressed
          : colors.bg.transparentPressed;
      return Stack(
        children: [
          Positioned.fill(
            child: AnimatedContainer(
              duration: SeedDuration.d3,
              curve: SeedCurves.easing,
              margin: EdgeInsets.symmetric(
                horizontal: engaged ? SeedDimension.x1_5 : 0,
              ),
              decoration: BoxDecoration(
                color: engaged ? pressedColor : idleColor,
                borderRadius: BorderRadius.circular(
                  engaged ? SeedDimension.x2_5 : 0,
                ),
              ),
            ),
          ),
          Padding(
            padding: padding,
            child: hasControl || parentInteraction != null
                ? SeedContentScale(
                    pressed: parentInteraction?.pressed,
                    child: row,
                  )
                : row,
          ),
        ],
      );
    }

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasControl)
          SeedPressable(
            enabled: enabled && onTap != null,
            semanticsLinkUrl: linkUrl,
            onTap: onTap,
            enableScale: false,
            // Rows touch their neighbours, so an outside ring would be cut.
            focusRingInside: true,
            semanticButton:
                checked == null &&
                toggled == null &&
                onTap != null &&
                linkUrl == null,
            activateOnEnter: checked == null && toggled == null,
            unfocusOnDisabledTap:
                !enabled && (checked != null || toggled != null),
            checked: checked,
            mixed: _mixed,
            toggled: toggled,
            builder: (context, isPressed) => surface(isPressed),
          )
        else
          surface(false),
        if (showDivider ?? list?.showDividers ?? false) const SeedDivider(),
      ],
    );
    return _radioContent || list == null
        ? content
        : Semantics(role: SemanticsRole.listItem, child: content);
  }
}

/// A link row with the same visual layout as [SeedListItem].
///
/// The URI is part of its semantics. [onTap] opens the destination in the
/// application, allowing consumers to choose their navigation integration.
class SeedListLinkItem extends StatelessWidget {
  /// Creates a link-semantics list row; [onTap] performs actual navigation.
  const SeedListLinkItem({
    super.key,
    required this.uri,
    this.title,
    this.titleText,
    this.detail,
    this.detailText,
    this.prefix,
    this.suffix,
    this.suffixText,
    this.align = SeedListItemAlign.center,
    this.highlighted = false,
    this.enabled = true,
    this.showDivider,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(
      horizontal: SeedDimension.x4,
      vertical: SeedDimension.x3,
    ),
  }) : assert(title == null || titleText == null);

  /// Destination URI announced to assistive technologies.
  final Uri uri;

  /// Optional custom [title] and [detail] content, plus [prefix] and [suffix]
  /// adornments. [title] cannot be combined with [titleText].
  final Widget? title, detail, prefix, suffix;

  /// Plain-text [titleText], [detailText], and [suffixText] alternatives.
  final String? titleText, detailText, suffixText;

  /// Position of leading and trailing content, defaulting to center.
  final SeedListItemAlign align;

  /// [highlighted] gives a brand background; [enabled] gates interactions.
  final bool highlighted, enabled;

  /// Optional divider override; null inherits [SeedList.showDividers].
  final bool? showDivider;

  /// Invoked for navigation; a URI by itself does not open its destination.
  final VoidCallback? onTap;

  /// Row inset; defaults to 16 horizontal and 12 vertical pixels.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => SeedListItem(
    title: title,
    titleText: titleText,
    detail: detail,
    detailText: detailText,
    prefix: prefix,
    suffix: suffix,
    suffixText: suffixText,
    align: align,
    highlighted: highlighted,
    enabled: enabled,
    showDivider: showDivider,
    onTap: onTap,
    linkUrl: uri,
    padding: padding,
  );
}

/// Container that groups multiple [SeedListItem] items with optional dividers.
class SeedList extends StatelessWidget {
  /// Rows or other list content in display order.
  final List<Widget> children;

  /// Controls default dividers within [SeedListItem] descendants (false).
  final bool showDividers;

  /// Creates a semantic list with inherited divider behavior.
  const SeedList({
    super.key,
    required this.children,
    this.showDividers = false,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    role: SemanticsRole.list,
    child: _SeedListDividers(
      showDividers: showDividers,
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    ),
  );
}

class _SeedListDividers extends InheritedWidget {
  const _SeedListDividers({required this.showDividers, required super.child});

  final bool showDividers;

  static _SeedListDividers? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SeedListDividers>();

  @override
  bool updateShouldNotify(_SeedListDividers oldWidget) =>
      showDividers != oldWidget.showDividers;
}

/// Header presentation variants: [SeedListHeaderVariant.mediumWeak] is
/// muted medium text, [SeedListHeaderVariant.boldSolid] is bold neutral text.
enum SeedListHeaderVariant {
  /// Muted medium-weight heading.
  mediumWeak,

  /// Bold neutral heading.
  boldSolid,
}

/// Accessible section heading with optional trailing content.
class SeedListHeader extends StatelessWidget {
  /// Creates a list header using themed spacing and typography.
  const SeedListHeader({
    super.key,
    required this.title,
    this.suffix,
    this.variant = SeedListHeaderVariant.mediumWeak,
    this.padding = const EdgeInsets.symmetric(
      horizontal: SeedSpacingX.globalGutter,
      vertical: SeedDimension.x2,
    ),
  });

  /// Heading text.
  final String title;

  /// Optional trailing widget displayed beside [title]. Text inherits the
  /// header's variant style and can override individual style properties.
  final Widget? suffix;

  /// Typography variant, defaulting to [SeedListHeaderVariant.mediumWeak].
  final SeedListHeaderVariant variant;

  /// Insets around the heading; defaults to the global gutter horizontally.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final typography = context.seedTypography;
    final foreground = context.seedColor.fg;
    final style = variant == SeedListHeaderVariant.boldSolid
        ? typography.t4Bold.copyWith(color: foreground.neutral)
        : typography.t4Medium.copyWith(color: foreground.neutralSubtle);
    return Semantics(
      header: true,
      child: Padding(
        padding: padding,
        child: DefaultTextStyle.merge(
          style: style,
          child: Row(
            spacing: SeedDimension.x2_5,
            children: [
              Expanded(child: Text(title)),
              ?suffix,
            ],
          ),
        ),
      ),
    );
  }
}

/// One accessible selection target for the whole row, including its visual mark.
class SeedCheckListItem extends StatelessWidget {
  /// Creates a checkbox row with one semantics and tap target.
  const SeedCheckListItem({
    super.key,
    required this.title,
    bool? value,
    ValueChanged<bool>? onChanged,
    bool? checked,
    this.defaultChecked = false,
    ValueChanged<bool>? onCheckedChange,
    this.indeterminate = false,
    this.detail,
    this.prefix,
    this.enabled = true,
    this.showDivider,
  }) : value = checked ?? value ?? defaultChecked,
       _controlled = checked != null || value != null,
       onChanged = onCheckedChange ?? onChanged,
       assert(value == null || checked == null),
       assert(onChanged == null || onCheckedChange == null);

  /// Label displayed in the row.
  final String title;

  /// Optional supporting text below [title].
  final String? detail;

  /// Optional leading element before [title].
  final Widget? prefix;

  /// Legacy controlled value, or the configured initial value if uncontrolled.
  final bool value;

  /// Parent-controlled checked value. Use either [checked] or [value].
  bool? get checked => _controlled ? value : null;

  /// Initial checked state when neither controlled value is supplied.
  final bool defaultChecked;

  /// Shows a mixed mark and semantics independently of the checked value.
  final bool indeterminate;

  /// Whether the row accepts input when all enclosing control scopes are enabled.
  final bool enabled;

  final bool _controlled;

  /// Divider override; null inherits from [SeedList].
  final bool? showDivider;

  /// Legacy name for [onCheckedChange].
  final ValueChanged<bool>? onChanged;

  /// Receives the inverted checked value after activation, including when mixed.
  ValueChanged<bool>? get onCheckedChange => onChanged;

  @override
  Widget build(BuildContext context) => _CheckableRow(
    controlled: _controlled,
    value: value,
    enabled: enabled,
    onChanged: onChanged,
    builder: (checked, enabled, onTap) => SeedListItem._checkContent(
      checked: checked,
      indeterminate: indeterminate,
      titleText: title,
      detailText: detail,
      prefix: prefix,
      enabled: enabled,
      showDivider: showDivider,
      onTap: onTap,
      suffix: ExcludeSemantics(
        child: Icon(
          indeterminate
              ? Icons.indeterminate_check_box_rounded
              : checked
              ? Icons.check_box_rounded
              : Icons.check_box_outline_blank_rounded,
        ),
      ),
    ),
  );
}

/// A generic radio selection row backed by [SeedRadio].
///
/// The entire row uses the radio control's selected state and callback.
class SeedRadioListItem<T> extends StatelessWidget {
  /// Creates a radio row whose item identity is [value].
  const SeedRadioListItem({
    super.key,
    required this.title,
    required this.value,
    this.groupValue,
    this.onChanged,
    this.detail,
    this.prefix,
    this.enabled = true,
    this.showDivider,
    this.tone = SeedControlTone.brand,
  });

  /// Radio mark color tone, defaulting to [SeedControlTone.brand].
  final SeedControlTone tone;

  /// Text shown beside the radio mark.
  final String title;

  /// Supporting text shown below the title.
  final String? detail;

  /// This row's radio option value.
  final T value;

  /// Selected value shared with other options; null indicates no selection.
  final T? groupValue;

  /// Optional leading widget after the radio mark.
  final Widget? prefix;

  /// Disables radio interaction when false.
  final bool enabled;

  /// Divider override; null inherits from [SeedList].
  final bool? showDivider;

  /// Receives the option value after user selection.
  final ValueChanged<T?>? onChanged;
  @override
  Widget build(BuildContext context) {
    final radio = SeedRadio<T>(
      value: value,
      groupValue: groupValue,
      onChanged: onChanged,
      enabled: enabled,
      tone: tone,
      size: SeedRadioSize.large,
      // The row hosts the mark so it shares the padding and pressed surface.
      rowBuilder: (context, mark) => SeedListItem._radioContent(
        titleText: title,
        detailText: detail,
        prefix: prefix == null
            ? mark
            : Row(mainAxisSize: MainAxisSize.min, children: [mark, prefix!]),
        enabled: enabled,
        showDivider: showDivider,
      ),
    );
    return _SeedListDividers.maybeOf(context) == null
        ? radio
        : Semantics(role: SemanticsRole.listItem, child: radio);
  }
}

/// A switch row with a single focus and accessibility target.
class SeedSwitchListItem extends StatelessWidget {
  /// Creates a switch row with one focus and semantics target.
  const SeedSwitchListItem({
    super.key,
    required this.title,
    bool? value,
    ValueChanged<bool>? onChanged,
    bool? checked,
    this.defaultChecked = false,
    ValueChanged<bool>? onCheckedChange,
    this.detail,
    this.prefix,
    this.enabled = true,
    this.showDivider,
  }) : value = checked ?? value ?? defaultChecked,
       _controlled = checked != null || value != null,
       onChanged = onCheckedChange ?? onChanged,
       assert(value == null || checked == null),
       assert(onChanged == null || onCheckedChange == null);

  /// Visible row label.
  final String title;

  /// Optional supporting text below [title].
  final String? detail;

  /// Optional leading widget.
  final Widget? prefix;

  /// Legacy controlled value, or the configured initial value if uncontrolled.
  final bool value;

  /// Parent-controlled checked value. Use either [checked] or [value].
  bool? get checked => _controlled ? value : null;

  /// Initial checked state when neither controlled value is supplied.
  final bool defaultChecked;

  /// Whether the row accepts input when all enclosing control scopes are enabled.
  final bool enabled;

  final bool _controlled;

  /// Divider override; null inherits from [SeedList].
  final bool? showDivider;

  /// Legacy name for [onCheckedChange].
  final ValueChanged<bool>? onChanged;

  /// Receives the inverted toggled state after row activation.
  ValueChanged<bool>? get onCheckedChange => onChanged;

  @override
  Widget build(BuildContext context) => _CheckableRow(
    controlled: _controlled,
    value: value,
    enabled: enabled,
    onChanged: onChanged,
    builder: (checked, enabled, onTap) => SeedListItem(
      titleText: title,
      detailText: detail,
      prefix: prefix,
      enabled: enabled,
      showDivider: showDivider,
      toggled: checked,
      onTap: onTap,
      suffix: ExcludeFocus(
        child: ExcludeSemantics(
          child: IgnorePointer(
            child: SeedSwitchMark(
              checked: checked,
              interactive: false,
              enabled: enabled,
            ),
          ),
        ),
      ),
    ),
  );
}

class _CheckableRow extends StatefulWidget {
  const _CheckableRow({
    required this.controlled,
    required this.value,
    required this.enabled,
    required this.onChanged,
    required this.builder,
  });

  final bool controlled, value, enabled;
  final ValueChanged<bool>? onChanged;
  final Widget Function(bool checked, bool enabled, VoidCallback? onTap)
  builder;

  @override
  State<_CheckableRow> createState() => _CheckableRowState();
}

class _CheckableRowState extends State<_CheckableRow> {
  late bool _checked;

  @override
  void initState() {
    super.initState();
    _checked = widget.value;
  }

  @override
  void didUpdateWidget(_CheckableRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controlled) _checked = widget.value;
  }

  void _toggle() {
    final next = !_checked;
    if (!widget.controlled) setState(() => _checked = next);
    widget.onChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && SeedControlScope.enabledOf(context);
    final interactive =
        enabled && (!widget.controlled || widget.onChanged != null);
    return widget.builder(_checked, enabled, interactive ? _toggle : null);
  }
}

enum _ListItemTextSlot { body, text, trailing }

// Gives the auxiliary text a finite width after laying out the trailing widget.
class _ListItemTextLayout
    extends SlottedMultiChildRenderObjectWidget<_ListItemTextSlot, RenderBox> {
  const _ListItemTextLayout({
    required this.align,
    required this.titleReserve,
    required this.body,
    required this.text,
    required this.trailing,
  });

  final SeedListItemAlign align;
  final double titleReserve;
  final Widget body;
  final Widget? text, trailing;

  @override
  Iterable<_ListItemTextSlot> get slots => _ListItemTextSlot.values;

  @override
  Widget? childForSlot(_ListItemTextSlot slot) => switch (slot) {
    _ListItemTextSlot.body => body,
    _ListItemTextSlot.text => text,
    _ListItemTextSlot.trailing => trailing,
  };

  @override
  _RenderListItemTextLayout createRenderObject(BuildContext context) =>
      _RenderListItemTextLayout(
        align,
        Directionality.of(context),
        titleReserve,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderListItemTextLayout renderObject,
  ) => renderObject.configure(align, Directionality.of(context), titleReserve);
}

class _RenderListItemTextLayout extends RenderBox
    with SlottedContainerRenderObjectMixin<_ListItemTextSlot, RenderBox> {
  _RenderListItemTextLayout(this._align, this._direction, this._titleReserve);

  SeedListItemAlign _align;
  TextDirection _direction;
  double _titleReserve;

  void configure(
    SeedListItemAlign align,
    TextDirection direction,
    double titleReserve,
  ) {
    if (align == _align &&
        direction == _direction &&
        titleReserve == _titleReserve) {
      return;
    }
    _align = align;
    _direction = direction;
    _titleReserve = titleReserve;
    markNeedsLayout();
  }

  RenderBox get _body => childForSlot(_ListItemTextSlot.body)!;
  RenderBox? get _text => childForSlot(_ListItemTextSlot.text);
  RenderBox? get _trailing => childForSlot(_ListItemTextSlot.trailing);

  double get _trailingGap =>
      _text != null && _trailing != null ? SeedDimension.x1 : 0;

  @override
  Iterable<RenderBox> get children sync* {
    for (final slot in _ListItemTextSlot.values) {
      if (childForSlot(slot) case final child?) yield child;
    }
  }

  Size _layout(BoxConstraints room, {required bool dry}) {
    Size measure(RenderBox child, BoxConstraints constraints) {
      if (dry) return child.getDryLayout(constraints);
      child.layout(constraints, parentUsesSize: true);
      return child.size;
    }

    final trailing = _trailing;
    final trailingSize = trailing == null
        ? Size.zero
        : measure(trailing, room.loosen());
    final textRoom = math.max(0.0, room.maxWidth - trailingSize.width);
    final trailingGap = math.min(textRoom, _trailingGap);
    final bodyGap = math.min(textRoom - trailingGap, SeedDimension.x2_5);
    final available = textRoom - trailingGap - bodyGap;
    // Keep two scaled title ems when possible and share the space on narrow rows.
    final reserve = math.min(_titleReserve, available / 2);
    final text = _text;
    final textSize = text == null
        ? Size.zero
        : measure(
            text,
            BoxConstraints(
              maxWidth: available - reserve,
              maxHeight: room.maxHeight,
            ),
          );
    final bodySize = measure(
      _body,
      BoxConstraints(
        minWidth: room.hasBoundedWidth ? available - textSize.width : 0,
        maxWidth: available - textSize.width,
        maxHeight: room.maxHeight,
      ),
    );
    final suffixHeight = math.max(textSize.height, trailingSize.height);
    final size = room.constrain(
      Size(
        bodySize.width +
            bodyGap +
            textSize.width +
            trailingGap +
            trailingSize.width,
        math.max(bodySize.height, suffixHeight),
      ),
    );

    if (!dry) {
      final center = _align == SeedListItemAlign.center;
      final suffixTop = center ? (size.height - suffixHeight) / 2 : 0.0;
      void position(RenderBox child, double start, double top) {
        final x = _direction == TextDirection.ltr
            ? start
            : size.width - start - child.size.width;
        (child.parentData! as BoxParentData).offset = Offset(x, top);
      }

      position(_body, 0, center ? (size.height - bodySize.height) / 2 : 0);
      if (text != null) {
        position(
          text,
          bodySize.width + bodyGap,
          suffixTop + (suffixHeight - textSize.height) / 2,
        );
      }
      if (trailing != null) {
        position(
          trailing,
          size.width - trailingSize.width,
          suffixTop + (suffixHeight - trailingSize.height) / 2,
        );
      }
    }
    return size;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _layout(constraints, dry: true);

  @override
  void performLayout() => size = _layout(constraints, dry: false);

  @override
  double computeMinIntrinsicWidth(double height) => children.fold(
    SeedDimension.x2_5 + _trailingGap,
    (width, child) => width + child.getMinIntrinsicWidth(height),
  );

  @override
  double computeMaxIntrinsicWidth(double height) => children.fold(
    SeedDimension.x2_5 + _trailingGap,
    (width, child) => width + child.getMaxIntrinsicWidth(height),
  );

  @override
  double computeMinIntrinsicHeight(double width) =>
      getDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    double? firstBaseline;
    for (final child in children) {
      final distance = child.getDistanceToBaseline(baseline, onlyReal: true);
      if (distance != null) {
        final offset = (child.parentData! as BoxParentData).offset;
        final height = offset.dy + distance;
        firstBaseline = math.min(firstBaseline ?? height, height);
      }
    }
    return firstBaseline;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(
        child,
        offset + (child.parentData! as BoxParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final slot in _ListItemTextSlot.values.reversed) {
      final child = childForSlot(slot);
      if (child != null &&
          result.addWithPaintOffset(
            offset: (child.parentData! as BoxParentData).offset,
            position: position,
            hitTest: (result, position) =>
                child.hitTest(result, position: position),
          )) {
        return true;
      }
    }
    return false;
  }
}
