import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import 'spa_types.dart';

/// Demonstrations corresponding to the display-related Stackflow activities.
/// The parent SPA shell owns navigation and the top bar.
Widget? buildDisplayPage(
  String activity,
  BuildContext context, {
  required SpaNavigate navigate,
  required VoidCallback goBack,
  Object? arguments,
}) {
  switch (activity) {
    case 'ActivityActionButton':
    case 'ActivityToggleButton':
    case 'ActivityReactionButton':
    case 'ActivityChipButton':
    case 'ActivityChipToggle':
    case 'ActivityAvatar':
    case 'ActivityAvatarStack':
      return _VariantPage(activity: activity);
    case 'ActivityBadge':
      return const _BadgePage();
    case 'ActivityTagGroup':
      return const _TagGroupPage();
    case 'ActivityMannerTempLevel':
      return const _MannerTempPage();
    case 'ActivityAccordion':
      return const _AccordionPage();
    case 'ActivityResultSection':
      return const _ResultPage();
    case 'ActivityScaleFeedback':
      return const _ScaleFeedbackPage();
    case 'ActivityTypographyScale':
      return const _TypographyPage();
    case 'ActivityPartialDarkMode':
      return const _PartialDarkPage();
    default:
      return null;
  }
}

Widget _scroll(
  Widget child, {
  EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(16, 16, 16, 32),
}) => ListView(padding: padding, children: [child]);

Widget _readingLine(BuildContext context, String text) => Text(
  text,
  style: context.seedTypography.t2Regular.copyWith(
    color: context.seedColor.fg.neutralMuted,
  ),
);

Widget _sizeHeader(BuildContext context, String name, String size) => Row(
  crossAxisAlignment: CrossAxisAlignment.end,
  children: [
    Flexible(
      child: Text(name, softWrap: true, style: context.seedTypography.t4Bold),
    ),
    const SizedBox(width: 6),
    // React HStack's text items may shrink/wrap within the available width.
    // A fixed-intrinsic trailing token label overflows at 320px/large fonts.
    Flexible(
      child: Text(
        size,
        softWrap: true,
        style: context.seedTypography.t2Regular.copyWith(
          color: context.seedColor.fg.neutralMuted,
        ),
      ),
    ),
  ],
);

Widget _namedSection(
  BuildContext context,
  String name,
  TextStyle style,
  Widget content,
) => Padding(
  padding: const EdgeInsets.only(bottom: 8),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: _sizeHeader(
          context,
          name,
          '${style.fontSize!.toStringAsFixed(0)}px / '
          '${(style.fontSize! * style.height!).toStringAsFixed(0)}px',
        ),
      ),
      content,
    ],
  ),
);

Widget _stage(BuildContext context, Widget child) => Container(
  width: double.infinity,
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(
    color: context.seedColor.bg.layerDefault,
    border: Border.all(color: context.seedColor.stroke.neutralWeak),
    borderRadius: BorderRadius.circular(12),
  ),
  child: child,
);

Widget _scaleStage(
  BuildContext context,
  Widget child, {
  Key? key,
  Key? stageKey,
  bool failure = false,
  bool concentric = false,
}) => SizedBox(
  key: stageKey,
  width: double.infinity,
  child: _ScaleSurface(
    key: key,
    radius: 12,
    failure: failure,
    color: context.seedColor.bg.layerDefault,
    child: Padding(
      // ScaleFeedbackPlayground.css.ts: stage uses x4 on every side while
      // stageConcentric gives full-bleed List rows only x1_5 vertically.
      padding: concentric
          ? const EdgeInsets.symmetric(vertical: SeedDimension.x1_5)
          : const EdgeInsets.all(SeedDimension.x4),
      child: child,
    ),
  ),
);

/// The playground's 1px surface; "misconfigured" specimens are dashed red.
class _ScaleSurface extends StatelessWidget {
  const _ScaleSurface({
    super.key,
    required this.child,
    required this.color,
    this.radius = 8,
    this.failure = false,
  });

  final Widget child;
  final Color color;
  final double radius;
  final bool failure;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 200),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: failure
          ? null
          : Border.all(color: context.seedColor.stroke.neutralMuted),
    ),
    child: failure
        ? CustomPaint(
            foregroundPainter: _DashedBorderPainter(
              context.seedColor.stroke.criticalSolid,
              radius,
            ),
            child: child,
          )
        : child,
  );
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final rect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.5),
      Radius.circular(radius),
    );
    for (final metric in (Path()..addRRect(rect)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 6) {
        canvas.drawPath(metric.extractPath(d, d + 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color || old.radius != radius;
}

Widget _scaleLabel(BuildContext context, String label) => _ScaleSurface(
  color: context.seedColor.bg.layerDefault,
  child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    constraints: const BoxConstraints(minHeight: 48),
    alignment: Alignment.center,
    child: Text(label, style: context.seedTypography.t6Bold),
  ),
);

/// Tests the hand-written scaling equation separately from SeedPressable.
/// 2 / max(height, width / 4, 24) matches the recipe's distance rule.
class _ManualScalePressable extends StatefulWidget {
  const _ManualScalePressable({required this.label});
  final String label;

  @override
  State<_ManualScalePressable> createState() => _ManualScalePressableState();
}

class _ManualScalePressableState extends State<_ManualScalePressable> {
  bool _pressed = false;
  void _update(bool next) {
    if (mounted && _pressed != next) setState(() => _pressed = next);
  }

  @override
  Widget build(BuildContext context) {
    final width = (widget.label.runes.length * 10 + 28).toDouble();
    final ratio = 1 - 2 / math.max(38, math.max(width / 4, 24));
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _update(true),
      onTapUp: (_) => _update(false),
      onTapCancel: () => _update(false),
      child: AnimatedScale(
        scale: _pressed ? ratio : 1,
        duration: const Duration(milliseconds: 100),
        child: _scaleLabel(context, widget.label),
      ),
    );
  }
}

class _MeasureOnlyPressable extends StatefulWidget {
  const _MeasureOnlyPressable();

  @override
  State<_MeasureOnlyPressable> createState() => _MeasureOnlyPressableState();
}

class _MeasureOnlyPressableState extends State<_MeasureOnlyPressable> {
  final _node = GlobalKey();
  Size? _lastSize;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) {
      final render = _node.currentContext?.findRenderObject();
      if (render is RenderBox) _lastSize = render.size;
      setState(() => _pressed = true);
    },
    onPointerUp: (_) => setState(() => _pressed = false),
    onPointerCancel: (_) => setState(() => _pressed = false),
    child: _ScaleSurface(
      key: _node,
      failure: true,
      color: _pressed
          ? context.seedColor.bg.layerDefaultPressed
          : context.seedColor.bg.layerDefault,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        child: Text(
          'ref만',
          style: context.seedTypography.t6Bold,
          semanticsLabel: _lastSize == null
              ? 'ref만, 크기 미측정'
              : 'ref만, 폭 ${_lastSize!.width.round()}px 측정됨',
        ),
      ),
    ),
  );
}

