// Copyright 2014 The Flutter Authors. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in third_party/flutter/LICENSE.
//
// Adapted from Flutter 3.50.0 `packages/flutter/lib/src/widgets/reorderable_list.dart`
// (SliverReorderableList and its drag listeners). Changes for seed_design:
//  * classes are renamed with a `Seed` prefix and are not exported;
//  * [SeedSliverReorderableList.canReorderItem] removes the move
//    accessibility actions from items that cannot be reordered. The Flutter
//    list attaches them to every item unconditionally;
//  * edge scrolling follows the pointer as in Lynx Sortable, and gap/drop
//    motion respects the list's MediaQuery.
// ignore_for_file: public_member_api_docs

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A sliver list that allows the user to interactively reorder the list items.
///
/// It is up to the application to wrap each child (or an internal part of the
/// child) with a drag listener that will recognize the start of an item drag
/// and then start the reorder by calling
/// [SeedSliverReorderableListState.startItemDragReorder]. This is most easily
/// achieved by wrapping each child in a [SeedReorderableDragStartListener] or
/// a [SeedReorderableDelayedDragStartListener]. These will take care of
/// recognizing the start of a drag gesture and call the list state's start
/// item drag method.
///
/// This widget's [SeedSliverReorderableListState] can be used to manually start an item
/// reorder, or cancel a current drag that's already underway. To refer to the
/// [SeedSliverReorderableListState] either provide a [GlobalKey] or use the static
/// [SeedSliverReorderableList.of] method from an item's build method.
///
/// See also:
///
///  * [ReorderableList], a regular widget list that allows the user to reorder
///    its items.
///  * [ReorderableListView], a Material Design list that allows the user to
///    reorder its items.
class SeedSliverReorderableList extends StatefulWidget {
  /// Creates a sliver list that allows the user to interactively reorder its
  /// items.
  ///
  /// The [itemCount] must be greater than or equal to zero.
  const SeedSliverReorderableList({
    super.key,
    required this.itemBuilder,
    required this.itemId,
    this.findChildIndexCallback,
    required this.itemCount,
    @Deprecated(
      'Use the onReorderItem callback instead. '
      'The onReorderItem callback adjusts the newIndex parameter for a removed item at the oldIndex. '
      'This feature was deprecated after v3.41.0-0.0.pre.',
    )
    this.onReorder,
    this.onReorderItem,
    this.onReorderStart,
    this.onReorderEnd,
    this.onDragReset,
    this.itemExtent,
    this.itemExtentBuilder,
    this.prototypeItem,
    this.proxyDecorator,
    this.dragBoundaryProvider,
    this.canReorderItem,
    double? autoScrollerVelocityScalar,
  }) : autoScrollerVelocityScalar =
           autoScrollerVelocityScalar ?? _kDefaultAutoScrollVelocityScalar,
       assert(itemCount >= 0),
       assert(
         (itemExtent == null && prototypeItem == null) ||
             (itemExtent == null && itemExtentBuilder == null) ||
             (prototypeItem == null && itemExtentBuilder == null),
         'You can only pass one of itemExtent, prototypeItem and itemExtentBuilder.',
       ),
       assert(
         (onReorderItem != null && onReorder == null) ||
             (onReorderItem == null && onReorder != null),
         'The onReorder callback is obsolete and is replaced by onReorderItem. '
         'Remove the onReorder callback when both callbacks are provided.',
       );

  // An eyeballed value for a smooth scrolling experience.
  static const double _kDefaultAutoScrollVelocityScalar = 50;

  /// Builds the keyed list item. The proxy uses the subtree's content with
  /// its own element, since an overlay can outlive a list rebuild by a frame.
  final KeyedSubtree Function(
    BuildContext,
    int,
    Map<CustomSemanticsAction, VoidCallback>,
  )
  itemBuilder;

  /// Returns the identity at a display index, or null beyond the current list.
  final Object? Function(int) itemId;

  /// {@macro flutter.widgets.SliverChildBuilderDelegate.findChildIndexCallback}
  final ChildIndexGetter? findChildIndexCallback;

  /// {@macro flutter.widgets.reorderable_list.itemCount}
  final int itemCount;

  /// {@macro flutter.widgets.reorderable_list.onReorder}
  @Deprecated(
    'Use the onReorderItem callback instead. '
    'The onReorderItem callback adjusts the newIndex parameter for a removed item at the oldIndex. '
    'This feature was deprecated after v3.41.0-0.0.pre.',
  )
  final ReorderCallback? onReorder;

  /// {@macro flutter.widgets.reorderable_list.onReorderItem}
  final ReorderCallback? onReorderItem;

  /// {@macro flutter.widgets.reorderable_list.onReorderStart}
  final void Function(int)? onReorderStart;

  /// {@macro flutter.widgets.reorderable_list.onReorderEnd}
  final void Function(int)? onReorderEnd;

  /// Called after an active drag's proxy and gaps are cleared on drop or cancel.
  final VoidCallback? onDragReset;

  /// {@macro flutter.widgets.reorderable_list.proxyDecorator}
  final ReorderItemProxyDecorator? proxyDecorator;

  /// {@macro flutter.widgets.list_view.itemExtent}
  final double? itemExtent;

  /// {@macro flutter.widgets.list_view.itemExtentBuilder}
  final ItemExtentBuilder? itemExtentBuilder;

  /// {@macro flutter.widgets.list_view.prototypeItem}
  final Widget? prototypeItem;

  /// {@macro flutter.widgets.EdgeDraggingAutoScroller.velocityScalar}
  ///
  /// {@template flutter.widgets.SeedSliverReorderableList.autoScrollerVelocityScalar.default}
  /// Defaults to 50 if not set or set to null.
  /// {@endtemplate}
  final double autoScrollerVelocityScalar;

