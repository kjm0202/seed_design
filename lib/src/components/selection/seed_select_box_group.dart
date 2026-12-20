import 'dart:ui' show SemanticsRole;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart' show SemanticsValidationResult;

import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/feedback/seed_control.dart';
import '../../localization/seed_localizations.dart';
import '../layout/equal_height_grid.dart';
import 'seed_select_box.dart';

/// Legacy inherited scope for [SeedSelectBoxGroup].
@Deprecated('Use SeedSelectBoxGroup.radio to configure radio cards.')
class SeedSelectBoxGroupScope extends InheritedWidget {
  /// Passes group configuration and focus coordination to descendant cards.
  const SeedSelectBoxGroupScope({
    super.key,
    required this.defaultLayout,
    required this.isRadioGroup,
    required this.selectedValue,
    required this.enabled,
    required this.readOnly,
    this.invalid = false,
    required this.onSelect,
    this.focusCoordinator,
    required super.child,
  });

  /// Default layout for descendant cards, if the card does not override it.
  final SeedSelectBoxLayout? defaultLayout;

  /// Whether items use mutually exclusive radio semantics.
  final bool isRadioGroup;

  /// Active card identifier, or null for no selection.
  final Object? selectedValue;

  /// Whether interaction is allowed in the group.
  final bool enabled;

  /// Whether the group permits focus but suppresses selection changes.
  final bool readOnly;

  /// Marks the radio group and its options invalid for assistive technology.
  final bool invalid;

  /// Called by a descendant when the user proposes another identifier.
  final ValueChanged<Object?> onSelect;

  /// Optional keyboard coordinator for radio-style cards.
  final SeedSelectBoxFocusCoordinator? focusCoordinator;

  /// Returns the nearest group scope, or null outside a group.
  static SeedSelectBoxGroupScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SeedSelectBoxGroupScope>();

  /// Notifies descendants when layout, selection or interaction policy changes.
  @override
  bool updateShouldNotify(SeedSelectBoxGroupScope oldWidget) =>
      defaultLayout != oldWidget.defaultLayout ||
      isRadioGroup != oldWidget.isRadioGroup ||
      selectedValue != oldWidget.selectedValue ||
      enabled != oldWidget.enabled ||
      readOnly != oldWidget.readOnly ||
      invalid != oldWidget.invalid ||
      focusCoordinator != oldWidget.focusCoordinator;
}

/// Legacy radio focus policy for [SeedSelectBoxGroup].
@Deprecated('Use SeedSelectBoxGroup.radio for radio card keyboard navigation.')
class SeedSelectBoxFocusCoordinator {
  /// Creates a coordinator for one group. Call [dispose] when the group leaves.
  SeedSelectBoxFocusCoordinator();

  /// Non-focusable root used to determine widget traversal order.
  final FocusNode root = FocusNode(canRequestFocus: false);
  final _items =
      <FocusNode, ({Object value, bool enabled, VoidCallback select})>{};

  /// Currently selected identifier; influences the group's single Tab stop.
  Object? selectedValue;
  bool _scheduled = false;
  bool _disposed = false;

  List<FocusNode> _enabledInWidgetOrder() {
    final nodes = [
      for (final entry in _items.entries)
        if (entry.value.enabled && entry.key.context != null) entry.key,
    ];
    final rootContext = root.context;
    if (rootContext == null || nodes.length < 2) return nodes;

    // Keyed moves preserve both the card's focus node and its registration.
    // Visit current widget children, pruning branches without eligible cards.
    final paths = <BuildContext>{};
    final cardsByContext = <BuildContext, List<FocusNode>>{};
    for (final node in nodes) {
      final context = node.context!;
      (cardsByContext[context] ??= []).add(node);
      if (paths.add(context)) {
        context.visitAncestorElements(
          (ancestor) => ancestor != rootContext && paths.add(ancestor),
        );
      }
    }

    final ordered = <FocusNode>[];
    void visit(BuildContext context) {
      if (!paths.contains(context)) return;
      ordered.addAll(cardsByContext[context] ?? const []);
      context.visitChildElements(visit);
    }

    paths.add(rootContext);
    visit(rootContext);
    // Legacy callers can register cards outside the coordinator's root.
    return ordered.length == nodes.length ? ordered : nodes;
  }

  /// Registers a card's [node], its [value] and its activation callback.
  ///
  /// [enabled] excludes disabled entries from keyboard traversal, while
  /// [select] is invoked after arrow/Home/End navigation changes focus.
  void register(
    FocusNode node,
    Object value,
    bool enabled,
    VoidCallback select,
  ) {
    _items[node] = (value: value, enabled: enabled, select: select);
    syncTraversal();
  }

  /// Removes a card's focus node and recalculates the group's Tab stop.
  void unregister(FocusNode node) {
    _items.remove(node);
    syncTraversal();
  }

