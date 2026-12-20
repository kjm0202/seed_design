import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Internal keyboard policy shared by tabs, segments and bottom navigation.
/// Only the selected choice is in the Tab order; arrows wrap and skip disabled
/// items. Moving focus proposes a selection that the parent may reject.
class SeedChoiceGroup extends StatefulWidget {
  /// Distinguishes equal values by their occurrence in display order.
  static List<Object> idsFor(Iterable<Object?> values) {
    final counts = <Object?, int>{};
    return [
      for (final value in values)
        (value, counts.update(value, (n) => n + 1, ifAbsent: () => 0)),
    ];
  }

  /// Index of the active choice; an invalid or disabled index moves the Tab stop to the first enabled choice.
  final int selectedIndex;

  /// Per-choice enable flags; list length determines the number of focus nodes.
  final List<bool> enabled;

  /// Receives the new enabled index selected by arrow/Home/End keyboard navigation.
  final ValueChanged<int> onSelected;

  /// False when the group scrolls its selection into view itself, so moving
  /// focus never scrolls an enclosing page.
  final bool revealOnMove;

  /// Builds the group with one managed [FocusNode] for each entry in [enabled].
  final Widget Function(BuildContext, List<FocusNode>) builder;

  /// Direction of arrow-key navigation: horizontal, vertical, or null for both.
  final Axis? axis;

  /// Stable identities for choices that can move; defaults to index identity.
  final List<Object>? itemIds;

  /// Keeps cross-axis arrows out of Flutter's directional focus traversal.
  final bool keepCrossAxisFocus;

  /// Receives the index that keyboard navigation just focused, before
  /// [onSelected] proposes it. A controlled parent may reject the proposal.
  final ValueChanged<int>? onFocusMoved;

  /// Creates a roving-keyboard-focus selection group.
  ///
  /// [selectedIndex] selects the Tab stop, [enabled] specifies each item enabled state, and [onSelected]
  /// receives the chosen index. [builder] receives owned [FocusNode]s; [axis] limits arrow navigation
  /// (null accepts both axes). [revealOnMove] defaults to true.
  const SeedChoiceGroup({
    super.key,
    required this.selectedIndex,
    required this.enabled,
    required this.onSelected,
    this.revealOnMove = true,
    required this.builder,
    this.axis,
    this.itemIds,
    this.keepCrossAxisFocus = false,
    this.onFocusMoved,
  });

  /// Creates the state that owns focus nodes and handles roving keyboard selection.
  @override
  State<SeedChoiceGroup> createState() => _SeedChoiceGroupState();
}

class _SeedChoiceGroupState extends State<SeedChoiceGroup> {
  Map<Object, FocusNode> _nodesById = {};
  List<FocusNode> _nodes = [];

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final current = _nodes.indexWhere((node) => node.hasPrimaryFocus);
    if (current < 0) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final allowHorizontal =
        widget.axis == null || widget.axis == Axis.horizontal;
    final allowVertical = widget.axis == null || widget.axis == Axis.vertical;
    final forward =
        (allowVertical && key == LogicalKeyboardKey.arrowDown) ||
        (allowHorizontal &&
            key ==
                (rtl
                    ? LogicalKeyboardKey.arrowLeft
                    : LogicalKeyboardKey.arrowRight));
    final backward =
        (allowVertical && key == LogicalKeyboardKey.arrowUp) ||
        (allowHorizontal &&
            key ==
                (rtl
                    ? LogicalKeyboardKey.arrowRight
                    : LogicalKeyboardKey.arrowLeft));
    if (!forward &&
        !backward &&
        key != LogicalKeyboardKey.home &&
        key != LogicalKeyboardKey.end) {
      if (widget.keepCrossAxisFocus &&
          ((!allowVertical &&
                  (key == LogicalKeyboardKey.arrowUp ||
                      key == LogicalKeyboardKey.arrowDown)) ||
              (!allowHorizontal &&
                  (key == LogicalKeyboardKey.arrowLeft ||
                      key == LogicalKeyboardKey.arrowRight)))) {
        return KeyEventResult.skipRemainingHandlers;
      }
      return KeyEventResult.ignored;
    }
    var next = key == LogicalKeyboardKey.home
        ? -1
        : key == LogicalKeyboardKey.end
        ? 0
        : current;
    final direction = key == LogicalKeyboardKey.end || backward ? -1 : 1;
    for (var i = 0; i < _nodes.length; i++) {
      next = (next + direction) % _nodes.length;
      if (widget.enabled[next]) {
        _nodes[next].requestFocus();
        if (widget.revealOnMove) {
          // Reveal only the clipped portion, including SeedPressable's
          // 2px focus ring and its 2px gap.
          final target = _nodes[next].context?.findRenderObject();
          target?.showOnScreen(rect: target.paintBounds.inflate(4));
        }
        widget.onFocusMoved?.call(next);
        widget.onSelected(next);
        break;
      }
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final focused = FocusManager.instance.primaryFocus;
    final hadFocus = _nodes.contains(focused);
    final ids =
        widget.itemIds ?? List<int>.generate(widget.enabled.length, (i) => i);
    final nextNodes = <Object, FocusNode>{
      for (final id in ids) id: _nodesById.remove(id) ?? FocusNode(),
    };
    for (final retired in _nodesById.values) {
      WidgetsBinding.instance.addPostFrameCallback((_) => retired.dispose());
    }
    _nodesById = nextNodes;
    _nodes = nextNodes.values.toList();
    final entry =
        widget.selectedIndex >= 0 &&
            widget.selectedIndex < _nodes.length &&
            widget.enabled[widget.selectedIndex]
        ? widget.selectedIndex
        : widget.enabled.indexOf(true);
    for (var i = 0; i < _nodes.length; i++) {
      _nodes[i].skipTraversal = i != entry;
    }
    // Only recover a lost choice. A controlled parent may keep a different
    // selection while the user continues navigating with the keyboard.
    if (focused != null && hadFocus && entry >= 0) {
      final index = _nodes.indexOf(focused);
      if (index < 0 || !widget.enabled[index]) {
        final target = _nodes[entry];
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_nodes.contains(target) || target.skipTraversal) {
            return;
          }
          final current = FocusManager.instance.primaryFocus;
          if (current == null || current == focused) {
            target.requestFocus();
          }
        });
      }
    }
    return FocusTraversalGroup(
      child: Focus(
        canRequestFocus: false,
        onKeyEvent: _onKey,
        child: widget.builder(context, _nodes),
      ),
    );
  }
}