  /// {@macro flutter.widgets.reorderable_list.dragBoundaryProvider}
  final ReorderDragBoundaryProvider? dragBoundaryProvider;

  /// Whether the item at an index can be reordered. seed_design addition.
  ///
  /// Items for which this returns false keep their semantics container but
  /// receive no move accessibility actions. Null treats every item as movable.
  final bool Function(int index)? canReorderItem;

  @override
  SeedSliverReorderableListState createState() =>
      SeedSliverReorderableListState();

  /// The state from the closest instance of this class that encloses the given
  /// context.
  ///
  /// This method is typically used by [SeedSliverReorderableList] item widgets to
  /// start or cancel an item drag operation.
  ///
  /// If no [SeedSliverReorderableList] surrounds the context given, this function
  /// will assert in debug mode and throw an exception in release mode.
  ///
  /// This method can be expensive (it walks the element tree).
  ///
  /// See also:
  ///
  ///  * [maybeOf], a similar function that will return null if no
  ///    [SeedSliverReorderableList] ancestor is found.
  static SeedSliverReorderableListState of(BuildContext context) {
    final SeedSliverReorderableListState? result = context
        .findAncestorStateOfType<SeedSliverReorderableListState>();
    assert(() {
      if (result == null) {
        throw FlutterError.fromParts(<DiagnosticsNode>[
          ErrorSummary(
            'SeedSliverReorderableList.of() called with a context that does not contain a SeedSliverReorderableList.',
          ),
          ErrorDescription(
            'No SeedSliverReorderableList ancestor could be found starting from the context that was passed to SeedSliverReorderableList.of().',
          ),
          ErrorHint(
            'This can happen when the context provided is from the same StatefulWidget that '
            'built the SeedSliverReorderableList. Please see the SeedSliverReorderableList documentation for examples '
            'of how to refer to an SeedSliverReorderableList object:\n'
            '  https://api.flutter.dev/flutter/widgets/SeedSliverReorderableListState-class.html',
          ),
          context.describeElement('The context used was'),
        ]);
      }
      return true;
    }());
    return result!;
  }

  /// The state from the closest instance of this class that encloses the given
  /// context.
  ///
  /// This method is typically used by [SeedSliverReorderableList] item widgets that
  /// insert or remove items in response to user input.
  ///
  /// If no [SeedSliverReorderableList] surrounds the context given, this function
  /// will return null.
  ///
  /// This method can be expensive (it walks the element tree).
  ///
  /// See also:
  ///
  ///  * [of], a similar function that will throw if no [SeedSliverReorderableList]
  ///    ancestor is found.
  static SeedSliverReorderableListState? maybeOf(BuildContext context) {
    return context.findAncestorStateOfType<SeedSliverReorderableListState>();
  }
}

