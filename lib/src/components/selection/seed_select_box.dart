import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart' show SemanticsValidationResult;

import '../../foundations/colors/seed_color_scheme.dart';
import '../../foundations/colors/seed_palette.dart';
import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../theme/seed_theme.dart';
import '../../foundations/feedback/seed_control.dart';
import '../../foundations/motion/seed_motion.dart';
import 'seed_select_box_group.dart';

/// Type of selection glyph displayed in a select box.
enum SeedSelectBoxControl {
  /// Checkbox-style tick mark.
  checkmark,

  /// Radio-style circle mark.
  radiomark,

  /// Omit the selection mark.
  none,
}

/// Arrangement of a select box's content.
enum SeedSelectBoxLayout {
  /// Content arranged left to right.
  horizontal,

  /// Content arranged top to bottom.
  vertical,
}

/// Visibility policy for the footer of a [SeedSelectBox].
enum SeedSelectBoxFooterVisibility {
  /// Show only when selected.
  whenSelected,

  /// Show only when not selected.
  whenNotSelected,

  /// Show regardless of selection.
  always,
}

/// Select Box component of SEED Design System.
///
/// An explicit bordered card container for selecting single or multiple options.
class SeedSelectBox extends StatefulWidget {
  /// Primary text of the selection card.
  final String title;

  /// Optional supporting text below [title].
  final String? description;

  /// Optional leading graphic.
  final Widget? prefix;

  /// Decorative glyph for [SeedSelectBoxControl.checkmark] in all states.
  /// Defaults to a check. Selection changes its inherited icon color.
  final Widget? checkmarkIcon;

  /// Custom content region within the card.
  final Widget? customContent;
  final bool? _selected;

  /// Deprecated spelling of [defaultChecked].
  @Deprecated('Use defaultChecked instead.')
  final bool defaultSelected;

  /// Parent-controlled selection state, null for internal state.
  bool? get checked => _selected;

  /// Initial selection for uncontrolled use, false by default.
  bool get defaultChecked => defaultSelected;

  /// Optional callback for a proposed change of selection.
  /// A controlled card remains operable when this is omitted.
  ValueChanged<bool>? get onCheckedChange => onSelected;

  /// Called before a selection proposal, including reactivation of a selected
  /// radio card. Disabled, read-only and arrow navigation events are excluded.
  final VoidCallback? onPressed;

  /// Identifier for radio-mode selection within [SeedSelectBoxGroup].
  final Object? value;

  /// Deprecated spelling of [onCheckedChange].
  @Deprecated('Use onCheckedChange instead.')
  final ValueChanged<bool>? onSelected;
  final SeedSelectBoxControl? _control;
  final SeedSelectBoxLayout? _layout;

  /// Whether the card accepts input; defaults to true.
  final bool enabled;

  /// Allows focus while suppressing changes to selection; defaults to false.
  final bool readOnly;

  /// Exposes mixed check semantics independently of the checked glyph color.
  final bool indeterminate;

  /// Marks the control invalid for accessible form semantics.
  final bool invalid;

  /// Whether assistive technology should announce a required checkbox.
  final bool required;

  /// Additional leading label and trailing decoration.
  final Widget? label, suffix;

  /// Expandable footer. A conditional footer stays mounted when collapsed
  /// and its descendant tickers are muted while fully collapsed.
  final Widget? footer;

  /// Whether a hidden footer is removed from layout, true by default.
  final bool collapseFooter;

  /// Conditional visibility of [footer], independent of [collapseFooter].
  final SeedSelectBoxFooterVisibility? footerVisibility;

