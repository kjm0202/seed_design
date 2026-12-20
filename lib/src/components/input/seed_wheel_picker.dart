import 'dart:collection';

import 'package:flutter/gestures.dart'
    show
        GestureBinding,
        PointerDeviceKind,
        PointerScrollEvent,
        kPrimaryMouseButton;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, listEquals, TargetPlatform;

import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../foundations/feedback/seed_haptic.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../theme/seed_theme.dart';
import '../layout/seed_scroll_fog.dart';

/// Size options for [SeedWheelPicker].
enum SeedWheelPickerSize {
  /// Compact wheel: 180px tall with 36px rows.
  small(height: 180.0, itemExtent: 36.0),

  /// Standard wheel: 220px tall with 44px rows.
  medium(height: 220.0, itemExtent: 44.0);

  /// Creates a wheel size with its [height] and [itemExtent].
  const SeedWheelPickerSize({required this.height, required this.itemExtent});

  /// Default total wheel height for this size.
  final double height;

  /// Default height of an individual option row.
  final double itemExtent;
}

/// How a wheel column moves when its parent changes the controlled selection.
enum SeedWheelPickerValueChangeBehavior {
  /// Uses the default immediate movement.
  auto,

  /// Moves immediately to the new selection.
  instant,

  /// Animates when the wheel geometry is stable and motion is enabled.
  smooth,
}

/// React WheelPicker value-change details, independent of option type.
class SeedWheelPickerValueChangeDetails {
  /// Creates details recording the signed number of traversed [stepDelta] steps.
  const SeedWheelPickerValueChangeDetails({required this.stepDelta});

  /// Signed number of wheel steps traversed during this committed change.
  final int stepDelta;
}

/// Specification for a single column in [SeedWheelPicker].
///
/// Use [SeedWheelColumn.value] to mirror React's value/defaultValue callbacks,
/// or [SeedWheelColumn.typed] for Flutter's index-based API.
abstract class SeedWheelColumn {
  /// Creates a column specification for implementations that subclass it.
  ///
  /// Supply a stable, unique [id] to retain selection, scroll and focus when
  /// recreating columns in a different order. Without one, reused column
  /// objects keep their identity and new columns can inherit state by position.
  const SeedWheelColumn({String? id}) : _columnId = id;

  // Keep the picker key independent of any id defined by a consumer subclass.
  final String? _columnId;

  /// Creates a typed column specification for [SeedWheelPicker].
  ///
  /// [items] supplies rows and [itemBuilder] optionally renders custom widgets.
  /// [id] retains the column's scroll, selection and focus across reordering.
  /// [index] controls the current selection; [initialIndex] seeds an
  /// uncontrolled column (default zero). [onChanged] reports the settled index,
  /// [onStepChanged] includes signed travel steps, and [onIndexChanged] is an
  /// additional observer of index changes.
  ///
  /// [itemExtent] overrides the wheel's row height; [width] reserves an
  /// explicit width, otherwise [flex] (default one) allocates remaining space.
  /// [alignment] aligns row contents. [loop] wraps at both ends and defaults
  /// to false; [looping] is its deprecated name. [enabled] is true and
  /// [readOnly] false by default. The [semanticsLabel] and
  /// [semanticsValueFormatter] describe the accessible column.
  /// [valueChangeBehavior] controls external index updates.
  static SeedWheelColumn typed<T>({
    required List<T> items,
    String? id,
    int initialIndex = 0,
    int? index,
    ValueChanged<int>? onChanged,
    void Function(int index, int stepDelta)? onStepChanged,
    Widget Function(BuildContext context, T item, bool isSelected)? itemBuilder,
    double? itemExtent,
    double? width,
    AlignmentGeometry alignment = Alignment.center,
    int flex = 1,
    bool? loop,
    @Deprecated('Use loop instead.') bool? looping,
    bool enabled = true,
    bool readOnly = false,
    String? semanticsLabel,
    String Function(T)? semanticsValueFormatter,
    ValueChanged<int>? onIndexChanged,
    SeedWheelPickerValueChangeBehavior valueChangeBehavior =
        SeedWheelPickerValueChangeBehavior.auto,
  }) {
    assert(loop == null || looping == null);
    return _SeedWheelColumnImpl<T>(
      id: id,
      items: items,
      initialIndex: initialIndex,
      index: index,
      onChanged: onChanged,
      onStepChanged: onStepChanged,
      itemBuilder: itemBuilder,
      rowExtent: itemExtent,
      width: width,
      alignment: alignment,
      flex: flex,
      looping: loop ?? looping ?? false,
      enabled: enabled,
      readOnly: readOnly,
      semanticsLabel: semanticsLabel,
      semanticsValueFormatter: semanticsValueFormatter,
      onIndexChanged: onIndexChanged,
      valueChangeBehavior: valueChangeBehavior,
    );
  }

  /// Creates a React-compatible value-based wheel column.
  ///
  /// [value] controls selection, whereas [defaultValue] initializes the local
  /// selection (first item by default). Both must occur in [items].
  /// Removing [value] restores the last local selection.
  /// An absent uncontrolled selection is displayed as the first item until it
  /// returns or the user selects a different item.
  /// [onValueChange] receives the selected item and
  /// [SeedWheelPickerValueChangeDetails.stepDelta] after wheel movement;
  /// [onIndexChange] observes its position. The deprecated [onValueChanged],
  /// [onValueStepChanged], and [looping] names remain compatibility options.
  /// [id], [loop], [enabled], [readOnly], [width], [flex], [alignment], [itemBuilder],
  /// [semanticsLabel], [valueChangeBehavior] and [semanticsValueFormatter]
  /// configure the column as in [SeedWheelColumn.typed]. [items] must not be empty.
  static SeedWheelColumn value<T>({
    required List<T> items,
    String? id,
    T? value,
    T? defaultValue,
    void Function(T value, SeedWheelPickerValueChangeDetails details)?
    onValueChange,
    void Function(int index, T value)? onIndexChange,
    @Deprecated('Use onValueChange instead.') ValueChanged<T>? onValueChanged,
    @Deprecated('Use onValueChange(value, details) instead.')
    void Function(T value, int stepDelta)? onValueStepChanged,
    Widget Function(BuildContext, T, bool)? itemBuilder,
    double? width,
    AlignmentGeometry alignment = Alignment.center,
    int flex = 1,
    bool? loop,
    @Deprecated('Use loop instead.') bool? looping,
    bool enabled = true,
    bool readOnly = false,
    String? semanticsLabel,
    String Function(T)? semanticsValueFormatter,
    SeedWheelPickerValueChangeBehavior valueChangeBehavior =
        SeedWheelPickerValueChangeBehavior.auto,
  }) {
    assert(items.isNotEmpty);
    assert(value == null || items.contains(value));
    assert(defaultValue == null || items.contains(defaultValue));
    assert(
      onValueChange == null ||
          (onValueChanged == null && onValueStepChanged == null),
    );
    assert(loop == null || looping == null);
    // Keep the previous widget's options available even if the caller mutates
    // its list in place before rebuilding.
    final options = List<T>.of(items);
    return _SeedWheelColumnImpl<T>(
      id: id,
      preserveInitialSelection: true,
      notifyFullTurns: onValueStepChanged != null,
      items: options,
      index: value == null ? null : options.indexOf(value),
      initialIndex: defaultValue == null ? 0 : options.indexOf(defaultValue),
      onChanged: (index) => onValueChanged?.call(options[index]),
      onStepChanged: onValueChange == null && onValueStepChanged == null
          ? null
          : (index, stepDelta) {
              if (stepDelta % options.length != 0) {
                onValueChange?.call(
                  options[index],
                  SeedWheelPickerValueChangeDetails(stepDelta: stepDelta),
                );
              }
              onValueStepChanged?.call(options[index], stepDelta);
            },
      onIndexChanged: onIndexChange == null
          ? null
          : (index) => onIndexChange(index, options[index]),
      itemBuilder: itemBuilder,
      width: width,
      alignment: alignment,
      flex: flex,
      looping: loop ?? looping ?? false,
      enabled: enabled,
      readOnly: readOnly,
      semanticsLabel: semanticsLabel,
      semanticsValueFormatter: semanticsValueFormatter,
      valueChangeBehavior: valueChangeBehavior,
    );
  }