/// The state for a sliver list that allows the user to interactively reorder
/// the list items.
///
/// An app that needs to start a new item drag or cancel an existing one
/// can refer to the [SeedSliverReorderableList]'s state with a global key:
///
/// ```dart
/// // (e.g. in a stateful widget)
/// GlobalKey<SeedSliverReorderableListState> listKey = GlobalKey<SeedSliverReorderableListState>();
///
/// // ...
///
/// @override
/// Widget build(BuildContext context) {
///   return SeedSliverReorderableList(
///     key: listKey,
///     itemBuilder: (BuildContext context, int index) => const SizedBox(height: 10.0),
///     itemCount: 5,
///     onReorderItem: (int oldIndex, int newIndex) {
///        // ...
///     },
///   );
/// }
///
/// // ...
///
/// void _stop() {
///   listKey.currentState!.cancelReorder();
/// }
/// ```
///
/// [SeedReorderableDragStartListener] and [SeedReorderableDelayedDragStartListener]
/// refer to their [SeedSliverReorderableList] with the static
/// [SeedSliverReorderableList.of] method.
class SeedSliverReorderableListState extends State<SeedSliverReorderableList>
    with TickerProviderStateMixin {
  // Map of index -> child state used manage where the dragging item will need
  // to be inserted.
  final Map<int, _ReorderableItemState> _items = <int, _ReorderableItemState>{};

  OverlayEntry? _overlayEntry;
  int? _dragIndex;
  _DragInfo? _dragInfo;
  List<Object?>? _dragOrder;
  int? _insertIndex;
  Offset? _finalDropPosition;
  MultiDragGestureRecognizer? _recognizer;

  EdgeDraggingAutoScroller? _autoScroller;

  late ScrollableState _scrollable;
  late bool _disableAnimations;
  Axis get _scrollDirection => axisDirectionToAxis(_scrollable.axisDirection);
  bool get _reverse => axisDirectionIsReversed(_scrollable.axisDirection);

  @protected
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _scrollable = Scrollable.of(context);
    if (_autoScroller?.scrollable != _scrollable) {
      _autoScroller?.stopAutoScroll();
      _autoScroller = EdgeDraggingAutoScroller(
        _scrollable,
        onScrollViewScrolled: _handleScrollableAutoScrolled,
        velocityScalar: widget.autoScrollerVelocityScalar,
      );
    }
  }

  @protected
  @override
  void didUpdateWidget(covariant SeedSliverReorderableList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final index = _dragIndex;
    if (index != null &&
        (widget.itemCount != oldWidget.itemCount ||
            _dragOrderChanged() ||
            widget.itemId(index) == null ||
            !(widget.canReorderItem?.call(index) ?? true))) {
      cancelReorder();
    }

    if (widget.autoScrollerVelocityScalar !=
        oldWidget.autoScrollerVelocityScalar) {
      _autoScroller?.stopAutoScroll();
      _autoScroller = EdgeDraggingAutoScroller(
        _scrollable,
        onScrollViewScrolled: _handleScrollableAutoScrolled,
        velocityScalar: widget.autoScrollerVelocityScalar,
      );
    }
  }

  bool _dragOrderChanged() {
    final order = _dragOrder;
    if (order == null) return false;
    if (widget.itemId(order.length) != null) return true;
    for (var i = 0; i < order.length; i++) {
      if (widget.itemId(i) != order[i]) return true;
    }
    return false;
  }

  @protected
  @override
  void dispose() {
    _dragReset();
    super.dispose();
  }

  /// Initiate the dragging of the item at [index] that was started with
  /// the pointer down [event].
  ///
  /// The given [recognizer] will be used to recognize and start the drag
  /// item tracking and lead to either an item reorder, or a canceled drag.
  ///
  /// Most applications will not use this directly, but will wrap the item
  /// (or part of the item, like a drag handle) in either a
  /// [SeedReorderableDragStartListener] or [SeedReorderableDelayedDragStartListener]
  /// which call this method when they detect the gesture that triggers a drag
  /// start.
  void startItemDragReorder({
    required int index,
    required PointerDownEvent event,
    required MultiDragGestureRecognizer recognizer,
  }) {
    assert(0 <= index && index < widget.itemCount);
    if (_dragInfo != null) {
      recognizer.dispose();
      return;
    }
    _dragReset();
    final item = _items[index];
    final id = widget.itemId(index);
    if (item == null ||
        id == null ||
        !(widget.canReorderItem?.call(index) ?? true)) {
      recognizer.dispose();
      return;
    }
    _dragIndex = index;
    _recognizer = recognizer
      ..onStart = (position) {
        if (!identical(_recognizer, recognizer) ||
            !identical(_items[index], item) ||
            widget.itemId(index) != id ||
            !(widget.canReorderItem?.call(index) ?? true)) {
          return null;
        }
        return _dragStart(item, position);
      }
      ..addPointer(event);
  }

  /// Cancel a pending or active item drag.
  ///
  /// This should be called before any major changes to the item list
  /// occur so that any item drags will not get confused by
  /// changes to the underlying list.
  ///
  /// If a drag operation is in progress, this will immediately reset
  /// the list to back to its pre-drag state.
  ///
  /// If no drag is pending or active, this will do nothing.
  void cancelReorder() {
    setState(() {
      _dragReset();
    });
  }

  void _registerItem(_ReorderableItemState item) {
    if (_dragInfo != null && _items[item.index] != item) {
      item.updateForGap(
        _dragInfo!.index,
        _dragInfo!.index,
        _dragInfo!.itemExtent,
        false,
        _reverse,
      );
    }
    _items[item.index] = item;
    if (item.index == _dragInfo?.index) {
      item.dragging = true;
      item.rebuild();
    }
  }

  void _unregisterItem(int index, _ReorderableItemState item) {
    final _ReorderableItemState? currentItem = _items[index];
    if (currentItem == item) {
      _items.remove(index);
    }
  }

  Drag _dragStart(_ReorderableItemState item, Offset position) {
    assert(_dragInfo == null);
    _dragOrder = List.generate(
      widget.itemCount,
      widget.itemId,
      growable: false,
    );
    item.dragging = true;
    widget.onReorderStart?.call(item.index);

    _insertIndex = item.index;
    final drag = _dragInfo = _DragInfo(
      item: item,
      initialPosition: position,
      scrollDirection: _scrollDirection,
      onUpdate: _dragUpdate,
      onCancel: _dragCancel,
      onEnd: _dragEnd,
      onDropCompleted: _dropCompleted,
      proxyDecorator: widget.proxyDecorator,
      tickerProvider: this,
    );
    drag.startDrag();

    final OverlayState overlay = Overlay.of(context, debugRequiredFor: widget);
    assert(_overlayEntry == null);
    _overlayEntry = OverlayEntry(
      builder: (context) => identical(_dragInfo, drag)
          ? drag.createProxy(context)
          : const SizedBox.shrink(),
    );
    overlay.insert(_overlayEntry!);

    for (final _ReorderableItemState childItem in _items.values) {
      if (childItem == item || !childItem.mounted) {
        continue;
      }
      childItem.updateForGap(
        _insertIndex!,
        _insertIndex!,
        _dragInfo!.itemExtent,
        false,
        _reverse,
      );
    }
    return drag;
  }

  void _dragUpdate(_DragInfo item, Offset position, Offset delta) {
    if (!identical(_dragInfo, item)) return;
    _overlayEntry?.markNeedsBuild();
    _dragUpdateItems();
    _updateAutoScroll(item);
  }

  void _dragCancel(_DragInfo item) {
    if (identical(_dragInfo, item)) cancelReorder();
  }

  void _dragEnd(_DragInfo item) {
    if (!identical(_dragInfo, item)) return;
    _autoScroller?.stopAutoScroll();
    if (_disableAnimations) {
      widget.onReorderEnd?.call(_insertIndex!);
      _dropCompleted();
      return;
    }
    setState(() {
      if (_insertIndex! - item.index == 1) {
        // When returning to original position from below, _insertIndex equals
        // item.index + 1 because insertion index is calculated with the dragged
        // item still present. Use the actual target position for animation.
        _finalDropPosition = _itemOffsetAt(_insertIndex! - 1);
      } else if (_insertIndex == item.index) {
        // No movement - animate to current position
        _finalDropPosition = _itemOffsetAt(_insertIndex!);
      } else if (_reverse) {
        // _items contains only laid-out children, not all logical indices.
        if (_insertIndex! == widget.itemCount) {
          _finalDropPosition =
              _itemOffsetAt(widget.itemCount - 1) -
              _extentOffset(item.itemExtent, _scrollDirection);
        } else {
          // Drop at the end of the current element occupying the insert position
          _finalDropPosition =
              _itemOffsetAt(_insertIndex!) +
              _extentOffset(_itemExtentAt(_insertIndex!), _scrollDirection);
        }
      } else {
        if (_insertIndex! == 0) {
          // Drop at the starting position of the first element and offset its own extent
          _finalDropPosition =
              _itemOffsetAt(0) -
              _extentOffset(item.itemExtent, _scrollDirection);
        } else {
          // Drop at the end of the previous element occupying the insert position
          final int atIndex = _insertIndex! - 1;
          _finalDropPosition =
              _itemOffsetAt(atIndex) +
              _extentOffset(_itemExtentAt(atIndex), _scrollDirection);
        }
      }
    });
    widget.onReorderEnd?.call(_insertIndex!);
    item._proxyAnimation!.reverse();
  }

  void _dropCompleted() {
    final int oldIndex = _dragIndex!;
    final int newIndex = _insertIndex!;

    // A consumer can mutate its list before the next widget update, including
    // when reduced motion commits directly in the pointer-up handler.
    if (!_dragOrderChanged() &&
        (widget.canReorderItem?.call(oldIndex) ?? true)) {
      _handleReorderItem(oldIndex, newIndex);
    }

    setState(() {
      _dragReset();
    });
  }

  void _dragReset() {
    final item = _items[_dragIndex];
    final drag = _dragInfo;
    _dragIndex = null;
    _dragInfo = null;
    _dragOrder = null;
    _insertIndex = null;
    _finalDropPosition = null;
    if (drag != null) {
      item?.dragging = false;
      _autoScroller?.stopAutoScroll();
      _resetItemGap();
      _overlayEntry?.remove();
      _overlayEntry?.dispose();
      _overlayEntry = null;
      drag.dispose();
    }
    final recognizer = _recognizer;
    _recognizer = null;
    recognizer?.dispose();
    if (drag != null) widget.onDragReset?.call();
  }

  void _resetItemGap() {
    for (final _ReorderableItemState item in _items.values) {
      item.resetGap();
    }
  }

  void _handleReorderItem(int oldIndex, int newIndex) {
    if (widget.onReorder != null && oldIndex != newIndex) {
      widget.onReorder?.call(oldIndex, newIndex);
      return;
    }

    // Removing an item at the old index shortens the list by one.
    if (newIndex > oldIndex) {
      newIndex -= 1;
    }

    if (oldIndex != newIndex) {
      widget.onReorderItem?.call(oldIndex, newIndex);
    }
  }

  void _handleScrollableAutoScrolled() {
    final item = _dragInfo;
    if (item == null || _finalDropPosition != null) {
      return;
    }
    _dragUpdateItems();
    _updateAutoScroll(item);
  }

  void _dragUpdateItems() {
    assert(_dragInfo != null);
    final double gapExtent = _dragInfo!.itemExtent;
    final double proxyItemStart = _offsetExtent(
      _dragInfo!.dragPosition - _dragInfo!.dragOffset,
      _scrollDirection,
    );
    final double proxyItemEnd = proxyItemStart + gapExtent;

    // Find the new index for inserting the item being dragged.
    int newIndex = _insertIndex!;
    for (final _ReorderableItemState item in _items.values) {
      if ((_reverse && item.index == _dragIndex!) || !item.mounted) {
        continue;
      }

      final Rect geometry = item.targetGeometry();
      final double itemStart = _scrollDirection == Axis.vertical
          ? geometry.top
          : geometry.left;
      final double itemExtent = _scrollDirection == Axis.vertical
          ? geometry.height
          : geometry.width;
      final double itemEnd = itemStart + itemExtent;
      final double itemMiddle = itemStart + itemExtent / 2;

      if (_reverse) {
        if (itemEnd >= proxyItemEnd && proxyItemEnd >= itemMiddle) {
          // The start of the proxy is in the beginning half of the item, so
          // we should swap the item with the gap and we are done looking for
          // the new index.
          newIndex = item.index;
          break;
        } else if (itemMiddle >= proxyItemStart &&
            proxyItemStart >= itemStart) {
          // The end of the proxy is in the ending half of the item, so
          // we should swap the item with the gap and we are done looking for
          // the new index.
          newIndex = item.index + 1;
          break;
        } else if (itemStart > proxyItemEnd && newIndex < (item.index + 1)) {
          newIndex = item.index + 1;
        } else if (proxyItemStart > itemEnd && newIndex > item.index) {
          newIndex = item.index;
        }
      } else {
        if (item.index == _dragIndex!) {
          // If end of the proxy is not in ending half of item,
          // we don't process, because it's original dragged item.
          if (itemMiddle <= proxyItemEnd && proxyItemEnd <= itemEnd) {
            newIndex = _dragIndex!;
          }
        } else if (itemStart <= proxyItemStart &&
            proxyItemStart <= itemMiddle) {
          // The start of the proxy is in the beginning half of the item, so
          // we should swap the item with the gap and we are done looking for
          // the new index.
          newIndex = item.index;
          break;
        } else if (itemMiddle <= proxyItemEnd && proxyItemEnd <= itemEnd) {
          // The end of the proxy is in the ending half of the item, so
          // we should swap the item with the gap and we are done looking for
          // the new index.
          newIndex = item.index + 1;
          break;
        } else if (itemEnd < proxyItemStart && newIndex < (item.index + 1)) {
          newIndex = item.index + 1;
        } else if (proxyItemEnd < itemStart && newIndex > item.index) {
          newIndex = item.index;
        }
      }
    }

    if (newIndex != _insertIndex) {
      _insertIndex = newIndex;
      for (final _ReorderableItemState item in _items.values) {
        if (item.index == _dragIndex! || !item.mounted) {
          continue;
        }
        item.updateForGap(
          _dragIndex!,
          newIndex,
          gapExtent,
          !_disableAnimations,
          _reverse,
        );
      }
    }
  }

  void _updateAutoScroll(_DragInfo item) {
    // Lynx Sortable compares the finger with the physical viewport edge, and
    // measures drag direction in content space (including scroll since pickup).
    const edgeBand = 24.0;
    const scrollStep = 12.0;
    final box = _scrollable.context.findRenderObject()! as RenderBox;
    final viewport = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    final pointer = item._rawDragPosition;
    final axis = _scrollDirection;
    final displacement = _offsetExtent(
      pointer + _scrollable.deltaToScrollOrigin - item._startAtScrollOrigin,
      axis,
    );
    final coordinate = _offsetExtent(pointer, axis);
    final start = _offsetExtent(viewport.topLeft, axis);
    final end = _offsetExtent(viewport.bottomRight, axis);
    final double target;
    if (displacement < 0 && coordinate < start + edgeBand) {
      target = start - scrollStep;
    } else if (displacement > 0 && coordinate > end - edgeBand) {
      target = end + scrollStep;
    } else {
      _autoScroller?.stopAutoScroll();
      return;
    }
    // The SDK scroller expects an out-of-bounds target; use a point, not the tile.
    _autoScroller?.startAutoScrollIfNecessary(
      (pointer + _extentOffset(target - coordinate, axis)) & Size.zero,
    );
  }

  Offset _itemOffsetAt(int index) {
    return _items[index]!.targetGeometry().topLeft;
  }

  double _itemExtentAt(int index) {
    return _sizeExtent(_items[index]!.targetGeometry().size, _scrollDirection);
  }

  Widget _itemBuilder(BuildContext context, int index) {
    if (_dragInfo != null && index >= widget.itemCount) {
      return switch (_scrollDirection) {
        Axis.horizontal => SizedBox(width: _dragInfo!.itemExtent),
        Axis.vertical => SizedBox(height: _dragInfo!.itemExtent),
      };
    }
    final child = widget.itemBuilder(context, index, _moveActions(index));
    assert(child.key != null, 'All list items must have a key');
    return _ReorderableItem(
      key: _ReorderableItemGlobalKey(child.key!, index, this),
      index: index,
      child: child,
    );
  }

  Map<CustomSemanticsAction, VoidCallback> _moveActions(int index) {
    // First, determine which semantics actions apply.
    final semanticsActions = <CustomSemanticsAction, VoidCallback>{};
    if (!(widget.canReorderItem?.call(index) ?? true)) {
      return semanticsActions;
    }

    // Create the appropriate semantics actions.
    void moveTo(int destination) {
      if (_dragInfo == null) _handleReorderItem(index, destination);
    }

    void moveToStart() => moveTo(0);
    void moveToEnd() => moveTo(widget.itemCount);
    void moveBefore() => moveTo(index - 1);
    // To move after, go to index+2 because it is moved to the space
    // before index+2, which is after the space at index+1.
    void moveAfter() => moveTo(index + 2);

    final WidgetsLocalizations localizations = WidgetsLocalizations.of(context);
    final isHorizontal = _scrollDirection == Axis.horizontal;
    // If the item can move to before its current position in the list.
    if (index > 0) {
      semanticsActions[CustomSemanticsAction(
            label: localizations.reorderItemToStart,
          )] =
          moveToStart;
      String reorderItemBefore = localizations.reorderItemUp;
      if (isHorizontal) {
        reorderItemBefore = Directionality.of(context) == TextDirection.ltr
            ? localizations.reorderItemLeft
            : localizations.reorderItemRight;
      }
      semanticsActions[CustomSemanticsAction(label: reorderItemBefore)] =
          moveBefore;
    }

    // If the item can move to after its current position in the list.
    if (index < widget.itemCount - 1) {
      String reorderItemAfter = localizations.reorderItemDown;
      if (isHorizontal) {
        reorderItemAfter = Directionality.of(context) == TextDirection.ltr
            ? localizations.reorderItemRight
            : localizations.reorderItemLeft;
      }
      semanticsActions[CustomSemanticsAction(label: reorderItemAfter)] =
          moveAfter;
      semanticsActions[CustomSemanticsAction(
            label: localizations.reorderItemToEnd,
          )] =
          moveToEnd;
    }

    return semanticsActions;
  }

  @protected
  @override
  Widget build(BuildContext context) {
    assert(debugCheckHasOverlay(context));
    final childrenDelegate = SliverChildBuilderDelegate(
      _itemBuilder,
      childCount: widget.itemCount,
      findChildIndexCallback: widget.findChildIndexCallback,
    );
    if (widget.itemExtent != null) {
      return SliverFixedExtentList(
        delegate: childrenDelegate,
        itemExtent: widget.itemExtent!,
      );
    } else if (widget.itemExtentBuilder != null) {
      return SliverVariedExtentList(
        delegate: childrenDelegate,
        itemExtentBuilder: widget.itemExtentBuilder!,
      );
    } else if (widget.prototypeItem != null) {
      return SliverPrototypeExtentList(
        delegate: childrenDelegate,
        prototypeItem: widget.prototypeItem!,
      );
    }
    return SliverList(delegate: childrenDelegate);
  }
}

