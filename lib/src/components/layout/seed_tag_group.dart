import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

import 'dart:math' as math;

import '../../theme/seed_theme.dart';
import '../../foundations/colors/seed_palette.dart';

/// Size of [SeedTagItem] and [SeedTagGroup].
enum SeedTagGroupSize {
  /// Twelve-point tag typography.
  t2, // 12pt
  /// Thirteen-point tag typography.
  t3, // 13pt
  /// Fourteen-point tag typography.
  t4, // 14pt
}

/// Tone of [SeedTagItem].
/// [SeedTagTone.neutralSubtle] uses a muted neutral, [SeedTagTone.neutral] a
/// primary neutral, and [SeedTagTone.brand] a brand foreground color.
enum SeedTagTone {
  /// Muted neutral text.
  neutralSubtle,

  /// Primary neutral text.
  neutral,

  /// Brand-colored text.
  brand,
}

/// An individual tag item in a [SeedTagGroup].
class SeedTagItem {
  /// Text used for display and default accessibility semantics.
  final String label;

  /// Optional icon before [label], sized according to [size].
  final Widget? icon;

  /// Optional trailing icon/element.
  final Widget? suffix;

  /// Custom label widget replacing the standard text display.
  final Widget? labelWidget;

  /// Relative shrinking weight when [SeedTagGroup.truncate] is enabled.
  final double flexShrink;

  /// Size override; null inherits [SeedTagGroup.size].
  final SeedTagGroupSize? size;

  /// Foreground tone override; null inherits [SeedTagGroup.tone].
  final SeedTagTone? tone;

  /// Boldness override; null inherits [SeedTagGroup.bold].
  final bool? bold;

  /// Accessible label; null falls back to [label] for standard text.
  final String? semanticsLabel;

  /// Creates the text and optional adornments of one metadata tag.
  const SeedTagItem({
    required this.label,
    this.icon,
    this.suffix,
    this.labelWidget,
    this.flexShrink = 1,
    this.size,
    this.tone,
    this.bold,
    this.semanticsLabel,
  });
}

/// Tag Group component of SEED Design System.
///
/// Displays metadata, summary tags, or entity attributes horizontally
/// separated by a bullet dot (`·`).
class SeedTagGroup extends StatelessWidget {
  /// Tags rendered in order.
  final List<SeedTagItem> items;

  /// Default text size for each item; defaults to [SeedTagGroupSize.t2].
  final SeedTagGroupSize size;

  /// Default text tone for each item; defaults to [SeedTagTone.neutralSubtle].
  final SeedTagTone tone;

  /// Default boldness of labels, initially false.
  final bool bold;

  /// Text between adjacent tags; defaults to the centered dot.
  final String separator;

  /// Optional separator widget replacing [separator].
  final Widget? separatorWidget;

  /// Restricts labels to one line and shrinks them according to
  /// [SeedTagItem.flexShrink] in the width available to the group.
  final bool truncate;