  /// Number of selectable items in this column.
  int get itemCount;

  /// Starting zero-based selection index of an uncontrolled column.
  int get initialIndex;

  /// Controlled zero-based index, or null for an uncontrolled column.
  int? get index => null;

  /// Visual transition for an externally supplied controlled value or index.
  /// Programmatic movement does not report user selection callbacks.
  SeedWheelPickerValueChangeBehavior get valueChangeBehavior =>
      SeedWheelPickerValueChangeBehavior.auto;

  /// Called once when scrolling settles on a different value.
  ValueChanged<int>? get onChanged;

  /// Called once when scrolling settles, providing both the resolved index and
  /// the signed step delta traversed on the wheel.
  void Function(int index, int stepDelta)? get onStepChanged => null;

  /// Preferred height of one row in logical pixels.
  double get itemExtent;

  /// Fixed column width in logical pixels, or null to allocate flex space.
  double? get width => null;

  /// Content alignment within the column (default center).
  AlignmentGeometry get alignment => Alignment.center;

  /// Proportional share of remaining space when [width] is absent.
  int get flex;

  /// Whether the column repeats across its first/last item boundary.
  /// A wheel with fewer than two items never repeats.
  /// Change callbacks still report indices in `0 .. itemCount - 1`.
  bool get loop => looping;

  /// Deprecated wraparound alias; use [loop].
  @Deprecated('Use loop instead.')
  bool get looping => false;

  /// Whether this column accepts interaction (default true).
  bool get enabled => true;

  /// Whether the column is viewable but cannot be changed (default false).
  bool get readOnly => false;

  /// Optional accessible label for this column.
  String? get semanticsLabel => null;

  /// Reports each zero-based index passed while the wheel moves, before
  /// the final [onChanged] or [onStepChanged] notification on scroll settle.
  ValueChanged<int>? get onIndexChanged => null;

  /// Text that assistive technologies announce for [index].
  String semanticValue(int index) => '$index';

  /// Builds the option at [index]; [isSelected] identifies the centered option.
  Widget buildItem(BuildContext context, int index, bool isSelected);

  /// Resolves the row height, preserving custom column implementations.
  double effectiveItemExtent(SeedWheelPickerSize size) => itemExtent;

  /// Builds an option for [size], delegating to [buildItem] by default.
  Widget buildItemForSize(
    BuildContext context,
    int index,
    bool isSelected,
    SeedWheelPickerSize size,
  ) => buildItem(context, index, isSelected);
}

extension _ColumnState on SeedWheelColumn {
  bool get _loops => itemCount > 1 && loop;

  int _boundary(int current, {required bool end}) {
    final last = itemCount - 1;
    if (!_loops) return end ? last : 0;
    // Hours start physically at 12, but the official option order is 1…12.
    final column = this;
    final first = column is TimePickerWheelColumn && column.isHour ? 1 : 0;
    final logical = (current - first) % itemCount;
    if (end && logical == 0) return current - 1;
    if (!end && logical == last) return current + 1;
    return current + (end ? last : 0) - logical;
  }

  Object? get _initialLocalValue {
    final column = this;
    if (column is _SeedWheelColumnImpl && column.preserveInitialSelection) {
      return _valueAt(initialIndex);
    }
    return null;
  }

  bool get _usesSmoothUpdates {
    if (index == null) return false;
    try {
      return valueChangeBehavior == SeedWheelPickerValueChangeBehavior.smooth;
    } on NoSuchMethodError {
      // A 2.2.0 implementation with noSuchMethod can lack this newer getter.
      // Propagate errors from overrides on actual SeedWheelColumn subclasses.
      if (_pickerIdentity != null) rethrow;
      return false;
    }
  }

  // An unkeyed subclass has a null ID. A direct implementation has no
  // constructor-backed identity at all, even if it defines its own public ID.
  ({String? id})? get _pickerIdentity {
    try {
      return (id: _columnId);
    } on NoSuchMethodError {
      return null;
    }
  }

  Object? _valueAt(int index) {
    final column = this;
    if (column is! _SeedWheelColumnImpl || index >= column.items.length) {
      return null;
    }
    return column.items[index];
  }
}

class _SeedWheelColumnImpl<T> extends SeedWheelColumn {
  const _SeedWheelColumnImpl({
    super.id,
    required this.items,
    this.initialIndex = 0,
    this.index,
    this.onChanged,
    this.onStepChanged,
    this.itemBuilder,
    this.rowExtent,
    this.width,
    this.alignment = Alignment.center,
    this.flex = 1,
    this.looping = false,
    this.enabled = true,
    this.readOnly = false,
    this.semanticsLabel,
    this.semanticsValueFormatter,
    this.onIndexChanged,
    this.preserveInitialSelection = false,
    this.notifyFullTurns = true,
    this.valueChangeBehavior = SeedWheelPickerValueChangeBehavior.auto,
  });

  final bool preserveInitialSelection;
  // Index-based and legacy step observers can report signed full turns.
  final bool notifyFullTurns;
  bool _hasSameOptions(SeedWheelColumn previous) =>
      previous is _SeedWheelColumnImpl && listEquals(items, previous.items);