class _ReorderableItem extends StatefulWidget {
  const _ReorderableItem({
    required Key super.key,
    required this.index,
    required this.child,
  });

  final int index;
  final KeyedSubtree child;

  @override
  _ReorderableItemState createState() => _ReorderableItemState();
}

class _ReorderableItemState extends State<_ReorderableItem> {
  late SeedSliverReorderableListState _listState;

  Offset _startOffset = Offset.zero;
  Offset _targetOffset = Offset.zero;
  AnimationController? _offsetAnimation;

  Key get key => widget.key!;
  int get index => widget.index;

  bool get dragging => _dragging;
  set dragging(bool dragging) {
    if (mounted && _dragging != dragging) {
      setState(() {
        _dragging = dragging;
      });
    }
  }

  bool _dragging = false;

  @override
  void initState() {
    _listState = SeedSliverReorderableList.of(context);
    _listState._registerItem(this);
    super.initState();
  }

  @override
  void dispose() {
    _offsetAnimation?.dispose();
    _listState._unregisterItem(index, this);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _ReorderableItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      _listState._unregisterItem(oldWidget.index, this);
      _listState._registerItem(this);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_dragging) {
      final Size size = _extentSize(
        _listState._dragInfo!.itemExtent,
        _listState._scrollDirection,
      );
      return SizedBox.fromSize(size: size);
    }
    _listState._registerItem(this);
    return Transform.translate(offset: offset, child: widget.child);
  }

  @override
  void deactivate() {
    _listState._unregisterItem(index, this);
    super.deactivate();
  }

  Offset get offset {
    if (_offsetAnimation != null) {
      final double animValue = Curves.easeInOut.transform(
        _offsetAnimation!.value,
      );
      return Offset.lerp(_startOffset, _targetOffset, animValue)!;
    }
    return _targetOffset;
  }

  void updateForGap(
    int dragIndex,
    int gapIndex,
    double gapExtent,
    bool animate,
    bool reverse,
  ) {
    // An offset needs to be added to create a gap when we are between the
    // moving element (dragIndex) and the current gap position (gapIndex).
    // For how to update the gap position, refer to [_dragUpdateItems].
    final Offset newTargetOffset;
    if (gapIndex < dragIndex && index < dragIndex && index >= gapIndex) {
      newTargetOffset = _extentOffset(
        reverse ? -gapExtent : gapExtent,
        _listState._scrollDirection,
      );
    } else if (gapIndex > dragIndex && index > dragIndex && index < gapIndex) {
      newTargetOffset = _extentOffset(
        reverse ? gapExtent : -gapExtent,
        _listState._scrollDirection,
      );
    } else {
      newTargetOffset = Offset.zero;
    }
    if (newTargetOffset != _targetOffset) {
      final Offset previousTarget = _targetOffset;
      _targetOffset = newTargetOffset;
      if (animate) {
        if (_offsetAnimation == null) {
          _offsetAnimation =
              AnimationController(
                  vsync: _listState,
                  duration: const Duration(milliseconds: 250),
                )
                ..addListener(rebuild)
                ..addStatusListener((AnimationStatus status) {
                  if (status.isCompleted) {
                    _startOffset = _targetOffset;
                    _offsetAnimation!.dispose();
                    _offsetAnimation = null;
                  }
                })
                ..forward();
        } else {
          // Animation interrupted - calculate current position from previous animation
          final double currentAnimValue = Curves.easeInOut.transform(
            _offsetAnimation!.value,
          );
          final Offset currentPosition = Offset.lerp(
            _startOffset,
            previousTarget,
            currentAnimValue,
          )!;
          _startOffset = currentPosition;
          _offsetAnimation!.forward(from: 0.0);
        }
      } else {
        if (_offsetAnimation != null) {
          _offsetAnimation!.dispose();
          _offsetAnimation = null;
        }
        _startOffset = _targetOffset;
      }
      rebuild();
    }
  }

  void resetGap() {
    if (_offsetAnimation != null) {
      _offsetAnimation!.dispose();
      _offsetAnimation = null;
    }
    _startOffset = Offset.zero;
    _targetOffset = Offset.zero;
    rebuild();
  }

  Rect targetGeometry() {
    final itemRenderBox = context.findRenderObject()! as RenderBox;
    final Offset itemPosition =
        itemRenderBox.localToGlobal(Offset.zero) + _targetOffset;
    return itemPosition & itemRenderBox.size;
  }

  void rebuild() {
    if (mounted) {
      setState(() {});
    }
  }
}