  /// Creates a sequence of tag items separated by decorative markers.
  const SeedTagGroup({
    super.key,
    required this.items,
    this.size = SeedTagGroupSize.t2,
    this.tone = SeedTagTone.neutralSubtle,
    this.bold = false,
    this.separator = ' · ',
    this.separatorWidget,
    this.truncate = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final typography = context.seedTypography;

    TextStyle baseStyleFor(SeedTagGroupSize targetSize) {
      switch (targetSize) {
        case SeedTagGroupSize.t2:
          return typography.t2Regular;
        case SeedTagGroupSize.t3:
          return typography.t3Regular;
        case SeedTagGroupSize.t4:
          return typography.t4Regular;
      }
    }

    double iconSizeFor(SeedTagGroupSize targetSize) =>
        targetSize == SeedTagGroupSize.t2
        ? 12.0
        : (targetSize == SeedTagGroupSize.t3 ? 13.0 : 14.0);

    final TextStyle groupBaseStyle = baseStyleFor(size);

    TextStyle style(SeedTagItem item) {
      final effectiveSize = item.size ?? size;
      final effectiveTone = item.tone ?? tone;
      final effectiveBold = item.bold ?? bold;
      return baseStyleFor(effectiveSize).copyWith(
        color: switch (effectiveTone) {
          SeedTagTone.neutralSubtle => colors.fg.neutralSubtle,
          SeedTagTone.neutral => colors.fg.neutral,
          SeedTagTone.brand => colors.fg.brand,
        },
        fontWeight: effectiveBold ? FontWeight.bold : FontWeight.normal,
      );
    }

    Widget tag(SeedTagItem item) {
      final itemStyle = style(item);
      final itemIconSize = iconSizeFor(item.size ?? size);
      Widget? customLabel = item.labelWidget;
      if (customLabel is Text || customLabel is RichText) {
        if (truncate && customLabel is RichText) {
          customLabel = RichText(
            key: customLabel.key,
            text: customLabel.text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            textAlign: customLabel.textAlign,
            textDirection: customLabel.textDirection,
            textScaler: customLabel.textScaler,
            locale: customLabel.locale,
            strutStyle: customLabel.strutStyle,
            textWidthBasis: customLabel.textWidthBasis,
            textHeightBehavior: customLabel.textHeightBehavior,
            hyphens: customLabel.hyphens,
            selectionRegistrar: customLabel.selectionRegistrar,
            selectionColor: customLabel.selectionColor,
          );
        } else if (truncate) {
          customLabel = DefaultTextStyle.merge(
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            child: customLabel!,
          );
        }
        if (item.semanticsLabel != null) {
          customLabel = ExcludeSemantics(child: customLabel!);
        }
      }
      final content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (item.icon != null) ...[
            IconTheme(
              data: IconThemeData(color: itemStyle.color, size: itemIconSize),
              child: item.icon is Icon
                  ? ExcludeSemantics(child: item.icon!)
                  : item.icon!,
            ),
            const SizedBox(width: 2),
          ],
          Flexible(
            child:
                customLabel ??
                ExcludeSemantics(
                  child: Text(
                    item.label,
                    style: itemStyle,
                    maxLines: truncate ? 1 : null,
                    overflow: truncate ? TextOverflow.ellipsis : null,
                  ),
                ),
          ),
          if (item.suffix != null) ...[
            const SizedBox(width: 2),
            IconTheme(
              data: IconThemeData(color: itemStyle.color, size: itemIconSize),
              child: item.suffix is Icon
                  ? ExcludeSemantics(child: item.suffix!)
                  : item.suffix!,
            ),
          ],
        ],
      );
      if (item.semanticsLabel != null || item.labelWidget == null) {
        return Semantics(
          label: item.semanticsLabel ?? item.label,
          explicitChildNodes: true,
          child: content,
        );
      }
      return content;
    }

    Widget buildSeparator() => ExcludeSemantics(
      child:
          separatorWidget ??
          Text(
            separator,
            style: groupBaseStyle.copyWith(
              color: colors.isDark
                  ? SeedPalette.gray600Dark
                  : SeedPalette.gray600Light,
            ),
          ),
    );
    if (!truncate) {
      return Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (items.isNotEmpty) tag(items.first),
          for (final item in items.skip(1))
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                buildSeparator(),
                Flexible(child: tag(item)),
              ],
            ),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final affixes = [
          for (final item in items)
            (item.icon == null ? 0.0 : iconSizeFor(item.size ?? size) + 2) +
                (item.suffix == null
                    ? 0.0
                    : iconSizeFor(item.size ?? size) + 2),
        ];
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          primary: false,
          physics: const NeverScrollableScrollPhysics(),
          child: _SeedTruncatedTags(
            availableWidth: constraints.maxWidth,
            minimumWidths: affixes,
            shrinkFactors: items.map((item) => item.flexShrink).toList(),
            direction: Directionality.of(context),
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) buildSeparator(),
                tag(items[i]),
              ],
            ],
          ),
        );
      },
    );
  }
}