const _avatarUrls = [
  'https://avatars.githubusercontent.com/u/54893898?v=4',
  'https://avatars.githubusercontent.com/u/102206520?v=4',
  'https://avatars.githubusercontent.com/u/56245920?v=4',
];

const _avatarSizes = [
  SeedAvatarSize.size20,
  SeedAvatarSize.size24,
  SeedAvatarSize.size36,
  SeedAvatarSize.size42,
  SeedAvatarSize.size48,
  SeedAvatarSize.size56,
  SeedAvatarSize.size64,
  SeedAvatarSize.size80,
  SeedAvatarSize.size96,
  SeedAvatarSize.size108,
];

// ComponentAnalyzer uses one preference provider across React activities.
// Scope this Flutter preference to the owning Navigator, not to a global
// process singleton, so a newly created SPA starts with grid disabled.
final _sharedDisplayGrid = Expando<bool>('stackflow-show-grid');
const _gridLabel = '그리드 표시';

typedef _VariantSpec = ({
  String variant,
  String size,
  String layout,
  String avatarSize,
});

class _VariantPage extends StatefulWidget {
  const _VariantPage({required this.activity});
  final String activity;

  @override
  State<_VariantPage> createState() => _VariantPageState();
}

class _VariantPageState extends State<_VariantPage> {
  String variant = 'brandSolid';
  String size = 'medium';
  String layout = 'withText';
  String avatarSize = '64';
  final Map<_VariantSpec, bool> _pressed = {};
  bool showGrid = false;
  bool _loadedGrid = false;
  bool enabled = true;
  bool loading = false;

  bool get _isAction => widget.activity == 'ActivityActionButton';
  bool get _isToggle => widget.activity == 'ActivityToggleButton';
  bool get _isReaction => widget.activity == 'ActivityReactionButton';
  bool get _isChip => widget.activity.startsWith('ActivityChip');

  bool get _isAvatar => widget.activity.startsWith('ActivityAvatar');

  // Only values in the React recipe maps are listed here. Flutter avatar
  // compatibility aliases (small, medium, large, xlarge) are not extra sizes.
  List<String> get _variants => _isAction
      ? const [
          'brandSolid',
          'neutralSolid',
          'neutralWeak',
          'criticalSolid',
          'brandOutline',
          'neutralOutline',
          'ghost',
        ]
      : _isToggle
      ? SeedToggleButtonVariant.values.map((item) => item.name).toList()
      : _isChip
      ? SeedChipVariant.values.map((item) => item.name).toList()
      : const [];

  List<String> get _sizes => _isAction
      ? SeedButtonSize.values.map((item) => item.name).toList()
      : _isToggle
      ? SeedToggleButtonSize.values.map((item) => item.name).toList()
      : _isReaction
      ? SeedReactionButtonSize.values.map((item) => item.name).toList()
      : _isChip
      ? const ['large', 'medium', 'small']
      : const [];

  List<String> get _avatarSizeOptions =>
      _avatarSizes.map((item) => item.dimension.toStringAsFixed(0)).toList();

  List<String> get _layouts =>
      _isChip ? const ['iconOnly', 'withText'] : const ['withText', 'iconOnly'];

  List<String> _expand(String selected, List<String> official) =>
      selected == 'ALL' ? official : [selected];

  List<_VariantSpec> _combinations() {
    if (_isAvatar) {
      return [
        for (final item in _expand(avatarSize, _avatarSizeOptions))
          (variant: variant, size: size, layout: layout, avatarSize: item),
      ];
    }
    return [
      for (final itemVariant
          in _variants.isEmpty ? [variant] : _expand(variant, _variants))
        for (final itemSize in _expand(size, _sizes))
          for (final itemLayout
              in _isAction || _isChip ? _expand(layout, _layouts) : [layout])
            (
              variant: itemVariant,
              size: itemSize,
              layout: itemLayout,
              avatarSize: avatarSize,
            ),
    ];
  }

  int get _reactColumns {
    // Matches getGridColumnCount: the last dimension set to ALL determines
    // the React showcase's preferred column count.
    if (_isAvatar && avatarSize == 'ALL') return _avatarSizes.length;
    if ((_isAction || _isChip) && layout == 'ALL') return 2;
    if (_sizes.isNotEmpty && size == 'ALL') return _sizes.length;
    if (_variants.isNotEmpty && variant == 'ALL') return _variants.length;
    return 1;
  }

  String _specLabel(_VariantSpec spec) {
    if (_isAvatar) return 'size: ${spec.avatarSize}';
    final parts = <String>[
      if (_variants.isNotEmpty) 'variant: ${spec.variant}',
      'size: ${spec.size}',
      if (_isAction || _isChip) 'layout: ${spec.layout}',
    ];
    return parts.join('\n');
  }

