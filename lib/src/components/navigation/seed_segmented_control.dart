import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import '../layout/equal_height_grid.dart';

import 'package:flutter/semantics.dart' show SemanticsValidationResult;

import 'package:material_ui/material_ui.dart';

import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/colors/seed_palette.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../theme/seed_theme.dart';
import '../../foundations/feedback/seed_choice_group.dart';
import '../../foundations/feedback/seed_control.dart';
import '../../localization/seed_localizations.dart';
import '../badge/seed_notification_badge.dart';

/// Item definition for [SeedSegmentedControl].
class SeedSegment<T> {
  /// Selection identity passed to [SeedSegmentedControl.onValueChange].
  final T value;

  /// Visible and accessible text; defaults to empty when [child] renders it.
  final String label;

  /// Optional custom segment contents in place of [label].
  final Widget? child;

  /// Optional badge count to show beside the segment content.
  final int? notificationCount;

  /// Displays a notification dot when no positive count is shown.
  final bool showNotificationDot;

  /// Enables this segment independently of the group; defaults to true.
  final bool enabled;

  /// Called for each enabled activation, including reselection.
  final VoidCallback? onPressed;

  /// Marks this segment invalid in accessibility semantics; defaults to false.
  final bool invalid;

  /// Describes a mutually exclusive segment with its [value] and contents.
  ///
  /// [label] defaults to an empty string; [child] optionally replaces the
  /// displayed label. [notificationCount] or [showNotificationDot] adds a
  /// badge. [enabled] defaults to true and [invalid] to false.
  const SeedSegment({
    required this.value,
    this.label = '',
    this.child,
    this.notificationCount,
    this.showNotificationDot = false,
    this.enabled = true,
    this.invalid = false,
    this.onPressed,
  });
}

/// Segmented Control component of SEED Design System.
///
/// Smoothly transitions between two or more mutually exclusive options
/// with animated floating pill indicator and SEED elevation shadow.
class SeedSegmentedControl<T> extends StatefulWidget {
  /// Two or more mutually exclusive options, each with a distinct value.
  /// Building with fewer than two options throws [ArgumentError].
  final List<SeedSegment<T>> segments;

  /// Legacy parent-controlled selection property; prefer [value].
  @Deprecated('Use value instead.')
  final T? selectedValue;

  /// React-style controlled selection; null leaves the control unmanaged
  /// unless [controlled] is true.
  T? get value => selectedValue;

  /// Initial uncontrolled selection; falls back to the first segment.
  final T? defaultValue;

  /// Legacy callback property; prefer [onValueChange].
  @Deprecated('Use onValueChange instead.')
  final ValueChanged<T>? onValueChanged;

  /// React-style callback for changed selections, without repeated same-value
  /// notifications; alias of [onValueChanged].
  ValueChanged<T>? get onValueChange => onValueChanged;

  /// Whether the whole group is interactive; defaults to true.
  final bool enabled;

  /// Keeps [selectedValue], including null, under parent control.
  final bool controlled;

  /// Accessible name of the radio group, like the official `aria-label`.
  final String? semanticsLabel;

  /// Creates a segmented selector with two or more [segments].
  ///
  /// [value] and [onValueChange] match the React controlled API, while
  /// [defaultValue] initializes uncontrolled selection. [selectedValue] and
  /// [onValueChanged] are deprecated compatibility aliases and cannot be
  /// combined with their modern counterparts. [controlled] forces a null
  /// selection to remain parent-owned. [enabled] defaults to true and
  /// [semanticsLabel] labels the accessible radio group. An optional `key`
  /// preserves Flutter widget identity.
  const SeedSegmentedControl({
    super.key,
    required this.segments,
    T? value,
    @Deprecated('Use value instead.') T? selectedValue,
    this.defaultValue,
    ValueChanged<T>? onValueChange,
    @Deprecated('Use onValueChange instead.') ValueChanged<T>? onValueChanged,
    this.enabled = true,
    this.controlled = false,
    this.semanticsLabel,
  }) : selectedValue = value ?? selectedValue,
       assert(value == null || selectedValue == null),
       onValueChanged = onValueChange ?? onValueChanged,
       assert(onValueChange == null || onValueChanged == null);

