import 'dart:async';
import 'dart:ui' show PointerDeviceKind;
import 'dart:math' as math;

import '../../localization/seed_localizations.dart';

import 'seed_field.dart';
import '../overlay/seed_anchored_overlay.dart';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, listEquals, TargetPlatform;

import '../../foundations/feedback/seed_control.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/feedback/seed_item_highlight.dart';
import '../../foundations/motion/seed_motion.dart';

import 'package:material_ui/material_ui.dart';

import '../../foundations/colors/seed_color_scheme.dart';
import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../foundations/typography/seed_typography.dart';
import '../../theme/seed_theme.dart';
import '../layout/seed_divider.dart';
import 'seed_input_button.dart';

/// An individual option item in a [SeedSelect].
class SeedSelectItem<T> {
  /// Creates an option with a machine [value], visible [label], and optional
  /// [description], [prefixIcon], and custom [labelWidget].
  ///
  /// [enabled] defaults to true.
  const SeedSelectItem({
    required this.value,
    required this.label,
    this.description,
    this.prefixIcon,
    this.selected = const Icon(Icons.check),
    this.unselected,
    this.enabled = true,
    this.labelWidget,
    this.textValue,
    this.typeaheadLabel,
  });

  /// Flutter-specific replacement widget for the option's label content.
  final Widget? labelWidget;

  /// Value reported by a selection callback.
  final T value;

  /// Option text shown in the menu and used by default for display and search.
  ///
  /// Selection identity is determined by [value], not by this label.
  final String label;

  /// Plain trigger display text, defaulting to [label].
  final String? textValue;

  /// Keyboard search text, defaulting to [label].
  final String? typeaheadLabel;

  /// Secondary descriptive text under the label.
  final String? description;

  /// Leading icon displayed before the label.
  final Widget? prefixIcon;

  /// Decorative trailing indicator while selected. Pass null to hide the check.
  /// Selection itself is determined by [SeedSelect.value] or local state.
  final Widget? selected;

  /// Decorative trailing indicator while unselected. Defaults to no indicator.
  final Widget? unselected;

  /// Whether this option can be selected; defaults to true.
  final bool enabled;
}

/// A selected value and its option, if the option is currently available.
class SeedSelectSelectedItem<T> {
  /// Creates a projection of a selected value.
  const SeedSelectSelectedItem({required this.value, this.item});

  /// Selected value, including values whose options have not loaded yet.
  final T value;

  /// Matching option, or null while it is unresolved.
  final SeedSelectItem<T>? item;

  /// Whether an option currently resolves this value.
  bool get resolved => item != null;

  /// Trigger text, or an empty string for an unresolved value.
  String get textValue => item?.textValue ?? item?.label ?? '';
}

/// A group of items in a [SeedSelect].
class SeedSelectGroup<T> {
  /// Groups [items] under an optional visible [label].
  const SeedSelectGroup({this.label, required this.items});

  /// Optional group heading.
  final String? label;

  /// Options in this group, shown in their supplied order.
  final List<SeedSelectItem<T>> items;
}

/// A SEED Design Select component for form inputs.
///
/// Combines an input-styled trigger button with an anchored popup menu of options
/// organized into items and groups.
///
/// A non-null list [value] controls selection, including an empty list. [controlled] also treats null as
/// an authoritative empty selection. Defaults seed local state once. [open] is
/// independent of selection ownership; [onOpenChanged] proposes visibility with
/// a reason, without overriding a supplied [open].
class SeedSelect<T> extends StatefulWidget {
  /// Creates a single- or multi-select from [groups].
  ///
  /// React's `value`, `defaultValue`, and `onValueChange` use [List]
  /// for both modes; [multiple] enables multi-selection. When [value] is null
  /// and [controlled] is false, [defaultValue] initializes local selection.
  /// [values], [initialValues], and [defaultValues] are legacy set-valued
  /// alternatives; supplying them alongside the list equivalents is invalid.
  ///
  /// [open] controls popup visibility independently of the selected values.
  /// [onOpenChange] receives the proposed state and dismissal reason;
  /// [onOpenChanged] is its deprecated alias. With the default [menuAlignment]
  /// the anchored overlay positions using [side], [align], [flip], [shift],
  /// and [menuOffset]; a custom alignment retains the compatibility popup.
  /// [semanticsLabel] names the trigger when a visible [label] is absent.
  const SeedSelect({
    super.key,
    required this.groups,
    this.value,
    String? placeholder,
    this.prefixIcon,
    this.suffixIcon = const Icon(Icons.keyboard_arrow_down),
    this.onChanged,
    this.size = SeedInputButtonSize.large,
    this.enabled = true,
    bool? invalid,
    @Deprecated('Use invalid instead.') bool? isError,
    this.readOnly = false,
    this.required,
    this.showRequiredIndicator = false,
    this.controlled = false,
    this.matchWidth = true,
    this.menuAlignment = AlignmentDirectional.bottomStart,
    this.menuOffset = const Offset(0, SeedDimension.x2),
    this.side,
    this.align = SeedOverlayAlign.center,
    this.overflowPadding = SeedDimension.x2,
    this.flip = true,
    this.shift = true,
    this.multiple = false,
    @Deprecated('Use value instead.') this.values,
    @Deprecated('Use defaultValue instead.') Set<T>? defaultValues,
    @Deprecated('Use defaultValue instead.') Set<T>? initialValues,
    this.defaultValue,
    this.onValueChange,
    this.onValuesChanged,
    this.open,
    this.defaultOpen = false,
    @Deprecated('Use onOpenChange instead.')
    SeedOverlayOpenChanged? onOpenChanged,
    SeedOverlayOpenChanged? onOpenChange,
    this.onOpenStateChanged,
    this.onValueChanged,
    this.maxMenuHeight = 480,
    this.valueBuilder,
    this.formatValue,
    this.formatSelectedValue,
    this.label,
    this.labelWeight = SeedFieldLabelWeight.medium,
    this.description,
    this.errorMessage,
    this.showClear = false,
    this.onClear,
    this.semanticsLabel,
    // Preserve the public named parameter and String getter.
    // ignore: prefer_initializing_formals
  }) : _placeholder = placeholder,
       isError = invalid ?? isError ?? false,
       assert(invalid == null || isError == null),
       onOpenChanged = onOpenChanged ?? onOpenChange,
       initialValues = defaultValues ?? initialValues ?? const {},
       assert(onOpenChanged == null || onOpenChange == null),
       assert(defaultValues == null || initialValues == null),
       assert(
         defaultValue == null ||
             (defaultValues == null && initialValues == null),
       ),
       assert(value == null || values == null);

  /// The groups and options available for selection.
  final List<SeedSelectGroup<T>> groups;

  /// Accessible name of the trigger, like the official SelectTrigger
  /// `aria-label`, for a Select without a visible [label].
  final String? semanticsLabel;

  /// Selected option values, matching React for both single and multiple mode.
  /// An empty list is a controlled empty selection.
  final List<T>? value;

  /// Placeholder text when [value] is null.
  final String? _placeholder;

  /// Text shown when no options are selected (default `선택해주세요`).
  String get placeholder => _placeholder ?? '선택해주세요';

  /// Prefix icon for the trigger.
  final Widget? prefixIcon;

  /// Decorative trigger icon that rotates when the menu opens.
  /// Pass null to hide the default down chevron.
  final Widget? suffixIcon;

  /// Legacy scalar callback, called with an option as it is selected.
  ///
  /// Prefer [onValueChange] to observe the full selected-value list.
  final ValueChanged<T>? onChanged;

  /// The size variant of the select trigger.
  final SeedInputButtonSize size;

  /// Whether the select is enabled.
  final bool enabled;

  /// Whether the select trigger displays an error stroke.
  @Deprecated('Use invalid instead.')
  final bool isError;

  /// Whether the trigger displays invalid/error styling (default false).
  bool get invalid => isError;

  /// Whether users can interact without changing selection (default false).
  final bool readOnly;

  /// Whether the trigger is required for accessibility. Defaults to the
  /// enclosing Field's requirement, or false. Does not install validation.
  final bool? required;