/// A wrapper widget that will recognize the start of a drag on the wrapped
/// widget by a [PointerDownEvent], and immediately initiate dragging the
/// wrapped item to a new location in a reorderable list.
///
/// See also:
///
///  * [SeedReorderableDelayedDragStartListener], a similar wrapper that will
///    only recognize the start after a long press event.
///  * [ReorderableList], a widget list that allows the user to reorder
///    its items.
///  * [SeedSliverReorderableList], a sliver list that allows the user to reorder
///    its items.
///  * [ReorderableListView], a Material Design list that allows the user to
///    reorder its items.
class SeedReorderableDragStartListener extends StatelessWidget {
  /// Creates a listener for a drag immediately following a pointer down
  /// event over the given child widget.
  ///
  /// This is most commonly used to wrap part of a list item like a drag
  /// handle.
  const SeedReorderableDragStartListener({
    super.key,
    required this.child,
    required this.index,
    this.axis,
    this.touchHold,
    this.enabled = true,
  });

  /// The widget for which the application would like to respond to a tap and
  /// drag gesture by starting a reordering drag on a reorderable list.
  final Widget child;

  /// The index of the associated item that will be dragged in the list.
  final int index;

  /// Restricts recognition to movement along this axis when specified.
  final Axis? axis;

  /// When set, a touch must stay within the tolerance until the delay elapses.
  final ({Duration delay, double tolerance})? touchHold;