  @override
  /// Creates state for selection and the animated segment indicator.
  State<SeedSegmentedControl<T>> createState() =>
      _SeedSegmentedControlState<T>();
}

class _SeedSegmentedControlState<T> extends State<SeedSegmentedControl<T>> {
  late T? _uncontrolledValue =
      widget.defaultValue ?? widget.segments.first.value;

  bool get _isControlled => widget.controlled || widget.selectedValue != null;
  T? get _effectiveValue =>
      _isControlled ? widget.selectedValue : _uncontrolledValue;

  Widget _segmentLabel(SeedSegment<T> segment) {
    final label = segment.child == null
        ? Text(segment.label, textAlign: TextAlign.center)
        : segment.label.isEmpty
        ? segment.child!
        : Semantics(
            label: segment.label,
            excludeSemantics: true,
            child: segment.child,
          );
    if ((segment.notificationCount ?? 0) > 0) {
      // Numeric badges are an inline Flutter extension; only dots attach to text.
      return Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: SeedDimension.x1_5,
        children: [
          label,
          SeedNotificationBadge(count: segment.notificationCount),
        ],
      );
    }
    if (!segment.showNotificationDot) return label;
    return SeedNotificationBadgePositioner(
      attach: SeedNotificationBadgeAttach.text,
      badge: const SeedNotificationBadge.dot(),
      child: label,
    );
  }

  void _handleSelect(T value) {
    final prev = _effectiveValue;
    if (!_isControlled && _uncontrolledValue != value) {
      setState(() => _uncontrolledValue = value);
    }
    if (prev != value) {
      widget.onValueChanged?.call(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final segments = widget.segments;
    if (segments.length < 2) {
      throw ArgumentError.value(
        segments.length,
        'segments.length',
        'Must be at least 2',
      );
    }
    final enabled = widget.enabled && SeedControlScope.enabledOf(context);
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final colorDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : SeedDuration.colorTransition;
    final effectiveValue = _effectiveValue;
    final int selectedIndex = segments.indexWhere(
      (s) => s.value == effectiveValue,
    );

    return LayoutBuilder(
      builder: (context, slotConstraints) {
        return Semantics(
          container: true,
          role: SemanticsRole.radioGroup,
          enabled: enabled,
          hint: seedWebDisabledHint(context, enabled),
          label: widget.semanticsLabel,
          child: SeedChoiceGroup(
            itemIds: SeedChoiceGroup.idsFor(segments.map((item) => item.value)),
            selectedIndex: selectedIndex,
            enabled: segments.map((s) => enabled && s.enabled).toList(),
            onSelected: (index) => _handleSelect(segments[index].value),
            builder: (context, nodes) => Container(
              padding: const EdgeInsets.all(SeedDimension.x1),
              decoration: BoxDecoration(
                color: colors.bg.neutralWeakAlpha,
                borderRadius: SeedBorderRadius.full,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // Like the mounted CSS grid, let equal tracks shrink together.
                  // In a horizontal scroll view there is no finite width to fill.
                  final scaler = MediaQuery.textScalerOf(context);
                  final textStyle = typography.t5Bold;
                  // Use the recipe insets where possible. In a constrained
                  // track let an unbroken word borrow padding before wrapping.
                  final bounded = constraints.hasBoundedWidth;
                  var segmentWidth = bounded
                      ? constraints.maxWidth / segments.length
                      : 86.0;
                  var contentWidth = math.max(
                    38.0,
                    scaler.scale(textStyle.fontSize!) * 2,
                  );
                  for (final segment in segments) {
                    if (segment.child != null) continue;
                    final painter = TextPainter(
                      text: TextSpan(text: segment.label, style: textStyle),
                      textDirection: Directionality.of(context),
                      textScaler: scaler,
                    )..layout();
                    if (bounded) {
                      final word = painter.minIntrinsicWidth.ceilToDouble();
                      if (word <= segmentWidth - 2 * SeedDimension.x1) {
                        contentWidth = math.max(contentWidth, word);
                      }
                    } else {
                      segmentWidth = math.max(
                        segmentWidth,
                        painter.width.ceilToDouble() + 2 * SeedDimension.x6,
                      );
                    }
                    painter.dispose();
                  }
                  final width = segmentWidth * segments.length;
                  final inset = ((segmentWidth - contentWidth) / 2).clamp(
                    0.0,
                    SeedDimension.x6,
                  );
                  final rtl = Directionality.of(context) == TextDirection.rtl;

                  return SizedBox(
                    width: width,
                    child: Stack(
                      children: [
                        // Animated Floating Pill Indicator
                        if (selectedIndex != -1)
                          AnimatedPositioned(
                            duration: SeedDuration.d4,
                            curve: SeedCurves.easing,
                            left: rtl ? null : selectedIndex * segmentWidth,
                            right: rtl ? selectedIndex * segmentWidth : null,
                            top: 0,
                            bottom: 0,
                            width: segmentWidth,
                            child: Container(
                              decoration: BoxDecoration(
                                color:
                                    enabled && segments[selectedIndex].enabled
                                    ? (colors.isDark
                                          ? SeedPalette.gray00Dark
                                          : SeedPalette.gray00Light)
                                    : colors.bg.disabled,
                                borderRadius: SeedBorderRadius.full,
                                border: Border.all(
                                  color: colors.stroke.neutralMuted,
                                ),
                              ),
                            ),
                          ),

                        // Segment Items
                        EqualHeightGrid(
                          columns: segments.length,
                          children: List.generate(segments.length, (index) {
                            final segment = segments[index];
                            final bool isSelected = index == selectedIndex;
                            final bool isSegmentEnabled =
                                enabled && segment.enabled;

                            final TextStyle textStyle = typography.t5Bold
                                .copyWith(
                                  color: !isSegmentEnabled
                                      ? colors.fg.disabled
                                      : (isSelected
                                            ? colors.fg.neutral
                                            : colors.fg.neutralSubtle),
                                );

                            return SeedPressable(
                              key: ObjectKey(nodes[index]),
                              semanticsValidationResult: segment.invalid
                                  ? SemanticsValidationResult.invalid
                                  : SemanticsValidationResult.none,
                              enabled: isSegmentEnabled,
                              disabledMouseCursor: SystemMouseCursors.forbidden,
                              checked: isSelected,
                              selected: isSelected,
                              inMutuallyExclusiveGroup: true,
                              semanticButton: false,
                              focusBorderRadius: SeedBorderRadius.full,
                              focusNode: nodes[index],
                              enableScale: false,
                              activateOnEnter: false,
                              onTap: () {
                                _handleSelect(segment.value);
                                segment.onPressed?.call();
                              },
                              builder: (context, pressed) => AnimatedContainer(
                                duration: colorDuration,
                                curve: SeedCurves.easing,
                                constraints: const BoxConstraints(
                                  minHeight: 34.0,
                                ),
                                padding: EdgeInsets.symmetric(
                                  horizontal: inset,
                                  vertical: SeedDimension.x1_5,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: !pressed
                                      ? colors.bg.transparent
                                      : isSelected
                                      ? (colors.isDark
                                            ? SeedPalette.gray100Dark
                                            : SeedPalette.gray100Light)
                                      : colors.bg.neutralWeakPressed,
                                  borderRadius: SeedBorderRadius.full,
                                ),
                                foregroundDecoration: BoxDecoration(
                                  borderRadius: SeedBorderRadius.full,
                                  border: Border.all(
                                    color: pressed
                                        ? colors.stroke.neutralMuted
                                        : colors.bg.transparent,
                                  ),
                                ),
                                child: SeedContentScale(
                                  child: AnimatedDefaultTextStyle(
                                    duration: colorDuration,
                                    curve: SeedCurves.easing,
                                    style: textStyle,
                                    child: IconTheme.merge(
                                      data: IconThemeData(
                                        color: textStyle.color,
                                      ),
                                      child: _segmentLabel(segment),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