// Lay out separators before allocating tag widths. Measuring them in the same
// layout pass also handles custom separators that resize after a rebuild.
class _SeedTruncatedTags extends MultiChildRenderObjectWidget {
  const _SeedTruncatedTags({
    required this.availableWidth,
    required this.minimumWidths,
    required this.shrinkFactors,
    required this.direction,
    required super.children,
  });
  final double availableWidth;
  final List<double> minimumWidths, shrinkFactors;
  final TextDirection direction;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _SeedTruncatedTagsRender(
        availableWidth,
        minimumWidths,
        shrinkFactors,
        direction,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _SeedTruncatedTagsRender renderObject,
  ) {
    renderObject
      ..availableWidth = availableWidth
      ..minimumWidths = minimumWidths
      ..shrinkFactors = shrinkFactors
      ..direction = direction
      ..markNeedsLayout();
  }
}

class _SeedTagParentData extends ContainerBoxParentData<RenderBox> {}

class _SeedTruncatedTagsRender extends RenderBox
    with
        ContainerRenderObjectMixin<
          RenderBox,
          ContainerBoxParentData<RenderBox>
        >,
        RenderBoxContainerDefaultsMixin<
          RenderBox,
          ContainerBoxParentData<RenderBox>
        > {
  _SeedTruncatedTagsRender(
    this.availableWidth,
    this.minimumWidths,
    this.shrinkFactors,
    this.direction,
  );
  double availableWidth;
  List<double> minimumWidths, shrinkFactors;
  TextDirection direction;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! ContainerBoxParentData<RenderBox>) {
      child.parentData = _SeedTagParentData();
    }
  }

  @override
  void performLayout() {
    final children = getChildrenAsList();
    // Measure the actual rendered children (including inherited text style,
    // rounded paragraph widths and custom label widgets), rather than forcing
    // TextPainter's fractional glyph width back onto a RenderParagraph.
    final naturalConstraints = BoxConstraints(maxHeight: constraints.maxHeight);
    final widths = <double>[];
    var naturalWidth = 0.0;
    for (var i = 0; i < children.length; i += 2) {
      final child = children[i];
      child.layout(naturalConstraints, parentUsesSize: true);
      final width = child.size.width;
      widths.add(width);
      naturalWidth += width;
    }
    final separatorConstraints = BoxConstraints(
      maxWidth: availableWidth,
      maxHeight: constraints.maxHeight,
    );
    var separatorsWidth = 0.0;
    for (var i = 1; i < children.length; i += 2) {
      children[i].layout(separatorConstraints, parentUsesSize: true);
      separatorsWidth += children[i].size.width;
    }
    var deficit = naturalWidth + separatorsWidth - availableWidth;
    for (var pass = 0; pass < widths.length && deficit > .01; pass++) {
      var sum = 0.0;
      for (var i = 0; i < widths.length; i++) {
        if (widths[i] > minimumWidths[i]) {
          sum += shrinkFactors[i] * widths[i];
        }
      }
      if (sum <= 0) break;
      var removed = 0.0;
      for (var i = 0; i < widths.length; i++) {
        // A custom affix can be narrower than its icon token reservation.
        final capacity = widths[i] - minimumWidths[i];
        if (capacity <= 0) continue;
        final weight = shrinkFactors[i] * widths[i];
        final reduction = (deficit * weight / sum).clamp(0.0, capacity);
        widths[i] -= reduction;
        removed += reduction;
      }
      deficit -= removed;
    }
    var height = 0.0;
    var totalWidth = 0.0;
    for (var i = 0; i < children.length; i++) {
      final child = children[i];
      if (i.isEven) {
        child.layout(
          BoxConstraints(
            minWidth: widths[i ~/ 2],
            maxWidth: widths[i ~/ 2],
            maxHeight: constraints.maxHeight,
          ),
          parentUsesSize: true,
        );
      }
      totalWidth += child.size.width;
      height = math.max(height, child.size.height);
    }
    size = constraints.constrain(Size(totalWidth, height));
    var x = 0.0;
    for (final child in children) {
      final data = child.parentData! as ContainerBoxParentData<RenderBox>;
      data.offset = Offset(
        direction == TextDirection.rtl ? size.width - x - child.size.width : x,
        (size.height - child.size.height) / 2,
      );
      x += child.size.width;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