  /// Schedules a post-frame update of eligible [FocusNode.skipTraversal] flags.
  ///
  /// Only the selected enabled item (or first enabled item) participates in
  /// the Tab order. Arrow navigation can still move between registered items.
  void syncTraversal() {
    if (_scheduled || _disposed) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (_disposed) return;
      assert(() {
        final values = _items.values.map((item) => item.value).toList();
        assert(
          values.toSet().length == values.length,
          'Radio select boxes must have unique values within a group.',
        );
        return true;
      }());
      FocusNode? entry;
      for (final item in _items.entries) {
        if (item.value.enabled &&
            item.value.value == selectedValue &&
            item.key.context != null) {
          entry = item.key;
          break;
        }
      }
      entry ??= _enabledInWidgetOrder().firstOrNull;
      for (final node in _items.keys) {
        node.skipTraversal = node != entry;
      }
    });
  }

  /// Handles arrow, Home and End keys for the registered [node].
  ///
  /// Horizontal arrows respect text direction. Returns handled only when an
  /// eligible item is focused and a supported navigation key is pressed.
  KeyEventResult onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    switch (key) {
      case LogicalKeyboardKey.home ||
          LogicalKeyboardKey.end ||
          LogicalKeyboardKey.arrowDown ||
          LogicalKeyboardKey.arrowUp ||
          LogicalKeyboardKey.arrowLeft ||
          LogicalKeyboardKey.arrowRight:
        break;
      default:
        return KeyEventResult.ignored;
    }

    final nodes = _enabledInWidgetOrder();
    final current = nodes.indexWhere((item) => item.hasPrimaryFocus);
    if (current < 0) return KeyEventResult.ignored;

    final rtl =
        Directionality.of(node.context ?? nodes[current].context!) ==
        TextDirection.rtl;
    final forward = rtl
        ? LogicalKeyboardKey.arrowLeft
        : LogicalKeyboardKey.arrowRight;
    final target = switch (key) {
      LogicalKeyboardKey.home => nodes.first,
      LogicalKeyboardKey.end => nodes.last,
      LogicalKeyboardKey.arrowDown => nodes[(current + 1) % nodes.length],
      LogicalKeyboardKey.arrowUp => nodes[(current - 1) % nodes.length],
      _ => nodes[(current + (key == forward ? 1 : -1)) % nodes.length],
    };
    target.requestFocus();
    Scrollable.ensureVisible(target.context!);
    _items[target]!.select();
    return KeyEventResult.handled;
  }

  /// Clears registered entries and disposes the coordinator-owned [root].
  void dispose() {
    _disposed = true;
    _items.clear();
    root.dispose();
  }
}

/// Container that groups multiple [SeedSelectBox] items with official SEED Design spacing.
///
/// Features `gapX: 12px` and `gapY: 12px` (`componentDefault`).
/// When [controlled] is true or [value], [defaultValue], or [onValueChanged] is
/// provided, manages
/// mutually exclusive radio selection for child [SeedSelectBox] items that
/// specify a [SeedSelectBox.value].
class SeedSelectBoxGroup extends StatefulWidget {
  /// Cards or other widgets laid out by the group.
  final List<Widget> children;

  /// Layout axis, vertical by default.
  final Axis direction;

  /// Optional number of columns. With multiple columns, every row uses the
  /// height of the tallest card, including the last row.
  /// Changing the column count preserves the state of retained cards.
  final int? columns;

  /// Alignment of wrapped rows along their cross axis.
  final WrapCrossAlignment crossAxisAlignment;

  /// Parent-controlled radio selection when non-null.
  final Object? value;

  /// Initial radio selection when uncontrolled.
  final Object? defaultValue;

  /// Keeps [value], including null (no selection), under parent control.
  final bool controlled;

  final bool _explicitRadio;

  /// Deprecated spelling of [onValueChange].
  @Deprecated('Use onValueChange instead.')
  final ValueChanged<Object?>? onValueChanged;

  /// Reports proposed radio selection changes.
  ValueChanged<Object?>? get onValueChange => onValueChanged;

  /// Enables all descendant controls, true by default.
  final bool enabled;

  /// Allows navigation while preventing selection changes.
  final bool readOnly;

  /// Marks the radio group and its options invalid for assistive technology.
  final bool invalid;

  /// Accessible name of the radio group, like the official Root `label`
  /// when the visible label comes from a surrounding [SeedField].
  final String? semanticsLabel;

