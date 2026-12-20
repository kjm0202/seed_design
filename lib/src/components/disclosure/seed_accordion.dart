import 'dart:ui' show PointerDeviceKind;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart' show RendererBinding;

import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/feedback/seed_item_highlight.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../theme/seed_theme.dart';
import '../layout/seed_divider.dart';

/// Variant of [SeedAccordionItem].
enum SeedAccordionVariant {
  /// Flush rows with optional dividers.
  inline,

  /// Rounded bordered cards with spacing.
  separated,
}

/// Size of [SeedAccordionItem].
enum SeedAccordionSize {
  /// Compact header and 20 px chevron.
  medium,

  /// Spacious header and 24 px chevron.
  large,

  /// Resolves to medium below a 768 px viewport, large otherwise.
  responsive;

  /// Chevron icon size (20 px for medium, 24 px otherwise).
  double get iconSize => this == SeedAccordionSize.medium ? 20.0 : 24.0;

  /// Header insets (16 px or 20 px vertical, 16 px horizontal).
  EdgeInsets get padding => this == SeedAccordionSize.medium
      ? const EdgeInsets.symmetric(
          horizontal: SeedDimension.x4,
          vertical: SeedDimension.x4,
        )
      : const EdgeInsets.symmetric(
          horizontal: SeedDimension.x4,
          vertical: SeedDimension.x5,
        );
}

/// Internal focus policy for a collapsed Accordion content subtree. Hidden
/// controls remain excluded from pointer, semantics and sequential traversal,
/// but an already-open floating overlay can return focus to its trigger.
class SeedAccordionContentFocusScope extends InheritedWidget {
  /// Marks a collapsed Accordion subtree for overlay focus-return policy.
  const SeedAccordionContentFocusScope({
    super.key,
    required this.hidden,
    required super.child,
  });

  /// Whether the associated content subtree is currently fully hidden.
  final bool hidden;

  /// Returns the nearest Accordion content focus policy, or null outside one.
  static SeedAccordionContentFocusScope? maybeOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<SeedAccordionContentFocusScope>();

  @override
  bool updateShouldNotify(SeedAccordionContentFocusScope oldWidget) =>
      oldWidget.hidden != hidden;
}

/// Expansion and trigger state available to the item's header and content.
class SeedAccordionItemScope extends InheritedWidget {
  const SeedAccordionItemScope._({
    required this.open,
    required this.disabled,
    required this.toggle,
    required this._requestOpen,
    required super.child,
  });

  final ValueChanged<bool> _requestOpen;

  /// Whether the panel is expanded.
  final bool open;

  /// Whether activation is blocked.
  final bool disabled;

  /// Requests the opposite state using the same policy as the trigger.
  final VoidCallback toggle;

  /// Requests a change only if [value] differs from the current expansion.
  /// Controlled items use the parent value until it is updated.
  void setOpen(bool value) => _requestOpen(value);

  /// Nearest item state, or null outside an accordion item.
  static SeedAccordionItemScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SeedAccordionItemScope>();

  @override
  bool updateShouldNotify(SeedAccordionItemScope oldWidget) =>
      oldWidget.open != open || oldWidget.disabled != disabled;
}

/// Accordion item component of SEED Design System.
///
/// Features animated chevron rotation, trigger header with prefix/title/description,
/// and smooth content expand/collapse.
class SeedAccordionItem extends StatefulWidget {
  /// Required header text.
  final String title;

  /// Optional smaller text beneath [title].
  final String? description;

  /// Optional leading header widget.
  final Widget? prefix;

  /// Optional widget shown in place of the [title] text, as with React's
  /// `Accordion.Title` children. It inherits the title text style. [title]
  /// stays the accessible name of the panel, so keep it meaningful.
  final Widget? titleWidget;

  /// Optional widget shown in place of the [description] text. It inherits
  /// the description text style.
  final Widget? descriptionWidget;

  /// Optional trailing icon replacing the default chevron, as with React's
  /// `Accordion.SuffixIcon`. It rotates half a turn while expanded and
  /// inherits the chevron's size and color through [IconTheme].
  final Widget? suffixIcon;

  /// Panel body, shown or hidden by the expansion state.
  final Widget content;