  /// Whether the [child] item can be dragged and moved in the list.
  ///
  /// If true, the item can be moved to another location in the list when the
  /// user taps on the child. If false, tapping on the child will be ignored.
  ///
  /// Defaults to true.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: enabled
          ? (PointerDownEvent event) => _startDragging(context, event)
          : null,
      child: child,
    );
  }

  /// Provides the gesture recognizer used to indicate the start of a reordering
  /// drag operation.
  ///
  /// Uses an immediate multi-drag recognizer, restricted to [axis] when set.
  /// Subclasses can override this method to customize the drag start gesture.
  @protected
  MultiDragGestureRecognizer createRecognizer() {
    return switch (axis) {
      Axis.horizontal => HorizontalMultiDragGestureRecognizer(debugOwner: this),
      Axis.vertical => VerticalMultiDragGestureRecognizer(debugOwner: this),
      null => ImmediateMultiDragGestureRecognizer(debugOwner: this),
    };
  }

  void _startDragging(BuildContext context, PointerDownEvent event) {
    final list = SeedSliverReorderableList.maybeOf(context);
    if (list == null) return;
    final hold = touchHold;
    final recognizer = event.kind == PointerDeviceKind.touch && hold != null
        ? (DelayedMultiDragGestureRecognizer(
            delay: hold.delay,
            debugOwner: this,
          )..gestureSettings = DeviceGestureSettings(touchSlop: hold.tolerance))
        : (createRecognizer()
            ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context));
    list.startItemDragReorder(
      index: index,
      event: event,
      recognizer: recognizer,
    );
  }
}

