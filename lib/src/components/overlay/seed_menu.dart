import 'dart:async';

import 'dart:ui' show SemanticsRole;

import 'package:flutter/rendering.dart' show RenderAbstractViewport, RenderBox;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'seed_anchored_overlay.dart';

import '../../foundations/colors/seed_color_scheme.dart';
import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/feedback/seed_item_highlight.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../foundations/typography/seed_typography.dart';
import '../../theme/seed_theme.dart';
import '../badge/seed_badge.dart';
import '../layout/seed_divider.dart';

/// Menu sizing policy: `small` is 200px, `medium` is 240px, and `responsive`
/// selects small at viewport widths of at least 1280px and medium otherwise.
enum SeedMenuSize {
  /// Compact 200px menu.
  small,

  /// Standard 240px menu.
  medium,

  /// Choose small at viewport width 1280px or more, medium otherwise.
  responsive,
}

/// An individual action or selectable item in [SeedMenu].
///
/// This immutable Flutter data object corresponds to a React Menu.Item and
/// its optional label, supporting content, and action. Disabled items are
/// omitted from keyboard traversal and cannot invoke [onTap].
class SeedMenuItemData {
  /// Creates a menu item with a required [label] and optional action.
  ///
  /// [typeaheadLabel] overrides the text matched by incremental typing;
  /// [enabled] is true and [isDestructive] is false by default.
  const SeedMenuItemData({
    required this.label,
    this.description,
    this.typeaheadLabel,
    this.linkUrl,
    this.prefixIcon,
    this.suffixIcon,
    this.badge,
    this.onTap,
    this.isDestructive = false,
    this.enabled = true,
  });

  /// Visible primary label, also used for typeahead by default.
  final String label;

  /// Optional secondary line of explanatory text.
  final String? description;

  /// Search text for keyboard navigation; defaults to [label] followed by [description].
  final String? typeaheadLabel;

  /// Link destination exposed by [SeedMenu] for assistive technologies.
  /// The application handles navigation in [onTap].
  final Uri? linkUrl;

  /// Optional widget before the item label.
  final Widget? prefixIcon;

  /// Optional widget following the label.
  final Widget? suffixIcon;

  /// Optional trailing badge text.
  final String? badge;

  /// Invoked when the enabled item is activated.
  final VoidCallback? onTap;

  /// Whether the label/action uses critical styling.
  final bool isDestructive;

  /// Whether selection and keyboard focus are allowed; true by default.
  final bool enabled;
}

/// A group of items in [SeedMenu].
class SeedMenuGroupData {
  /// Creates an item group with an optional section [label].
  const SeedMenuGroupData({this.label, required this.items});

  /// Optional section heading above [items].
  final String? label;

  /// Ordered menu entries within this group.
  final List<SeedMenuItemData> items;
}

/// A SEED Design Menu component providing a list of actions or options.
///
/// Keyboard behavior follows React's menu navigation: Arrow Up/Down move
/// among enabled entries, Home/End jump to first/last, and typing searches
/// [SeedMenuItemData.typeaheadLabel] (or its label and description). Opening with Arrow Up
/// focuses the last enabled item. Arrow Down and other keyboard opening
/// focus the first enabled item. Pointer opening initially focuses the root.
/// Place this surface inside [SeedAnchoredOverlay] for outside/Escape handling.
class SeedMenu extends StatefulWidget {
  /// Creates a grouped menu whose [groups] provide its actions.
  ///
  /// [size] defaults to medium; [width] overrides the calculated width.
  /// [maxHeight] defaults to 480px and [closeOnSelect] defaults to true.
  const SeedMenu({
    super.key,
    required this.groups,
    this.semanticsLabel,
    this.width,
    this.size = SeedMenuSize.medium,
    this.closeOnSelect = true,
    this.maxHeight = 480,
  });

  /// Preferred menu width policy.
  final SeedMenuSize size;

  /// Whether item selection requests dismissal of its nearest overlay.
  final bool closeOnSelect;

  /// Maximum menu height before content scrolls, 480px by default.
  final double maxHeight;

  /// Accessible name for this menu, corresponding to the trigger's label
  /// (the React MenuContent aria-labelledby/aria-label contract).
  final String? semanticsLabel;