  /// Initial expansion for standalone/uncontrolled use (default false).
  final bool initiallyExpanded;

  /// Receives the proposed expansion state after activating the header.
  final ValueChanged<bool>? onExpansionChanged;

  /// Row or card presentation, default [SeedAccordionVariant.inline].
  final SeedAccordionVariant variant;

  /// Header dimensions, default [SeedAccordionSize.medium].
  final SeedAccordionSize size;

  /// Whether users can expand/collapse this row (default true).
  final bool enabled;

  /// Optional identifier when used in [SeedAccordion]; index used if null.
  final String? value;

  /// Controlled expansion; null uses internally managed [initiallyExpanded].
  final bool? expanded;

  /// Optional externally owned header focus node.
  final FocusNode? focusNode;

  /// Displays a divider in inline mode when true (default true).
  final bool showDivider;

  /// Semantic header level, restricted to 1 through 6 (default 3).
  final int headingLevel;

  /// Creates one animated, keyboard-accessible Accordion row.
  ///
  /// [expanded] overrides internal expansion when non-null, so the parent
  /// must update it after [onExpansionChanged]. When uncontrolled, expansion
  /// starts at [initiallyExpanded] and toggles on activation.
  const SeedAccordionItem({
    super.key,
    required this.title,
    this.description,
    this.prefix,
    this.titleWidget,
    this.descriptionWidget,
    this.suffixIcon,
    required this.content,
    this.initiallyExpanded = false,
    this.onExpansionChanged,
    this.variant = SeedAccordionVariant.inline,
    this.size = SeedAccordionSize.medium,
    this.enabled = true,
    this.value,
    this.expanded,
    this.focusNode,
    this.showDivider = true,
    this.headingLevel = 3,
  }) : assert(headingLevel >= 1 && headingLevel <= 6);

  @override
  State<SeedAccordionItem> createState() => _SeedAccordionItemState();
}