/// A wrapper widget that will recognize the start of a drag operation by
/// looking for a long press event. Once it is recognized, it will start
/// a drag operation on the wrapped item in the reorderable list.
///
/// See also:
///
///  * [SeedReorderableDragStartListener], a similar wrapper that will
///    recognize the start of the drag immediately after a pointer down event.
///  * [ReorderableList], a widget list that allows the user to reorder
///    its items.
///  * [SeedSliverReorderableList], a sliver list that allows the user to reorder
///    its items.
///  * [ReorderableListView], a Material Design list that allows the user to
///    reorder its items.
class SeedReorderableDelayedDragStartListener
    extends SeedReorderableDragStartListener {
  /// Creates a listener for an drag following a long press event over the
  /// given child widget.
  ///
  /// This is most commonly used to wrap an entire list item in a reorderable
  /// list.
  const SeedReorderableDelayedDragStartListener({
    super.key,
    required super.child,
    required super.index,
    super.enabled,
  });

  @override
  MultiDragGestureRecognizer createRecognizer() {
    return DelayedMultiDragGestureRecognizer(debugOwner: this);
  }
}

typedef _DragItemUpdate = void Function(
  _DragInfo item,
  Offset position,
  Offset delta,
);
typedef _DragItemCallback = void Function(_DragInfo item);

class _DragInfo extends Drag {
  _DragInfo({
    required _ReorderableItemState item,
    Offset initialPosition = Offset.zero,
    this.scrollDirection = Axis.vertical,
    this.onUpdate,
    this.onEnd,
    this.onCancel,
    this.onDropCompleted,
    this.proxyDecorator,
    required this.tickerProvider,
  }) {
    assert(debugMaybeDispatchCreated('widgets', '_DragInfo', this));
    final itemRenderBox = item.context.findRenderObject()! as RenderBox;
    listState = item._listState;
    index = item.index;
    child = item.widget.child.child;
    capturedThemes = InheritedTheme.capture(
      from: item.context,
      to: Overlay.of(item.context).context,
    );
    dragOffset = itemRenderBox.globalToLocal(initialPosition);
    itemSize = item.context.size!;
    _rawDragPosition = initialPosition;
    if (listState.widget.dragBoundaryProvider != null) {
      boundary = listState.widget.dragBoundaryProvider!.call(listState.context);
    } else {
      boundary = DragBoundary.forRectMaybeOf(listState.context);
    }
    dragPosition = _adjustedDragOffset(initialPosition);
    itemExtent = _sizeExtent(itemSize, scrollDirection);
    itemLayoutConstraints = itemRenderBox.constraints;
    _startAtScrollOrigin =
        initialPosition + listState._scrollable.deltaToScrollOrigin;
  }

  final Axis scrollDirection;
  final _DragItemUpdate? onUpdate;
  final _DragItemCallback? onEnd;
  final _DragItemCallback? onCancel;
  final VoidCallback? onDropCompleted;
  final ReorderItemProxyDecorator? proxyDecorator;
  final TickerProvider tickerProvider;

  late DragBoundaryDelegate<Rect>? boundary;
  late SeedSliverReorderableListState listState;
  late int index;
  late Widget child;
  late Offset dragPosition;
  late Offset dragOffset;
  late Size itemSize;
  late BoxConstraints itemLayoutConstraints;
  late double itemExtent;
  late CapturedThemes capturedThemes;
  late Offset _startAtScrollOrigin;
  AnimationController? _proxyAnimation;
  late Offset _rawDragPosition;

  void dispose() {
    assert(debugMaybeDispatchDisposed(this));
    _proxyAnimation?.dispose();
  }