  @override
  void initState() {
    super.initState();
    if (widget.activity == 'ActivityActionButton') size = 'xsmall';
    if (widget.activity == 'ActivityToggleButton' ||
        widget.activity == 'ActivityReactionButton') {
      size = 'small';
    }
    if (widget.activity.startsWith('ActivityChip')) variant = 'solid';
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loadedGrid) {
      showGrid = _sharedDisplayGrid[Navigator.of(context)] ?? false;
      _loadedGrid = true;
    }
  }

  void _setShowGrid(bool next) {
    _sharedDisplayGrid[Navigator.of(context)] = next;
    setState(() => showGrid = next);
  }

  Widget _choose(
    String title,
    String value,
    List<String> options,
    ValueChanged<String> onChanged,
  ) {
    return _analyzerControlRow(
      context,
      title,
      _analyzerSelect(
        value: value,
        options: {for (final option in options) option: option, 'ALL': 'All'},
        onChanged: (next) {
          setState(() {
            onChanged(next);
            // React's ComponentAnalyzer keys each preview by the full
            // variant tuple. A key that leaves
            // the showcase unmounts and loses its local pressed state.
            // Keep only keys still rendered (including when switching to
            // or from ALL, where some keyed children remain mounted).
            final active = _combinations().toSet();
            _pressed.removeWhere((spec, _) => !active.contains(spec));
          });
        },
      ),
    );
  }

  Widget _preview(_VariantSpec spec) {
    final isPressed = _pressed[spec] ?? false;
    void changePressed(bool next) => setState(() => _pressed[spec] = next);
    switch (widget.activity) {
      case 'ActivityActionButton':
        final buttonSize = SeedButtonSize.values.byName(spec.size);
        final buttonVariant = SeedButtonVariant.values.byName(spec.variant);
        if (spec.layout == 'iconOnly') {
          return SeedButton.iconOnly(
            icon: const Icon(Icons.add),
            onPressed: () {},
            size: buttonSize,
            variant: buttonVariant,
            loading: loading,
            enabled: enabled,
            semanticsLabel: '추가',
          );
        }
        return SeedButton(
          label: '야옹',
          prefixIcon: const Icon(Icons.add),
          suffixIcon: const Icon(Icons.keyboard_arrow_down),
          onPressed: () {},
          size: buttonSize,
          variant: buttonVariant,
          loading: loading,
          enabled: enabled,
        );
      case 'ActivityToggleButton':
        return SeedToggleButton(
          pressed: isPressed,
          onPressedChange: changePressed,
          prefixIcon: const Icon(Icons.thumb_up),
          label: 'Like',
          variant: SeedToggleButtonVariant.values.byName(spec.variant),
          size: SeedToggleButtonSize.values.byName(spec.size),
          loading: loading,
          enabled: enabled,
        );
      case 'ActivityReactionButton':
        return SeedReactionButton(
          pressed: isPressed,
          onPressedChange: changePressed,
          prefixIcon: _SolidSmileIcon(
            dimension: spec.size == 'small' ? 16 : 20,
          ),
          label: '야옹쓰',
          count: 10,
          size: SeedReactionButtonSize.values.byName(spec.size),
          loading: loading,
          enabled: enabled,
        );
      case 'ActivityChipButton':
      case 'ActivityChipToggle':
        final chipSize = SeedChipSize.values.byName(spec.size);
        final chipVariant = SeedChipVariant.values.byName(spec.variant);
        final isToggle = widget.activity == 'ActivityChipToggle';
        if (spec.layout == 'iconOnly') {
          return SeedChip.iconOnly(
            icon: const Icon(Icons.add),
            semanticsLabel: '추가',
            size: chipSize,
            variant: chipVariant,
            enabled: enabled,
            checked: isToggle ? isPressed : null,
            onCheckedChange: isToggle ? changePressed : null,
            onPressed: isToggle ? null : () {},
          );
        }
        return SeedChip(
          label: '야옹',
          size: chipSize,
          variant: chipVariant,
          enabled: enabled,
          checked: isToggle ? isPressed : null,
          onCheckedChange: isToggle ? changePressed : null,
          onPressed: isToggle ? null : () {},
        );
      case 'ActivityAvatar':
        return SeedAvatar(
          size: _avatarSizes.firstWhere(
            (item) => item.dimension.toStringAsFixed(0) == spec.avatarSize,
          ),
          image: NetworkImage(_avatarUrls[0]),
          badge: const SizedBox(
            width: 20,
            height: 20,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black,
                shape: BoxShape.circle,
              ),
            ),
          ),
        );
      case 'ActivityAvatarStack':
        final currentSize = _avatarSizes.firstWhere(
          (item) => item.dimension.toStringAsFixed(0) == spec.avatarSize,
        );
        return SeedAvatarStack(
          size: currentSize,
          children: [
            SeedAvatar.inheritSize(image: NetworkImage(_avatarUrls[0])),
            SeedAvatar.inheritSize(image: NetworkImage(_avatarUrls[1])),
            SeedAvatar(
              image: NetworkImage(_avatarUrls[2]),
              size: SeedAvatarSize.size36,
            ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _previewTile(_VariantSpec spec) => Semantics(
    container: true,
    label: _specLabel(spec),
    child: Align(alignment: Alignment.topLeft, child: _preview(spec)),
  );

  @override
  Widget build(BuildContext context) {
    final combinations = _combinations();
    final columns = _reactColumns;
    return _DisplayAnalyzer(
      showGrid: showGrid,
      preview: combinations.length == 1
          ? _previewTile(combinations.single)
          : IntrinsicWidth(
              child: Table(
                defaultColumnWidth: const IntrinsicColumnWidth(flex: 1),
                defaultVerticalAlignment: TableCellVerticalAlignment.top,
                children: [
                  for (var row = 0; row < combinations.length; row += columns)
                    TableRow(
                      children: [
                        for (var col = 0; col < columns; col++)
                          Padding(
                            padding: EdgeInsetsDirectional.only(
                              end: col == columns - 1 ? 0 : SeedDimension.x4,
                              bottom: row + columns < combinations.length
                                  ? SeedDimension.x4
                                  : 0,
                            ),
                            child: row + col < combinations.length
                                ? _previewTile(combinations[row + col])
                                : const SizedBox.shrink(),
                          ),
                      ],
                    ),
                ],
              ),
            ),
      controls: [
        _analyzerControlRow(
          context,
          _gridLabel,
          SeedSwitch(
            size: SeedSwitchSize.size24,
            checked: showGrid,
            onCheckedChange: _setShowGrid,
            semanticsLabel: _gridLabel,
          ),
        ),
        if (_variants.isNotEmpty)
          _choose('variant', variant, _variants, (v) => variant = v),
        if (_sizes.isNotEmpty) _choose('size', size, _sizes, (v) => size = v),
        if (_isAction || _isChip)
          _choose('layout', layout, _layouts, (v) => layout = v),
        if (_isAvatar)
          _choose(
            'size',
            avatarSize,
            _avatarSizeOptions,
            (v) => avatarSize = v,
          ),
      ],
    );
  }
}

Widget _analyzerControlRow(BuildContext context, String title, Widget control) {
  final label = Text(title, style: context.seedTypography.t5Bold);
  return Container(
    constraints: const BoxConstraints(minHeight: SeedDimension.x13),
    padding: const EdgeInsets.symmetric(horizontal: SeedDimension.x4),
    decoration: BoxDecoration(
      border: Border(
        bottom: BorderSide(color: context.seedColor.stroke.neutralMuted),
      ),
    ),
    child: Row(
      children: [
        Expanded(
          child: control is SeedSwitch && control.semanticsLabel == title
              ? ExcludeSemantics(child: label)
              : label,
        ),
        if (control is DropdownButton<Object>)
          Expanded(child: control)
        else
          control,
      ],
    ),
  );
}

Widget _analyzerSelect<T>({
  required T value,
  required Map<T, String> options,
  required ValueChanged<T> onChanged,
}) => DropdownButton<T>(
  value: value,
  isExpanded: true,
  isDense: true,
  alignment: AlignmentDirectional.centerEnd,
  underline: const SizedBox.shrink(),
  selectedItemBuilder: (context) => [
    for (final label in options.values)
      Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
  ],
  items: [
    for (final entry in options.entries)
      DropdownMenuItem(
        value: entry.key,
        child: Text(entry.value, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
  ],
  onChanged: (next) {
    if (next != null) onChanged(next);
  },
);

class _DisplayAnalyzer extends StatelessWidget {
  const _DisplayAnalyzer({
    required this.showGrid,
    required this.preview,
    required this.controls,
  });

  final bool showGrid;
  final Widget preview;
  final List<Widget> controls;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    minimum: EdgeInsets.only(
      bottom: MediaQuery.systemGestureInsetsOf(context).bottom,
    ),
    child: LayoutBuilder(
      builder: (context, bounds) {
        final gap = math.min(SeedDimension.x2, bounds.maxHeight);
        final availableHeight = bounds.maxHeight - gap;
        const previewRowHeight = SeedDimension.x12 + 2 * SeedDimension.x4;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (showGrid)
                    const IgnorePointer(
                      child: CustomPaint(painter: _ShowcaseGridPainter()),
                    ),
                  LayoutBuilder(
                    builder: (context, viewport) {
                      final wide =
                          viewport.maxWidth >= SeedBreakpoint.sm.minWidth;
                      return SingleChildScrollView(
                        key: const ValueKey('analyzer-preview'),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minWidth: viewport.maxWidth,
                              minHeight: wide ? viewport.maxHeight : 0,
                            ),
                            child: Align(
                              alignment: wide
                                  ? Alignment.center
                                  : AlignmentDirectional.topStart,
                              child: Padding(
                                padding: const EdgeInsets.all(SeedDimension.x4),
                                child: preview,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            SizedBox(height: gap),
            ConstrainedBox(
              constraints: BoxConstraints(
                // Reserve room for a specimen in short windows. If the
                // entire window is tiny, share the space with the controls.
                maxHeight: math.max(
                  availableHeight - previewRowHeight,
                  availableHeight / 2,
                ),
              ),
              child: Material(
                color: context.seedColor.bg.layerDefault,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: context.seedColor.stroke.neutralMuted,
                      ),
                    ),
                  ),
                  child: SingleChildScrollView(
                    key: const ValueKey('analyzer-controls'),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: controls,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _ShowcaseGridPainter extends CustomPainter {
  const _ShowcaseGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // ComponentShowcase.css.ts: a 16px phase offset, 64px strong grid,
    // 16px fine grid; both use fixed gray (130,130,130).
    for (var x = 16.0; x <= size.width; x += 16) {
      final major = (x - 16).round() % 64 == 0;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = Color.fromRGBO(130, 130, 130, major ? 0.5 : 0.25)
          ..strokeWidth = 1,
      );
    }
    for (var y = 16.0; y <= size.height; y += 16) {
      final major = (y - 16).round() % 64 == 0;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = Color.fromRGBO(130, 130, 130, major ? 0.5 : 0.25)
          ..strokeWidth = 1,
      );
    }
  }

  @override
  bool shouldRepaint(_ShowcaseGridPainter oldDelegate) => false;
}

/// React uses IconFaceSmileCircleFill, whose face is a solid disc with
/// reversed eyes and smile. Material's outlined face is visually different.
class _SolidSmileIcon extends StatelessWidget {
  const _SolidSmileIcon({required this.dimension});
  final double dimension;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: dimension,
    child: CustomPaint(
      painter: _SolidSmilePainter(IconTheme.of(context).color ?? Colors.black),
    ),
  );
}

class _SolidSmilePainter extends CustomPainter {
  const _SolidSmilePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 16, size.height / 16);
    canvas.drawCircle(const Offset(8, 8), 7.75, Paint()..color = color);
    final details = Paint()..color = Colors.white;
    canvas.drawCircle(const Offset(5.6, 6.4), 0.9, details);
    canvas.drawCircle(const Offset(10.4, 6.4), 0.9, details);
    canvas.drawArc(
      const Rect.fromLTWH(4.4, 5.0, 7.2, 6.8),
      0.15,
      math.pi - 0.3,
      false,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 1.25
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SolidSmilePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _BadgePage extends StatelessWidget {
  const _BadgePage();

  Widget _badgeSection(BuildContext context, String title, Widget child) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: context.seedTypography.t4Bold),
            const SizedBox(height: 16),
            child,
          ],
        ),
      );

  Widget _badgeSubheading(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      title,
      style: context.seedTypography.t2Medium.copyWith(
        color: context.seedColor.fg.neutralMuted,
      ),
    ),
  );

  void _showHelp(BuildContext context, String title, String detail) {
    showSeedBottomSheet<void>(
      context: context,
      child: SeedBottomSheet(
        title: title,
        description: '집주인이 직접 등록한 매물에 표시돼요.',
        content: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(detail),
        ),
        footer: Builder(
          builder: (sheetContext) => Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: SeedButton(
                label: '확인',
                onPressed: () => Navigator.of(sheetContext).pop(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _badgeSheetAction(BuildContext context, String description) =>
      SeedBadgeAction(
        semanticsLabel: '집주인 인증 안내',
        onPressed: () => _showHelp(context, '집주인 인증 매물', description),
        child: const Icon(Icons.help_outline),
      );

  // Official ActivityBadge uses HelpBubbleTooltipTrigger: a hover/focus
  // tooltip without a close button.
  Widget _badgeTooltip(String title) => SeedHelpBubbleTooltip(
    title: title,
    child: SeedBadgeAction(
      semanticsLabel: '도움말',
      onPressed: () {},
      child: const Icon(Icons.help_outline),
    ),
  );

  @override
  Widget build(BuildContext context) {
    const lorem = 'Est eiusmod sit do minim sunt incididunt aliqua et sit.';
    return _scroll(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final size in SeedBadgeSize.values)
            _badgeSection(
              context,
              size.name,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (size == SeedBadgeSize.medium ? 't1 ' : 't2 ') + lorem,
                    style: size == SeedBadgeSize.medium
                        ? context.seedTypography.t1Bold
                        : context.seedTypography.t2Bold,
                  ),
                  const SizedBox(height: 16),
                  for (final prefix in [false, true]) ...[
                    if (prefix) _badgeSubheading(context, 'Prefix'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final variant in [
                          SeedBadgeVariant.weak,
                          SeedBadgeVariant.solid,
                          SeedBadgeVariant.outline,
                        ])
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final tone in SeedBadgeTone.values)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: SeedBadge(
                                    label: prefix
                                        ? '관심 등록'
                                        : '${size == SeedBadgeSize.medium ? 't1' : 't2'} $lorem',
                                    size: size,
                                    variant: variant,
                                    tone: tone,
                                    prefix: prefix
                                        ? const Icon(Icons.favorite)
                                        : null,
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  _badgeSubheading(context, 'Action'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SeedBadge(
                        label: '판매 완료',
                        size: size,
                        variant: SeedBadgeVariant.weak,
                        action: _badgeTooltip('판매 완료된 상품이에요'),
                      ),
                      SeedBadge(
                        label: '집주인',
                        size: size,
                        variant: SeedBadgeVariant.outline,
                        action: _badgeSheetAction(
                          context,
                          '매물을 올린 사람이 집주인임을 확인할 수 있어, 중개소에서 등록한 매물과 구분할 수 있어요.',
                        ),
                      ),
                      SeedBadge(
                        label: '관심 등록',
                        size: size,
                        variant: SeedBadgeVariant.solid,
                        tone: SeedBadgeTone.brand,
                        prefix: const Icon(Icons.favorite),
                        action: _badgeTooltip('관심 등록한 이웃이 많은 상품이에요'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _badgeSubheading(context, 'Truncate'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SeedBadge(label: lorem, size: size, maxWidth: 120),
                      SeedBadge(
                        label: lorem,
                        size: size,
                        maxWidth: 160,
                        prefix: const Icon(Icons.favorite),
                        action: _badgeTooltip(lorem),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TagGroupPage extends StatelessWidget {
  const _TagGroupPage();

  static const _items = [
    SeedTagItem(label: '광고', suffix: Icon(Icons.campaign)),
    SeedTagItem(label: '끌올 3시간 전'),
    SeedTagItem(label: '서초4동', icon: Icon(Icons.location_pin)),
  ];

  @override
  Widget build(BuildContext context) => _scroll(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, size) in SeedTagGroupSize.values.indexed) ...[
          if (index > 0) const SizedBox(height: SeedDimension.x6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(size.name, style: context.seedTypography.t4Bold),
              const SizedBox(height: SeedDimension.x3),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Default',
                    style: context.seedTypography.t2Medium.copyWith(
                      color: context.seedColor.fg.neutralMuted,
                    ),
                  ),
                  const SizedBox(height: SeedDimension.x1),
                  SeedTagGroup(
                    size: size,
                    tone: SeedTagTone.neutralSubtle,
                    items: _items,
                  ),
                ],
              ),
              const SizedBox(height: SeedDimension.x3),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Truncate',
                      style: context.seedTypography.t2Medium.copyWith(
                        color: context.seedColor.fg.neutralMuted,
                      ),
                    ),
                    const SizedBox(height: SeedDimension.x1),
                    SeedTagGroup(
                      size: size,
                      tone: SeedTagTone.neutralSubtle,
                      truncate: true,
                      items: _items,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    ),
    padding: const EdgeInsets.all(SeedDimension.x4),
  );
}

class _MannerTempPage extends StatefulWidget {
  const _MannerTempPage();

  @override
  State<_MannerTempPage> createState() => _MannerTempPageState();
}

class _MannerTempPageState extends State<_MannerTempPage> {
  int? level = 1;
  bool showGrid = false;
  bool _loadedGrid = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loadedGrid) {
      showGrid = _sharedDisplayGrid[Navigator.of(context)] ?? false;
      _loadedGrid = true;
    }
  }

  void _setShowGrid(bool next) {
    _sharedDisplayGrid[Navigator.of(context)] = next;
    setState(() => showGrid = next);
  }

  @override
  Widget build(BuildContext context) => _DisplayAnalyzer(
    showGrid: showGrid,
    preview: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: SeedDimension.x4,
      children: [
        for (final current
            in level == null ? List.generate(10, (i) => i + 1) : [level!])
          SeedMannerTempBadge(temperature: 36.5, level: current),
      ],
    ),
    controls: [
      _analyzerControlRow(
        context,
        '그리드 표시',
        SeedSwitch(
          size: SeedSwitchSize.size24,
          checked: showGrid,
          onCheckedChange: _setShowGrid,
        ),
      ),
      _analyzerControlRow(
        context,
        'level',
        _analyzerSelect(
          value: level ?? 0,
          options: {
            for (var value = 1; value <= 10; value++) value: 'l$value',
            0: 'All',
          },
          onChanged: (value) =>
              setState(() => level = value == 0 ? null : value),
        ),
      ),
    ],
  );
}

const _faq = [
  (
    'service',
    '당근마켓은 어떤 서비스인가요?',
    null,
    '당근마켓은 동네 이웃 간의 중고거래를 돕는 플랫폼입니다. 가까운 이웃과 직거래로 안전하게 거래할 수 있어요.',
  ),
  (
    'safety',
    '안전하게 거래하는 방법이 있나요?',
    '직거래 안전 가이드',
    '공공장소에서 만나거나 안전거래 서비스를 이용해 보세요. 상품을 직접 확인하고 거래하는 것을 권장합니다.',
  ),
  (
    'manner-temp',
    '매너온도는 무엇인가요?',
    null,
    '매너온도는 당근마켓 회원들의 거래 매너를 수치화한 지표입니다. 좋은 거래 경험을 쌓을수록 온도가 올라갑니다.',
  ),
];

class _AccordionPage extends StatelessWidget {
  const _AccordionPage();

  Widget _faqSection(
    BuildContext context, {
    required String title,
    required String description,
    required SeedAccordionVariant variant,
    required bool multiple,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: _stage(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.seedTypography.t5Bold),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: context.seedTypography.t3Regular.copyWith(
                        color: context.seedColor.fg.neutralMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                key: ValueKey('accordion-variant-${variant.name}'),
                padding: const EdgeInsets.symmetric(
                  horizontal: SeedDimension.x2,
                  vertical: SeedDimension.x1,
                ),
                decoration: BoxDecoration(
                  color: context.seedColor.bg.layerBasement,
                  borderRadius: SeedBorderRadius.r2,
                ),
                child: Text(
                  variant.name,
                  style: context.seedTypography.t2Bold.copyWith(
                    color: context.seedColor.fg.neutralMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SeedAccordion(
            variant: variant,
            multiple: multiple,
            items: [
              for (final faq in _faq)
                SeedAccordionItem(
                  value: faq.$1,
                  title: faq.$2,
                  description: faq.$3,
                  content: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    child: Text(
                      faq.$4,
                      style: context.seedTypography.t4Regular.copyWith(
                        color: context.seedColor.fg.neutralMuted,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => _scroll(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _faqSection(
          context,
          title: 'Inline',
          description: '여러 항목을 동시에 열 수 있는 기본 accordion 예시입니다.',
          variant: SeedAccordionVariant.inline,
          multiple: true,
        ),
        _faqSection(
          context,
          title: 'Separated',
          description: '카드형 항목을 하나씩 열고 닫는 accordion 예시입니다.',
          variant: SeedAccordionVariant.separated,
          multiple: false,
        ),
      ],
    ),
  );
}

class _ResultPage extends StatefulWidget {
  const _ResultPage();

  @override
  State<_ResultPage> createState() => _ResultPageState();
}

class _ResultPageState extends State<_ResultPage> {
  bool showAsset = true;
  SeedResultSectionSize size = SeedResultSectionSize.large;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () async {
      await Future<void>.delayed(const Duration(seconds: 1));
    },
    child: LayoutBuilder(
      builder: (context, constraints) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: SeedResultSection(
              size: size,
              asset: showAsset
                  ? const Padding(
                      padding: EdgeInsets.only(bottom: 16),
                      child: _MulticolorDiamond(),
                    )
                  : null,
              title: '완료되었어요',
              description: '요청하신 작업이 성공적으로 완료되었습니다.\n확인 후 다음 단계로 진행해주세요.',
              primaryActionLabel: showAsset ? '에셋 숨김' : '에셋 표시',
              onPrimaryAction: () => setState(() => showAsset = !showAsset),
              secondaryActionLabel: size == SeedResultSectionSize.large
                  ? 'medium으로 전환'
                  : 'large로 전환',
              onSecondaryAction: () => setState(() {
                size = size == SeedResultSectionSize.large
                    ? SeedResultSectionSize.medium
                    : SeedResultSectionSize.large;
              }),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Faceted geometry of the React example's multi-color diamond asset.
class _MulticolorDiamond extends StatelessWidget {
  const _MulticolorDiamond();

  @override
  Widget build(BuildContext context) => Semantics(
    label: '다이아몬드',
    image: true,
    child: const SizedBox.square(
      dimension: 40,
      child: CustomPaint(painter: _DiamondPainter()),
    ),
  );
}

class _DiamondPainter extends CustomPainter {
  const _DiamondPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 40;
    final sy = size.height / 40;
    void facet(Color color, List<Offset> points) {
      final path = Path()..moveTo(points.first.dx * sx, points.first.dy * sy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx * sx, point.dy * sy);
      }
      canvas.drawPath(path..close(), Paint()..color = color);
    }

    const left = Offset(1, 17);
    const topLeft = Offset(11, 2);
    const topMid = Offset(20, 2);
    const topRight = Offset(29, 2);
    const right = Offset(39, 17);
    const middle = Offset(20, 17);
    const bottom = Offset(20, 36);
    facet(const Color(0xFF77A5FF), [left, topLeft, topMid, middle]);
    facet(const Color(0xFF4E7FFF), [topMid, topRight, right, middle]);
    facet(const Color(0xFFB5CAFF), [left, middle, bottom]);
    facet(const Color(0xFF4D78FF), [middle, bottom, right]);
  }

  @override
  bool shouldRepaint(_DiamondPainter oldDelegate) => false;
}

class _ScaleFeedbackPage extends StatefulWidget {
  const _ScaleFeedbackPage();

  @override
  State<_ScaleFeedbackPage> createState() => _ScaleFeedbackPageState();
}

class _ScaleFeedbackPageState extends State<_ScaleFeedbackPage> {
  bool check = true;
  bool checkInList = true;
  bool nestedCheck = true;
  String radio = 'first';
  int rerenderCount = 0;
  final _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  // ScaleFeedbackPlayground.css.ts: page x12, group x8. Do not use the
  // shared _section helper: its padding/bottom gap belong to other pages.
  Widget _group(String title, List<Widget> sections) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Text(
            title,
            style: context.seedTypography.t1Regular.copyWith(
              color: context.seedColor.fg.neutralMuted,
              fontFamily: 'monospace',
              letterSpacing: 0.88,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Divider(
              height: 1,
              thickness: 1,
              color: context.seedColor.stroke.neutralMuted,
            ),
          ),
        ],
      ),
      const SizedBox(height: SeedDimension.x8),
      for (var i = 0; i < sections.length; i++) ...[
        if (i > 0) const SizedBox(height: SeedDimension.x8),
        sections[i],
      ],
    ],
  );

  Widget _demo(
    String title,
    String description,
    Widget? child, {
    bool highlighted = false,
    Widget? footer,
    List<Widget>? separateStages,
    bool concentric = false,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: context.seedTypography.t5Bold.copyWith(
          color: context.seedColor.fg.neutral,
        ),
      ),
      const SizedBox(height: SeedDimension.x1),
      Text(
        description,
        style: context.seedTypography.t3Regular.copyWith(
          color: context.seedColor.fg.neutralSubtle,
        ),
      ),
      const SizedBox(height: SeedDimension.x3),
      for (var i = 0; i < (separateStages?.length ?? 1); i++) ...[
        if (i > 0) const SizedBox(height: SeedDimension.x3),
        _scaleStage(
          context,
          separateStages == null ? child! : separateStages[i],
          // Preserve the original first-panel key used by screen_routes_test
          // while exposing :0 for the newer multi-stage geometry checks.
          key: ValueKey(
            i == 0
                ? 'scale-feedback-panel:$title'
                : 'scale-feedback-panel:$title:$i',
          ),
          stageKey: i == 0 ? ValueKey('scale-feedback-panel:$title:0') : null,
          failure: highlighted,
          concentric: concentric,
        ),
      ],
      if (footer != null) ...[const SizedBox(height: SeedDimension.x3), footer],
    ],
  );

  Widget _pressable(
    String text, {
    double? width,
    double? height,
    bool enableScale = true,
    FocusNode? focusNode,
    VoidCallback? onTap,
    String? semanticsLabel,
  }) {
    return SeedPressable(
      focusNode: focusNode,
      semanticsLabel: semanticsLabel,
      // ScaleFeedbackPressables.tsx:19-59 has no click feedback for the
      // specimens; keep the press gesture active for visual scale alone.
      onTap: onTap ?? () {},
      enableScale: enableScale,
      builder: (ctx, pressed) => _ScaleSurface(
        color: pressed
            ? ctx.seedColor.bg.layerDefaultPressed
            : ctx.seedColor.bg.layerDefault,
        child: Container(
          width: width,
          height: height,
          constraints: BoxConstraints(minHeight: height == null ? 48 : 0),
          padding: width == null
              ? const EdgeInsets.symmetric(horizontal: 16)
              : EdgeInsets.zero,
          alignment: Alignment.center,
          child: Text(
            text,
            style: ctx.seedTypography.t6Bold.copyWith(
              color: ctx.seedColor.fg.neutral,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _scroll(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '요소를 누르는 동안 축소가 유지됩니다. 각 섹션의 설명이 그 패널에서 무엇을 확인할 수 있는지 알려줍니다.',
          style: context.seedTypography.t3Regular,
        ),
        const SizedBox(height: SeedDimension.x12),
        _group('SEED 컴포넌트', [
          _demo(
            'ActionButton — size',
            'size가 달라도 세로로 줄어드는 거리는 같습니다.',
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final size in SeedButtonSize.values)
                  SeedButton(label: size.name, size: size, onPressed: () {}),
              ],
            ),
          ),
          _demo(
            'ActionButton — 폭',
            '배율의 기준은 max(높이, 폭 / 4, 24)입니다. 폭이 긴 요소는 세로로 덜 줄고 가로로 더 줄어듭니다.',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SeedButton.iconOnly(
                  icon: const Icon(Icons.add),
                  semanticsLabel: '아이콘 전용 정사각 버튼',
                  onPressed: () {},
                ),
                const SizedBox(height: SeedDimension.x3),
                SizedBox(
                  width: double.infinity,
                  child: SeedButton(
                    isFullWidth: true,
                    label: '화면 폭을 채우는 버튼',
                    onPressed: () {},
                  ),
                ),
              ],
            ),
          ),
          _demo(
            'Checkbox / RadioGroup — 단독',
            '마크가 줄어듭니다.',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SeedCheckbox(
                  label: 'Checkbox',
                  checked: check,
                  onCheckedChange: (value) => setState(() => check = value),
                ),
                const SizedBox(height: 8),
                Text('RadioGroup', style: context.seedTypography.t3Medium),
                SeedRadio<String>(
                  value: 'first',
                  groupValue: radio,
                  onChanged: (value) =>
                      setState(() => radio = value ?? 'first'),
                  label: 'RadioGroupItem',
                ),
              ],
            ),
          ),
          _demo(
            'Checkbox / RadioGroup — ListItem 안',
            '행 배경만 바뀌고 마크는 줄지 않습니다.',
            null,
            concentric: true,
            separateStages: [
              SeedList(
                children: [
                  SeedListItem(
                    titleText: 'prefix Checkmark',
                    prefix: Icon(
                      checkInList
                          ? Icons.check_box
                          : Icons.check_box_outline_blank,
                    ),
                    checked: checkInList,
                    onTap: () => setState(() => checkInList = !checkInList),
                  ),
                  SeedCheckListItem(
                    title: 'suffix Checkmark',
                    value: !checkInList,
                    onChanged: (value) => setState(() => checkInList = !value),
                  ),
                ],
              ),
              SeedList(
                children: [
                  for (final value in ['first', 'second'])
                    SeedRadioListItem<String>(
                      title: value == 'first' ? 'Radiomark 1' : 'Radiomark 2',
                      value: value,
                      groupValue: radio,
                      onChanged: (next) =>
                          setState(() => radio = next ?? 'first'),
                    ),
                ],
              ),
            ],
          ),
          _demo(
            'Callout — 루트 전체',
            '누를 수 있는 Callout만 전체가 줄어듭니다.',
            null,
            separateStages: [
              SeedCallout(
                title: 'asChild button',
                description: '루트 전체가 줄어듭니다.',
                onTap: () {},
              ),
              SeedCallout(
                title: 'asChild anchor',
                description: '링크처럼 동작해도 같습니다.',
                onTap: () {},
              ),
            ],
          ),
          _demo(
            '닫기 버튼',
            '닫기 버튼만 줄어듭니다. 반복해서 눌러볼 수 있도록 열린 상태로 고정했습니다.',
            null,
            separateStages: [
              SeedCallout(
                open: true,
                title: 'Callout',
                description: '닫기 버튼만 줄어듭니다.',
                onDismiss: () {},
              ),
              SeedPageBanner(
                open: true,
                dismissible: true,
                title: 'PageBanner',
                description: '닫기 버튼만 줄어듭니다.',
                onDismiss: () {},
              ),
            ],
          ),
        ]),
        const SizedBox(height: SeedDimension.x12),
        _group('커스텀 구현', [
          _demo(
            '적용 방법 세 가지',
            '직접 계산, ScaleFeedback 콘텐츠 스케일, SeedPressable 래퍼의 세 구현을 비교합니다.',
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                const _ManualScalePressable(label: '순수 CSS'),
                SeedPressable(
                  enableScale: false,
                  onTap: () {},
                  builder: (ctx, pressed) => SeedContentScale(
                    pressed: pressed,
                    child: _scaleLabel(ctx, 'scale-feedback 상수'),
                  ),
                ),
                _pressable('ScaleFeedback', focusNode: _focusNode),
              ],
            ),
            footer: SeedButton(
              size: SeedButtonSize.xsmall,
              variant: SeedButtonVariant.neutralWeak,
              label: '자식에 단 ref로 포커스 이동',
              onPressed: () => _focusNode.requestFocus(),
            ),
          ),
          _demo(
            '불안정한 ref',
            '누르는 대상 자체가 다시 빌드되어도 축소 피드백을 유지합니다.',
            _pressable(
              '리렌더 $rerenderCount회',
              onTap: () => setState(() => rerenderCount++),
            ),
          ),
          _demo(
            '크기 대비',
            '24px 정사각은 2px, 300×44 바는 가로로 8px 줄어듭니다.',
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                _pressable(
                  '',
                  width: 24,
                  height: 24,
                  semanticsLabel: '24px 정사각',
                ),
                _pressable('300px 바', width: 300, height: 44),
              ],
            ),
          ),
        ]),
        const SizedBox(height: SeedDimension.x12),
        _group('간섭·실패 케이스', [
          _demo(
            'ref와 클래스 중 하나만',
            '축소만 일어나지 않고 배경색은 바뀝니다.',
            Wrap(
              spacing: 8,
              children: [
                SeedPressable(
                  enableScale: false,
                  onTap: () {},
                  builder: (ctx, pressed) => _ScaleSurface(
                    failure: true,
                    color: pressed
                        ? ctx.seedColor.bg.layerDefaultPressed
                        : ctx.seedColor.bg.layerDefault,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      alignment: Alignment.center,
                      child: Text('클래스만', style: ctx.seedTypography.t6Bold),
                    ),
                  ),
                ),
                const _MeasureOnlyPressable(),
              ],
            ),
            highlighted: true,
          ),
          _demo(
            '커스텀 래퍼 안의 SEED 마크',
            '래퍼와 마크를 함께 축소하는 경우와 마크의 축소를 끈 경우입니다.',
            null,
            separateStages: [
              for (final optOut in [false, true])
                _NestedScaleSurface(
                  child: Builder(
                    builder: (context) {
                      final checkbox = SeedCheckbox(
                        label: optOut ? '마크 축소 끔' : '이중 축소',
                        checked: nestedCheck,
                        onCheckedChange: (value) =>
                            setState(() => nestedCheck = value),
                      );
                      // The React opt-out suppresses the inner mark's scale.
                      // Scope reduced motion to this checkbox so the wrapper
                      // still demonstrates its own visual feedback.
                      return optOut
                          ? MediaQuery(
                              data: MediaQuery.of(context)
                                  .copyWith(disableAnimations: true),
                              child: checkbox,
                            )
                          : checkbox;
                    },
                  ),
                ),
            ],
          ),
        ]),
      ],
    ),
  );
}

// React's NestedPressable is a passive surface. Observe pointer events
// without adding a gesture recognizer, a focus node, or a semantics action.
class _NestedScaleSurface extends StatefulWidget {
  const _NestedScaleSurface({required this.child});

  final Widget child;

  @override
  State<_NestedScaleSurface> createState() => _NestedScaleSurfaceState();
}

class _NestedScaleSurfaceState extends State<_NestedScaleSurface> {
  final _pointers = <int>{};

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (event) => setState(() => _pointers.add(event.pointer)),
    onPointerUp: (event) => setState(() => _pointers.remove(event.pointer)),
    onPointerCancel: (event) => setState(() => _pointers.remove(event.pointer)),
    child: SeedContentScale(
      pressed: _pointers.isNotEmpty,
      child: _ScaleSurface(
        color: _pointers.isNotEmpty
            ? context.seedColor.bg.layerDefaultPressed
            : context.seedColor.bg.layerDefault,
        child: Padding(
          padding: const EdgeInsets.all(SeedDimension.x3),
          child: SizedBox(width: double.infinity, child: widget.child),
        ),
      ),
    ),
  );
}

const _typeSizes = <double>[
  SeedFontSize.t1,
  SeedFontSize.t2,
  SeedFontSize.t3,
  SeedFontSize.t4,
  SeedFontSize.t5,
  SeedFontSize.t6,
  SeedFontSize.t7,
  SeedFontSize.t8,
  SeedFontSize.t9,
  SeedFontSize.t10,
  SeedFontSize.t11,
  SeedFontSize.t12,
  SeedFontSize.t13,
  SeedFontSize.t14,
];

const _typeHeights = <double>[
  SeedLineHeight.t1,
  SeedLineHeight.t2,
  SeedLineHeight.t3,
  SeedLineHeight.t4,
  SeedLineHeight.t5,
  SeedLineHeight.t6,
  SeedLineHeight.t7,
  SeedLineHeight.t8,
  SeedLineHeight.t9,
  SeedLineHeight.t10,
  SeedLineHeight.t11,
  SeedLineHeight.t12,
  SeedLineHeight.t13,
  SeedLineHeight.t14,
];

class _TypographyPage extends StatefulWidget {
  const _TypographyPage();

  @override
  State<_TypographyPage> createState() => _TypographyPageState();
}

class _TypographyPageState extends State<_TypographyPage> {
  String weight = 'Regular';

  FontWeight get _weight => switch (weight) {
    'Medium' => FontWeight.w500,
    'Bold' => FontWeight.w700,
    _ => FontWeight.w400,
  };

  List<TextStyle> _styles(SeedTypography type) => switch (weight) {
    'Medium' => [
      type.t1Medium,
      type.t2Medium,
      type.t3Medium,
      type.t4Medium,
      type.t5Medium,
      type.t6Medium,
      type.t7Medium,
      type.t8Medium,
      type.t9Medium,
      type.t10Medium,
      type.t11Medium,
      type.t12Medium,
      type.t13Medium,
      type.t14Medium,
    ],
    'Bold' => [
      type.t1Bold,
      type.t2Bold,
      type.t3Bold,
      type.t4Bold,
      type.t5Bold,
      type.t6Bold,
      type.t7Bold,
      type.t8Bold,
      type.t9Bold,
      type.t10Bold,
      type.t11Bold,
      type.t12Bold,
      type.t13Bold,
      type.t14Bold,
    ],
    _ => [
      type.t1Regular,
      type.t2Regular,
      type.t3Regular,
      type.t4Regular,
      type.t5Regular,
      type.t6Regular,
      type.t7Regular,
      type.t8Regular,
      type.t9Regular,
      type.t10Regular,
      type.t11Regular,
      type.t12Regular,
      type.t13Regular,
      type.t14Regular,
    ],
  };

  Widget _row(
    String label,
    TextStyle style,
    double baseline, {
    TextScaler? scaler,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 60,
            child: Text(label, style: context.seedTypography.t1Regular),
          ),
          Container(
            width: 3,
            height: baseline,
            decoration: BoxDecoration(
              color: context.seedColor.fg.neutralMuted,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: ClipRect(
                child: ColoredBox(
                  color: context.seedColor.bg.neutralWeak,
                  child: Text(
                    '당근 Ag 12',
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: style.copyWith(color: context.seedColor.fg.neutral),
                    textScaler: scaler,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final typo = context.seedTypography;
    final styles = _styles(typo);
    final named = <String, TextStyle>{
      'screenTitle': typo.screenTitle,
      'articleBody': typo.articleBody,
      'articleNote': typo.articleNote,
    };
    return _scroll(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SeedCallout(
            tone: SeedCalloutTone.informative,
            title: '폰트 스케일링 검증',
            description: 'dynamic과 raw px / raw rem은 시스템 글꼴 배율을 따라가고 static만 기준 막대에 고정됩니다. Flutter의 시스템 글꼴 크기를 변경해 비교해 보세요.',
          ),
          const SizedBox(height: SeedDimension.x3),
          SeedSegmentedControl<String>(
            semanticsLabel: 'Font weight',
            value: weight,
            onValueChange: (next) => setState(() => weight = next),
            segments: const [
              SeedSegment(value: 'Regular', label: 'Regular'),
              SeedSegment(value: 'Medium', label: 'Medium'),
              SeedSegment(value: 'Bold', label: 'Bold'),
            ],
          ),
          const SizedBox(height: SeedDimension.x3),
          Text('읽는 법', style: context.seedTypography.t3Bold),
          const SizedBox(height: SeedDimension.x1),
          _readingLine(context, '세로 막대 = 그 단계의 기준 line-height를 px로 고정한 자'),
          const SizedBox(height: SeedDimension.x1),
          _readingLine(
            context,
            'dynamic = fontSize.t5 / static = fontSize.t5Static',
          ),
          const SizedBox(height: SeedDimension.x1),
          _readingLine(context, 'raw px, raw rem = SEED 토큰 없이 직접 지정한 값'),
          const SizedBox(height: SeedDimension.x3),
          for (var index = 0; index < _typeSizes.length; index++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: _sizeHeader(
                      context,
                      't${index + 1}',
                      '${_typeSizes[index].toStringAsFixed(0)}px / ${_typeHeights[index].toStringAsFixed(0)}px',
                    ),
                  ),
                  _row('dynamic', styles[index], _typeHeights[index]),
                  _row(
                    'static',
                    TextStyle(
                      fontSize: _typeSizes[index],
                      height: _typeHeights[index] / _typeSizes[index],
                      fontWeight: _weight,
                    ),
                    _typeHeights[index],
                    scaler: TextScaler.noScaling,
                  ),
                  _row(
                    'raw px',
                    TextStyle(
                      fontSize: _typeSizes[index],
                      height: _typeHeights[index] / _typeSizes[index],
                      fontWeight: _weight,
                    ),
                    _typeHeights[index],
                  ),
                  _row(
                    'raw rem',
                    TextStyle(
                      // Resolve the rem-like responsive value from the current
                      // font scale, then prevent Text from scaling it twice.
                      fontSize: MediaQuery.textScalerOf(context)
                          .scale(_typeSizes[index]),
                      height: _typeHeights[index] / _typeSizes[index],
                      fontWeight: _weight,
                    ),
                    _typeHeights[index],
                    scaler: TextScaler.noScaling,
                  ),
                ],
              ),
            ),
          Text('이름 있는 텍스트 스타일', style: context.seedTypography.t4Bold),
          const SizedBox(height: SeedDimension.x1),
          _readingLine(context, 'static 대응이 없어 항상 스케일링을 따라갑니다.'),
          const SizedBox(height: SeedDimension.x3),
          for (final entry in named.entries)
            _namedSection(
              context,
              entry.key,
              entry.value,
              Column(
                children: [
                  _row(
                    'dynamic',
                    entry.value,
                    (entry.value.fontSize ?? 16) * (entry.value.height ?? 1.35),
                  ),
                  _row(
                    'raw px',
                    TextStyle(
                      fontSize: entry.value.fontSize,
                      height: entry.value.height,
                      fontWeight: entry.value.fontWeight,
                    ),
                    (entry.value.fontSize ?? 16) * (entry.value.height ?? 1.35),
                  ),
                ],
              ),
            ),
        ],
      ),
      // ActivityTypographyScale.tsx:190-194 sets horizontal/bottom gutters
      // without a top inset; this page must not inherit _scroll's top x4.
      padding: const EdgeInsets.fromLTRB(16, 0, 16, SeedDimension.x14),
    );
  }
}

class _PartialDarkPage extends StatelessWidget {
  const _PartialDarkPage();

  Widget _modePanel(String label, {SeedThemeData? seedTheme}) {
    Widget body = Builder(
      builder: (context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        color: context.seedColor.bg.layerDefault,
        child: Text(
          label,
          style: context.seedTypography.t4Regular.copyWith(
            color: context.seedColor.fg.neutral,
          ),
        ),
      ),
    );
    if (seedTheme != null) {
      body = SeedTheme(data: seedTheme, child: body);
    }
    return body;
  }

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      _modePanel('This is System Mode'),
      _modePanel('This is Light Only Mode', seedTheme: SeedThemeData.light()),
      _modePanel('This is Dark Only Mode', seedTheme: SeedThemeData.dark()),
    ],
  );
}