  /// The groups of items in the menu. When there are no items, the menu can
  /// still open and be dismissed. The surface retains [semanticsLabel] and
  /// omits the menu role.
  ///
  /// Reuse a [SeedMenuItemData] instance when moving an item to retain its
  /// keyboard focus.
  final List<SeedMenuGroupData> groups;

  /// Width of the menu container.
  final double? width;

  @override
  State<SeedMenu> createState() => _SeedMenuState();
}

typedef _MenuItemIdentity = (ObjectKey, int);
typedef _MenuRowPosition = ({int index, int group});

class _SeedMenuState extends State<SeedMenu> {
  var _items = <SeedMenuItemData>[];
  var _itemKeys = <UniqueKey>[];
  var _itemKeysByIdentity = <_MenuItemIdentity, UniqueKey>{};
  var _itemPositions = <UniqueKey, _MenuRowPosition>{};
  final _groupStarts = <int>[];
  final _enabled = <int>[];
  final _enabledPositions = <int, int>{};
  final _mountedRows = <UniqueKey, _SeedMenuItemFocus>{};
  final _scroll = ScrollController();
  final FocusNode _rootFocus = FocusNode(debugLabel: 'SeedMenu');
  FocusNode? _returnSurface;
  String _search = '';
  Timer? _searchReset;
  int? _pendingFocus;
  bool _seekScheduled = false;
  SeedMenuSize get size => widget.size == SeedMenuSize.responsive
      ? (MediaQuery.sizeOf(context).width >= 1280
            ? SeedMenuSize.small
            : SeedMenuSize.medium)
      : widget.size;

  bool _wasOpen = false;

  @override
  void initState() {
    super.initState();
    _indexItems();
  }

  @override
  void didUpdateWidget(covariant SeedMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    final pending = _pendingFocus;
    final active = pending == null ? _focusedRow?.itemKey : _itemKeys[pending];
    final previous = _itemPositions[active];
    // Consumers can update a group by mutating and resupplying the same list.
    _indexItems();
    if (active == null) return;
    final current = _itemPositions[active];
    if (current == null || !_items[current.index].enabled) {
      _pendingFocus = null;
      _rootFocus.requestFocus();
    } else if (pending != null) {
      _pendingFocus = current.index;
    } else if (previous?.group != current.group) {
      // A row in another sliver gets a new element and focus node.
      _pendingFocus = current.index;
      _rootFocus.requestFocus();
      _scheduleSeek(tryEdge: true);
    }
  }

  void _indexItems() {
    final items = <SeedMenuItemData>[];
    final positions = <_MenuItemIdentity, _MenuRowPosition>{};
    _groupStarts.clear();
    _enabled.clear();
    _enabledPositions.clear();
    // An instance can appear more than once, including canonical const items.
    final occurrences = Map<SeedMenuItemData, int>.identity();
    for (var group = 0; group < widget.groups.length; group++) {
      _groupStarts.add(items.length);
      for (final item in widget.groups[group].items) {
        final index = items.length;
        final occurrence = occurrences.update(
          item,
          (count) => count + 1,
          ifAbsent: () => 0,
        );
        positions[(ObjectKey(item), occurrence)] = (index: index, group: group);
        if (item.enabled) {
          _enabledPositions[index] = _enabled.length;
          _enabled.add(index);
        }
        items.add(item);
      }
    }

    // Reserve moved items' keys before matching recreated data in place.
    final retained = <UniqueKey>{
      for (final identity in positions.keys) ?_itemKeysByIdentity[identity],
    };
    final itemKeys = <UniqueKey>[];
    final keysByIdentity = <_MenuItemIdentity, UniqueKey>{};
    final itemPositions = <UniqueKey, _MenuRowPosition>{};
    for (final MapEntry(key: identity, value: position) in positions.entries) {
      var key = _itemKeysByIdentity[identity];
      final index = position.index;
      if (key == null && index < _items.length) {
        final oldKey = _itemKeys[index];
        final oldItem = _items[index];
        final item = items[index];
        if (!retained.contains(oldKey) &&
            _itemPositions[oldKey]?.group == position.group &&
            oldItem.label == item.label &&
            oldItem.typeaheadLabel == item.typeaheadLabel) {
          key = oldKey;
        }
      }
      key ??= UniqueKey();
      itemKeys.add(key);
      keysByIdentity[identity] = key;
      itemPositions[key] = position;
    }
    _items = items;
    _itemKeys = itemKeys;
    _itemKeysByIdentity = keysByIdentity;
    _itemPositions = itemPositions;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isOpen = SeedOverlayScope.maybeOf(context)?.isOpen ?? false;
    if (isOpen && !_wasOpen) _scheduleOpeningFocus();
    if (!isOpen && _wasOpen) {
      _clearReturnSurface();
      _pendingFocus = null;
      _search = '';
    }
    _wasOpen = isOpen;
  }