  /// Creates a selection card that can be standalone or grouped.
  ///
  /// [checked], [defaultChecked] and [onCheckedChange] use React's checkbox
  /// ownership model. [selected], [defaultSelected] and [onSelected] are
  /// deprecated compatibility spellings and cannot coexist with their
  /// matching official parameter. In a radio [SeedSelectBoxGroup], [value]
  /// identifies this option and the group controls selection.
  ///
  /// [control] defaults to a checkmark outside a radio group and a radio mark
  /// inside one; [layout] defaults to horizontal.
  const SeedSelectBox({
    super.key,
    required this.title,
    this.description,
    this.prefix,
    this.checkmarkIcon,
    this.customContent,
    bool? checked,
    @Deprecated('Use checked instead.') bool? selected,
    bool? defaultChecked,
    @Deprecated('Use defaultChecked instead.') bool? defaultSelected,
    this.value,
    this.onPressed,
    ValueChanged<bool>? onCheckedChange,
    @Deprecated('Use onCheckedChange instead.') ValueChanged<bool>? onSelected,
    SeedSelectBoxControl? control,
    SeedSelectBoxLayout? layout,
    this.enabled = true,
    this.readOnly = false,
    this.indeterminate = false,
    this.invalid = false,
    this.required = false,
    this.label,
    this.suffix,
    this.footer,
    this.collapseFooter = true,
    this.footerVisibility,
    // ignore: prefer_initializing_formals
  }) : _selected = checked ?? selected,
       defaultSelected = defaultChecked ?? defaultSelected ?? false,
       onSelected = onCheckedChange ?? onSelected,
       assert(checked == null || selected == null),
       assert(defaultChecked == null || defaultSelected == null),
       assert(onCheckedChange == null || onSelected == null),
       // ignore: prefer_initializing_formals
       _control = control,
       // ignore: prefer_initializing_formals
       _layout = layout;

  /// Legacy effective selection, using initial state when uncontrolled.
  @Deprecated('Use checked or defaultChecked instead.')
  bool get selected => _selected ?? defaultSelected;

  /// Effective icon type, default [SeedSelectBoxControl.checkmark].
  SeedSelectBoxControl get control =>
      _control ?? SeedSelectBoxControl.checkmark;

  /// Effective layout, default [SeedSelectBoxLayout.horizontal].
  SeedSelectBoxLayout get layout => _layout ?? SeedSelectBoxLayout.horizontal;

  /// Creates state for uncontrolled card selection and group focus.
  @override
  State<SeedSelectBox> createState() => _SeedSelectBoxState();
}

class _SeedSelectBoxState extends State<SeedSelectBox> {
  late bool _uncontrolledSelected = widget.defaultSelected;
  final FocusNode _radioFocusNode = FocusNode();
  SeedSelectBoxFocusCoordinator? _focusCoordinator;