  void startDrag() {
    _proxyAnimation =
        AnimationController(
            vsync: tickerProvider,
            duration: const Duration(milliseconds: 250),
          )
          ..addStatusListener((AnimationStatus status) {
            if (status.isDismissed) {
              _dropCompleted();
            }
          })
          ..forward();
  }

  @override
  void update(DragUpdateDetails details) {
    final Offset delta = _restrictAxis(details.delta, scrollDirection);
    _rawDragPosition += delta;
    dragPosition = _adjustedDragOffset(_rawDragPosition);
    onUpdate?.call(this, dragPosition, details.delta);
  }

  @override
  void end(DragEndDetails details) {
    onEnd?.call(this);
  }

  @override
  void cancel() {
    _proxyAnimation?.dispose();
    _proxyAnimation = null;
    onCancel?.call(this);
  }

  Offset _adjustedDragOffset(Offset offset) {
    if (boundary == null) {
      return offset;
    }
    final Offset adjOffset = boundary!
        .nearestPositionWithinBoundary((offset - dragOffset) & itemSize)
        .shift(dragOffset)
        .topLeft;
    return adjOffset;
  }

  void _dropCompleted() {
    _proxyAnimation?.dispose();
    _proxyAnimation = null;
    onDropCompleted?.call();
  }

  Widget createProxy(BuildContext context) {
    return capturedThemes.wrap(
      _DragItemProxy(
        listState: listState,
        index: index,
        size: itemSize,
        constraints: itemLayoutConstraints,
        animation: _proxyAnimation!,
        position: dragPosition - dragOffset - _overlayOrigin(context),
        proxyDecorator: proxyDecorator,
        child: child,
      ),
    );
  }
}

Offset _overlayOrigin(BuildContext context) {
  final OverlayState overlay = Overlay.of(
    context,
    debugRequiredFor: context.widget,
  );
  final overlayBox = overlay.context.findRenderObject()! as RenderBox;
  return overlayBox.localToGlobal(Offset.zero);
}

class _DragItemProxy extends StatelessWidget {
  const _DragItemProxy({
    required this.listState,
    required this.index,
    required this.child,
    required this.position,
    required this.size,
    required this.constraints,
    required this.animation,
    required this.proxyDecorator,
  });

  final SeedSliverReorderableListState listState;
  final int index;
  final Widget child;
  final Offset position;
  final Size size;
  final BoxConstraints constraints;
  final AnimationController animation;
  final ReorderItemProxyDecorator? proxyDecorator;

  @override
  Widget build(BuildContext context) {
    final Widget proxyChild =
        proxyDecorator?.call(child, index, animation.view) ?? child;
    final Offset overlayOrigin = _overlayOrigin(context);

    return MediaQuery(
      // Remove the top padding so that any nested list views in the item
      // won't pick up the scaffold's padding in the overlay.
      data: MediaQuery.of(context).removePadding(removeTop: true),
      child: AnimatedBuilder(
        animation: animation,
        builder: (BuildContext context, Widget? child) {
          Offset effectivePosition = position;
          final Offset? dropPosition = listState._finalDropPosition;
          if (dropPosition != null) {
            effectivePosition = Offset.lerp(
              dropPosition - overlayOrigin,
              effectivePosition,
              Curves.easeOut.transform(animation.value),
            )!;
          }
          return Positioned(
            left: effectivePosition.dx,
            top: effectivePosition.dy,
            child: SizedBox(
              width: size.width,
              height: size.height,
              child: OverflowBox(
                minWidth: constraints.minWidth,
                minHeight: constraints.minHeight,
                maxWidth: constraints.maxWidth,
                maxHeight: constraints.maxHeight,
                alignment: listState._scrollDirection == Axis.horizontal
                    ? Alignment.centerLeft
                    : Alignment.topCenter,
                child: child,
              ),
            ),
          );
        },
        child: proxyChild,
      ),
    );
  }
}

double _sizeExtent(Size size, Axis scrollDirection) {
  return switch (scrollDirection) {
    Axis.horizontal => size.width,
    Axis.vertical => size.height,
  };
}

Size _extentSize(double extent, Axis scrollDirection) {
  return switch (scrollDirection) {
    Axis.horizontal => Size(extent, 0),
    Axis.vertical => Size(0, extent),
  };
}

double _offsetExtent(Offset offset, Axis scrollDirection) {
  return switch (scrollDirection) {
    Axis.horizontal => offset.dx,
    Axis.vertical => offset.dy,
  };
}

Offset _extentOffset(double extent, Axis scrollDirection) {
  return switch (scrollDirection) {
    Axis.horizontal => Offset(extent, 0.0),
    Axis.vertical => Offset(0.0, extent),
  };
}

Offset _restrictAxis(Offset offset, Axis scrollDirection) {
  return switch (scrollDirection) {
    Axis.horizontal => Offset(offset.dx, 0.0),
    Axis.vertical => Offset(0.0, offset.dy),
  };
}

// A global key that takes its identity from the object and uses a value of a
// particular type to identify itself.
//
// The difference with GlobalObjectKey is that it uses [==] instead of [identical]
// of the objects used to generate widgets.
@optionalTypeArgs
class _ReorderableItemGlobalKey extends GlobalObjectKey {
  const _ReorderableItemGlobalKey(this.subKey, this.index, this.state)
    : super(subKey);

  final Key subKey;
  final int index;
  final SeedSliverReorderableListState state;

  @override
  bool operator ==(Object other) {
    if (other.runtimeType != runtimeType) {
      return false;
    }
    return other is _ReorderableItemGlobalKey &&
        other.subKey == subKey &&
        other.index == index &&
        other.state == state;
  }

  @override
  int get hashCode => Object.hash(subKey, index, state);
}