  void _scheduleOpeningFocus() {
    // The overlay itself initially receives keyboard focus. As in React Menu's
    // list navigation, a keyboard open selects an edge and a pointer open
    // focuses the root, leaving selection to the next input.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || SeedOverlayScope.maybeOf(context)?.isOpen != true) return;
      if (seedLastInputWasPointer) {
        _rootFocus.requestFocus();
        return;
      }
      final last =
          SeedOverlayScope.maybeOf(context)?.focusLastMenuItem ?? false;
      if (_enabled.isNotEmpty) {
        _focusItem(last ? _enabled.last : _enabled.first);
      }
    });
  }

  void _clearReturnSurface() {
    _returnSurface?.removeListener(_onSurfaceFocus);
    _returnSurface = null;
  }

  void _onSurfaceFocus() {
    if (_returnSurface?.hasPrimaryFocus != true) return;
    _clearReturnSurface();
    if (mounted && _wasOpen) _rootFocus.requestFocus();
  }

  @override
  void dispose() {
    _clearReturnSurface();
    _searchReset?.cancel();
    _scroll.dispose();
    _rootFocus.dispose();
    super.dispose();
  }

  int? get _activePosition {
    if (_pendingFocus case final index?) return _enabledPositions[index];
    return _enabledPositions[_itemPositions[_focusedRow?.itemKey]?.index];
  }

  _SeedMenuItemFocus? get _focusedRow {
    var focus = FocusManager.instance.primaryFocus;
    while (focus != null && !identical(focus, _rootFocus)) {
      if (focus is _SeedMenuItemFocus &&
          identical(_mountedRows[focus.itemKey], focus)) {
        return focus;
      }
      focus = focus.parent;
    }
    return null;
  }

  void _move(int delta, {bool edge = false}) {
    if (_enabled.isEmpty) return;
    final current = edge ? null : _activePosition;
    final position = current == null
        ? (delta > 0 ? 0 : _enabled.length - 1)
        : (current + delta) % _enabled.length;
    _focusItem(_enabled[position]);
  }

  bool _focusMountedItem(int index) {
    final node = _mountedRows[_itemKeys[index]];
    final target = node?.context;
    if (node == null || target == null) return false;
    final render = target.findRenderObject();
    if (render is! RenderBox || !render.hasSize || !render.attached) {
      return false;
    }
    node.requestFocus();
    Scrollable.ensureVisible(target);
    return true;
  }

  void _focusItem(int index) {
    _pendingFocus = null;
    if (_focusMountedItem(index)) return;
    _pendingFocus = index;
    // While the destination mounts, keep keyboard activation in the menu
    // root so it cannot run the previously focused action by mistake.
    _rootFocus.requestFocus();
    _seekToItem(tryEdge: true);
  }

  void _seekToItem({bool tryEdge = false}) {
    final target = _pendingFocus;
    if (target == null || !_scroll.hasClients) return;
    if (_focusMountedItem(target)) {
      _pendingFocus = null;
      return;
    }

    // A distant target has no geometry until Flutter lays out its variable
    // height row. Use the known scroll edges or advance by one viewport to
    // bring it into the layout cache, then focus the actual action.
    final position = _scroll.position;
    double? next;
    if (tryEdge && target == 0) {
      next = position.minScrollExtent;
    } else if (tryEdge && target == _items.length - 1) {
      next = position.maxScrollExtent;
    }
    if (next == null || next == position.pixels) {
      final nearest = _nearestMountedItem(position);
      final direction = nearest != null && target < nearest ? -1 : 1;
      next = position.pixels + position.viewportDimension * direction;
    }
    next = next.clamp(position.minScrollExtent, position.maxScrollExtent);
    if (next == position.pixels) {
      _pendingFocus = null;
      return;
    }
    position.jumpTo(next);
    _scheduleSeek();
  }

  void _scheduleSeek({bool tryEdge = false}) {
    if (_seekScheduled) return;
    _seekScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _seekScheduled = false;
      if (mounted) _seekToItem(tryEdge: tryEdge);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  int? _nearestMountedItem(ScrollPosition position) {
    int? nearest;
    var distance = double.infinity;
    for (final MapEntry(key: key, value: node) in _mountedRows.entries) {
      final location = _itemPositions[key];
      if (location == null) continue;
      final box = node.context?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final viewport = RenderAbstractViewport.of(box);
      final offset = viewport.getOffsetToReveal(box, 0).offset;
      final currentDistance = (offset - position.pixels).abs();
      if (currentDistance < distance) {
        nearest = location.index;
        distance = currentDistance;
      }
    }
    return nearest;
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if ((event is! KeyDownEvent && event is! KeyRepeatEvent) ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return KeyEventResult.ignored;
    }
    if (_wasOpen &&
        event.logicalKey == LogicalKeyboardKey.tab &&
        HardwareKeyboard.instance.isShiftPressed) {
      // Shift+Tab returns to the trigger. Forward Tab targets the outer
      // overlay surface, so restore this menu's shortcut scope on re-entry.
      _clearReturnSurface();
      _returnSurface = Focus.maybeOf(context, createDependency: false);
      _returnSurface?.addListener(_onSurfaceFocus);
      return KeyEventResult.ignored;
    }
    if (_pendingFocus case final index? when event is KeyDownEvent) {
      if (!HardwareKeyboard.instance.isShiftPressed &&
          (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.numpadEnter ||
              event.logicalKey == LogicalKeyboardKey.space)) {
        _activate(_items[index]);
        return KeyEventResult.handled;
      }
    }
    final character = event.character?.toLowerCase();
    if (character == null || character.trim().isEmpty) {
      return KeyEventResult.ignored;
    }
    _searchReset?.cancel();
    _searchReset = Timer(const Duration(milliseconds: 750), () => _search = '');
    String searchText(int index) {
      final item = _items[index];
      return (item.typeaheadLabel ?? '${item.label}${item.description ?? ''}')
          .toLowerCase();
    }

    // Keep doubled initials searchable (e.g. Aaron) before cycling.
    final cycle =
        _search == character &&
        !_enabled.any(
          (index) => searchText(index).startsWith(character + character),
        );
    final continuing = !cycle && _search.isNotEmpty;
    _search = continuing ? _search + character : character;
    final current = _activePosition;
    final start = current == null ? 0 : current + (continuing ? 0 : 1);
    for (var step = 0; step < _enabled.length; step++) {
      final index = _enabled[(start + step) % _enabled.length];
      if (searchText(index).startsWith(_search)) {
        _focusItem(index);
        return KeyEventResult.handled;
      }
    }
    _search = '';
    return KeyEventResult.ignored;
  }

  void _activate(SeedMenuItemData item) {
    item.onTap?.call();
    if (mounted && widget.closeOnSelect) {
      SeedOverlayScope.maybeOf(context)
          ?.close(SeedOverlayDismissReason.itemClick);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final shadows = context.seedShadows;

    return Semantics(
      role: _items.isEmpty ? SemanticsRole.none : SemanticsRole.menu,
      label: widget.semanticsLabel,
      // Above the root Focus so the keys also work before any item is active.
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowDown): () => _move(1),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () => _move(-1),
          const SingleActivator(LogicalKeyboardKey.home): () =>
              _move(1, edge: true),
          const SingleActivator(LogicalKeyboardKey.end): () =>
              _move(-1, edge: true),
        },
        child: Focus(
          focusNode: _rootFocus,
          onKeyEvent: _handleKey,
          child: Listener(
            onPointerDown: (_) => _pendingFocus = null,
            child: Container(
              constraints: BoxConstraints(maxHeight: widget.maxHeight),
              width: widget.width ?? (size == SeedMenuSize.small ? 200 : 240),
              decoration: BoxDecoration(
                color: colors.bg.layerFloating,
                borderRadius: SeedBorderRadius.r5,
                boxShadow: shadows.s3,
              ),
              padding: const EdgeInsets.symmetric(vertical: SeedDimension.x2),
              child: CustomScrollView(
                controller: _scroll,
                primary: false,
                shrinkWrap: true,
                slivers: [
                  for (var group = 0; group < _groupStarts.length; group++) ...[
                    if (group > 0)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: SeedDimension.x4,
                            vertical: SeedDimension.x2,
                          ),
                          child: SeedDivider(),
                        ),
                      ),
                    _buildGroup(group, colors, typography),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGroup(
    int group,
    SeedColorScheme colors,
    SeedTypography typography,
  ) {
    final label = widget.groups[group].label;
    final start = _groupStarts[group];
    final end = group + 1 < _groupStarts.length
        ? _groupStarts[group + 1]
        : _items.length;
    return SliverSemantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      sliver: SliverMainAxisGroup(
        slivers: [
          if (label != null)
            SliverToBoxAdapter(
              child: ExcludeSemantics(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: SeedDimension.x4,
                    vertical: size == SeedMenuSize.small
                        ? SeedDimension.x2
                        : SeedDimension.x2_5,
                  ),
                  child: Text(
                    label,
                    style:
                        (size == SeedMenuSize.small
                                ? typography.t3Regular
                                : typography.t4Medium)
                            .copyWith(color: colors.fg.neutralSubtle),
                  ),
                ),
              ),
            ),
          SliverList.builder(
            itemCount: end - start,
            addSemanticIndexes: false,
            findChildIndexCallback: (key) {
              final index = _itemPositions[key]?.index;
              if (index == null || index < start || index >= end) return null;
              return index - start;
            },
            itemBuilder: (context, offset) {
              final index = start + offset;
              return _SeedMenuRow(
                itemKey: _itemKeys[index],
                nodes: _mountedRows,
                builder: (node) =>
                    _buildMenuItem(_items[index], colors, typography, node),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem(
    SeedMenuItemData item,
    SeedColorScheme colors,
    SeedTypography typography,
    FocusNode focusNode,
  ) {
    Color labelColor;
    if (!item.enabled) {
      labelColor = colors.fg.disabled;
    } else if (item.isDestructive) {
      labelColor = colors.fg.critical;
    } else {
      labelColor = colors.fg.neutral;
    }

    return SeedPressable(
      focusNode: focusNode,
      enabled: item.enabled,
      enableScale: false,
      semanticButton: false,
      semanticsRole: SemanticsRole.menuItem,
      semanticsLinkUrl: item.enabled ? item.linkUrl : null,
      paintFocusRing: false,
      onTap: () => _activate(item),
      builder: (context, engaged) => Stack(
        children: [
          // The official highlight insets from the menu while pressed.
          Positioned.fill(
            child: AnimatedContainer(
              duration: seedItemHighlightDuration(
                context,
                pointerKind: SeedInteractionState.maybeOf(context)?.pointerKind,
              ),
              curve: SeedCurves.easing,
              margin: EdgeInsets.symmetric(
                horizontal: engaged ? SeedDimension.x2 : 0,
              ),
              decoration: BoxDecoration(
                color: engaged
                    ? colors.bg.transparentPressed
                    : colors.bg.transparent,
                borderRadius: SeedBorderRadius.r3,
              ),
            ),
          ),
          if (SeedInteractionState.maybeOf(context)?.focusVisible ?? false)
            Positioned.fill(
              left: SeedDimension.x2,
              right: SeedDimension.x2,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: SeedBorderRadius.r3,
                  border: Border.all(color: colors.stroke.focusRing, width: 2),
                ),
              ),
            ),
          SeedContentScale(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 16,
                vertical: size == SeedMenuSize.small ? 10 : 12,
              ),
              child: Row(
                spacing: size == SeedMenuSize.small
                    ? SeedDimension.x2
                    : SeedDimension.x3,
                children: [
                  if (item.prefixIcon != null)
                    IconTheme(
                      data: IconThemeData(
                        size: size == SeedMenuSize.small ? 18 : 22,
                        color: !item.enabled
                            ? colors.fg.disabled
                            : (item.isDestructive
                                  ? colors.fg.critical
                                  : colors.fg.neutral),
                      ),
                      child: item.prefixIcon!,
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.label,
                          style:
                              (size == SeedMenuSize.small
                                      ? typography.t4Regular
                                      : typography.t5Regular)
                                  .copyWith(color: labelColor),
                        ),
                        if (item.description != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            item.description!,
                            style:
                                (size == SeedMenuSize.small
                                        ? typography.t2Regular
                                        : typography.t3Regular)
                                    .copyWith(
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
                  if (item.suffixIcon != null)
                    IconTheme(
                      data: IconThemeData(
                        size: size == SeedMenuSize.small ? 16 : 18,
                        color: item.enabled
                            ? (item.isDestructive
                                  ? colors.fg.critical
                                  : colors.fg.neutral)
                            : colors.fg.disabled,
                      ),
                      child: item.suffixIcon!,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SeedMenuItemFocus extends FocusNode {
  _SeedMenuItemFocus(this.itemKey);

  final UniqueKey itemKey;
}

class _SeedMenuRow extends StatefulWidget {
  const _SeedMenuRow({
    required this.itemKey,
    required this.nodes,
    required this.builder,
  }) : super(key: itemKey);

  final Map<UniqueKey, _SeedMenuItemFocus> nodes;
  final UniqueKey itemKey;
  final Widget Function(FocusNode) builder;

  @override
  State<_SeedMenuRow> createState() => _SeedMenuRowState();
}

class _SeedMenuRowState extends State<_SeedMenuRow>
    with AutomaticKeepAliveClientMixin {
  late final node = _SeedMenuItemFocus(widget.itemKey);

  @override
  void initState() {
    super.initState();
    widget.nodes[widget.itemKey] = node;
    node.addListener(updateKeepAlive);
  }

  @override
  bool get wantKeepAlive => node.hasFocus;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.builder(node);
  }

  @override
  void dispose() {
    final nodes = widget.nodes;
    if (identical(nodes[widget.itemKey], node)) nodes.remove(widget.itemKey);
    node.dispose();
    super.dispose();
  }
}

/// Anchored menu supporting controlled open, independent anchor and focus lifecycle.
class SeedMenuTrigger extends SeedAnchoredOverlay {
  /// Builds a keyboard-navigable menu anchored to [triggerBuilder].
  ///
  /// [builder] creates menu content, usually [SeedMenu]. Escape and outside
  /// interaction request dismissal; [open] takes precedence over [controller].
  /// [defaultOpen] seeds local state when neither is provided. Focus may leave
  /// this menu with Tab, and its popup is mounted lazily by default.
  const SeedMenuTrigger({
    super.key,
    required super.triggerBuilder,
    required WidgetBuilder builder,
    super.anchor,
    this.disabled = false,
    this.matchReferenceWidth = false,
    super.controller,
    super.open,
    super.defaultOpen,
    super.onOpenChange,
    @Deprecated('Use onOpenChange instead.') super.onOpenChanged,
    super.side = SeedOverlaySide.bottom,
    super.align,
    super.gap,
    super.overflowPadding = 8,
    super.flip,
    super.shift,
    super.maxWidth,
    super.maxHeight,
    super.skipAnimation,
  }) : super(
         overlayBuilder: builder,
         enterCurve: SeedCurves.enter,
         exitCurve: const FlippedCurve(SeedCurves.exit),
         tabExitsContent: true,
         // MIN_HEIGHT in React's useMenu.
         fitMinExtent:
             side == SeedOverlaySide.top || side == SeedOverlaySide.bottom
             ? 200
             : null,
       );

  /// Ignore opening via the trigger or arrow keys. Existing menus may close.
  @override
  final bool disabled;

  /// Match the width of the separate anchor, or the trigger when absent.
  @override
  final bool matchReferenceWidth;

  @override
  bool get isMenuTrigger => true;
}