  /// Whether to show a mark beside [label], independently of [required].
  final bool showRequiredIndicator;

  /// Makes null [value] mean an explicitly empty controlled selection.
  final bool controlled;

  /// Matches the laid-out trigger width, subject to available popup space.
  /// Defaults to true. When false, the anchored popup requests 240 logical
  /// pixels and the compatibility popup sizes to its contents.
  final bool matchWidth;

  /// Compatibility popup alignment; defaults to bottom-start.
  final AlignmentGeometry menuAlignment;

  /// Defaults to an 8 logical pixel gap. In the anchored popup, [Offset.dy]
  /// sets the gap along the resolved side and positive [Offset.dx] shifts the
  /// requested position to the right before viewport collision handling.
  /// Custom [menuAlignment] uses the compatibility popup's alignment offset.
  final Offset menuOffset;

  /// Preferred anchored-popup side, when specified.
  final SeedOverlaySide? side;

  /// Alignment of the popup along its chosen [side] (default center).
  final SeedOverlayAlign align;

  /// Extra safe-area clearance for the anchored popup, 8 logical pixels.
  /// Custom [menuAlignment] uses Material's compatibility menu instead.
  final double overflowPadding;

  /// Whether the popup can flip sides or shift along the viewport to fit.
  final bool flip, shift;

  /// Enables selecting several options (default false).
  final bool multiple;

  /// Deprecated controlled set-valued selection; prefer [value].
  @Deprecated('Use value instead.')
  final Set<T>? values;

  /// Deprecated uncontrolled set seed; prefer [defaultValue].
  @Deprecated('Use defaultValue instead.')
  final Set<T> initialValues;

  /// Legacy set-valued seed; prefer the React-compatible list [defaultValue].
  @Deprecated('Use defaultValue instead.')
  Set<T> get defaultValues => initialValues;

  /// Initial uncontrolled selected values, as in the React Select API.
  final List<T>? defaultValue;

  /// Called with the complete selection whenever a user proposes a change.
  final ValueChanged<List<T>>? onValueChange;

  /// Legacy observer receiving a set of selected values.
  final ValueChanged<Set<T>>? onValuesChanged;

  /// Externally controlled popup visibility, or null for local visibility.
  final bool? open;

  /// Initial uncontrolled popup visibility (default false).
  final bool defaultOpen;

  /// Deprecated callback name for [onOpenChange].
  @Deprecated('Use onOpenChange instead.')
  final SeedOverlayOpenChanged? onOpenChanged;

  /// Optional visibility-only observer, alongside [onOpenChanged].
  final ValueChanged<bool>? onOpenStateChanged;

  /// Reports proposed popup visibility with a [SeedOverlayDismissReason].
  SeedOverlayOpenChanged? get onOpenChange => onOpenChanged;

  /// Legacy scalar observer of selected value, or null when cleared.
  final ValueChanged<T?>? onValueChanged;

  /// Maximum popup height, in logical pixels (default 480).
  final double maxMenuHeight;

  /// Flutter-specific widget builder for the trigger's selected-value display.
  final Widget Function(BuildContext, List<SeedSelectItem<T>>)? valueBuilder;

  /// Formats selected option labels into trigger text.
  final String Function(List<SeedSelectItem<T>>)? formatValue;

  /// Formats selected values, including unresolved entries in selection order.
  /// Called when selected options resolve, or when values are selected before
  /// any options are available. An empty selection shows the placeholder.
  /// When supplied, this takes precedence over [formatValue].
  final String Function(List<SeedSelectSelectedItem<T>>)? formatSelectedValue;

  /// Optional field label above the Select.
  final String? label;

  /// The official `labelWeight`.
  final SeedFieldLabelWeight labelWeight;

  /// Supporting description below the field.
  final String? description;

  /// Validation message displayed when [invalid] is true.
  final String? errorMessage;

  /// Allows clearing a displayed selection (default false).
  final bool showClear;

  /// Invoked when the clear-selection control is activated.
  final VoidCallback? onClear;

  @override
  State<SeedSelect<T>> createState() => _SeedSelectState<T>();
}

// Keep option data independent of the popup's mounted widgets.
class _SelectOptions<T> {
  _SelectOptions(this.groups);

  final List<SeedSelectGroup<T>> groups;
  late final items = [for (final group in groups) ...group.items];
  late final groupLayout = [
    for (final group in groups) (label: group.label, count: group.items.length),
  ];
  late final firstIndexByValue = <T, int>{
    for (var i = items.length - 1; i >= 0; i--) items[i].value: i,
  };

  SeedSelectItem<T>? itemFor(T value) {
    final index = firstIndexByValue[value];
    return index == null ? null : items[index];
  }

  late final searchLabels = [
    for (final item in items) (item.typeaheadLabel ?? item.label).toLowerCase(),
  ];
  late final enabled = [
    for (var i = 0; i < items.length; i++)
      if (items[i].enabled) i,
  ];
  late final enabledPosition = {
    for (var i = 0; i < enabled.length; i++) enabled[i]: i,
  };
}

class _SeedSelectState<T> extends State<SeedSelect<T>> {
  final MenuController _menuController = MenuController();
  final SeedOverlayController _anchored = SeedOverlayController();
  late var _options = _SelectOptions<T>(widget.groups);
  final _menuItemFocusNodes = <int, FocusNode>{};
  final _viewportKey = GlobalKey<_SelectOptionViewportState>();
  int? _pendingOption;

  int? get _focusedOption {
    for (final entry in _menuItemFocusNodes.entries) {
      if (entry.value.hasFocus) return entry.key;
    }
    return null;
  }

  final FocusNode _menuTriggerFocus = FocusNode();
  final FocusNode _readOnlyFocus = FocusNode();
  final FocusNode _readOnlyVisualFocus = FocusNode();
  bool _showReadOnlyFocus = false;
  // Keep the overlay mounted when adding or removing the Field wrapper.
  final _menuKey = GlobalKey();
  final _legacyTriggerKey = GlobalKey();
  double? _legacyTriggerWidth;
  bool _legacyWidthCheckQueued = false;
  bool _legacyBarrierProtected = false;
  int? _triggerPointer;
  bool _awaitingKeyboardHighlight = true;

  /// A custom [SeedSelect.menuAlignment] keeps the legacy MenuAnchor, whose
  /// alignment has no equivalent in the official floating placement.
  bool get _usesMenuAnchor =>
      widget.side == null &&
      widget.menuAlignment != AlignmentDirectional.bottomStart;

  bool get _menuIsOpen => _usesMenuAnchor
      ? _menuController.isOpen
      : widget.open ?? _anchored.isOpen;

  bool get _enabled =>
      widget.enabled &&
      !(SeedFieldScope.maybeOf(context)?.disabled ?? false) &&
      SeedControlScope.enabledOf(context);

  bool get _readOnly =>
      widget.readOnly || (SeedFieldScope.maybeOf(context)?.readOnly ?? false);

  bool get _canEdit => _enabled && !_readOnly;

  String? get _visibleError =>
      widget.invalid && widget.errorMessage != '' ? widget.errorMessage : null;

  FocusNode get _triggerFocus => widget.label != null
      ? _menuTriggerFocus
      : SeedFieldScope.maybeOf(context)?.focusNode ?? _menuTriggerFocus;

  /// The active option while Shift+Tab has moved focus back to the open
  /// Select's trigger; React keeps it highlighted and keeps handling its keys.
  int? _triggerHeldHighlight;

  bool _reportedOpen = false;
  void _emitOpen(bool open, SeedOverlayDismissReason reason) {
    // Controlled closes take effect in didUpdateWidget only if accepted.
    if (!open && widget.open == null) {
      _triggerHeldHighlight = null;
      _pendingOption = null;
      _resetTypeahead();
    }
    if (_reportedOpen == open && widget.open == null) return;
    _reportedOpen = open;
    widget.onOpenStateChanged?.call(open);
    widget.onOpenChanged?.call(open, reason);
  }