  int _indexOfValueOrFirst(Object? value) {
    final index = items.indexWhere((item) => item == value);
    return index < 0 ? 0 : index;
  }

  final List<T> items;
  @override
  final int initialIndex;
  @override
  final int? index;
  @override
  final SeedWheelPickerValueChangeBehavior valueChangeBehavior;
  @override
  final ValueChanged<int>? onChanged;
  @override
  final void Function(int index, int stepDelta)? onStepChanged;
  final Widget Function(BuildContext context, T item, bool isSelected)?
  itemBuilder;
  bool get _usesLabel => itemBuilder == null;
  @override
  double get itemExtent => rowExtent ?? SeedWheelPickerSize.medium.itemExtent;
  final double? rowExtent;
  @override
  final double? width;
  @override
  final AlignmentGeometry alignment;

  @override
  double effectiveItemExtent(SeedWheelPickerSize size) =>
      rowExtent ?? size.itemExtent;
  @override
  final int flex;
  @override
  final bool looping;
  @override
  final bool enabled;
  @override
  final bool readOnly;
  @override
  final String? semanticsLabel;
  final String Function(T)? semanticsValueFormatter;
  @override
  final ValueChanged<int>? onIndexChanged;
  @override
  String semanticValue(int index) =>
      semanticsValueFormatter?.call(items[index]) ?? items[index].toString();

  @override
  int get itemCount => items.length;

  @override
  Widget buildItem(BuildContext context, int index, bool isSelected) =>
      buildItemForSize(context, index, isSelected, SeedWheelPickerSize.medium);

  @override
  Widget buildItemForSize(
    BuildContext context,
    int index,
    bool isSelected,
    SeedWheelPickerSize size,
  ) {
    if (itemBuilder != null) {
      return _buildCustomItem(context, index, isSelected);
    }
    final colors = context.seedColor;
    return _buildLabel(
      context,
      index,
      size,
      isSelected ? colors.fg.neutral : colors.fg.disabled,
    );
  }

  Widget _buildCustomItem(
    BuildContext context,
    int index,
    bool selected, {
    FixedExtentScrollController? controller,
    double rowCenter = 0,
    double bandHeight = 0,
  }) {
    final fg = context.seedColor.fg;
    return DefaultTextStyle.merge(
      style: TextStyle(color: selected ? fg.neutral : fg.disabled),
      child: Builder(
        builder: (context) {
          final label = itemBuilder!(context, items[index], selected);
          final row = Align(alignment: alignment, child: label);
          // Match background-clip:text for plain inherited labels without
          // tinting arbitrary widgets, rich spans or explicitly styled ink.
          if (controller == null ||
              label is! Text ||
              label.data == null ||
              label.style?.color != null ||
              label.style?.foreground != null ||
              label.style?.backgroundColor != null ||
              label.style?.background != null ||
              label.style?.inherit == false) {
            return row;
          }
          return ListenableBuilder(
            listenable: controller,
            child: row,
            builder: (context, child) => _maskLabel(
              context,
              child!,
              bandHeight,
              offset: controller.offset - rowCenter,
            ),
          );
        },
      ),
    );
  }

  Widget _buildLabel(
    BuildContext context,
    int index,
    SeedWheelPickerSize size,
    Color ink,
  ) {
    final typography = context.seedTypography;
    final timeLabel = this is TimePickerWheelColumn;
    final style = size == SeedWheelPickerSize.small
        ? typography.t7Medium
        : typography.t10Medium;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: SeedDimension.x4),
      child: Align(
        alignment: alignment,
        child: Text(
          items[index].toString(),
          textScaler: TextScaler.noScaling,
          maxLines: 1,
          softWrap: false,
          overflow: timeLabel ? null : TextOverflow.ellipsis,
          style: style.copyWith(
            color: ink,
            fontFeatures: timeLabel
                ? const [FontFeature.tabularFigures()]
                : null,
          ),
        ),
      ),
    );
  }
}

Widget _maskLabel(
  BuildContext context,
  Widget child,
  double height, {
  double offset = 0,
}) {
  final fg = context.seedColor.fg;
  return ShaderMask(
    blendMode: BlendMode.srcIn,
    shaderCallback: (bounds) {
      final center = bounds.height / 2 + offset;
      final start = ((center - height / 2) / bounds.height).clamp(0.0, 1.0);
      final end = ((center + height / 2) / bounds.height).clamp(0.0, 1.0);
      return LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [fg.disabled, fg.neutral, fg.neutral, fg.disabled],
        stops: [start, start, end, end],
      ).createShader(bounds);
    },
    child: child,
  );
}

/// Internal time-picker column. Its localized labels are also its spoken values.
class TimePickerWheelColumn extends _SeedWheelColumnImpl<String> {
  /// Creates a column of preformatted labels in the time picker's wheel.
  const TimePickerWheelColumn({
    super.id,
    super.valueChangeBehavior,
    required super.items,
    required super.initialIndex,
    required super.index,
    required super.semanticsLabel,
    required super.width,
    super.alignment,
    super.looping,
    super.onChanged,
    super.onStepChanged,
    this.isHour = false,
  }) : super(notifyFullTurns: false);

  /// Whether Home and End should use the web's hour order (1 through 12).
  final bool isHour;
}

/// A SEED Design multi-column vertical wheel picker.
///
/// Features:
/// - 44px item extent per SEED spec
/// - Centered selection indicator band with rounded corners
/// - Scroll fog overlays on top and bottom
/// - Optional haptic feedback on item snapping
class SeedWheelPicker extends StatefulWidget {
  /// Creates a wheel containing one or more [columns].
  ///
  /// [size] defaults to [SeedWheelPickerSize.medium] (220px tall);
  /// [height] overrides the size's height. [showFog] and [showIndicator]
  /// default to true. [enabled] is true and [readOnly] false by default.
  /// [semanticsLabel] labels the overall wheel; each column may have its
  /// own [SeedWheelColumn.semanticsLabel].
  const SeedWheelPicker({
    super.key,
    required this.columns,
    this.size = SeedWheelPickerSize.medium,
    this.height,
    this.showFog = true,
    this.scrollFogSize,
    this.showIndicator = true,
    this.hapticFeedback = true,
    this.enabled = true,
    this.readOnly = false,
    this.semanticsLabel,
  });

  /// The columns of data to display in the wheel picker.
  /// Pass a stable, unique `id` for each column when changing their order.
  final List<SeedWheelColumn> columns;

  /// The size variant of the wheel picker.
  final SeedWheelPickerSize size;

  /// Overall height of the picker. If null, defaults to [SeedWheelPickerSize.height].
  final double? height;