  @override
  void dispose() {
    _focusCoordinator?.unregister(_radioFocusNode);
    _radioFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final group = SeedSelectBoxGroupScope.maybeOf(context);
    assert(
      group?.isRadioGroup != true || widget.value != null,
      'A radio select box must have a non-null value.',
    );
    final inRadioGroup =
        group != null && group.isRadioGroup && widget.value != null;
    final effectiveControl =
        widget._control ??
        (inRadioGroup
            ? SeedSelectBoxControl.radiomark
            : SeedSelectBoxControl.checkmark);
    final effectiveLayout =
        widget._layout ??
        group?.defaultLayout ??
        SeedSelectBoxLayout.horizontal;
    final effectiveSelected = inRadioGroup
        ? group.selectedValue == widget.value
        : widget._selected ?? _uncontrolledSelected;
    final enabled =
        widget.enabled &&
        (group?.enabled ?? true) &&
        SeedControlScope.enabledOf(context);
    final readOnly = widget.readOnly || (group?.readOnly ?? false);
    final canChangeSelection = enabled && !readOnly;

    void selectRadio() {
      if (!canChangeSelection || !inRadioGroup || effectiveSelected) return;
      group.onSelect(widget.value);
      widget.onSelected?.call(true);
    }

    final coordinator = inRadioGroup ? group.focusCoordinator : null;
    if (_focusCoordinator != coordinator) {
      _focusCoordinator?.unregister(_radioFocusNode);
      _focusCoordinator = coordinator;
    }
    coordinator?.register(_radioFocusNode, widget.value!, enabled, selectRadio);

    final colors = context.seedColor;
    final typography = context.seedTypography;

    final TextStyle titleStyle = typography.t5Medium.copyWith(
      color: enabled ? colors.fg.neutral : colors.fg.disabled,
    );

    final TextStyle descStyle = typography.t3Regular.copyWith(
      color: enabled ? colors.fg.neutralMuted : colors.fg.disabled,
    );

    final effectiveFooterVisibility =
        widget.footerVisibility ??
        (widget.collapseFooter
            ? SeedSelectBoxFooterVisibility.whenSelected
            : SeedSelectBoxFooterVisibility.always);
    final isFooterOpen = switch (effectiveFooterVisibility) {
      SeedSelectBoxFooterVisibility.whenSelected => effectiveSelected,
      SeedSelectBoxFooterVisibility.whenNotSelected => !effectiveSelected,
      SeedSelectBoxFooterVisibility.always => true,
    };
    final isFooterCollapsible =
        widget.footer != null &&
        effectiveFooterVisibility != SeedSelectBoxFooterVisibility.always;

    // React's stroke is an overlay; the padding is measured from the outer edge.
    final horizontal = effectiveLayout == SeedSelectBoxLayout.horizontal;
    final padding = horizontal
        ? const EdgeInsets.fromLTRB(20, 16, 16, 16)
        : const EdgeInsets.symmetric(horizontal: 16, vertical: 20);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final prefixWidget = widget.prefix != null
        ? IconTheme(
            data: IconThemeData(
              size: 22.0,
              color: enabled ? colors.fg.neutral : colors.fg.disabled,
            ),
            child: widget.prefix!,
          )
        : null;

    final bodyColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DefaultTextStyle.merge(
          style: titleStyle,
          child: widget.label ?? Text(widget.title),
        ),
        if (widget.description != null) ...[
          const SizedBox(height: SeedDimension.x0_5),
          Text(widget.description!, style: descStyle),
        ],
      ],
    );

    final duration = disableAnimations
        ? Duration.zero
        : SeedDuration.colorTransition;
    final footer = !isFooterCollapsible
        ? widget.footer
        : AnimatedOpacity(
            opacity: isFooterOpen ? 1.0 : 0.0,
            duration: disableAnimations
                ? Duration.zero
                : (isFooterOpen
                      ? SeedDuration.d6
                      : const Duration(milliseconds: 400)),
            curve: SeedCurves.easing,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: isFooterOpen ? 1 : 0),
              duration: disableAnimations
                  ? Duration.zero
                  : (isFooterOpen
                        ? const Duration(milliseconds: 400)
                        : SeedDuration.d6),
              curve: SeedCurves.easing,
              builder: (context, heightFactor, child) => ClipRect(
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  widthFactor: 1,
                  heightFactor: heightFactor,
                  child: TickerMode(
                    enabled: isFooterOpen || heightFactor > 0,
                    child: child!,
                  ),
                ),
              ),
              child: ExcludeFocus(
                excluding: !isFooterOpen,
                child: IgnorePointer(
                  ignoring: !isFooterOpen,
                  child: ExcludeSemantics(
                    excluding: !isFooterOpen,
                    child: widget.footer,
                  ),
                ),
              ),
            ),
          );
    Widget content(bool isPressed) => SeedContentScale(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        // Split extra grid height above and below the horizontal
        // trigger, keeping the footer at the bottom even in a
        // shrink-wrapped column with an unbounded maximum height.
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (horizontal) const SizedBox.shrink(),
          Padding(
            padding: padding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: horizontal
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.start,
                  children: [
                    if (horizontal) ...[
                      if (prefixWidget != null) ...[
                        prefixWidget,
                        const SizedBox(width: SeedDimension.x3),
                      ],
                      Expanded(child: bodyColumn),
                    ] else
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (prefixWidget != null) ...[
                              prefixWidget,
                              const SizedBox(height: SeedDimension.x2_5),
                            ],
                            bodyColumn,
                          ],
                        ),
                      ),
                    if (widget.suffix != null) ...[
                      const SizedBox(width: SeedDimension.x1_5),
                      widget.suffix!,
                    ],
                    if (effectiveControl != SeedSelectBoxControl.none) ...[
                      const SizedBox(width: SeedDimension.x1_5),
                      _buildControlMark(
                        colors,
                        enabled: enabled,
                        selected: effectiveSelected,
                        isPressed: isPressed,
                        control: effectiveControl,
                        duration: duration,
                      ),
                    ],
                  ],
                ),
                if (widget.customContent != null) ...[
                  const SizedBox(height: SeedDimension.x3),
                  widget.customContent!,
                ],
              ],
            ),
          ),
          footer ?? const SizedBox.shrink(),
        ],
      ),
    );
    return SeedPressable(
      semanticsValidationResult:
          widget.invalid || (inRadioGroup && group.invalid)
          ? SemanticsValidationResult.invalid
          : SemanticsValidationResult.none,
      semanticsReadOnly: readOnly,
      enabled: enabled,
      focusNode: inRadioGroup ? _radioFocusNode : null,
      semanticButton: false,
      activateOnEnter: false,
      checked: !inRadioGroup && widget.indeterminate ? null : effectiveSelected,
      mixed: !inRadioGroup && widget.indeterminate ? true : null,
      selected: effectiveSelected,
      inMutuallyExclusiveGroup: inRadioGroup ? true : null,
      expanded: isFooterCollapsible ? isFooterOpen : null,
      focusBorderRadius: SeedBorderRadius.r3,
      enableScale: false,
      onTap: () {
        if (!canChangeSelection) return;
        widget.onPressed?.call();
        if (inRadioGroup) {
          selectRadio();
          return;
        }
        final next = !(widget._selected ?? _uncontrolledSelected);
        if (widget._selected == null) {
          setState(() => _uncontrolledSelected = next);
        }
        widget.onSelected?.call(next);
      },
      builder: (context, isPressed) => Semantics(
        isRequired: widget.required && !inRadioGroup ? true : null,
        child: AnimatedContainer(
          duration: duration,
          curve: SeedCurves.easing,
          decoration: BoxDecoration(
            color: isPressed && enabled
                ? colors.bg.transparentPressed
                : colors.bg.transparent,
            borderRadius: SeedBorderRadius.r3,
          ),
          clipBehavior: Clip.antiAlias,
          child: AnimatedContainer(
            duration: disableAnimations ? Duration.zero : SeedDuration.d2,
            curve: SeedCurves.easing,
            foregroundDecoration: BoxDecoration(
              borderRadius: SeedBorderRadius.r3,
              border: Border.all(
                color: enabled && effectiveSelected
                    ? colors.stroke.neutralContrast
                    : colors.stroke.neutralContrast.withValues(alpha: 0),
                width: 2,
              ),
            ),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: SeedBorderRadius.r3,
                border: Border.all(
                  color: colors.stroke.neutralWeak,
                  width: !enabled && effectiveSelected ? 2 : 1,
                ),
              ),
              child: content(isPressed),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildControlMark(
    SeedColorScheme colors, {
    required bool enabled,
    required bool selected,
    required bool isPressed,
    required SeedSelectBoxControl control,
    required Duration duration,
  }) {
    if (control == SeedSelectBoxControl.checkmark) {
      final icon = widget.checkmarkIcon;
      final Color iconColor = !enabled
          ? colors.fg.disabled
          : (selected
                ? colors.fg.neutral
                : (isPressed
                      ? colors.fg.neutralSubtle
                      : colors.fg.placeholder));
      return SizedBox.square(
        dimension: 20,
        child: Center(
          child: TweenAnimationBuilder<Color?>(
            duration: duration,
            curve: SeedCurves.easing,
            tween: ColorTween(end: iconColor),
            builder: (context, color, _) => icon == null
                ? Icon(Icons.check_rounded, size: 15, color: color)
                : SizedBox.square(
                    dimension: 15,
                    child: ExcludeFocus(
                      child: IgnorePointer(
                        child: ExcludeSemantics(
                          child: IconTheme(
                            data: IconThemeData(size: 15, color: color),
                            child: icon,
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      );
    } else {
      final disabledMark = colors.isDark
          ? SeedPalette.gray300Dark
          : SeedPalette.gray300Light;
      return AnimatedContainer(
        duration: duration,
        curve: SeedCurves.easing,
        width: 20.0,
        height: 20.0,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: !enabled && !selected
              ? disabledMark
              : selected && enabled
              ? (isPressed
                    ? colors.bg.neutralSolidPressed
                    : colors.bg.neutralSolid)
              : (isPressed && enabled
                    ? colors.bg.transparentPressed
                    : colors.bg.transparent),
          border: selected && enabled
              ? null
              : Border.all(
                  color: selected ? disabledMark : colors.stroke.neutralWeak,
                ),
        ),
        alignment: Alignment.center,
        child: selected
            ? Container(
                width: enabled ? 8 : 10,
                height: enabled ? 8 : 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: enabled ? colors.fg.onNeutralSolid : disabledMark,
                ),
              )
            : null,
      );
    }
  }
}