class _SeedAccordionItemState extends State<SeedAccordionItem>
    with SingleTickerProviderStateMixin {
  late bool _isExpanded;
  late final AnimationController _controller;
  late final Animation<double> _iconTurns;
  late final CurvedAnimation _heightFactor;
  final GlobalKey _contentKey = GlobalKey();
  PointerDeviceKind? _highlightPointer;
  bool _bodyHasFocus = false;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.expanded ?? widget.initiallyExpanded;
    _controller = AnimationController(
      duration: SeedDuration.d6,
      vsync: this,
      value: _isExpanded ? 1.0 : 0.0,
    );
    _heightFactor = CurvedAnimation(
      parent: _controller,
      curve: SeedCurves.easing,
      reverseCurve: SeedCurves.easing.flipped,
    );
    _iconTurns = _heightFactor.drive(Tween<double>(begin: 0, end: 0.5));
    _controller.addStatusListener(_releaseHiddenFocus);
  }

  // React's collapsible applies `hidden` once the exit finishes, and browsers
  // drop focus from hidden elements. Excluding traversal alone would leave an
  // already focused control in the body able to receive Enter or Space.
  // Overlay portals render outside this subtree, so an open menu keeps focus.
  void _releaseHiddenFocus(AnimationStatus status) {
    if (status != AnimationStatus.dismissed || _isExpanded) return;
    if (_focusInsideBody()) FocusManager.instance.primaryFocus?.unfocus();
  }

  bool _focusInsideBody() {
    final focus = FocusManager.instance.primaryFocus;
    final content = _contentKey.currentContext?.findRenderObject();
    for (
      RenderObject? node = focus?.context?.findRenderObject();
      node != null;
      node = node.parent
    ) {
      if (identical(node, content)) return true;
    }
    return false;
  }

  // A portal may return focus after dismissal. Its trigger remains a valid
  // return target, but must not reopen an invisible menu. Check render ancestry
  // so keyboard events still reach a visible portal in the same focus subtree.
  void _onBodyFocus(bool focused) {
    if (_bodyHasFocus == focused) return;
    _bodyHasFocus = focused;
    if (focused) {
      FocusManager.instance.addEarlyKeyEventHandler(_guardHiddenActivation);
    } else {
      FocusManager.instance.removeEarlyKeyEventHandler(_guardHiddenActivation);
    }
  }

  KeyEventResult _guardHiddenActivation(KeyEvent event) {
    if (!mounted ||
        _isExpanded ||
        !_controller.isDismissed ||
        event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }
    const activationKeys = [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.gameButtonA,
      LogicalKeyboardKey.select,
    ];
    return activationKeys.contains(event.logicalKey) && _focusInsideBody()
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  @override
  void didUpdateWidget(SeedAccordionItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded != null && widget.expanded != _isExpanded) {
      _isExpanded = widget.expanded!;
      _isExpanded ? _controller.forward() : _controller.reverse();
    }
  }

  @override
  void dispose() {
    _onBodyFocus(false);
    _heightFactor.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _setOpen(bool value) {
    if (!mounted || !widget.enabled) return;
    // A group can already have pending changes before this row rebuilds.
    // A standalone item nested in a panel does not own a group header node.
    final group = context.getInheritedWidgetOfExactType<SeedAccordionScope>();
    final id = widget.value;
    if (group != null &&
        id != null &&
        widget.focusNode != null &&
        group._targets[id] == widget.focusNode) {
      group._state._changeItem(id, requested: value);
    } else if (value != _isExpanded) {
      _handleTap();
    }
  }

  void _handleTap() {
    if (!mounted || !widget.enabled) return;
    if (widget.expanded != null) {
      widget.onExpansionChanged?.call(!_isExpanded);
      return;
    }
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
    widget.onExpansionChanged?.call(_isExpanded);
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size == SeedAccordionSize.responsive
        ? (MediaQuery.sizeOf(context).width < 768
              ? SeedAccordionSize.medium
              : SeedAccordionSize.large)
        : widget.size;
    final colors = context.seedColor;
    final typography = context.seedTypography;

    final TextStyle titleStyle =
        (size == SeedAccordionSize.medium
                ? typography.t5Medium
                : typography.t7Medium)
            .copyWith(
              color: widget.enabled ? colors.fg.neutral : colors.fg.disabled,
            );

    final TextStyle descStyle =
        (size == SeedAccordionSize.medium
                ? typography.t3Medium
                : typography.t5Medium)
            .copyWith(
              color: widget.enabled
                  ? colors.fg.neutralSubtle
                  : colors.fg.disabled,
            );

    final header = Semantics(
      container: true,
      explicitChildNodes: true,
      header: true,
      headingLevel: widget.headingLevel,
      child: SeedPressable(
        focusNode: widget.focusNode,
        enabled: widget.enabled,
        expanded: _isExpanded,
        enableScale: false,
        // The panel's clip would cut an outside ring.
        focusRingInside: true,
        onTap: _handleTap,
        builder: (context, _) {
          final interaction = SeedInteractionState.maybeOf(context);
          // The official surface uses `:--engaged`, which includes hover.
          final mouse = RendererBinding.instance.mouseTracker.mouseIsConnected;
          final isPressed =
              interaction != null &&
              (interaction.hovered ||
                  (interaction.pressed && (!mouse || seedLastInputWasPointer)));
          final insetPressed =
              isPressed && widget.variant == SeedAccordionVariant.inline;
          // The official `::before` insets alone; the trigger content stays put.
          return Stack(
            children: [
              Positioned.fill(
                child: AnimatedContainer(
                  duration: seedItemHighlightDuration(
                    context,
                    pointerKind: interaction?.hovered == true
                        ? PointerDeviceKind.mouse
                        : _highlightPointer,
                    changesShape: widget.variant == SeedAccordionVariant.inline,
                  ),
                  curve: SeedCurves.easing,
                  margin: EdgeInsets.symmetric(
                    horizontal: insetPressed ? SeedDimension.x1_5 : 0,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      insetPressed ? SeedDimension.x2_5 : 0,
                    ),
                    color: isPressed
                        ? colors.bg.transparentPressed
                        : colors.bg.transparentPressed.withValues(alpha: 0),
                  ),
                ),
              ),
              Padding(
                padding: size.padding,
                child: SeedContentScale(
                  child: Row(
                    children: [
                      if (widget.prefix != null) ...[
                        IconTheme.merge(
                          data: IconThemeData(
                            size: 22,
                            color: widget.enabled
                                ? colors.fg.neutral
                                : colors.fg.disabled,
                          ),
                          child: widget.prefix!,
                        ),
                        const SizedBox(width: SeedDimension.x3),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.titleWidget != null)
                              DefaultTextStyle.merge(
                                style: titleStyle,
                                child: widget.titleWidget!,
                              )
                            else
                              Text(widget.title, style: titleStyle),
                            if (widget.descriptionWidget != null) ...[
                              const SizedBox(height: SeedDimension.x0_5),
                              DefaultTextStyle.merge(
                                style: descStyle,
                                child: widget.descriptionWidget!,
                              ),
                            ] else if (widget.description?.isNotEmpty ==
                                true) ...[
                              const SizedBox(height: SeedDimension.x0_5),
                              Text(widget.description!, style: descStyle),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: SeedDimension.x3),
                      RotationTransition(
                        turns: _iconTurns,
                        child: IconTheme.merge(
                          data: IconThemeData(
                            size: size.iconSize,
                            color: widget.enabled
                                ? colors.fg.neutralSubtle
                                : colors.fg.disabled,
                          ),
                          child:
                              widget.suffixIcon ??
                              const Icon(Icons.keyboard_arrow_down_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    // Keep the local pointer kind for both halves of the press animation.
    // SeedPressable rebuilds the surface on press, release and hover changes.
    final trigger = MouseRegion(
      onEnter: (event) => _highlightPointer = event.kind,
      child: Listener(
        onPointerDown: (event) => _highlightPointer = event.kind,
        child: header,
      ),
    );

    final contentBody = ClipRect(
      child: AnimatedBuilder(
        animation: _controller.view,
        builder: (context, child) {
          final hidden = _controller.isDismissed && !_isExpanded;
          // A floating Menu/Popover portal can remain open when a controlled
          // Accordion is externally collapsed. Keep its trigger eligible for
          // programmatic focus return, while excluding the entire hidden body
          // from sequential Tab traversal. Pointer and accessibility exclusion
          // below remain independently enforced.
          return SeedAccordionContentFocusScope(
            hidden: hidden,
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              includeSemantics: false,
              descendantsAreTraversable: !hidden,
              onFocusChange: _onBodyFocus,
              child: ExcludeSemantics(
                excluding: !_isExpanded,
                child: IgnorePointer(
                  ignoring: hidden,
                  child: Opacity(
                    opacity: _heightFactor.value,
                    child: Align(
                      alignment: AlignmentDirectional.topStart,
                      heightFactor: _heightFactor.value,
                      child: TickerMode(enabled: !hidden, child: child!),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          label: widget.title,
          child: SizedBox(
            key: _contentKey,
            width: double.infinity,
            child: AnimatedSize(
              alignment: AlignmentDirectional.topStart,
              curve: SeedCurves.easing,
              duration: _isExpanded && !MediaQuery.disableAnimationsOf(context)
                  ? SeedDuration.d6
                  : Duration.zero,
              child: widget.content,
            ),
          ),
        ),
      ),
    );

    Widget scoped(Widget child) => SeedAccordionItemScope._(
      open: _isExpanded,
      disabled: !widget.enabled,
      toggle: _handleTap,
      requestOpen: _setOpen,
      child: child,
    );

    if (widget.variant == SeedAccordionVariant.separated) {
      return scoped(
        Container(
          decoration: const BoxDecoration(borderRadius: SeedBorderRadius.r3),
          // Paint the stroke above the content without changing its insets.
          foregroundDecoration: BoxDecoration(
            borderRadius: SeedBorderRadius.r3,
            border: Border.all(color: colors.stroke.neutralWeak, width: 1.0),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [trigger, contentBody],
          ),
        ),
      );
    }

    return scoped(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          trigger,
          contentBody,
          if (widget.showDivider)
            SeedDivider(
              color: colors.stroke.neutralSubtle,
              indent: SeedDimension.x3,
              endIndent: SeedDimension.x3,
            ),
        ],
      ),
    );
  }
}

/// Group state and keyboard navigation shared by accordion descendants.
class SeedAccordionScope extends InheritedWidget {
  SeedAccordionScope._({
    required Set<String> values,
    required this.toggle,
    required this.disabled,
    required this.multiple,
    required this._state,
    required super.child,
  }) : values = Set.unmodifiable(values);

  /// Expanded item identifiers in display state.
  final Set<String> values;

  /// Whether the entire group is disabled.
  final bool disabled;

  /// Whether more than one panel may be open.
  final bool multiple;

  /// Requests activation of an enabled item by its identifier.
  final ValueChanged<String> toggle;

  final _SeedAccordionState _state;
  Map<String, FocusNode> get _targets => _state._targets;

  /// Whether the specified item is open.
  bool isOpen(String value) => values.contains(value);

  /// Nearest group state, or null outside a group.
  static SeedAccordionScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SeedAccordionScope>();

  static void _focus(FocusNode target) {
    if (!target.canRequestFocus) return;
    target.requestFocus();
    target.context?.findRenderObject()?.showOnScreen();
  }

  void _relative(String value, int delta) {
    final ids = _targets.keys.toList();
    final index = ids.indexOf(value);
    if (index >= 0) _focus(_targets[ids[(index + delta) % ids.length]]!);
  }

  /// Focuses the next enabled header, wrapping at the end.
  void focusNext(String value) => _relative(value, 1);

  /// Focuses the previous enabled header, wrapping at the start.
  void focusPrev(String value) => _relative(value, -1);

  /// Focuses the first enabled header.
  void focusFirst() {
    if (_targets.isNotEmpty) _focus(_targets.values.first);
  }

  /// Focuses the last enabled header.
  void focusLast() {
    if (_targets.isNotEmpty) _focus(_targets.values.last);
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final current = _targets.entries
        .where((entry) => entry.value.hasFocus)
        .firstOrNull
        ?.key;
    if (current == null) return KeyEventResult.ignored;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.home:
        focusFirst();
      case LogicalKeyboardKey.end:
        focusLast();
      case LogicalKeyboardKey.arrowDown:
        focusNext(current);
      case LogicalKeyboardKey.arrowUp:
        focusPrev(current);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  bool updateShouldNotify(SeedAccordionScope oldWidget) => true;
}

/// Controlled or uncontrolled single/multiple accordion group.
class SeedAccordion extends StatefulWidget {
  /// Creates a single- or multi-expansion Accordion group.
  ///
  /// [values] controls the open item identifiers when non-null. Otherwise
  /// internal state starts from [defaultValues]. [onValuesChange] receives an
  /// unmodifiable set of proposed IDs. [onValuesChanged] is the deprecated
  /// callback alias and cannot be specified alongside [onValuesChange].
  const SeedAccordion({
    super.key,
    required this.items,
    this.values,
    this.defaultValues = const {},
    ValueChanged<Set<String>>? onValuesChange,
    @Deprecated('Use onValuesChange instead.')
    ValueChanged<Set<String>>? onValuesChanged,
    this.multiple = false,
    this.collapsible = true,
    this.enabled = true,
    this.variant = SeedAccordionVariant.inline,
    this.size = SeedAccordionSize.medium,
  }) : onValuesChanged = onValuesChange ?? onValuesChanged,
       assert(onValuesChange == null || onValuesChanged == null);

  /// Ordered rows. Supply unique [SeedAccordionItem.value] identifiers to
  /// preserve item state across reordering.
  final List<SeedAccordionItem> items;

  /// Parent-controlled IDs of expanded items, or null for internal state.
  final Set<String>? values;

  /// Initial expanded IDs in uncontrolled mode (empty by default).
  final Set<String> defaultValues;

  /// Legacy alias of [onValuesChange].
  @Deprecated('Use onValuesChange instead.')
  final ValueChanged<Set<String>>? onValuesChanged;

  /// Reports the proposed expanded IDs as an unmodifiable set.
  ValueChanged<Set<String>>? get onValuesChange => onValuesChanged;

  /// Allows several items open at once when true (default false).
  final bool multiple;

  /// Allows all items to be closed when true (default true).
  final bool collapsible;

  /// Global interaction flag; combines with each item's [SeedAccordionItem.enabled].
  final bool enabled;

  /// Group-wide row or separated-card presentation.
  final SeedAccordionVariant variant;

  /// Group-wide dimension preset; responsive resolves at 768 px.
  final SeedAccordionSize size;
  @override
  State<SeedAccordion> createState() => _SeedAccordionState();
}

class _SeedAccordionState extends State<SeedAccordion> {
  late Set<String> _values;
  final Map<String, FocusNode> _nodes = {};
  Map<String, FocusNode> _targets = const {};
  Map<String, SeedAccordionItem> _items = const {};

  @override
  void initState() {
    super.initState();
    _values = Set.of(widget.defaultValues);
  }

  @override
  void didUpdateWidget(SeedAccordion oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ownedIds = {
      for (final (index, item) in widget.items.indexed)
        if (item.focusNode == null) item.value ?? '$index',
    };
    final removed = _nodes.keys.where((id) => !ownedIds.contains(id)).toList();
    for (final id in removed) {
      final node = _nodes.remove(id)!;
      WidgetsBinding.instance.addPostFrameCallback((_) => node.dispose());
    }
  }

  @override
  void dispose() {
    _targets = const {};
    _items = const {};
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _changeItem(String id, {bool? requested}) {
    if (!mounted || !widget.enabled) return;
    final item = _items[id];
    if (item == null || !item.enabled) return;
    final values = widget.values ?? _values;
    final open = widget.multiple
        ? values.contains(id)
        : values.firstOrNull == id;
    if (requested == open) return;
    final expanded = requested ?? !open;
    final next = widget.multiple ? Set<String>.of(values) : <String>{};
    if (expanded) {
      next.add(id);
    } else {
      next.remove(id);
    }
    if (!widget.collapsible && next.isEmpty) return;
    if (widget.values == null) setState(() => _values = next);
    widget.onValuesChanged?.call(Set.unmodifiable(next));
    item.onExpansionChanged?.call(expanded);
  }

  @override
  Widget build(BuildContext context) {
    final rawValues = widget.values ?? _values;
    final values = widget.multiple ? rawValues : rawValues.take(1).toSet();
    final size = widget.size == SeedAccordionSize.responsive
        ? (MediaQuery.sizeOf(context).width < 768
              ? SeedAccordionSize.medium
              : SeedAccordionSize.large)
        : widget.size;
    final ids = [
      for (var i = 0; i < widget.items.length; i++)
        widget.items[i].value ?? '$i',
    ];
    // Retained scope callbacks must resolve the current row after reordering.
    _items = {for (var i = 0; i < ids.length; i++) ids[i]: widget.items[i]};
    assert(_items.length == ids.length, 'Accordion values must be unique');
    final nodes = [
      for (final (index, item) in widget.items.indexed)
        item.focusNode ?? _nodes.putIfAbsent(ids[index], FocusNode.new),
    ];
    _targets = {
      for (var i = 0; i < ids.length; i++)
        if (widget.enabled && widget.items[i].enabled) ids[i]: nodes[i],
    };
    final rows = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < widget.items.length; i++) ...[
          if (widget.variant == SeedAccordionVariant.separated && i > 0)
            SizedBox(
              height: size == SeedAccordionSize.medium
                  ? SeedDimension.x3
                  : SeedDimension.x4,
            ),
          SeedAccordionItem(
            key: ValueKey(ids[i]),
            value: ids[i],
            title: widget.items[i].title,
            description: widget.items[i].description,
            prefix: widget.items[i].prefix,
            titleWidget: widget.items[i].titleWidget,
            descriptionWidget: widget.items[i].descriptionWidget,
            suffixIcon: widget.items[i].suffixIcon,
            headingLevel: widget.items[i].headingLevel,
            content: widget.items[i].content,
            variant: widget.variant,
            size: size,
            enabled: widget.enabled && widget.items[i].enabled,
            showDivider:
                widget.items[i].showDivider &&
                (widget.variant != SeedAccordionVariant.inline ||
                    i < widget.items.length - 1),
            expanded: values.contains(ids[i]),
            focusNode: nodes[i],
            onExpansionChanged: (_) => _changeItem(ids[i]),
          ),
        ],
      ],
    );
    return SeedAccordionScope._(
      values: values,
      disabled: !widget.enabled,
      multiple: widget.multiple,
      state: this,
      toggle: _changeItem,
      child: Builder(
        builder: (context) {
          final scope = SeedAccordionScope.maybeOf(context)!;
          return Focus(
            canRequestFocus: false,
            onKeyEvent: scope._handleKey,
            child: rows,
          );
        },
      ),
    );
  }
}