  /// Whether to show the top and bottom fade/fog gradients.
  final bool showFog;

  /// Top and bottom fade depth in logical pixels when [showFog] is true.
  /// Defaults to 40% of the height, capped at three rows.
  final double? scrollFogSize;

  /// Whether to display the centered selection indicator.
  final bool showIndicator;

  /// Whether to request selection haptics when a column settles, true by default.
  ///
  /// Disabling haptics leaves selection and change callbacks active.
  final bool hapticFeedback;

  /// Whether scrolling, item selection and focus are allowed.
  final bool enabled;

  /// Whether the wheel remains visible while selection changes are blocked.
  ///
  /// Defaults to false and combines with each column's read-only state.
  final bool readOnly;

  /// Accessible name of the wheel containing all [columns].
  final String? semanticsLabel;

  /// Resolved picker height: explicit [height] or [size]'s default height.
  double get effectiveHeight => height ?? size.height;

  @override
  State<SeedWheelPicker> createState() => _SeedWheelPickerState();
}

/// Gives a date picker's wheel popover a full-width selection indicator.
class SeedWheelPickerIndicatorScope extends InheritedWidget {
  /// Applies the popover indicator width to descendant wheel pickers.
  const SeedWheelPickerIndicatorScope({super.key, required super.child});

  /// Resolves the horizontal inset for the active wheel surface.
  static double insetOf(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<SeedWheelPickerIndicatorScope>();
    return scope == null ? SeedDimension.x4 : 0;
  }

  @override
  bool updateShouldNotify(SeedWheelPickerIndicatorScope oldWidget) => false;
}

class _SeedWheelPickerState extends State<SeedWheelPicker> {
  late List<SeedWheelColumn> _columns;
  late List<LocalKey> _columnKeys;
  late List<FixedExtentScrollController> _controllers;
  late List<int> _itemCounts;
  late List<int> _selectedIndices;
  late List<int> _committedIndices;
  late List<int> _selectedScrollIndices;
  late List<int> _committedScrollIndices;
  // The displayed first-row fallback does not overwrite an unavailable value.
  late List<Object?> _uncontrolledValues;
  // A controlled value or option count can replace the scroll controller,
  // while the corresponding column remains the same keyboard focus target.
  final Map<LocalKey, FocusNode> _focusNodes = {};
  final Map<FixedExtentScrollController, int> _adjustmentTargets = {};
  // Per-animation identities keep an interrupted move from clearing its successor.
  final Map<FixedExtentScrollController, Object> _externalMoves = {};

  @override
  void initState() {
    super.initState();
    _columns = List.of(widget.columns);
    _columnKeys = _keysForColumns(_columns);
    _controllers = _columns.map((col) {
      return FixedExtentScrollController(
        initialItem: _validIndex(col),
        keepScrollOffset: false,
      );
    }).toList();
    _itemCounts = _columns.map((col) => col.itemCount).toList();
    _selectedIndices = _columns.map(_validIndex).toList();
    _committedIndices = List.of(_selectedIndices);
    _selectedScrollIndices = List.of(_selectedIndices);
    _committedScrollIndices = List.of(_selectedIndices);
    _uncontrolledValues = [for (final col in _columns) col._initialLocalValue];
  }

  int _validIndex(SeedWheelColumn col) => col.itemCount == 0
      ? 0
      : (col.index ?? col.initialIndex).clamp(0, col.itemCount - 1);

  List<LocalKey> _keysForColumns(
    List<SeedWheelColumn> columns, {
    List<SeedWheelColumn> previousColumns = const [],
    List<LocalKey> previousKeys = const [],
  }) {
    final keysByColumn = Map<SeedWheelColumn, Queue<LocalKey>>.identity();
    for (var i = 0; i < previousColumns.length; i++) {
      final column = previousColumns[i];
      if (previousKeys[i] is! ValueKey<String>) {
        (keysByColumn[column] ??= Queue()).addLast(previousKeys[i]);
      }
    }
    // Reserve reused objects' keys before matching fresh columns by position.
    final reusedKeys = [
      for (final column in columns)
        if (keysByColumn[column] case final keys? when keys.isNotEmpty)
          keys.removeFirst()
        else
          null,
    ];
    final reserved = reusedKeys.toSet();
    final keys = <LocalKey>[
      for (var i = 0; i < columns.length; i++)
        if (columns[i]._pickerIdentity?.id case final id?)
          ValueKey<String>(id)
        else if (reusedKeys[i] case final key?)
          key
        else if (i < previousColumns.length &&
            previousKeys[i] is! ValueKey<String> &&
            !reserved.contains(previousKeys[i]))
          previousKeys[i]
        else
          UniqueKey(),
    ];
    assert(keys.toSet().length == keys.length, 'Column IDs must be unique.');
    return keys;
  }