  /// Creates a group, arranging [children] along [direction].
  ///
  /// [columns] sets a wrapped grid count when present. A non-null [value],
  /// [defaultValue], [onValueChange] or explicit [controlled] enables radio
  /// selection for cards carrying identifiers. The default is an ungrouped
  /// selection layout. Use [controlled] to keep a null selection parent-owned.
  const SeedSelectBoxGroup({
    super.key,
    required this.children,
    this.direction = Axis.vertical,
    this.columns,
    this.crossAxisAlignment = WrapCrossAlignment.start,
    this.value,
    this.defaultValue,
    this.controlled = false,
    ValueChanged<Object?>? onValueChange,
    @Deprecated('Use onValueChange instead.')
    ValueChanged<Object?>? onValueChanged,
    this.enabled = true,
    this.readOnly = false,
    this.invalid = false,
    this.semanticsLabel,
  }) : onValueChanged = onValueChange ?? onValueChanged,
       _explicitRadio = false,
       assert(onValueChange == null || onValueChanged == null);

  /// Creates a radio group even when the initial selection and callback are null.
  ///
  /// Each descendant card must have a unique non-null value, and its selection
  /// is owned by the group. The default constructor retains layout-only mode.
  const SeedSelectBoxGroup.radio({
    super.key,
    required this.children,
    this.direction = Axis.vertical,
    this.columns,
    this.crossAxisAlignment = WrapCrossAlignment.start,
    this.value,
    this.defaultValue,
    this.controlled = false,
    ValueChanged<Object?>? onValueChange,
    @Deprecated('Use onValueChange instead.')
    ValueChanged<Object?>? onValueChanged,
    this.enabled = true,
    this.readOnly = false,
    this.invalid = false,
    this.semanticsLabel,
  }) : onValueChanged = onValueChange ?? onValueChanged,
       _explicitRadio = true,
       assert(onValueChange == null || onValueChanged == null);

  /// Creates state for group selection and keyboard focus coordination.
  @override
  State<SeedSelectBoxGroup> createState() => _SeedSelectBoxGroupState();
}

class _SeedSelectBoxGroupState extends State<SeedSelectBoxGroup> {
  late Object? _uncontrolledValue = widget.defaultValue;
  final _focusCoordinator = SeedSelectBoxFocusCoordinator();

  @override
  void dispose() {
    _focusCoordinator.dispose();
    super.dispose();
  }

  bool get _isRadioGroup =>
      widget._explicitRadio ||
      widget.controlled ||
      widget.value != null ||
      widget.defaultValue != null ||
      widget.onValueChanged != null;

  bool get _isControlled => widget.controlled || widget.value != null;
  Object? get _effectiveValue =>
      _isControlled ? widget.value : _uncontrolledValue;

  void _handleSelect(Object? next) {
    if (!widget.enabled || widget.readOnly) return;
    final prev = _effectiveValue;
    if (!_isControlled && _uncontrolledValue != next) {
      setState(() => _uncontrolledValue = next);
    }
    if (prev != next) {
      widget.onValueChanged?.call(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    _focusCoordinator.selectedValue = _effectiveValue;
    _focusCoordinator.syncTraversal();
    final columns = widget.columns;
    final defaultLayout = columns == null
        ? null
        : (columns == 1
              ? SeedSelectBoxLayout.horizontal
              : SeedSelectBoxLayout.vertical);

    Widget content;
    if (columns != null || widget.direction == Axis.vertical) {
      final columnCount = columns ?? 1;
      assert(columnCount > 0);
      // Keep card elements under one parent when the column count changes.
      content = EqualHeightGrid(
        columns: columnCount,
        gap: columns == null ? SeedSpacingY.componentDefault : SeedDimension.x3,
        useColumnLayout: columnCount == 1,
        children: widget.children,
      );
    } else {
      content = Wrap(
        direction: widget.direction,
        spacing: SeedDimension.x3,
        runSpacing: SeedSpacingY.componentDefault,
        crossAxisAlignment: widget.crossAxisAlignment,
        children: widget.children,
      );
    }

    Widget result = SeedSelectBoxGroupScope(
      defaultLayout: defaultLayout,
      isRadioGroup: _isRadioGroup,
      selectedValue: _effectiveValue,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      invalid: _isRadioGroup && widget.invalid,
      onSelect: _handleSelect,
      focusCoordinator: _isRadioGroup ? _focusCoordinator : null,
      child: content,
    );

    if (_isRadioGroup) {
      final enabled = widget.enabled && SeedControlScope.enabledOf(context);
      result = Semantics(
        container: true,
        role: SemanticsRole.radioGroup,
        enabled: enabled,
        hint: seedWebDisabledHint(context, enabled),
        validationResult: widget.invalid
            ? SemanticsValidationResult.invalid
            : SemanticsValidationResult.none,
        label: widget.semanticsLabel,
        child: FocusTraversalGroup(
          child: Focus(
            focusNode: _focusCoordinator.root,
            includeSemantics: false,
            onKeyEvent: _focusCoordinator.onKey,
            child: result,
          ),
        ),
      );
    }

    return result;
  }
}