  late List<T> _values = List.of(widget.defaultValue ?? widget.defaultValues);
  bool get _selectionControlled =>
      widget.controlled || widget.value != null || widget.values != null;
  List<T> get _selectedValues {
    final Iterable<T> selected =
        widget.value ?? widget.values ?? (widget.controlled ? <T>[] : _values);
    return (widget.multiple ? selected : selected.take(1)).toList();
  }

  void _changeValues(List<T> next) {
    if (!_selectionControlled) setState(() => _values = next);
    widget.onValueChange?.call(List<T>.unmodifiable(next));
    if (widget.multiple) {
      widget.onValuesChanged?.call(Set<T>.unmodifiable(next));
    } else {
      widget.onValueChanged?.call(next.firstOrNull);
      if (next.isNotEmpty) widget.onChanged?.call(next.first);
    }
  }

  KeyEventResult _handleOptionKey(
    BuildContext optionContext,
    int index,
    KeyEvent event,
  ) {
    if ((event is KeyDownEvent || event is KeyRepeatEvent) &&
        _awaitingKeyboardHighlight) {
      // A pointer or programmatic open defers highlighting until the first
      // Arrow key, starting at the selected (or first enabled) option.
      if (event.logicalKey == LogicalKeyboardKey.arrowDown ||
          event.logicalKey == LogicalKeyboardKey.arrowUp) {
        setState(() => _awaitingKeyboardHighlight = false);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.enter ||
          event.logicalKey == LogicalKeyboardKey.space) {
        _requestOpen(false, reason: SeedOverlayDismissReason.keyboardClose);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.home ||
          event.logicalKey == LogicalKeyboardKey.end) {
        setState(() => _awaitingKeyboardHighlight = false);
      }
    }
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.tab) {
      final shift = HardwareKeyboard.instance.isShiftPressed;
      if (shift && !_usesMenuAnchor) {
        setState(() {
          _triggerHeldHighlight = index;
          _awaitingKeyboardHighlight = false;
        });
        _triggerFocus.requestFocus();
        return KeyEventResult.handled;
      }
      _leaveMenu(
        backwards: shift,
        scope: _usesMenuAnchor
            ? null
            : optionContext.getInheritedWidgetOfExactType<SeedOverlayScope>(),
      );
      return KeyEventResult.handled;
    }
    return _handleTypeahead(event, open: true);
  }

  void _leaveMenu({required bool backwards, SeedOverlayScope? scope}) {
    if (scope != null) {
      scope.close(SeedOverlayDismissReason.focusOut);
    } else {
      _requestOpen(false, reason: SeedOverlayDismissReason.focusOut);
    }
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      if (!mounted) return;
      final trigger = _triggerFocus;
      if (trigger.context == null || !trigger.canRequestFocus) return;
      if (backwards) {
        trigger.previousFocus();
      } else {
        trigger.nextFocus();
      }
    });
    // A controlled parent can leave the popup open without rebuilding.
    binding.ensureVisualUpdate();
  }

  // floating-ui useTypeahead's default reset delay, used by useSelectHighlight.
  static const _typeaheadResetDelay = Duration(milliseconds: 750);
  String _typeaheadQuery = '';
  Timer? _typeaheadReset;

  void _resetTypeahead() {
    if (_typeaheadReset == null) return;
    FocusManager.instance.removeEarlyKeyEventHandler(_handleTypeaheadSpace);
    _typeaheadReset?.cancel();
    _typeaheadReset = null;
    _typeaheadQuery = '';
  }

  // The button's own Space shortcut runs before the trigger's enclosing
  // Focus handler. While searching, let the focused Select see Space first.
  KeyEventResult _handleTypeaheadSpace(KeyEvent event) {
    if (!mounted || event.logicalKey != LogicalKeyboardKey.space) {
      return KeyEventResult.ignored;
    }
    final open = _menuIsOpen;
    if (!_triggerFocus.hasPrimaryFocus && !(open && _focusedOption != null)) {
      return KeyEventResult.ignored;
    }
    return _handleTypeahead(event, open: open);
  }

  /// While open, a match moves the highlight. On a closed single-select trigger
  /// it commits directly without opening, like a native select.
  KeyEventResult _handleTypeahead(KeyEvent event, {required bool open}) {
    if (!_canEdit ||
        (event is! KeyDownEvent && event is! KeyRepeatEvent) ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final character = event.logicalKey == LogicalKeyboardKey.space
        ? ' '
        : event.character?.toLowerCase();
    if (character == null || character.isEmpty) return KeyEventResult.ignored;
    // Space belongs to the search only once a search is in progress.
    if (character.trim().isEmpty &&
        (character != ' ' || _typeaheadQuery.isEmpty)) {
      return KeyEventResult.ignored;
    }
    final items = _options.items;
    if (items.isEmpty) return KeyEventResult.ignored;
    if (_typeaheadReset == null) {
      FocusManager.instance.addEarlyKeyEventHandler(_handleTypeaheadSpace);
    } else {
      _typeaheadReset?.cancel();
    }
    _typeaheadReset = Timer(_typeaheadResetDelay, _resetTypeahead);
    _typeaheadQuery += character;
    // Repeated characters cycle through items with the same initial.
    final query = _typeaheadQuery.split('').every((c) => c == character)
        ? character
        : _typeaheadQuery;
    final selected = open ? null : _selectedValues;
    final int current;
    if (selected == null) {
      current = _pendingOption ?? _focusedOption ?? _triggerHeldHighlight ?? -1;
    } else {
      current = selected.isEmpty
          ? -1
          : _options.firstIndexByValue[selected.first] ?? -1;
    }
    final labels = _options.searchLabels;
    final start = current + (query.length > 1 ? 0 : 1);
    for (var step = 0; step < items.length; step++) {
      final index = (start + step) % items.length;
      final item = items[index];
      if (!item.enabled || !labels[index].startsWith(query)) continue;
      if (selected == null) {
        setState(() {
          _awaitingKeyboardHighlight = false;
          _triggerHeldHighlight = null;
        });
        _showOption(index);
      } else if (!selected.contains(item.value)) {
        _changeValues([item.value]);
      }
      break;
    }
    return KeyEventResult.handled;
  }

  void _focusOpenMenu() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_menuIsOpen || !_canEdit) return;
      final selected = _selectedValues.toSet();
      final index = selected.isEmpty
          ? -1
          : _options.items.indexWhere((item) => selected.contains(item.value));
      if (index >= 0 && !_options.items[index].enabled && !_usesMenuAnchor) {
        // A disabled selection is the keyboard origin, never a focusable
        // button. Keep focus on the trigger until navigating away.
        _triggerHeldHighlight = index;
        _triggerFocus.requestFocus();
        _showOption(index, requestFocus: false);
        return;
      }
      final enabled = _options.enabled;
      if (enabled.isEmpty) return;
      final target = index >= 0 && _options.items[index].enabled
          ? index
          : enabled.first;
      _showOption(target, reveal: !_usesMenuAnchor);
    });
  }

  /// Moves the highlight among enabled options, like useSelectHighlight.
  void _moveHighlight({int? delta, bool? toEnd}) {
    if (!_canEdit) return;
    final enabled = _options.enabled;
    if (enabled.isEmpty) return;
    final focused = _pendingOption ?? _focusedOption;
    final current = focused ?? _triggerHeldHighlight;
    final position = _options.enabledPosition[current];
    final int target;
    if (toEnd != null) {
      target = toEnd ? enabled.last : enabled.first;
    } else if (position == null && current != null) {
      target = delta! > 0
          ? enabled.firstWhere((i) => i > current, orElse: () => enabled.first)
          : enabled.lastWhere((i) => i < current, orElse: () => enabled.last);
    } else {
      target = position == null
          ? enabled.first
          : enabled[(position + delta!) % enabled.length];
    }
    final keepTriggerFocus = _triggerHeldHighlight != null || focused == null;
    if (keepTriggerFocus) {
      // Focus stays on the trigger; only the highlight moves.
      setState(() => _triggerHeldHighlight = target);
    }
    _showOption(target, requestFocus: !keepTriggerFocus);
  }

  void _showOption(int index, {bool requestFocus = true, bool reveal = true}) {
    final node = _menuItemFocusNodes[index];
    final viewport = _viewportKey.currentState;
    if (node != null && (viewport == null || _isLaidOut(node))) {
      _pendingOption = null;
      if (requestFocus) node.requestFocus();
      if (reveal) _revealOption(node);
      return;
    }
    if (viewport == null) return;

    // Recenter the variable-height sliver on a distant row. No preceding
    // label needs to be built or measured to locate it.
    final from = _pendingOption ?? _focusedOption;
    _pendingOption = index;
    viewport.recenter(index, from: from);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _pendingOption != index) return;
      _pendingOption = null;
      if (!_menuIsOpen || !_canEdit) return;
      final node = _menuItemFocusNodes[index];
      if (node == null) return;
      if (requestFocus) node.requestFocus();
      _revealOption(node);
    });
  }

  bool _isLaidOut(FocusNode node) {
    RenderObject? render = node.context?.findRenderObject();
    while (render != null) {
      final data = render.parentData;
      if (data is SliverMultiBoxAdaptorParentData) return !data.keptAlive;
      render = render.parent;
    }
    return false;
  }

  /// Scrolls only as far as needed, like `scrollIntoView({block: "nearest"})`.
  void _revealOption(FocusNode node) {
    final context = node.context;
    if (context == null) return;
    for (final policy in const [
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    ]) {
      Scrollable.ensureVisible(context, alignmentPolicy: policy);
    }
  }

  void _requestOpen(
    bool value, {
    SeedOverlayDismissReason reason = SeedOverlayDismissReason.trigger,
  }) {
    if (value && !_canEdit) return;
    // Semantic clicks have no raw pointer id; SeedPressable records their
    // click modality before invoking this callback. Actual keyboard events
    // clear that modality, including after a cancelled pointer gesture.
    final pointerOpen = _triggerPointer != null || seedLastInputWasPointer;
    _triggerPointer = null;
    // A rejected close must not turn the next Enter into a selection.
    if (value) _awaitingKeyboardHighlight = pointerOpen;
    // React's trigger takes focus on press, so closing returns to it rather
    // than to whichever control had focus before.
    if (value && !_usesMenuAnchor) {
      _triggerFocus.requestFocus();
    }
    _emitOpen(value, reason);
    if (widget.open == null) {
      if (_usesMenuAnchor) {
        value ? _menuController.open() : _menuController.close();
      } else {
        value ? _anchored.open() : _anchored.close(reason);
      }
      if (value) _focusOpenMenu();
    }
  }

  /// The official useSelectHighlight trigger keys. While the Select is open
  /// and its trigger holds focus, the same keys keep driving the list.
  KeyEventResult _handleTriggerKey(KeyEvent event) {
    if (!_canEdit) return KeyEventResult.ignored;
    final open = _menuIsOpen;
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      final key = event.logicalKey;
      final vertical =
          key == LogicalKeyboardKey.arrowDown ||
          key == LogicalKeyboardKey.arrowUp;
      if (!open && vertical && event is KeyDownEvent) {
        _triggerPointer = null;
        _requestOpen(true);
        return KeyEventResult.handled;
      }
      if (open && key == LogicalKeyboardKey.tab && _options.enabled.isEmpty) {
        _leaveMenu(backwards: HardwareKeyboard.instance.isShiftPressed);
        return KeyEventResult.handled;
      }
      if (open && !_usesMenuAnchor) {
        if (_awaitingKeyboardHighlight &&
            (vertical ||
                key == LogicalKeyboardKey.home ||
                key == LogicalKeyboardKey.end)) {
          setState(() => _awaitingKeyboardHighlight = false);
          if (vertical && _triggerHeldHighlight != null) {
            return KeyEventResult.handled;
          }
        }
        if (vertical) {
          _moveHighlight(delta: key == LogicalKeyboardKey.arrowDown ? 1 : -1);
          return KeyEventResult.handled;
        }
        if (key == LogicalKeyboardKey.home || key == LogicalKeyboardKey.end) {
          _moveHighlight(toEnd: key == LogicalKeyboardKey.end);
          return KeyEventResult.handled;
        }
        final held = _triggerHeldHighlight;
        if (key == LogicalKeyboardKey.tab) {
          if (HardwareKeyboard.instance.isShiftPressed) {
            _requestOpen(false, reason: SeedOverlayDismissReason.focusOut);
            FocusScope.of(context).previousFocus();
          } else if (held != null &&
              _options.enabledPosition.containsKey(held)) {
            _showOption(held);
            setState(() => _triggerHeldHighlight = null);
          } else if (held != null) {
            _showOption(_options.enabled.first);
            setState(() => _triggerHeldHighlight = null);
          } else {
            _focusOpenMenu();
          }
          return KeyEventResult.handled;
        }
      }
    }
    if (open) {
      return _usesMenuAnchor
          ? KeyEventResult.ignored
          : _handleTypeahead(event, open: true);
    }
    return widget.multiple
        ? KeyEventResult.ignored
        : _handleTypeahead(event, open: false);
  }

  /// The button's own Enter/Space activation lands here. While the open list
  /// is driven from its trigger, the keyboard commits the highlighted option.
  void _activateTrigger() {
    if (!_canEdit) return;
    final open = _menuIsOpen;
    final held = _triggerHeldHighlight;
    final items = _options.items;
    if (open &&
        _triggerPointer == null &&
        !_awaitingKeyboardHighlight &&
        held != null &&
        held < items.length) {
      if (items[held].enabled) _select(items[held].value);
      return;
    }
    _requestOpen(
      !open,
      reason: open && _triggerPointer == null && !seedLastInputWasPointer
          ? SeedOverlayDismissReason.keyboardClose
          : SeedOverlayDismissReason.trigger,
    );
  }

  void _select(T value) {
    if (!_canEdit) return;
    if (widget.multiple) {
      final next = _selectedValues;
      if (next.contains(value)) {
        next.removeWhere((entry) => entry == value);
      } else {
        next.add(value);
      }
      _changeValues(next);
    } else {
      final alreadySelected = _selectedValues.contains(value);
      if (!alreadySelected) {
        _changeValues([value]);
      }
      _requestOpen(false, reason: SeedOverlayDismissReason.action);
    }
  }

  bool _initializedOpen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initializedOpen) {
      _closeUncontrolledWhenLocked();
      return;
    }
    _initializedOpen = true;
    final openOnMount = widget.open ?? (_canEdit && widget.defaultOpen);
    _reportedOpen = openOnMount;
    if (!openOnMount) return;
    if (!_usesMenuAnchor && widget.open == null) {
      _anchored.open();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !(widget.open ?? _canEdit)) return;
      if (_usesMenuAnchor) _menuController.open();
      _focusOpenMenu();
    });
  }

  void _closeUncontrolledWhenLocked() {
    if (widget.open != null || _canEdit || !_menuIsOpen) return;
    _reportedOpen = false;
    _triggerHeldHighlight = null;
    _pendingOption = null;
    _awaitingKeyboardHighlight = false;
    _resetTypeahead();
    if (_usesMenuAnchor) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.open == null && _usesMenuAnchor && !_canEdit) {
          _menuController.close();
        }
      });
    } else {
      _anchored.close();
    }
  }

  @override
  void didUpdateWidget(SeedSelect<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _options = _SelectOptions(widget.groups);
    if (widget.open == false && oldWidget.open == true) {
      _pendingOption = null;
      _triggerHeldHighlight = null;
      _awaitingKeyboardHighlight = true;
      _resetTypeahead();
    }
    if (widget.open != null) _reportedOpen = widget.open!;
    _closeUncontrolledWhenLocked();
    if (!_usesMenuAnchor) {
      if (_canEdit && widget.open == true && oldWidget.open != true) {
        // The controlled overlay schedules its own show after this build.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.open == true) _focusOpenMenu();
        });
      }
      return;
    }
    if (widget.open != null && oldWidget.open != widget.open) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.open == null || !_usesMenuAnchor) return;
        widget.open! ? _menuController.open() : _menuController.close();
        if (widget.open!) _focusOpenMenu();
      });
    }
  }

  SeedInputButtonSize _effectiveSize(BuildContext context) {
    if (widget.size == SeedInputButtonSize.responsive) {
      return MediaQuery.sizeOf(context).width >= 1280
          ? SeedInputButtonSize.medium
          : SeedInputButtonSize.large;
    }
    return widget.size;
  }

  void _measureLegacyTrigger() {
    if (_legacyWidthCheckQueued || !widget.matchWidth) return;
    _legacyWidthCheckQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _legacyWidthCheckQueued = false;
      if (!mounted || !_usesMenuAnchor || !widget.matchWidth) return;
      final width = _legacyTriggerKey.currentContext?.size?.width;
      if (width != null && width != _legacyTriggerWidth) {
        setState(() => _legacyTriggerWidth = width);
      }
    });
  }

  Widget _legacyTrigger(BuildContext context, bool open, Widget trigger) {
    _measureLegacyTrigger();
    return TapRegion(
      enabled: open,
      onTapOutside: (event) {
        if (!_legacyBarrierProtected) {
          _legacyBarrierProtected =
              SeedSelectAnchoredOverlay.protectModalBarrier(context, event);
        }
      },
      child: NotificationListener<SizeChangedLayoutNotification>(
        onNotification: (_) {
          _measureLegacyTrigger();
          return false;
        },
        child: SizeChangedLayoutNotifier(
          key: _legacyTriggerKey,
          child: trigger,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final enabled = _enabled;
    final values = _selectedValues;
    final selected = values.toSet();
    final entries = [
      for (final value in values)
        SeedSelectSelectedItem(value: value, item: _options.itemFor(value)),
    ];
    final items = [for (final entry in entries) ?entry.item];
    final legacyWidth = widget.matchWidth ? _legacyTriggerWidth : null;

    final menu = LayoutBuilder(
      key: _menuKey,
      builder: (context, constraints) => _usesMenuAnchor
          ? MenuAnchor(
              alignmentOffset: widget.menuOffset,
              crossAxisUnconstrained: false,
              onOpen: () => _legacyBarrierProtected = false,
              onClose: () {
                _awaitingKeyboardHighlight = false;
                if (widget.open != false) {
                  _emitOpen(
                    false,
                    HardwareKeyboard.instance.logicalKeysPressed.contains(
                          LogicalKeyboardKey.escape,
                        )
                        ? SeedOverlayDismissReason.escapeKey
                        : SeedOverlayDismissReason.outside,
                  );
                  if (widget.open == true) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && widget.open == true && _usesMenuAnchor) {
                        _menuController.open();
                      }
                    });
                  }
                }
              },
              controller: _menuController,
              style: MenuStyle(
                alignment: widget.menuAlignment,
                visualDensity: legacyWidth == null
                    ? null
                    : VisualDensity.standard,
                maximumSize: WidgetStatePropertyAll(
                  Size(legacyWidth ?? double.infinity, widget.maxMenuHeight),
                ),
                minimumSize: WidgetStatePropertyAll(Size(legacyWidth ?? 0, 0)),
                backgroundColor: WidgetStatePropertyAll(
                  colors.bg.layerFloating,
                ),
                surfaceTintColor: const WidgetStatePropertyAll(
                  Colors.transparent,
                ),
                elevation: const WidgetStatePropertyAll(6.0),
                shape: WidgetStatePropertyAll(
                  RoundedRectangleBorder(borderRadius: SeedBorderRadius.r5),
                ),
                padding: const WidgetStatePropertyAll(
                  EdgeInsets.symmetric(vertical: SeedDimension.x2),
                ),
              ),
              menuChildren: _buildMenuChildren(
                context,
                colors,
                typography,
                enabled,
                selected,
              ),
              builder: (context, controller, child) => _legacyTrigger(
                context,
                controller.isOpen,
                _trigger(
                  context,
                  controller.isOpen,
                  enabled,
                  entries,
                  items,
                  _activateTrigger,
                  shrinkWrap: !constraints.hasBoundedWidth,
                ),
              ),
            )
          : SeedSelectAnchoredOverlay(
              side: widget.side ?? SeedOverlaySide.bottom,
              align: widget.align,
              menuOffset: widget.menuOffset,
              matchWidth: widget.matchWidth,
              overflowPadding: widget.overflowPadding,
              flip: widget.flip,
              shift: widget.shift,
              controller: _anchored,
              open: widget.open ?? (_canEdit ? null : false),
              contentFocusable: _canEdit && _options.enabled.isNotEmpty,
              onOpenChange: (open, reason) {
                if (!open || _canEdit) {
                  _emitOpen(open, reason);
                }
              },
              triggerBuilder: (context, open, toggle) => _trigger(
                context,
                open,
                enabled,
                entries,
                items,
                _activateTrigger,
                shrinkWrap: !constraints.hasBoundedWidth,
              ),
              overlayBuilder: (context) => DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: SeedBorderRadius.r5,
                  boxShadow: context.seedShadows.s3,
                ),
                child: Material(
                  color: colors.bg.layerFloating,
                  borderRadius: SeedBorderRadius.r5,
                  clipBehavior: Clip.antiAlias,
                  child: SizedBox(
                    width: widget.matchWidth ? null : 240,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: widget.maxMenuHeight,
                      ),
                      child: CallbackShortcuts(
                        bindings: {
                          const SingleActivator(
                            LogicalKeyboardKey.arrowDown,
                          ): () =>
                              _moveHighlight(delta: 1),
                          const SingleActivator(
                            LogicalKeyboardKey.arrowUp,
                          ): () =>
                              _moveHighlight(delta: -1),
                          const SingleActivator(LogicalKeyboardKey.home): () =>
                              _moveHighlight(toEnd: false),
                          const SingleActivator(LogicalKeyboardKey.end): () =>
                              _moveHighlight(toEnd: true),
                        },
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final isLarge =
                                _effectiveSize(context) ==
                                SeedInputButtonSize.large;
                            // Keep small menus shrink-wrapped. For the lazy
                            // viewport, even the rows' padding alone must fill
                            // the available space.
                            final count = _options.items.length;
                            final minOptionExtent = isLarge ? 24.0 : 20.0;
                            if (count >= 64 &&
                                constraints.hasBoundedHeight &&
                                count * minOptionExtent >=
                                    constraints.maxHeight) {
                              return _SelectOptionViewport(
                                key: _viewportKey,
                                height: constraints.maxHeight,
                                minOptionExtent: minOptionExtent,
                                groups: _options.groupLayout,
                                heading: (label) => _buildGroupHeading(
                                  label,
                                  colors,
                                  typography,
                                  isLarge,
                                ),
                                option: (index) => _buildOption(
                                  index,
                                  selected,
                                  colors,
                                  typography,
                                  enabled,
                                  isLarge,
                                ),
                              );
                            }
                            return SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(
                                vertical: SeedDimension.x2,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: _buildMenuChildren(
                                  context,
                                  colors,
                                  typography,
                                  enabled,
                                  selected,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
    final error = _visibleError;
    if (widget.label != null || widget.description != null || error != null) {
      final field = SeedFieldScope.maybeOf(context);
      return SeedField(
        label: widget.label,
        labelWeight: widget.labelWeight,
        required: widget.required ?? field?.required ?? false,
        showRequiredIndicator: widget.showRequiredIndicator,
        helperText: widget.description,
        invalid: widget.invalid || (field?.isInvalid ?? false),
        errorMessage: error,
        focusNode: _triggerFocus,
        child: menu,
      );
    }
    return menu;
  }

  @override
  void dispose() {
    _resetTypeahead();
    _anchored.dispose();
    _menuTriggerFocus.dispose();
    _readOnlyFocus.dispose();
    _readOnlyVisualFocus.dispose();
    super.dispose();
  }

  String? _displayValue(
    List<SeedSelectSelectedItem<T>> entries,
    List<SeedSelectItem<T>> items,
  ) {
    final waitingForOptions = entries.isNotEmpty && _options.items.isEmpty;
    if (widget.formatSelectedValue != null &&
        (items.isNotEmpty || waitingForOptions)) {
      return widget.formatSelectedValue!(List.unmodifiable(entries));
    }
    if (items.isEmpty) return waitingForOptions ? '' : null;
    if (widget.formatValue != null) return widget.formatValue!(List.of(items));
    return items.map((item) => item.textValue ?? item.label).join(', ');
  }

  Widget _trigger(
    BuildContext context,
    bool open,
    bool enabled,
    List<SeedSelectSelectedItem<T>> entries,
    List<SeedSelectItem<T>> items,
    VoidCallback toggle, {
    required bool shrinkWrap,
  }) {
    final effectiveSize = _effectiveSize(context);
    final field = SeedFieldScope.maybeOf(context);
    final readOnly = _readOnly;
    final isRequired = widget.required ?? field?.required ?? false;
    final label =
        widget.semanticsLabel ??
        widget.label ??
        SeedFieldScope.maybeOf(this.context)?.label;
    final displayValue = _displayValue(entries, items);
    final selectedItem = entries.length == 1 ? entries.single.item : null;
    final placeholder =
        widget._placeholder ??
        SeedLocalizations.label(context, SeedLabel.selectPlaceholder);
    final validation = widget.invalid || (field?.isInvalid ?? false)
        ? SemanticsValidationResult.invalid
        : SemanticsValidationResult.none;
    final suffix = widget.suffixIcon;
    // Validation must stay inside the button's semantics boundary even
    // when the suffix is hidden or the value has a custom builder.
    Widget? trailing;
    if (suffix != null ||
        isRequired ||
        validation != SemanticsValidationResult.none) {
      trailing = Semantics(
        isRequired: isRequired ? true : null,
        validationResult: validation,
        child: suffix == null
            ? const SizedBox.shrink()
            : AnimatedRotation(
                turns: open ? 0.5 : 0,
                duration: open ? SeedDuration.d3 : SeedDuration.d2,
                curve: SeedCurves.easing,
                child: _decorativeIcon(
                  suffix,
                  effectiveSize == SeedInputButtonSize.large ? 20 : 16,
                ),
              ),
      );
    }
    final input = SeedInputButton(
      size: widget.size,
      contentScale: true,
      semanticsLabel: label,
      // The readonly appearance has no independent focus target.
      focusNode: readOnly
          ? _readOnlyVisualFocus
          : field?.focusNode ?? _menuTriggerFocus,
      expanded: open,
      value: displayValue ?? '',
      // React SelectValue displays the selected labels joined by ", " for
      // both single and multiple selections. Chip-like custom rendering is
      // still available explicitly through valueBuilder, never by default.
      valueChild:
          widget.valueBuilder?.call(context, List.of(items)) ??
          (displayValue == '' ? const SizedBox.shrink() : null),
      readOnly: readOnly,
      showClear: widget.showClear && entries.isNotEmpty,
      onClear: () {
        if (!_canEdit || _selectedValues.isEmpty) return;
        _triggerPointer = null;
        _changeValues([]);
        widget.onClear?.call();
      },
      placeholder: placeholder,
      prefixIcon: selectedItem?.prefixIcon ?? widget.prefixIcon,
      showDefaultSuffix: false,
      suffixIcon: trailing,
      enabled: enabled,
      isError: widget.isError,
      onPressed: toggle,
    );
    final trigger = shrinkWrap ? IntrinsicWidth(child: input) : input;
    if (!readOnly) {
      return Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: (_, event) => _handleTriggerKey(event),
        child: Listener(
          onPointerDown: (event) => _triggerPointer = event.pointer,
          onPointerCancel: (event) {
            if (_triggerPointer == event.pointer) _triggerPointer = null;
          },
          onPointerUp: (event) {
            // GestureDetector activates the trigger after raw pointer dispatch.
            // Keep this event's origin until then, but never beyond this gesture
            // (e.g. a clear-button tap or a drag that did not open the Select).
            scheduleMicrotask(() {
              if (mounted && _triggerPointer == event.pointer) {
                _triggerPointer = null;
              }
            });
          },
          child: trigger,
        ),
      );
    }

    // Select's readonly combobox remains a focus target (useSelect.ts), while
    // FieldButton's readonly trigger is disabled. Keep that distinction here
    // instead of changing SeedInputButton for every consumer.
    final focusNode = field?.focusNode ?? _readOnlyFocus;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, event) {
        // A key press makes the pointer-focused trigger focus-visible.
        if (event is KeyDownEvent && focusNode.hasFocus) setState(() {});
        if ((event is KeyDownEvent || event is KeyRepeatEvent) &&
            (event.logicalKey == LogicalKeyboardKey.arrowDown ||
                event.logicalKey == LogicalKeyboardKey.arrowUp)) {
          // Keep focus on the trigger while honoring the enclosing page's
          // line scroll, as the browser does for a readonly combobox.
          _scrollReadOnly(
            context,
            event.logicalKey == LogicalKeyboardKey.arrowDown
                ? AxisDirection.down
                : AxisDirection.up,
          );
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Semantics(
        container: true,
        button: true,
        readOnly: true,
        isRequired: isRequired ? true : null,
        validationResult: validation,
        enabled: enabled,
        focusable: enabled,
        focused: focusNode.hasFocus,
        onFocus: enabled && defaultTargetPlatform != TargetPlatform.iOS
            ? focusNode.requestFocus
            : null,
        expanded: open,
        label: label,
        value: displayValue ?? placeholder,
        child: FocusableActionDetector(
          enabled: enabled,
          focusNode: focusNode,
          includeFocusSemantics: false,
          onFocusChange: (_) => setState(() {}),
          onShowFocusHighlight: (value) =>
              setState(() => _showReadOnlyFocus = value),
          child: Listener(
            onPointerDown: enabled ? (_) => focusNode.requestFocus() : null,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: effectiveSize == SeedInputButtonSize.large
                    ? SeedBorderRadius.r3
                    : SeedBorderRadius.r2,
                border:
                    _showReadOnlyFocus && enabled && !seedLastInputWasPointer
                    ? Border.all(
                        color: context.seedColor.stroke.focusRing,
                        width: 2,
                      )
                    : null,
              ),
              child: ExcludeSemantics(child: trigger),
            ),
          ),
        ),
      ),
    );
  }

  void _scrollReadOnly(BuildContext context, AxisDirection direction) {
    final intent = ScrollIntent(direction: direction);
    var scrollable = Scrollable.maybeOf(context, axis: Axis.vertical);
    while (scrollable != null) {
      final position = scrollable.position;
      if (position.hasContentDimensions &&
          position.physics.shouldAcceptUserOffset(position)) {
        final increment = ScrollAction.getDirectionalIncrement(
          scrollable,
          intent,
        );
        final target = (position.pixels + increment).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        );
        if (target != position.pixels) {
          unawaited(
            position.moveTo(
              target,
              duration: const Duration(milliseconds: 100),
              curve: Curves.easeInOut,
            ),
          );
          return;
        }
      }
      scrollable = Scrollable.maybeOf(scrollable.context, axis: Axis.vertical);
    }
  }

  List<Widget> _buildMenuChildren(
    BuildContext context,
    SeedColorScheme colors,
    SeedTypography typography,
    bool enabled,
    Set<T> selected,
  ) {
    final isLarge = _effectiveSize(context) == SeedInputButtonSize.large;
    final children = <Widget>[];
    var nextOption = 0;

    for (final group in widget.groups) {
      if (children.isNotEmpty) children.add(_selectGroupDivider);
      final firstOption = nextOption;
      nextOption += group.items.length;
      final endOption = nextOption;
      // MenuAnchor reads its children while closed. Build each group's rows
      // when the popup actually mounts the group.
      children.add(
        Builder(
          builder: (context) => Semantics(
            container: true,
            explicitChildNodes: true,
            label: group.label,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (group.label case final label?)
                  ExcludeSemantics(
                    child: _buildGroupHeading(
                      label,
                      colors,
                      typography,
                      isLarge,
                    ),
                  ),
                for (var index = firstOption; index < endOption; index++)
                  _buildOption(
                    index,
                    selected,
                    colors,
                    typography,
                    enabled,
                    isLarge,
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return children;
  }

  Widget _buildGroupHeading(
    String label,
    SeedColorScheme colors,
    SeedTypography typography,
    bool isLarge,
  ) => Padding(
    padding: EdgeInsets.symmetric(
      horizontal: SeedDimension.x4,
      vertical: isLarge ? SeedDimension.x2_5 : SeedDimension.x2,
    ),
    child: Text(
      label,
      style: (isLarge ? typography.t4Medium : typography.t3Regular).copyWith(
        color: colors.fg.neutralSubtle,
      ),
    ),
  );

  static Widget _decorativeIcon(Widget icon, double size) => ExcludeSemantics(
    child: ExcludeFocus(
      child: IgnorePointer(
        child: SizedBox.square(dimension: size, child: icon),
      ),
    ),
  );

  Widget _buildOption(
    int optionIndex,
    Set<T> selected,
    SeedColorScheme colors,
    SeedTypography typography,
    bool enabled,
    bool isLarge,
  ) {
    final item = _options.items[optionIndex];
    final isSelected = selected.contains(item.value);
    final indicator = isSelected ? item.selected : item.unselected;
    final indicatorSize = isLarge ? 14.0 : 12.0;
    final itemEnabled = enabled && item.enabled;
    final canSelect = itemEnabled && !_readOnly;
    final labelStyle = (isLarge ? typography.t5Regular : typography.t4Regular)
        .copyWith(
          color: itemEnabled ? colors.fg.neutral : colors.fg.disabled,
          fontWeight: FontWeight.normal,
        );
    return _SelectOptionFocus(
      key: ValueKey(optionIndex),
      index: optionIndex,
      nodes: _menuItemFocusNodes,
      onKey: _handleOptionKey,
      builder: (node) => Semantics(
        enabled: canSelect,
        selected: isSelected,
        child: MenuItemButton(
          focusNode: node,
          onHover: (hovering) {
            if (canSelect &&
                hovering &&
                (_awaitingKeyboardHighlight || _triggerHeldHighlight != null)) {
              setState(() {
                _awaitingKeyboardHighlight = false;
                _triggerHeldHighlight = null;
              });
            }
          },
          closeOnActivate: false,
          // The official content has the trigger's width, so labels wrap.
          overflowAxis: _usesMenuAnchor ? Axis.horizontal : Axis.vertical,
          style: ButtonStyle(
            // Material derives 12px from the standard density and 8px here,
            // the official affix gaps of the large and medium menus.
            visualDensity: isLarge
                ? VisualDensity.standard
                : const VisualDensity(horizontal: -2),
            padding: WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 16, vertical: isLarge ? 12 : 10),
            ),
            minimumSize: const WidgetStatePropertyAll(Size.zero),
            // The official option has no 48px mobile tap-target floor.
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            splashFactory: NoSplash.splashFactory,
            backgroundBuilder: (context, states, child) => _SelectItemHighlight(
              pressed: states.contains(WidgetState.pressed),
              highlighted:
                  itemEnabled &&
                  // Hover moves focus, so one option is highlighted even
                  // when scrolling slides another under the cursor.
                  (states.contains(WidgetState.pressed) ||
                      _triggerHeldHighlight == optionIndex ||
                      (states.contains(WidgetState.focused) &&
                          !_awaitingKeyboardHighlight)),
              child: child,
            ),
            foregroundBuilder: (context, states, child) => SeedContentScale(
              pressed: itemEnabled && states.contains(WidgetState.pressed),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
          onPressed: canSelect ? () => _select(item.value) : null,
          leadingIcon: item.prefixIcon != null
              ? IconTheme(
                  data: IconThemeData(
                    size: isLarge ? 22 : 18,
                    color: itemEnabled ? colors.fg.neutral : colors.fg.disabled,
                  ),
                  child: item.prefixIcon!,
                )
              : null,
          trailingIcon: indicator == null
              ? null
              : IconTheme(
                  data: IconThemeData(
                    color: itemEnabled ? colors.fg.neutral : colors.fg.disabled,
                    size: indicatorSize,
                  ),
                  child: _decorativeIcon(indicator, indicatorSize),
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (item.labelWidget case final label?)
                _SelectLabelFallback(
                  label: item.label,
                  child: DefaultTextStyle.merge(
                    style: labelStyle,
                    child: label,
                  ),
                )
              else
                Text(item.label, style: labelStyle),
              if (item.description != null) ...[
                const SizedBox(height: 2),
                // Keep both slots in reading order when the custom label
                // has its own boundary inside the merged option.
                Semantics(
                  container: item.labelWidget != null,
                  child: Text(
                    item.description!,
                    style:
                        (isLarge ? typography.t3Regular : typography.t2Regular)
                            .copyWith(
                              color: itemEnabled
                                  ? colors.fg.neutralSubtle
                                  : colors.fg.disabled,
                            ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

const _selectGroupDivider = Padding(
  padding: EdgeInsets.symmetric(
    horizontal: SeedDimension.x4,
    vertical: SeedDimension.x2,
  ),
  child: SeedDivider(),
);

class _SelectOptionFocus extends StatefulWidget {
  const _SelectOptionFocus({
    required super.key,
    required this.index,
    required this.nodes,
    required this.onKey,
    required this.builder,
  });

  final int index;
  final Map<int, FocusNode> nodes;
  final KeyEventResult Function(BuildContext, int, KeyEvent) onKey;
  final Widget Function(FocusNode) builder;

  @override
  State<_SelectOptionFocus> createState() => _SelectOptionFocusState();
}

class _SelectOptionFocusState extends State<_SelectOptionFocus>
    with AutomaticKeepAliveClientMixin {
  late final _node = FocusNode(
    debugLabel: 'SeedSelect option',
    onKeyEvent: (_, event) => widget.onKey(context, widget.index, event),
  );

  @override
  void initState() {
    super.initState();
    widget.nodes[widget.index] = _node;
    _node.addListener(updateKeepAlive);
  }

  // Retain keyboard focus while a manual scroll moves the active option
  // off-screen. The sliver can release it when focus moves to another row.
  @override
  bool get wantKeepAlive => _node.hasFocus;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.builder(_node);
  }

  @override
  void dispose() {
    if (identical(widget.nodes[widget.index], _node)) {
      widget.nodes.remove(widget.index);
    }
    _node.dispose();
    super.dispose();
  }
}

typedef _SelectGroupLayout = ({String? label, int count});

class _SelectOptionViewport extends StatefulWidget {
  const _SelectOptionViewport({
    required super.key,
    required this.height,
    required this.minOptionExtent,
    required this.groups,
    required this.heading,
    required this.option,
  });

  final double height;
  final double minOptionExtent;
  final List<_SelectGroupLayout> groups;
  final Widget Function(String label) heading;
  final Widget Function(int index) option;

  @override
  State<_SelectOptionViewport> createState() => _SelectOptionViewportState();
}

class _SelectOptionViewportState extends State<_SelectOptionViewport> {
  static const _centerKey = ValueKey('select center sliver');

  // Lazy options carry their group name even when the heading is offscreen.
  late List<Object?> _rows;
  late List<int> _optionRows;
  int _leadingOptions = 0;
  bool _anchorAtEnd = false;
  int _viewportRevision = 0;

  @override
  void initState() {
    super.initState();
    _indexRows();
  }

  @override
  void didUpdateWidget(_SelectOptionViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(widget.groups, oldWidget.groups)) {
      _indexRows();
      if (_leadingOptions > _optionRows.length) {
        _leadingOptions = _optionRows.length;
        _viewportRevision++;
      }
    }
  }

  void _indexRows() {
    _rows = [const SizedBox(height: SeedDimension.x2)];
    _optionRows = [];
    for (final (index, group) in widget.groups.indexed) {
      if (index > 0) _rows.add(null);
      if (group.label case final label?) _rows.add(label);
      for (var i = 0; i < group.count; i++) {
        _optionRows.add(_rows.length);
        _rows.add((index: _optionRows.length - 1, group: group.label));
      }
    }
    _rows.add(const SizedBox(height: SeedDimension.x2));
  }

  void recenter(int option, {required int? from}) {
    setState(() {
      _viewportRevision++;
      _anchorAtEnd = option > (from ?? 0);
      _leadingOptions = _anchorAtEnd ? option + 1 : option;
    });
  }

  Widget _buildRow(int row) => switch (_rows[row]) {
    (index: final int index, group: final String? group) => MergeSemantics(
      child: IndexedSemantics(
        index: index,
        child: Semantics(hint: group, child: widget.option(index)),
      ),
    ),
    final String label => Semantics(header: true, child: widget.heading(label)),
    final Widget padding => padding,
    _ => _selectGroupDivider,
  };

  @override
  Widget build(BuildContext context) {
    final count = _optionRows.length;
    final centerRow = switch (_leadingOptions) {
      0 => 0,
      _ when _leadingOptions == count => _rows.length,
      _ when _anchorAtEnd => _optionRows[_leadingOptions - 1] + 1,
      _ => _optionRows[_leadingOptions],
    };
    // Keep both sides within the minimum space their rows can fill.
    final rowsPerViewport = widget.height / widget.minOptionExtent;
    final anchor = _anchorAtEnd
        ? math.min(1.0, _leadingOptions / rowsPerViewport)
        : math.max(0.0, 1.0 - (count - _leadingOptions) / rowsPerViewport);

    return _SelectScrollView(
      // Updating the center starts the new viewport at offset zero. A sliver
      // on each side allows ordinary scrolling in either direction.
      key: ValueKey(_viewportRevision),
      center: _centerKey,
      anchor: anchor,
      semanticChildCount: count,
      slivers: [
        if (centerRow > 0)
          SliverList.builder(
            itemCount: centerRow,
            addSemanticIndexes: false,
            itemBuilder: (context, index) => _buildRow(centerRow - index - 1),
          ),
        SliverList.builder(
          key: _centerKey,
          itemCount: _rows.length - centerRow,
          addSemanticIndexes: false,
          itemBuilder: (context, index) => _buildRow(centerRow + index),
        ),
      ],
    );
  }
}

class _SelectScrollView extends CustomScrollView {
  const _SelectScrollView({
    required super.key,
    required super.center,
    required super.anchor,
    required super.semanticChildCount,
    required super.slivers,
  }) : super(primary: false);

  @override
  Widget buildViewport(
    BuildContext context,
    ViewportOffset offset,
    AxisDirection axisDirection,
    List<Widget> slivers,
  ) => _SelectViewport(
    axisDirection: axisDirection,
    offset: offset,
    center: center,
    anchor: anchor,
    slivers: slivers,
  );
}

class _SelectViewport extends Viewport {
  _SelectViewport({
    required super.axisDirection,
    required super.offset,
    required super.center,
    required super.anchor,
    required super.slivers,
  });

  @override
  RenderViewport createRenderObject(BuildContext context) =>
      _RenderSelectViewport(
        axisDirection: axisDirection,
        crossAxisDirection: Viewport.getDefaultCrossAxisDirection(
          context,
          axisDirection,
        ),
        offset: offset,
        anchor: anchor,
      );
}

class _RenderSelectViewport extends RenderViewport {
  _RenderSelectViewport({
    required super.axisDirection,
    required super.crossAxisDirection,
    required super.offset,
    required super.anchor,
  });

  @override
  RevealedOffset getOffsetToReveal(
    RenderObject target,
    double alignment, {
    Rect? rect,
    Axis? axis,
  }) {
    final result = super.getOffsetToReveal(
      target,
      alignment,
      rect: rect,
      axis: axis,
    );
    // Flutter's reveal offset is relative to the center sliver. Account for
    // its displacement from the top for keyboard and accessibility reveals.
    final displacement = size.height * anchor;
    return RevealedOffset(
      offset: result.offset + displacement,
      rect: result.rect.translate(0, -displacement),
    );
  }
}

// MenuItemButton merges the option's descendants. Inspect just the custom
// label before that merge: a description is not a substitute for its name.
class _SelectLabelFallback extends SingleChildRenderObjectWidget {
  const _SelectLabelFallback({required this.label, required super.child});

  final String label;

  @override
  _RenderSelectLabelFallback createRenderObject(BuildContext context) =>
      _RenderSelectLabelFallback(label, Directionality.of(context));

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSelectLabelFallback renderObject,
  ) {
    renderObject.updateLabel(label, Directionality.of(context));
  }
}

class _RenderSelectLabelFallback extends RenderProxyBox {
  _RenderSelectLabelFallback(this._label, this._textDirection);

  String _label;
  TextDirection _textDirection;

  void updateLabel(String value, TextDirection textDirection) {
    if (_label == value && _textDirection == textDirection) return;
    _label = value;
    _textDirection = textDirection;
    markNeedsSemanticsUpdate();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.isSemanticBoundary = true;
  }

  @override
  void assembleSemanticsNode(
    SemanticsNode node,
    SemanticsConfiguration config,
    Iterable<SemanticsNode> children,
  ) {
    if (_label.isNotEmpty && config.label.trim().isEmpty) {
      config = config.copy()..textDirection ??= _textDirection;
      if (children.isEmpty) {
        config.label = _label;
      } else {
        config.attributedLabel = _SelectFallbackName(_label, children);
      }
    }
    super.assembleSemanticsNode(node, config, children);
  }
}

// MenuItemButton merges its descendants again whenever any of their semantics
// change, including independently updating boundaries. Resolve the fallback
// when Flutter reads this option's merged label, using the live child nodes.
class _SelectFallbackName extends AttributedString {
  _SelectFallbackName(this._fallback, this._children) : super('');

  final String _fallback;
  final Iterable<SemanticsNode> _children;

  @override
  String get string => _children.any(_hasLabel) ? '' : _fallback;

  static bool _hasLabel(SemanticsNode node) {
    if (node.flagsCollection.isHidden) return false;
    if (node.label.trim().isNotEmpty) return true;
    var found = false;
    node.visitChildren((child) => !(found = _hasLabel(child)));
    return found;
  }

  // The name depends on live nodes. Compare the annotation by identity so
  // reassembling it always invalidates Flutter's cached semantics data.
  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => identityHashCode(this);
}

/// The official item's `::before`: the pressed color inset by marginX.
class _SelectItemHighlight extends StatefulWidget {
  const _SelectItemHighlight({
    required this.highlighted,
    required this.pressed,
    this.child,
  });

  final bool highlighted;
  final bool pressed;
  final Widget? child;

  @override
  State<_SelectItemHighlight> createState() => _SelectItemHighlightState();
}

class _SelectItemHighlightState extends State<_SelectItemHighlight> {
  PointerDeviceKind? _downKind;
  PointerDeviceKind? _pressKind;

  @override
  void didUpdateWidget(_SelectItemHighlight oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Keep the initiating pointer for the release transition only. Subsequent
    // focus changes come from keyboard navigation or mouse hover.
    if (!oldWidget.pressed) {
      _pressKind = widget.pressed ? _downKind : null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final duration = seedItemHighlightDuration(
      context,
      pointerKind: _pressKind,
    );
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) => _downKind = event.kind,
      onPointerUp: (_) => _downKind = null,
      onPointerCancel: (_) => _downKind = null,
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedPadding(
              padding: EdgeInsets.symmetric(
                horizontal: widget.highlighted ? SeedDimension.x2 : 0,
              ),
              duration: duration,
              curve: SeedCurves.easing,
              child: AnimatedContainer(
                duration: duration,
                curve: SeedCurves.easing,
                decoration: BoxDecoration(
                  color: widget.highlighted
                      ? context.seedColor.bg.transparentPressed
                      : context.seedColor.bg.transparentPressed.withValues(
                          alpha: 0,
                        ),
                  borderRadius: SeedBorderRadius.r3,
                ),
              ),
            ),
          ),
          ?widget.child,
        ],
      ),
    );
  }
}