  @override
  void didUpdateWidget(SeedWheelPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldColumns = _columns;
    final oldIndices = {
      for (var i = 0; i < _columnKeys.length; i++) _columnKeys[i]: i,
    };
    // A parent can reorder and reuse the same list for both widget instances.
    _columns = List.of(widget.columns);
    _columnKeys = _keysForColumns(
      _columns,
      previousColumns: oldColumns,
      previousKeys: _columnKeys,
    );
    final oldControllers = _controllers;
    final updatedControllers = <FixedExtentScrollController>[];
    final updatedItemCounts = <int>[];
    final updatedSelections = <int>[];
    final updatedCommits = <int>[];
    final updatedScrollSelections = <int>[];
    final updatedScrollCommits = <int>[];
    final updatedUncontrolledValues = <Object?>[];
    for (var i = 0; i < _columns.length; i++) {
      final column = _columns[i];
      final previousIndex = oldIndices[_columnKeys[i]];
      final previousController = previousIndex == null
          ? null
          : oldControllers[previousIndex];
      final itemCount = column.itemCount;
      // Previous and current typed columns can share a caller-owned list.
      updatedItemCounts.add(itemCount);
      final becameConstrained =
          previousIndex != null &&
          oldWidget.enabled &&
          !oldWidget.readOnly &&
          oldColumns[previousIndex].enabled &&
          !oldColumns[previousIndex].readOnly &&
          (!widget.enabled ||
              widget.readOnly ||
              !column.enabled ||
              column.readOnly);
      final previousColumn = previousIndex == null
          ? null
          : oldColumns[previousIndex];
      final hasPreviousValue =
          column is _SeedWheelColumnImpl &&
          column.preserveInitialSelection &&
          previousIndex != null &&
          previousColumn is _SeedWheelColumnImpl &&
          previousColumn.preserveInitialSelection;
      final preserveValue = hasPreviousValue && column.index == null;
      final optionsChanged =
          preserveValue &&
          (previousColumn.index != null ||
              !column._hasSameOptions(previousColumn));
      final targetIndex = optionsChanged
          ? column._indexOfValueOrFirst(_uncontrolledValues[previousIndex])
          : preserveValue && !becameConstrained
          ? _selectedIndices[previousIndex]
          : becameConstrained && column.index == null && column.itemCount > 0
          ? _committedIndices[previousIndex].clamp(0, column.itemCount - 1)
          : _validIndex(column);
      final sameWheel =
          !optionsChanged &&
          previousIndex != null &&
          itemCount == _itemCounts[previousIndex] &&
          column._loops == oldColumns[previousIndex]._loops &&
          column.effectiveItemExtent(widget.size) ==
              oldColumns[previousIndex].effectiveItemExtent(oldWidget.size);
      final sameTarget =
          sameWheel && targetIndex == _validIndex(oldColumns[previousIndex]);
      final scrolling =
          sameWheel &&
          previousController != null &&
          previousController.hasClients &&
          previousController.position.isScrollingNotifier.value;
      final externalMove =
          sameWheel && _externalMoves.containsKey(previousController);
      final useSmooth =
          column._usesSmoothUpdates && !MediaQuery.disableAnimationsOf(context);
      final updateSmoothly =
          sameWheel &&
          useSmooth &&
          !becameConstrained &&
          itemCount > 0 &&
          (oldColumns[previousIndex].index == null || !sameTarget) &&
          previousController != null &&
          previousController.hasClients &&
          (externalMove || !scrolling);
      final keepSelection =
          sameWheel &&
          (becameConstrained
              ? _committedIndices[previousIndex] == targetIndex
              : (preserveValue
                    ? _selectedIndices[previousIndex] == targetIndex
                    : ((_selectedIndices[previousIndex] == targetIndex &&
                              (column.index != null ||
                                  sameTarget ||
                                  _committedIndices[previousIndex] ==
                                      targetIndex)) ||
                          (sameTarget && column.index == null) ||
                          scrolling)));

      if (previousIndex != null &&
          (updateSmoothly || (keepSelection && (!externalMove || useSmooth)))) {
        // Parent rebuilds must not reset another column's user selection.
        final controller = oldControllers[previousIndex];
        updatedControllers.add(controller);
        updatedSelections.add(_selectedIndices[previousIndex]);
        updatedCommits.add(_committedIndices[previousIndex]);
        updatedScrollSelections.add(_selectedScrollIndices[previousIndex]);
        updatedScrollCommits.add(_committedScrollIndices[previousIndex]);
        if (updateSmoothly) {
          _syncControlledIndex(controller, replaceExternalMove: true);
        }
      } else {
        updatedControllers.add(
          FixedExtentScrollController(
            initialItem: targetIndex,
            keepScrollOffset: false,
          ),
        );
        updatedSelections.add(targetIndex);
        updatedCommits.add(targetIndex);
        updatedScrollSelections.add(targetIndex);
        updatedScrollCommits.add(targetIndex);
      }
      updatedUncontrolledValues.add(
        hasPreviousValue
            ? _uncontrolledValues[previousIndex]
            : column._initialLocalValue,
      );
    }

    // The previous ListWheelScrollView remains attached for this frame.
    for (final controller in oldControllers) {
      if (!updatedControllers.contains(controller)) {
        _adjustmentTargets.remove(controller);
        _externalMoves.remove(controller);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          controller.dispose();
        });
      }
    }
    _controllers = updatedControllers;
    _itemCounts = updatedItemCounts;
    _selectedIndices = updatedSelections;
    _committedIndices = updatedCommits;
    _selectedScrollIndices = updatedScrollSelections;
    _committedScrollIndices = updatedScrollCommits;
    _uncontrolledValues = updatedUncontrolledValues;
    final currentKeys = _columnKeys.toSet();
    for (final key in _focusNodes.keys.toList()) {
      if (!currentKeys.contains(key)) {
        final node = _focusNodes.remove(key)!;
        WidgetsBinding.instance.addPostFrameCallback((_) => node.dispose());
      }
    }
    for (var i = 0; i < _columns.length; i++) {
      final column = _columns[i];
      final previousIndex = oldIndices[_columnKeys[i]];
      if (column.itemCount == 0 ||
          !widget.enabled ||
          widget.readOnly ||
          !column.enabled ||
          column.readOnly) {
        _adjustmentTargets.remove(_controllers[i]);
      }
      final wasEditable =
          previousIndex != null &&
          oldWidget.enabled &&
          !oldWidget.readOnly &&
          oldColumns[previousIndex].enabled &&
          !oldColumns[previousIndex].readOnly;
      final isEditable =
          widget.enabled &&
          !widget.readOnly &&
          column.enabled &&
          !column.readOnly;
      if (wasEditable && !isEditable) {
        // Cancel in-flight movement at the last committed selection.
        _selectedIndices[i] = _committedIndices[i];
        _selectedScrollIndices[i] = _committedScrollIndices[i];
        final controller = _controllers[i];
        final target = _committedScrollIndices[i];
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final columnIndex = _controllers.indexOf(controller);
          if (columnIndex == -1) return;
          final current = _columns[columnIndex];
          if ((!widget.enabled ||
                  widget.readOnly ||
                  !current.enabled ||
                  current.readOnly) &&
              controller.hasClients) {
            controller.jumpToItem(target);
          }
        });
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _settleColumn(
    int columnIndex,
    SeedWheelColumn column,
    FixedExtentScrollController controller,
  ) {
    if (_externalMoves.containsKey(controller)) return;
    if (controller.hasClients &&
        _adjustmentTargets[controller] == controller.selectedItem) {
      _adjustmentTargets.remove(controller);
    }
    final index = _selectedIndices[columnIndex];
    final indexChanged = _committedIndices[columnIndex] != index;
    final stepDelta =
        _selectedScrollIndices[columnIndex] -
        _committedScrollIndices[columnIndex];
    if (indexChanged || (column._loops && stepDelta != 0)) {
      setState(() {
        _committedIndices[columnIndex] = index;
        if (indexChanged && column.index == null) {
          _uncontrolledValues[columnIndex] = column._valueAt(index);
        }
        _committedScrollIndices[columnIndex] =
            _selectedScrollIndices[columnIndex];
      });
      // A full lap still moves the physical origin of the next accessibility
      // step, even without a callback.
      if (indexChanged ||
          (column.onStepChanged != null &&
              (column is! _SeedWheelColumnImpl || column.notifyFullTurns))) {
        if (widget.hapticFeedback) {
          SeedHapticPreset.selection.play();
        }
        column.onStepChanged?.call(index, stepDelta);
        if (indexChanged) {
          column.onChanged?.call(index);
        }
      }
    }
    // A drag can settle on the same row after the parent supplied a new index.
    if (column.index == null || index == _validIndex(column)) return;
    _syncControlledIndex(controller);
  }

  void _syncControlledIndex(
    FixedExtentScrollController controller, {
    bool replaceExternalMove = false,
  }) {
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      if (!mounted) return;
      final columnIndex = _controllers.indexOf(controller);
      final movingExternally = _externalMoves.containsKey(controller);
      if (columnIndex == -1 ||
          !controller.hasClients ||
          (movingExternally && !replaceExternalMove) ||
          (!movingExternally &&
              controller.position.isScrollingNotifier.value)) {
        return;
      }
      final current = _columns[columnIndex];
      if (current.index == null || current.itemCount == 0) return;
      final target = _validIndex(current);
      if (movingExternally
          ? _committedIndices[columnIndex] == target
          : _selectedIndices[columnIndex] == target) {
        return;
      }
      final animate =
          current._usesSmoothUpdates &&
          !MediaQuery.disableAnimationsOf(context);
      var scrollTarget = target;
      if (animate && current._loops) {
        // Resolve the nearest copy of the logical option in the looping wheel.
        final position = controller.selectedItem;
        final forward = (target - position) % current.itemCount;
        scrollTarget = position + forward;
        if (forward * 2 > current.itemCount) {
          scrollTarget -= current.itemCount;
        }
      }
      final willAnimate =
          animate &&
          controller.offset !=
              scrollTarget * current.effectiveItemExtent(widget.size);

      _adjustmentTargets.remove(controller);
      final move = Object();
      _externalMoves[controller] = move;
      setState(() {
        _committedIndices[columnIndex] = target;
        _committedScrollIndices[columnIndex] = scrollTarget;
        if (!willAnimate) {
          _selectedIndices[columnIndex] = target;
          _selectedScrollIndices[columnIndex] = scrollTarget;
        }
      });
      if (willAnimate) {
        controller
            .animateToItem(
              scrollTarget,
              duration: SeedDuration.d3,
              curve: SeedCurves.easing,
            )
            .whenComplete(() {
              if (mounted && identical(_externalMoves[controller], move)) {
                _externalMoves.remove(controller);
              }
            });
      } else {
        controller.jumpToItem(scrollTarget);
        _externalMoves.remove(controller);
      }
    });
    binding.ensureVisualUpdate();
  }

  bool _interruptExternalMove(FixedExtentScrollController controller) {
    if (_externalMoves.remove(controller) == null) return false;
    final columnIndex = _controllers.indexOf(controller);
    if (columnIndex == -1) return false;
    // Future user step deltas start at the currently visible item.
    setState(() {
      _committedIndices[columnIndex] = _selectedIndices[columnIndex];
      _committedScrollIndices[columnIndex] =
          _selectedScrollIndices[columnIndex];
    });
    return true;
  }

  String _spokenValue(SeedWheelColumn column, int index) {
    final value = column.semanticValue(index);
    if (value.trim().isNotEmpty) return value;
    // Flutter requires nonempty spoken values for both ends of an adjustment.
    final position = index + 1;
    final localizations = Localizations.of<MaterialLocalizations>(
      context,
      MaterialLocalizations,
    );
    final number = localizations?.formatDecimal(position) ?? '$position';
    final isKorean = Localizations.maybeLocaleOf(context)?.languageCode == 'ko';
    return isKorean ? '옵션 $number' : 'Option $number';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final itemHeight = _columns.isNotEmpty
        ? _columns.first.effectiveItemExtent(widget.size)
        : widget.size.itemExtent;
    final pickerHeight = widget.effectiveHeight;
    final indicatorInset = SeedWheelPickerIndicatorScope.insetOf(context);
    final fogHeight =
        widget.scrollFogSize ?? (pickerHeight * 0.4).clamp(0.0, itemHeight * 3);

    return Container(
      color: colors.bg.layerFloating,
      height: pickerHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Centered selection indicator band
          if (widget.showIndicator)
            Positioned(
              left: indicatorInset,
              right: indicatorInset,
              height: itemHeight,
              child: Container(
                decoration: BoxDecoration(
                  color: colors.bg.neutralWeak,
                  borderRadius: SeedBorderRadius.r2,
                ),
              ),
            ),

          // Columns
          SeedScrollFogMask(
            size: widget.showFog ? fogHeight : 0,
            child: Semantics(
              label: widget.semanticsLabel,
              enabled: widget.enabled,
              child: ExcludeFocus(
                excluding: !widget.enabled,
                child: MouseRegion(
                  // Inert columns leave pointer input to the parent scroll view.
                  cursor: SystemMouseCursors.basic,
                  hitTestBehavior: HitTestBehavior.translucent,
                  child: _SeedWheelColumns(
                    columns: _columns,
                    keys: _columnKeys,
                    children: List.generate(_columns.length, (colIdx) {
                      final col = _columns[colIdx];
                      final hasItems = col.itemCount > 0;
                      final enabled = widget.enabled && col.enabled && hasItems;
                      final editable =
                          enabled && !widget.readOnly && !col.readOnly;
                      final controller = _controllers[colIdx];
                      final labelColumn =
                          col is _SeedWheelColumnImpl && col._usesLabel
                          ? col
                          : null;
                      final selected = _committedIndices[colIdx];
                      final canIncrease =
                          editable &&
                          (col._loops || selected < col.itemCount - 1);
                      final canDecrease =
                          editable && (col._loops || selected > 0);
                      final focusNode = _focusNodes.putIfAbsent(
                        _columnKeys[colIdx],
                        FocusNode.new,
                      );
                      final canSyncSmoothly = col._usesSmoothUpdates;
                      void syncAfterPointerRelease(PointerEvent _) {
                        final index = _controllers.indexOf(controller);
                        if (index != -1 &&
                            _committedIndices[index] !=
                                _validIndex(_columns[index])) {
                          _syncControlledIndex(controller);
                        }
                      }

                      void startPointerInteraction(PointerEvent event) {
                        if (editable &&
                            event.kind == PointerDeviceKind.mouse &&
                            event.buttons == kPrimaryMouseButton) {
                          focusNode.requestFocus();
                        }
                        _adjustmentTargets.remove(controller);
                        _interruptExternalMove(controller);
                      }

                      int adjustmentOrigin() =>
                          _adjustmentTargets[controller] ??
                          controller.selectedItem;

                      void move(int target, {bool repeat = false}) {
                        if (!editable || !controller.hasClients) return;
                        _interruptExternalMove(controller);
                        final destination = col._loops
                            ? target
                            : target.clamp(0, col.itemCount - 1);
                        _adjustmentTargets[controller] = destination;
                        if (repeat || reduceMotion) {
                          // Repeated keys and reduced motion move immediately.
                          controller.jumpToItem(destination);
                          return;
                        }
                        controller.animateToItem(
                          destination,
                          duration: SeedDuration.d3,
                          curve: SeedCurves.easing,
                        );
                      }

                      void adjust(int delta) {
                        final origin =
                            _adjustmentTargets[controller] ??
                            _committedScrollIndices[colIdx];
                        move(origin + delta);
                      }

                      final columnChild = Semantics(
                        container: true,
                        excludeSemantics: true,
                        slider: hasItems,
                        label: col.semanticsLabel,
                        focusable: enabled,
                        focused: enabled ? focusNode.hasFocus : null,
                        onFocus:
                            enabled &&
                                defaultTargetPlatform != TargetPlatform.iOS
                            ? focusNode.requestFocus
                            : null,
                        value: hasItems ? _spokenValue(col, selected) : null,
                        enabled: enabled,
                        readOnly: widget.readOnly || col.readOnly,
                        increasedValue: canIncrease
                            ? _spokenValue(col, (selected + 1) % col.itemCount)
                            : null,
                        decreasedValue: canDecrease
                            ? _spokenValue(col, (selected - 1) % col.itemCount)
                            : null,
                        onIncrease: canIncrease ? () => adjust(1) : null,
                        onDecrease: canDecrease ? () => adjust(-1) : null,
                        child: Focus(
                          focusNode: focusNode,
                          canRequestFocus: enabled,
                          onFocusChange: (_) => setState(() {}),
                          onKeyEvent: (_, event) {
                            if (event is! KeyDownEvent &&
                                event is! KeyRepeatEvent) {
                              return KeyEventResult.ignored;
                            }
                            final key = event.logicalKey;
                            final horizontal =
                                key == LogicalKeyboardKey.arrowLeft ||
                                key == LogicalKeyboardKey.arrowRight;
                            final vertical =
                                key == LogicalKeyboardKey.arrowDown ||
                                key == LogicalKeyboardKey.arrowUp;
                            final keyboard = HardwareKeyboard.instance;
                            if ((horizontal || vertical) &&
                                (keyboard.isAltPressed ||
                                    keyboard.isControlPressed ||
                                    keyboard.isMetaPressed ||
                                    keyboard.isShiftPressed)) {
                              return KeyEventResult.ignored;
                            }
                            // React keeps the column focused for unhandled
                            // horizontal arrows and for readonly navigation.
                            // Do not let Flutter's directional traversal move
                            // focus to another column or a neighboring control.
                            if (horizontal) {
                              return KeyEventResult.handled;
                            }
                            if (!editable || !controller.hasClients) {
                              return vertical
                                  ? KeyEventResult.handled
                                  : KeyEventResult.ignored;
                            }
                            final current = adjustmentOrigin();
                            int target;
                            if (key == LogicalKeyboardKey.arrowDown) {
                              target = current + 1;
                            } else if (key == LogicalKeyboardKey.arrowUp) {
                              target = current - 1;
                            } else if (key == LogicalKeyboardKey.pageDown) {
                              // React's column scrolls by its 4-row page here.
                              target = current + 4;
                            } else if (key == LogicalKeyboardKey.pageUp) {
                              target = current - 4;
                            } else if (key == LogicalKeyboardKey.home ||
                                key == LogicalKeyboardKey.end) {
                              final end = key == LogicalKeyboardKey.end;
                              target = col._boundary(current, end: end);
                            } else {
                              return KeyEventResult.ignored;
                            }
                            move(target, repeat: event is KeyRepeatEvent);
                            return KeyEventResult.handled;
                          },
                          child: _SeedWheelPointerRegion(
                            editable: editable,
                            child: NotificationListener<ScrollNotification>(
                              onNotification: (notification) {
                                if (notification is ScrollEndNotification &&
                                    notification.depth == 0 &&
                                    editable &&
                                    colIdx < _controllers.length &&
                                    identical(
                                      controller,
                                      _controllers[colIdx],
                                    )) {
                                  _settleColumn(colIdx, col, controller);
                                }
                                return false;
                              },
                              child: Listener(
                                onPointerDown: startPointerInteraction,
                                onPointerPanZoomStart: startPointerInteraction,
                                onPointerUp: canSyncSmoothly
                                    ? syncAfterPointerRelease
                                    : null,
                                onPointerCancel: canSyncSmoothly
                                    ? syncAfterPointerRelease
                                    : null,
                                onPointerPanZoomEnd: canSyncSmoothly
                                    ? syncAfterPointerRelease
                                    : null,
                                onPointerSignal: (_) {
                                  _adjustmentTargets.remove(controller);
                                  if (_interruptExternalMove(controller)) {
                                    _syncControlledIndex(controller);
                                  }
                                },
                                child: ListWheelScrollView.useDelegate(
                                  // A new controller means an externally supplied selection
                                  // or item count changed. Reset the wheel's Scrollable state
                                  // so its old scroll offset cannot override initialItem.
                                  key: ObjectKey(controller),
                                  controller: controller,
                                  itemExtent: col.effectiveItemExtent(
                                    widget.size,
                                  ),
                                  // The official pointer handling also takes mouse.
                                  scrollBehavior:
                                      ScrollConfiguration.of(context).copyWith(
                                        dragDevices: {
                                          ...ScrollConfiguration.of(context)
                                              .dragDevices,
                                          PointerDeviceKind.mouse,
                                        },
                                      ),
                                  // The official wheel is a flat scroller.
                                  perspective: 0.0001,
                                  diameterRatio: 1000,
                                  physics: editable
                                      ? const FixedExtentScrollPhysics()
                                      : const NeverScrollableScrollPhysics(),
                                  onSelectedItemChanged: (scrollIndex) {
                                    if (colIdx >= _controllers.length ||
                                        !identical(
                                          controller,
                                          _controllers[colIdx],
                                        )) {
                                      return;
                                    }
                                    final external = _externalMoves.containsKey(
                                      controller,
                                    );
                                    if (!editable && !external) return;
                                    final prevScrollIndex =
                                        _selectedScrollIndices[colIdx];
                                    final nextIndex = col._loops
                                        ? scrollIndex % col.itemCount
                                        : scrollIndex;
                                    setState(() {
                                      _selectedScrollIndices[colIdx] =
                                          scrollIndex;
                                      _selectedIndices[colIdx] = nextIndex;
                                    });
                                    if (!external &&
                                        col.onIndexChanged != null &&
                                        col.itemCount > 0) {
                                      final step =
                                          scrollIndex >= prevScrollIndex
                                          ? 1
                                          : -1;
                                      for (
                                        var s = prevScrollIndex + step;
                                        step > 0
                                            ? s <= scrollIndex
                                            : s >= scrollIndex;
                                        s += step
                                      ) {
                                        col.onIndexChanged!(
                                          col._loops ? s % col.itemCount : s,
                                        );
                                      }
                                    }
                                  },
                                  childDelegate: ListWheelChildBuilderDelegate(
                                    childCount: col._loops
                                        ? null
                                        : col.itemCount,
                                    builder: (context, scrollIndex) {
                                      final index = col._loops
                                          ? scrollIndex % col.itemCount
                                          : scrollIndex;
                                      final isSelected =
                                          _selectedScrollIndices[colIdx] ==
                                          scrollIndex;
                                      // Wheel slots have a tight itemExtent height. Center
                                      // custom content within the slot, just like defaults.
                                      final item = GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTapUp: editable
                                            ? (details) {
                                                if (!controller.hasClients ||
                                                    controller
                                                        .position
                                                        .isScrollingNotifier
                                                        .value) {
                                                  return;
                                                }
                                                final kind = details.kind;
                                                if (kind ==
                                                        PointerDeviceKind
                                                            .mouse ||
                                                    kind ==
                                                        PointerDeviceKind
                                                            .trackpad) {
                                                  focusNode.requestFocus();
                                                }
                                                if (reduceMotion) {
                                                  controller.jumpToItem(
                                                    scrollIndex,
                                                  );
                                                } else {
                                                  controller.animateToItem(
                                                    scrollIndex,
                                                    duration: SeedDuration.d4,
                                                    curve: SeedCurves.easing,
                                                  );
                                                }
                                              }
                                            : null,
                                        child: Center(
                                          child: labelColumn != null && enabled
                                              ? labelColumn._buildLabel(
                                                  context,
                                                  index,
                                                  widget.size,
                                                  const Color(0xffffffff),
                                                )
                                              : col is _SeedWheelColumnImpl &&
                                                    !col._usesLabel &&
                                                    enabled
                                              ? col._buildCustomItem(
                                                  context,
                                                  index,
                                                  isSelected,
                                                  controller: controller,
                                                  rowCenter:
                                                      scrollIndex *
                                                      col.effectiveItemExtent(
                                                        widget.size,
                                                      ),
                                                  bandHeight: itemHeight,
                                                )
                                              : col.buildItemForSize(
                                                  context,
                                                  index,
                                                  enabled && isSelected,
                                                  widget.size,
                                                ),
                                        ),
                                      );
                                      // Keep the editor's default tap region active
                                      // so a pen down does not dismiss its keyboard.
                                      return TextFieldTapRegion(
                                        enabled: editable,
                                        child: item,
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          // Color the glyphs in viewport coordinates; one tree serves
                          // both sides of the band, hit testing and accessibility.
                          if (labelColumn != null && enabled)
                            _maskLabel(context, columnChild, itemHeight)
                          else
                            columnChild,
                          if (enabled &&
                              focusNode.hasPrimaryFocus &&
                              FocusManager.instance.highlightMode ==
                                  FocusHighlightMode.traditional)
                            Center(
                              child: IgnorePointer(
                                child: Container(
                                  height: itemHeight,
                                  decoration: BoxDecoration(
                                    borderRadius: SeedBorderRadius.r2,
                                    border: Border.all(
                                      color: colors.stroke.focusRing,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    }),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps explicit widths out of the flex pool, while retaining the centered
/// intrinsic group and proportional shrink required by the React TimePicker.
class _SeedWheelPointerRegion extends StatefulWidget {
  const _SeedWheelPointerRegion({required this.editable, required this.child});

  final bool editable;
  final Widget child;

  @override
  State<_SeedWheelPointerRegion> createState() =>
      _SeedWheelPointerRegionState();
}

class _SeedWheelPointerRegionState extends State<_SeedWheelPointerRegion> {
  int? _pressedPointer;

  @override
  void didUpdateWidget(_SeedWheelPointerRegion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.editable) _pressedPointer = null;
  }

  void _releasePointer(PointerEvent event) {
    if (event.pointer == _pressedPointer) {
      setState(() => _pressedPointer = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editable = widget.editable;
    final hitTestBehavior = editable
        ? HitTestBehavior.opaque
        : HitTestBehavior.deferToChild;
    final axisModifiers = ScrollConfiguration.of(context).pointerAxisModifiers;
    return MouseRegion(
      cursor: !editable
          ? MouseCursor.defer
          : _pressedPointer == null
          ? SystemMouseCursors.grab
          : SystemMouseCursors.grabbing,
      opaque: editable,
      hitTestBehavior: hitTestBehavior,
      child: Listener(
        behavior: hitTestBehavior,
        onPointerDown: (event) {
          if (editable &&
              _pressedPointer == null &&
              event.kind == PointerDeviceKind.mouse &&
              event.buttons == kPrimaryMouseButton) {
            setState(() => _pressedPointer = event.pointer);
          }
        },
        onPointerUp: _releasePointer,
        onPointerCancel: _releasePointer,
        onPointerSignal: (event) {
          if (!editable || event is! PointerScrollEvent) return;
          final flipAxes =
              event.kind == PointerDeviceKind.mouse &&
              HardwareKeyboard.instance.logicalKeysPressed.any(
                axisModifiers.contains,
              );
          final delta = flipAxes ? event.scrollDelta.dx : event.scrollDelta.dy;
          if (delta == 0) return;
          // A movable Scrollable registers first. At an edge, claim its
          // vertical signal before an ancestor or the browser can scroll.
          GestureBinding.instance.pointerSignalResolver.register(
            event,
            (event) => event.respond(allowPlatformDefault: false),
          );
        },
        child: IgnorePointer(ignoring: !editable, child: widget.child),
      ),
    );
  }
}

class _SeedWheelColumns extends StatelessWidget {
  const _SeedWheelColumns({
    required this.columns,
    required this.keys,
    required this.children,
  });
  final List<SeedWheelColumn> columns;
  final List<LocalKey> keys;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final fixedWidth = columns.fold<double>(
        0,
        (sum, column) => sum + (column.width ?? 0),
      );
      final scale =
          constraints.hasBoundedWidth && fixedWidth > constraints.maxWidth
          ? constraints.maxWidth / fixedWidth
          : 1.0;
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Keep the same keyed wrapper when a column moves or changes width.
          for (var i = 0; i < columns.length; i++)
            Expanded(
              key: keys[i],
              flex: columns[i].width == null ? columns[i].flex : 0,
              child: SizedBox(
                width: columns[i].width == null
                    ? null
                    : columns[i].width! * scale,
                child: children[i],
              ),
            ),
        ],
      );
    },
  );
}
