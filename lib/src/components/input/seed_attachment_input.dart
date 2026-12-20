import '../../localization/seed_localizations.dart';

import 'dart:math' as math;
import 'dart:ui' as ui show ImageFilter;

import 'package:flutter/foundation.dart' show kIsWeb, listEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../layout/seed_middle_truncate.dart';

import 'package:material_ui/material_ui.dart';

import '../../foundations/colors/seed_color_scheme.dart';
import '../../foundations/colors/seed_palette.dart';
import '../../foundations/dimensions/seed_dimension.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/motion/seed_motion.dart';
import '../../foundations/radius/seed_radius.dart';
import '../../foundations/typography/seed_typography.dart';
import '../../theme/seed_theme.dart';
import '../feedback/seed_progress_circle.dart';
import '../button/seed_button.dart';
import '../layout/seed_safe_area_x.dart';
import 'attachment_display_scope.dart';
import 'seed_reorderable_sliver.dart';

/// Status of an individual attachment item.
enum SeedAttachmentStatus {
  /// Attachment is pending external processing.
  pending,

  /// Attachment has completed its display processing.
  completed,

  /// Success status retained for application compatibility.
  success,

  /// Attachment is currently loading.
  loading,

  /// Attachment is being uploaded by the application.
  uploading,

  /// Attachment has failed and may expose retry.
  error;

  /// True for [loading] or [uploading] status.
  bool get isLoading => this == loading || this == uploading;
}

/// Type of an individual attachment item as defined by SEED Design.
/// Use [image] for image thumbnails and [file] for generic file tiles.
enum SeedAttachmentType {
  /// Image preview tile.
  image,

  /// Generic file preview tile.
  file,
}

// The fixed-width file tile is part of the shared attachment layout contract.
// Keep the sliver's horizontal extent estimate in sync with its actual tile.
const double _attachmentFileTileWidth = 160.0;

// typeImage.enabled.badge·durationBadge backdropBlur (rootage 3.5.0).
const double _attachmentBadgeBackdropBlur = 2.0;

/// A model describing an attachment item.
class SeedAttachmentItem {
  /// Creates an immutable attachment presentation record.
  /// [id] is its stable identity. [name], [sizeText], [thumbnailUrl] and
  /// [imageProvider] are external display values. [type] defaults to image
  /// and [status] to completed. In standalone [SeedAttachmentInput], omitting
  /// [type] for a name and size without media shows a general file tile.
  /// Specify [SeedAttachmentType.image] to force an image placeholder.
  /// [progress] is app-supplied upload progress.
  /// [isRepresentative], [readOnly], [enabled], [isDragging] and
  /// [removeEnabled] configure item badges and interaction. [duration] and
  /// [durationLabel] show a video duration badge on image items.
  const SeedAttachmentItem({
    required this.id,
    this.name,
    this.sizeText,
    SeedAttachmentType? type,
    this.imageProvider,
    this.status = SeedAttachmentStatus.completed,
    this.isRepresentative = false,
    this.thumbnailUrl,
    this.progress,
    this.readOnly = false,
    this.enabled = true,
    this.isDragging = false,
    this.removeEnabled = true,
    this.duration,
    this.durationLabel,
    this.durationBadge,
    this.durationSemanticsLabel,
  }) : _explicitType = type;

  final SeedAttachmentType? _explicitType;

  /// Stable identifier used by controller updates and list keys.
  final String id;

  /// Displayed attachment file name.
  final String? name;

  /// Application-formatted file size; this model does not format bytes.
  final String? sizeText;

  /// Which preview tile variant to render.
  SeedAttachmentType get type => _explicitType ?? SeedAttachmentType.image;

  /// Flutter preview image; preferred over [thumbnailUrl].
  final ImageProvider? imageProvider;

  /// Current app-reported item status (default completed).
  final SeedAttachmentStatus status;

  /// Whether this thumbnail carries the representative badge.
  final bool isRepresentative;

  /// Remote preview URL used when [imageProvider] is absent.
  final String? thumbnailUrl;

  /// Optional application-supplied upload progress.
  final double? progress;

  /// Item flags for read-only, enabled, dragging and removal permission.
  /// Defaults: false, true, false and true, respectively.
  final bool readOnly, enabled, isDragging, removeEnabled;

  /// Video duration shown in a badge at the top-left of an image item, like
  /// the React `AttachmentInputItemDurationBadge` / `AttachmentDisplayItem
  /// DurationBadge` snippets' `seconds` (React 3.5.0).
  ///
  /// The badge reads `m:ss` below an hour and `h:mm:ss` from an hour on,
  /// such as `2:05` and `1:02:05`. Fractions of a second are dropped, hours
  /// keep counting past a day, and a negative duration shows `0:00`. Screen
  /// readers hear a localized phrase such as "재생시간 1시간 2분 5초". Apps can
  /// supply a complete phrase with [SeedLocalizations.attachmentDurationFormatter].
  /// Only image items show the badge, as in the official recipe.
  final Duration? duration;

  /// Replaces the badge's visible text, like passing children to the official
  /// `ItemDurationBadge`. When [duration] is also set, screen readers still
  /// hear its spoken phrase; otherwise they hear this text.
  final String? durationLabel;

  /// Custom content for the duration badge on image items. Takes precedence
  /// over [durationLabel] and the text formatted from [duration].
  final Widget? durationBadge;

  /// Accessible name for the visible duration badge. When omitted, a supplied
  /// [duration] or [durationLabel] names the badge. Custom content on its own
  /// supplies its own semantics.
  final String? durationSemanticsLabel;

  /// Returns [imageProvider], a [NetworkImage] for [thumbnailUrl], or null.
  ImageProvider? get effectiveImageProvider =>
      imageProvider ??
      (thumbnailUrl == null ? null : NetworkImage(thumbnailUrl!));

  /// Copies display values and status while preserving the original ID/type.
  /// Null arguments keep existing values; [clearProgress] explicitly clears
  /// [progress] instead of retaining its previous value, and [clearDuration]
  /// clears the duration, visible content and accessible name of the badge.
  SeedAttachmentItem copyWith({
    String? name,
    String? sizeText,
    ImageProvider? imageProvider,
    String? thumbnailUrl,
    SeedAttachmentStatus? status,
    double? progress,
    bool clearProgress = false,
    bool? readOnly,
    bool? enabled,
    bool? isDragging,
    bool? removeEnabled,
    bool? isRepresentative,
    Duration? duration,
    String? durationLabel,
    bool clearDuration = false,
  }) => SeedAttachmentItem(
    id: id,
    name: name ?? this.name,
    sizeText: sizeText ?? this.sizeText,
    type: _explicitType,
    imageProvider: imageProvider ?? this.imageProvider,
    thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
    status: status ?? this.status,
    progress: clearProgress ? null : progress ?? this.progress,
    readOnly: readOnly ?? this.readOnly,
    enabled: enabled ?? this.enabled,
    isDragging: isDragging ?? this.isDragging,
    removeEnabled: removeEnabled ?? this.removeEnabled,
    isRepresentative: isRepresentative ?? this.isRepresentative,
    duration: clearDuration ? null : duration ?? this.duration,
    durationLabel: clearDuration ? null : durationLabel ?? this.durationLabel,
    durationBadge: clearDuration ? null : durationBadge,
    durationSemanticsLabel: clearDuration ? null : durationSemanticsLabel,
  );
}

/// A 120px dropzone component for file/attachment upload adhering to SEED Design.
class SeedAttachmentDropzone extends StatelessWidget {
  /// Select-files button callback. A null callback disables the button.
  final VoidCallback? onTap;
  final String? _label;

  /// Custom hint or legacy Korean fallback label.
  String get label => _label ?? '또는 여기로 드래그해서 업로드';

  /// Icon for the internal select-files button.
  final Widget? icon;

  /// Externally supplied drag-over state for border styling.
  final bool isDraggingOver;

  /// Whether the select-files button is enabled (default true).
  final bool enabled;

  /// Shows a dropzone area with a select-files button.
  /// [onTap] requests a picker from the application; this widget handles
  /// neither native drop events nor uploading. [label] overrides localized
  /// helper text, [icon] replaces the button icon, [isDraggingOver] controls
  /// highlight styling and [enabled] defaults to true.
  const SeedAttachmentDropzone({
    super.key,
    this.onTap,
    String? label,
    this.icon,
    this.isDraggingOver = false,
    this.enabled = true,
    // Preserve the public named parameter and getter.
    // ignore: prefer_initializing_formals
  }) : _label = label;

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final typography = context.seedTypography;

    final Color strokeColor = isDraggingOver
        ? colors.stroke.neutralSolid
        : (colors.isDark ? SeedPalette.gray500Dark : SeedPalette.gray500Light);

    // Official AttachmentInput.DropzoneLabel is a plain div that never
    // receives data-disabled, so only the select-files button reflects
    // [enabled]; the helper keeps fg.neutralSubtle.
    final Color labelColor = colors.fg.neutralSubtle;

    // The official Dropzone is a plain drop target; only its ActionButton
    // opens the chooser, so the area itself is neither a tab stop nor a button.
    // The official dropzone is a block-level flex item of the attachment
    // root column, so it spans the available width rather than its content.
    return LayoutBuilder(
      builder: (context, constraints) => CustomPaint(
        foregroundPainter: _SeedDropzoneBorder(strokeColor, isDraggingOver),
        child: Container(
          width: constraints.hasBoundedWidth ? constraints.maxWidth : null,
          // The React recipe is 120px at its default text scale. Keep that
          // minimum without clipping the button + helper label when Flutter
          // accessibility text scaling makes them taller.
          constraints: const BoxConstraints(minHeight: 120.0),
          padding: const EdgeInsets.symmetric(horizontal: SeedDimension.x4),
          decoration: BoxDecoration(
            color: colors.bg.transparent,
            borderRadius: SeedBorderRadius.r3,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SeedButton(
                label: SeedLocalizations.label(context, SeedLabel.selectFiles),
                variant: SeedButtonVariant.neutralWeak,
                size: SeedButtonSize.small,
                prefixIcon: icon ?? const Icon(Icons.file_upload_outlined),
                onPressed: enabled ? onTap : null,
              ),
              const SizedBox(height: SeedDimension.x2),
              Text(
                _label ?? SeedLocalizations.label(context, SeedLabel.dropFiles),
                style: typography.t4Medium.copyWith(
                  color: labelColor,
                  // The dropzone uses the t4 font size for its line height.
                  height: 1,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeedDropzoneBorder extends CustomPainter {
  const _SeedDropzoneBorder(this.color, this.solid);
  final Color color;
  final bool solid;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(
        SeedBorderRadius.r3.toRRect((Offset.zero & size).deflate(0.5)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    if (solid) {
      canvas.drawPath(outline, paint);
    } else {
      for (final metric in outline.computeMetrics()) {
        for (double offset = 0; offset < metric.length; offset += 8) {
          canvas.drawPath(
            metric.extractPath(offset, math.min(offset + 4, metric.length)),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_SeedDropzoneBorder oldDelegate) =>
      oldDelegate.color != color || oldDelegate.solid != solid;
}

/// A SEED Design Attachment Input component for media (photos/videos) or files.
///
/// Displays a trigger box with count and an optional horizontal row of preview items.
class SeedAttachmentInput extends StatelessWidget {
  /// Displays supplied [items] as a horizontal attachment preview list.
  /// [maxCount] defaults to 1; [enabled] and [readOnly] control the add trigger
  /// and item actions. [onAdd], [onRemove] and [onRetry] notify the caller without
  /// mutating its item list. [onReorder] enables item dragging with Flutter index
  /// semantics. [itemSize] defaults to 80 logical pixels. [triggerIcon] overrides
  /// the default camera glyph; [showTrigger] hides the add tile for dropzones.
  /// Omit [representativeLabel] to render the localized badge text.
  /// [scrollPadding] is Flutter-only internal scrollport padding and defaults
  /// to [EdgeInsets.zero].
  /// [extendSafeAreaX] bleeds the list under the horizontal safe-area insets.
  const SeedAttachmentInput({
    super.key,
    required this.items,
    this.maxCount = 1,
    this.onAdd,
    this.onRemove,
    this.onRetry,
    this.itemSize = 80.0,
    this.tileBuilder,
    String? representativeLabel,
    this.triggerIcon,
    this.showTrigger = true,
    this.readOnly = false,
    this.onReorder,
    this.scrollPadding = EdgeInsets.zero,
    this.enabled = true,
    this.extendSafeAreaX = false,
    // Preserve the public named parameter and getter.
    // ignore: prefer_initializing_formals
  }) : _representativeLabel = representativeLabel;

  /// The list of currently attached items.
  final List<SeedAttachmentItem> items;

  /// Maximum allowed number of attachments.
  final int maxCount;

  /// Callback when user taps the trigger box to add a new attachment.
  /// A null callback disables the trigger.
  final VoidCallback? onAdd;

  /// Callback when user removes an attachment.
  final ValueChanged<SeedAttachmentItem>? onRemove;

  /// Callback when user taps retry on a failed item.
  final ValueChanged<SeedAttachmentItem>? onRetry;

  /// Size (width and height) of thumbnail squares.
  final double itemSize;

  /// Builds visual content inside each tile. Return null for the default preview.
  ///
  /// Images fill the thumbnail under badges and status overlays. File content
  /// replaces the icon, name and size unless progress or retry is visible.
  /// The list owns sizing, removal, retry, drag and keyboard interaction.
  /// Custom content cannot receive pointer or focus events. Supply accessible
  /// text for custom files. Images keep the list's existing preview labels.
  final Widget? Function(BuildContext, SeedAttachmentItem)? tileBuilder;

  final String? _representativeLabel;

  /// Explicit representative badge text, or the legacy getter value `대표`.
  ///
  /// When omitted, the rendered badge uses [SeedLabel.representative] from
  /// [SeedLocalizations], which defaults to `Cover` in English and `대표` in Korean.
  String get representativeLabel => _representativeLabel ?? '대표';

  /// Flutter composition option for React's separate image/general TriggerIcon.
  /// Omitted values keep the existing camera trigger.
  final Widget? triggerIcon;

  /// Whether to include the tile trigger beside previews (false for dropzones).
  final bool showTrigger;

  /// Whether the attachment list blocks add, remove and retry actions.
  final bool readOnly;

  /// Reorder handler; null disables dragging.
  /// Touch users hold a tile for 250 ms to reorder or swipe to scroll.
  /// The destination index follows ReorderableListView's before-removal convention.
  final ReorderCallback? onReorder;

  /// Inset applied *inside* the attachment scrollport (both reorderable and
  /// ordinary). The default remains zero for existing consumers.
  /// The reorderable path uses [SliverPadding] in a [CustomScrollView].
  /// The ordinary path uses [SingleChildScrollView.padding].
  ///
  /// React's --seed-attachment-input-extend-x enlarges the viewport while
  /// the scrollable container retains padding-inline. Use this when a parent
  /// has extended the input's width, rather than padding the list's parent,
  /// which would shorten the drag/scroll viewport.
  final EdgeInsets scrollPadding;

  /// Whether the attachment input is enabled.
  final bool enabled;

  /// Extends the attachment list edge to edge under the horizontal safe-area
  /// insets, like React `AttachmentInput` `extendSafeAreaX` (React 3.1.0+).
  /// Defaults to false, which keeps the existing layout.
  ///
  /// Place the input inside the safe area as usual. When true, the input
  /// widens by the device's physical left and right insets, so the list
  /// scrolls and drags across the full width, and the scrollport padding
  /// grows by the same insets on top of [scrollPadding], so the trigger and
  /// first preview start inside the safe area. A focused item, including one
  /// moved with the keyboard, stops at the inset boundary rather than under
  /// it (React's `scroll-padding`, without an extra item margin). The insets
  /// are the largest of the view padding and the ambient [MediaQuery]
  /// padding and view padding, also when an ancestor [SafeArea] has consumed
  /// them.
  ///
  /// Pointer input that starts in the inset strips reaches the list only
  /// when the ancestors also cover those strips; Flutter hit testing stops at
  /// each ancestor's bounds.
  final bool extendSafeAreaX;

  @override
  Widget build(BuildContext context) {
    final insets = SeedSafeAreaX.resolve(context, extendSafeAreaX);
    // The bleed and the focus reveals stay at zero insets when the flag is
    // false, so toggling it keeps the list's scroll offset, keyboard focus
    // and a provisional keyboard reorder.
    return SeedSafeAreaXBleed(
      insets: insets,
      child: _RemoveButtonHitScope(child: _buildList(context, insets)),
    );
  }

  ({Widget widget, double width, double height}) _buildTrigger(
    BuildContext context,
    SeedColorScheme colors,
    SeedTypography typography,
  ) {
    final canAdd =
        onAdd != null && enabled && !readOnly && items.length < maxCount;
    final countPainter = TextPainter(
      text: TextSpan(
        text: '${items.length}/$maxCount',
        style: DefaultTextStyle.of(context).style.merge(typography.t2Regular),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    )..layout();
    final triggerWidth = math.max(itemSize, countPainter.width + 16);
    final triggerHeight = math.max(itemSize, 24 + 4 + countPainter.height + 16);
    countPainter.dispose();

    final display = AttachmentDisplayScope.maybeOf(context);
    final trigger = SeedPressable(
      enabled: canAdd,
      focusRingInside: true,
      focusBorderRadius: SeedBorderRadius.r3,
      // Official Trigger aria-label; the count is visual only.
      semanticsValidationResult: display?.invalid == true
          ? SemanticsValidationResult.invalid
          : SemanticsValidationResult.none,
      onTap: canAdd ? onAdd : null,
      builder: (context, isPressed) {
        return Semantics(
          label: SeedLocalizations.label(context, SeedLabel.selectFiles),
          hint: display?.triggerHint,
          excludeSemantics: true,
          child: Container(
            width: triggerWidth,
            height: triggerHeight,
            decoration: BoxDecoration(
              color: isPressed
                  ? colors.bg.transparentPressed
                  : colors.bg.transparent,
              borderRadius: SeedBorderRadius.r3,
              border: Border.all(color: colors.stroke.neutralWeak, width: 1.0),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconTheme.merge(
                  data: IconThemeData(
                    size: 24,
                    color: canAdd
                        ? colors.fg.neutralSubtle
                        : colors.fg.disabled,
                  ),
                  child: triggerIcon ?? const Icon(Icons.camera_alt_outlined),
                ),
                const SizedBox(height: 4),
                Text.rich(
                  maxLines: 1,
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${items.length}',
                        style: typography.t2Regular.copyWith(
                          color: !canAdd
                              ? colors.fg.disabled
                              : items.isEmpty
                              ? colors.fg.neutralSubtle
                              : colors.fg.neutral,
                        ),
                      ),
                      TextSpan(
                        text: '/$maxCount',
                        style: typography.t2Regular.copyWith(
                          color: canAdd
                              ? colors.fg.neutralSubtle
                              : colors.fg.disabled,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    return (widget: trigger, width: triggerWidth, height: triggerHeight);
  }

  Widget _buildList(BuildContext context, SeedSafeAreaX insets) {
    if (!showTrigger && items.isEmpty) return const SizedBox.shrink();
    // React adds the safe-area insets to the container's padding-inline.
    final listPadding = extendSafeAreaX
        ? scrollPadding + insets.padding
        : scrollPadding;
    Widget revealing(Widget child) =>
        SeedSafeAreaXFocusReveal(insets: insets, child: child);
    final colors = context.seedColor;
    final typography = context.seedTypography;
    final trigger = showTrigger
        ? _buildTrigger(context, colors, typography)
        : null;
    // An all-immovable list should not advertise reorder actions.
    final hasMovableItems =
        items.isEmpty || items.any((item) => item.enabled && !item.readOnly);
    final reorderable =
        onReorder != null && enabled && !readOnly && hasMovableItems;
    final field = AttachmentDisplayScope.maybeOf(context);
    final display = field?.useDisplayPreviews == true ? field : null;
    // Display is image-first. A standalone input also accepts general file
    // metadata without a preview, unless the caller specified a type.
    bool isFile(SeedAttachmentItem item) =>
        item.type == SeedAttachmentType.file ||
        (display == null &&
            item._explicitType == null &&
            item.name != null &&
            item.sizeText != null &&
            item.imageProvider == null &&
            item.thumbnailUrl == null &&
            !item.isRepresentative &&
            item.duration == null &&
            item.durationLabel == null &&
            item.durationBadge == null);
    // The drag proxy marks its subtree with [_AttachmentDragProxyScope], so the
    // copy built into the overlay renders the official `dragging` state
    // (React's [data-dragging]) instead of a drop shadow.
    //
    // The official type=image dragging state dims the whole item to 50%, while
    // type=file keeps the item opaque and dims its thumbnail icon, name and
    // size with the `dragging` colors.
    Widget preview(
      SeedAttachmentItem item,
      bool moving,
      int? source,
    ) => Builder(
      builder: (context) {
        final proxy = _AttachmentDragProxyScope.draggingOf(context);
        final dragging = moving || item.isDragging || proxy;
        final muted = readOnly || item.readOnly || dragging;
        final image = !isFile(item);
        final remove = _removeAction(item, dragging: dragging);
        final showRemove =
            remove != null ||
            (readOnly &&
                !dragging &&
                item.enabled &&
                item.removeEnabled &&
                onRemove != null);
        final content = Opacity(
          opacity: !item.enabled || (image && muted) ? 0.5 : 1,
          child: Stack(
            fit: StackFit.passthrough,
            clipBehavior: Clip.none,
            children: [
              // Mask the entire surface, including its border and status layer,
              // but leave the overhanging remove button outside that clip.
              ClipPath(
                clipper: showRemove ? const _RemoveButtonNotch() : null,
                clipBehavior: showRemove ? Clip.antiAlias : Clip.none,
                child: image
                    ? _buildImageItem(
                        context,
                        item,
                        colors,
                        typography,
                        display: display,
                        reorderable: reorderable,
                        source: source,
                      )
                    : _buildFileItem(
                        context,
                        item,
                        colors,
                        typography,
                        muted: muted,
                        movable: source != null,
                      ),
              ),
              if (showRemove)
                Positioned(
                  top: -SeedDimension.x1,
                  right: -SeedDimension.x1,
                  child: _buildRemoveButton(context, remove, colors),
                ),
            ],
          ),
        );
        // Keyboard and external dragging share one transform. The overlay
        // proxy owns its own animation, including during a keyboard handoff.
        final skipScale = proxy || MediaQuery.disableAnimationsOf(context);
        return TweenAnimationBuilder<double>(
          tween: Tween(end: dragging && !skipScale ? 1.0 : 0.0),
          duration: skipScale ? Duration.zero : SeedDuration.pressedScale,
          curve: SeedCurves.pressedScale,
          builder: (context, progress, child) => _AttachmentDragScale(
            progress: progress,
            disableAnimations: skipScale,
            child: child!,
          ),
          child: content,
        );
      },
    );
    if (reorderable) {
      return SizedBox(
        height: math.max(
          trigger?.height ?? 0,
          items.any(isFile) ? _fileHeight(context, typography) : itemSize,
        ),
        child: _AttachmentReorderList(
          items: items,
          padding: listPadding,
          revealInsets: insets,
          header: trigger?.widget,
          headerWidth: trigger?.width ?? 0,
          itemSize: itemSize,
          canReorder: (item) =>
              enabled && !readOnly && item.enabled && !item.readOnly,
          onReorder: onReorder!,
          isFile: isFile,
          itemActions: (context, item, moving) {
            final remove = _removeAction(
              item,
              dragging: moving || _AttachmentDragProxyScope.draggingOf(context),
            );
            CustomSemanticsAction action(SeedLabel key) =>
                CustomSemanticsAction(
                  label: SeedLocalizations.label(context, key),
                );
            return {
              action(SeedLabel.deleteFile): ?remove,
              action(SeedLabel.retryUpload): ?_retryAction(item),
            };
          },
          itemBuilder: preview,
        ),
      );
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: listPadding,
      // The remove button overhangs the item's corner.
      clipBehavior: Clip.none,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trigger != null) revealing(trigger.widget),
          for (var index = 0; index < items.length; index++)
            Padding(
              key: ValueKey(items[index].id),
              padding: EdgeInsetsDirectional.only(
                start: showTrigger || index > 0 ? 8 : 0,
              ),
              child: revealing(preview(items[index], false, null)),
            ),
        ],
      ),
    );
  }

  Widget? _customPreview(BuildContext context, SeedAttachmentItem item) {
    final child = tileBuilder?.call(context, item);
    if (child == null) return null;
    return ExcludeFocus(child: IgnorePointer(child: child));
  }

  Widget _buildFileItem(
    BuildContext context,
    SeedAttachmentItem item,
    SeedColorScheme colors,
    SeedTypography typography, {
    required bool muted,
    required bool movable,
  }) {
    final foreground = muted ? colors.fg.disabled : null;
    final hasOverlay = item.status.isLoading || _showsRetry(item);
    final custom = hasOverlay ? null : _customPreview(context, item);
    final tile = SizedBox(
      width: _attachmentFileTileWidth,
      height: _fileHeight(context, typography),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.bg.transparent,
          borderRadius: SeedBorderRadius.r3,
          border: Border.all(color: colors.stroke.neutralWeak, width: 1),
        ),
        child: item.status.isLoading
            ? Center(
                child: Semantics(
                  container: movable,
                  label: SeedLocalizations.label(
                    context,
                    SeedLabel.uploadingFile,
                  ),
                  child: SeedProgressCircle(size: 24, value: item.progress),
                ),
              )
            : _showsRetry(item)
            ? _buildRetryAction(context, item, colors, typography)
            : custom != null
            ? ClipRRect(borderRadius: SeedBorderRadius.r3, child: custom)
            : Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: SeedDimension.x4,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Container(
                      width: SeedDimension.x12,
                      height: SeedDimension.x12,
                      decoration: BoxDecoration(
                        color: colors.bg.neutralWeak,
                        borderRadius: SeedBorderRadius.r2,
                      ),
                      child: Icon(
                        Icons.insert_drive_file_outlined,
                        size: SeedDimension.x6,
                        color: foreground ?? colors.fg.neutralSubtle,
                      ),
                    ),
                    const SizedBox(width: SeedDimension.x2_5),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (item.name != null)
                            _SeedAttachmentFileName(
                              name: item.name!,
                              style: typography.t2Medium.copyWith(
                                color: foreground ?? colors.fg.neutral,
                              ),
                            ),
                          if (item.sizeText != null)
                            Text(
                              item.sizeText!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: typography.t1Regular.copyWith(
                                color: foreground ?? colors.fg.neutralSubtle,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
    // React keeps the filename on the reorder handle when an upload or
    // retry overlay hides the metadata. Name the node with the move actions.
    return movable && hasOverlay && item.name != null
        ? Semantics(label: item.name, child: tile)
        : tile;
  }

  bool _showsRetry(SeedAttachmentItem item) =>
      item.status == SeedAttachmentStatus.error && onRetry != null;

  VoidCallback? _retryAction(SeedAttachmentItem item) =>
      _showsRetry(item) &&
          enabled &&
          !readOnly &&
          item.enabled &&
          !item.readOnly
      ? () => onRetry!(item)
      : null;

  Widget _buildRetryAction(
    BuildContext context,
    SeedAttachmentItem item,
    SeedColorScheme colors,
    SeedTypography typography, {
    bool image = false,
  }) {
    final retry = _retryAction(item);
    final color = image ? const Color(0xFFFFFFFF) : colors.fg.neutralSubtle;
    return Tooltip(
      message: SeedLocalizations.label(context, SeedLabel.retryUpload),
      child: SeedPressable(
        enabled: retry != null,
        semanticsLabel: SeedLocalizations.label(context, SeedLabel.retryUpload),
        onTap: retry,
        focusRingInside: true,
        focusBorderRadius: SeedBorderRadius.r3,
        builder: (context, isPressed) => ColoredBox(
          color: isPressed
              ? colors.bg.transparentPressed
              : colors.bg.transparent,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.refresh, size: 24, color: color),
                const SizedBox(height: SeedDimension.x1),
                Text(
                  SeedLocalizations.label(context, SeedLabel.retry),
                  style: typography.t2Medium.copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImageItem(
    BuildContext context,
    SeedAttachmentItem item,
    SeedColorScheme colors,
    SeedTypography typography, {
    required AttachmentDisplayScope? display,
    required bool reorderable,
    required int? source,
  }) {
    final uploadLabel = display == null ? item.name : null;
    Widget fallback(IconData icon, {double? size}) {
      final child = Center(
        child: Icon(icon, color: colors.fg.neutralSubtle, size: size),
      );
      return uploadLabel == null
          ? child
          : Semantics(
              container: true,
              image: true,
              label: uploadLabel,
              child: child,
            );
    }

    final custom = _customPreview(context, item);
    final imageProvider = custom == null ? item.effectiveImageProvider : null;
    final thumbnail = Container(
      width: itemSize,
      height: itemSize,
      decoration: BoxDecoration(
        color: colors.bg.neutralWeak,
        borderRadius: SeedBorderRadius.r3,
        border: Border.all(color: colors.stroke.neutralSubtle, width: 1.0),
      ),
      clipBehavior: Clip.antiAlias,
      child: custom != null
          ? Semantics(
              excludeSemantics: true,
              image: uploadLabel != null,
              label: uploadLabel,
              child: custom,
            )
          : imageProvider != null
          ? Image(
              image: imageProvider,
              semanticLabel: uploadLabel,
              excludeFromSemantics: display != null,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  fallback(Icons.broken_image_outlined),
            )
          : fallback(Icons.insert_drive_file_outlined, size: 24),
    );
    final displayLabel = display?.previewSemanticLabelBuilder
        ?.call(item)
        ?.trim();
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (displayLabel != null && displayLabel.isNotEmpty)
          Semantics(
            // In the reorderable list, the item node also owns the move actions.
            container: !reorderable,
            image: true,
            label: displayLabel,
            child: thumbnail,
          )
        else if (source != null &&
            (uploadLabel == null || uploadLabel.trim().isEmpty))
          // Name the reorder action independently of the decorative image.
          Semantics(label: _imageName(context, source), child: thumbnail)
        else
          thumbnail,

        // Representative badge at bottom. typeImage.enabled.badge blurs the
        // thumbnail behind it (backdropBlur 2px, CSS 3.5.0); CSS blur() and
        // Flutter's sigma share the Gaussian standard deviation.
        if (item.isRepresentative)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(SeedRadius.r3),
                bottomRight: Radius.circular(SeedRadius.r3),
              ),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(
                  sigmaX: _attachmentBadgeBackdropBlur,
                  sigmaY: _attachmentBadgeBackdropBlur,
                ),
                child: Container(
                  height: SeedDimension.x6,
                  padding: const EdgeInsets.symmetric(
                    horizontal: SeedDimension.x1,
                  ),
                  alignment: Alignment.center,
                  color: colors.bg.overlay,
                  child: Text(
                    _representativeLabel ??
                        SeedLocalizations.label(
                          context,
                          SeedLabel.representative,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: typography.t2Medium.copyWith(
                      color: const Color(0xFFFFFFFF),
                    ),
                  ),
                ),
              ),
            ),
          ),

        if (item.duration != null ||
            item.durationLabel != null ||
            item.durationBadge != null)
          Positioned(
            top: SeedDimension.x1_5,
            left: SeedDimension.x1_5,
            child: _SeedAttachmentDurationBadge(
              duration: item.duration,
              label: item.durationLabel,
              semanticsLabel: item.durationSemanticsLabel,
              child: item.durationBadge,
            ),
          ),

        // Loading overlay
        if (item.status.isLoading)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: colors.bg.overlay,
                borderRadius: SeedBorderRadius.r3,
              ),
              child: Center(
                child: SeedProgressCircle(
                  size: 24,
                  value: item.progress,
                  tone: SeedProgressCircleTone.staticWhite,
                ),
              ),
            ),
          ),

        // Error overlay with retry
        if (_showsRetry(item))
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: colors.bg.overlay,
                borderRadius: SeedBorderRadius.r3,
              ),
              child: _buildRetryAction(
                context,
                item,
                colors,
                typography,
                image: true,
              ),
            ),
          ),
      ],
    );
  }

  double _fileHeight(BuildContext context, SeedTypography typography) {
    double height(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
      )..layout();
      final result = painter.height;
      painter.dispose();
      return result;
    }

    return math.max(
      80,
      height('Ag\nAg', typography.t2Medium) +
          height('Ag', typography.t1Regular) +
          16,
    );
  }

  VoidCallback? _removeAction(
    SeedAttachmentItem item, {
    required bool dragging,
  }) =>
      !readOnly &&
          item.enabled &&
          !item.readOnly &&
          item.removeEnabled &&
          !item.isDragging &&
          !dragging &&
          onRemove != null
      ? () => onRemove!(item)
      : null;

  Widget _buildRemoveButton(
    BuildContext context,
    VoidCallback? remove,
    SeedColorScheme colors,
  ) {
    return _RemoveButtonHitTarget(
      child: SeedPressable(
        enabled: remove != null,
        semanticsLabel: SeedLocalizations.label(context, SeedLabel.deleteFile),
        enableScale: true,
        onTap: remove,
        focusRingInside: true,
        focusBorderRadius: SeedBorderRadius.full,
        builder: (context, isPressed) {
          return Container(
            width: SeedDimension.x5,
            height: SeedDimension.x5,
            decoration: BoxDecoration(
              color: isPressed
                  ? colors.bg.layerDefaultPressed
                  : colors.bg.layerDefault,
              shape: BoxShape.circle,
              border: Border.all(color: colors.stroke.neutralWeak, width: 1.0),
            ),
            child: Center(
              child: Icon(
                Icons.close_rounded,
                size: SeedDimension.x2_5,
                color: remove == null ? colors.fg.disabled : colors.fg.neutral,
              ),
            ),
          );
        },
      ),
    );
  }
}

String _imageName(BuildContext context, int index) =>
    Localizations.maybeLocaleOf(context)?.languageCode == 'ko'
    ? '${index + 1}번째 이미지'
    : 'Image ${index + 1}';

// The reorderable strip. It mirrors Material's ReorderableListView layout
// (header sliver followed by the reorderable sliver, same padding split) on
// top of the package's copy of the Flutter reorderable sliver, which can
// leave the move accessibility actions off items that cannot be reordered.
//
// A keyboard reorder is provisional: the moving item is shown at its target
// position, as in the upstream sortable example, and the consumer's callback
// runs once when Space commits it. Escape or losing focus restores the order.
class _AttachmentReorderList extends StatefulWidget {
  const _AttachmentReorderList({
    required this.items,
    required this.padding,
    required this.revealInsets,
    required this.header,
    required this.headerWidth,
    required this.itemSize,
    required this.canReorder,
    required this.isFile,
    required this.itemActions,
    required this.onReorder,
    required this.itemBuilder,
  });

  final List<SeedAttachmentItem> items;
  final EdgeInsets padding;
  // extendSafeAreaX: keeps revealed items inside these insets. Zero when the
  // flag is false; the reveal wrappers stay so the item trees do not change.
  final SeedSafeAreaX revealInsets;
  final Widget? header;
  final double headerWidth;
  final double itemSize;
  final bool Function(SeedAttachmentItem item) canReorder;
  final Map<CustomSemanticsAction, VoidCallback> Function(
    BuildContext,
    SeedAttachmentItem,
    bool,
  )
  itemActions;
  final ReorderCallback onReorder;
  final bool Function(SeedAttachmentItem item) isFile;
  final Widget Function(SeedAttachmentItem item, bool moving, int? source)
  itemBuilder;

  @override
  State<_AttachmentReorderList> createState() => _AttachmentReorderListState();
}

// A boundary takes one traversal request only when its item is outside the
// sliver cache. It has no semantics or pointer target of its own.
class _AttachmentBoundaryNode extends FocusNode {
  _AttachmentBoundaryNode(this.needsReveal);

  final bool Function() needsReveal;

  // Capture the origin before the focus manager changes primaryFocus.
  int? from;

  @override
  void requestFocus([FocusNode? node]) {
    final origin = primaryFocus?.context;
    from =
        origin != null &&
            origin.mounted &&
            origin.findAncestorStateOfType<_AttachmentReorderListState>() ==
                context?.findAncestorStateOfType<_AttachmentReorderListState>()
        ? origin
              .findAncestorWidgetOfExactType<_AttachmentKeyboardReorder>()
              ?.position
        : null;
    super.requestFocus(node);
  }

  @override
  bool get skipTraversal =>
      super.skipTraversal || (!hasPrimaryFocus && !needsReveal());
}

class _AttachmentReorderListState extends State<_AttachmentReorderList> {
  static final _announcementToken = RegExp(r'\{name\}|\{position\}');

  // Keyboard move in progress: the item's index in widget.items and the
  // position it is provisionally shown at.
  int? _from;
  int? _target;
  String? _movingId;
  List<String>? _keyboardOrder;
  String? _pointerName;
  int? _pointerIndex;
  VoidCallback? _announcePointerCancel;

  List<String> get _ids => [for (final item in widget.items) item.id];
  bool _pointerDrag = false;

  final ScrollController _controller = ScrollController();

  late final _startBoundary = _AttachmentBoundaryNode(
    () => _needsReveal(false),
  );
  late final _endBoundary = _AttachmentBoundaryNode(() => _needsReveal(true));

  int _destination(bool end, {int? from}) {
    final items = widget.items;
    if (from == null) {
      return end
          ? items.lastIndexWhere(widget.canReorder)
          : items.indexWhere(widget.canReorder);
    }
    return end
        ? items.indexWhere(widget.canReorder, from + 1)
        : items.lastIndexWhere(widget.canReorder, from - 1);
  }

  bool _needsReveal(bool end) {
    final index = _destination(end);
    if (index < 0) return false;
    final key = _AttachmentItemGlobalKey(
      ValueKey(widget.items[index].id),
      this,
    );
    return key.currentContext == null;
  }

  // From outside, enter at the first or last editable file. Within the
  // strip, cross a long run of disabled items to the next editable file.
  void _enter(_AttachmentBoundaryNode node, bool end) {
    final from = node.from;
    final index = _destination(end, from: from);
    final backwards = from == null ? end : !end;

    // The consumer may remove or disable the destination during layout.
    void resume() {
      if (backwards) {
        node.previousFocus();
      } else {
        node.nextFocus();
      }
    }

    if (index < 0) return resume();
    final id = widget.items[index].id;
    _reveal(index);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !node.hasPrimaryFocus) return;
      if (index >= widget.items.length || widget.items[index].id != id) {
        return resume();
      }
      // The end extent may have changed when the sliver built this file.
      _reveal(index);
      final targets = node.parent!.traversalDescendants.where((other) {
        final item = other.context
            ?.findAncestorWidgetOfExactType<_AttachmentKeyboardReorder>();
        return item?.position == index;
      });
      if (targets.isEmpty) return resume();
      // Within one file the last stop can be Remove or Retry.
      final order = ReadingOrderTraversalPolicy().sortDescendants(
        targets,
        node,
      );
      (backwards ? order.last : order.first).requestFocus();
    });
  }

  Widget _boundary(bool end) {
    final node = end ? _endBoundary : _startBoundary;
    return SliverToBoxAdapter(
      child: Focus.withExternalFocusNode(
        focusNode: node,
        includeSemantics: false,
        onFocusChange: (focused) {
          if (focused && mounted) _enter(node, end);
        },
        child: const SizedBox.shrink(),
      ),
    );
  }

  @override
  void dispose() {
    _startBoundary.dispose();
    _endBoundary.dispose();
    _controller.dispose();
    super.dispose();
  }

  bool get _hasHeader => widget.header != null;

  bool get _rtl => Directionality.of(context) == TextDirection.rtl;

  // The header sliver takes the start padding and the list sliver the end
  // padding. SliverPadding resolves physical insets along the axis
  // direction, so in RTL the start padding is the right one.
  EdgeInsets get _listPadding => !_hasHeader
      ? widget.padding
      : _rtl
      ? widget.padding.copyWith(right: 0)
      : widget.padding.copyWith(left: 0);

  EdgeInsets get _headerPadding => _rtl
      ? widget.padding.copyWith(left: 0)
      : widget.padding.copyWith(right: 0);

  // Reveal the new position in the same layout as the provisional order.
  // Animating to a far position can leave the moved item outside the sliver's
  // cache for a frame, unmounting its keyboard focus before it can be dropped.
  void _reveal(int display) {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    var leading = _rtl ? widget.padding.right : widget.padding.left;
    if (_hasHeader) leading += widget.headerWidth;
    for (var i = 0; i < display; i++) {
      leading += _extent(i);
    }
    final trailing = leading + _extent(display);
    // React's container scroll-padding equals the safe-area insets under
    // extendSafeAreaX, so the item stops at the inset boundary.
    final insets = widget.revealInsets;
    final direction = Directionality.of(context);
    final before = insets.start(direction), after = insets.end(direction);
    var target = position.pixels;
    if (leading - before < position.pixels) {
      target = leading - before;
    } else if (trailing + after >
        position.pixels + position.viewportDimension) {
      target = trailing + after - position.viewportDimension;
    }
    target = target.clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((target - position.pixels).abs() < 0.5) return;
    position.jumpTo(target);
  }

  @override
  void didUpdateWidget(_AttachmentReorderList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final from = _from, target = _target;
    if (from == null || target == null) return;
    // While dragging, keep the permutation valid so the sliver can detect
    // an external change even when the new order matches the old preview.
    if (from >= widget.items.length ||
        target >= widget.items.length ||
        (!_pointerDrag &&
            (!listEquals(_keyboardOrder, _ids) ||
                !widget.canReorder(widget.items[from])))) {
      _from = _target = _movingId = null;
    }
  }

  // Index in widget.items of the item shown at a display position.
  int _actual(int display) {
    final from = _from, target = _target;
    if (from == null || target == null || from == target) return display;
    if (display == target) return from;
    if (from < target) {
      return display >= from && display < target ? display + 1 : display;
    }
    return display > target && display <= from ? display - 1 : display;
  }

  // File and image tiles have known horizontal extents even when filenames
  // wrap or text scaling changes their height. Providing the actual extent
  // prevents the lazily-built sliver from underestimating maxScrollExtent
  // after dynamic add/remove and during edge auto-scrolling.
  double _extent(int display) =>
      (widget.isFile(widget.items[_actual(display)])
          ? _attachmentFileTileWidth
          : widget.itemSize) +
      (_hasHeader || display > 0 ? 8.0 : 0.0);

  String _name(int source) {
    final item = widget.items[source];
    final name = item.name;
    if (name != null && name.trim().isNotEmpty) return name;
    return widget.isFile(item) ? '${source + 1}' : _imageName(context, source);
  }

  VoidCallback _announcement(SeedLabel key, String name, int index) {
    final position = '${index + 1}';
    final message = SeedLocalizations.label(context, key).replaceAllMapped(
      _announcementToken,
      (match) => match[0] == '{name}' ? name : position,
    );
    final view = View.of(context);
    final direction = Directionality.of(context);
    return () => SemanticsService.sendAnnouncement(view, message, direction);
  }

  void _start(int index) {
    if (_pointerDrag) return;
    final item = widget.items[index];
    setState(() {
      _from = _target = index;
      _movingId = item.id;
      _keyboardOrder = _ids;
    });
    _announcement(SeedLabel.reorderStarted, _name(index), index)();
  }

  void _move(int delta) {
    final target = _target;
    if (target == null) return;
    final next = (target + delta).clamp(0, widget.items.length - 1);
    if (next == target) return;
    setState(() => _target = next);
    _reveal(next);
  }

  void _cancel({bool announce = true}) {
    final from = _from;
    if (from == null) return;
    setState(() => _from = _target = _movingId = null);
    _reveal(from);
    if (announce) {
      _announcement(SeedLabel.reorderCanceled, _name(from), from)();
    }
  }

  void _commit() {
    final from = _from, target = _target;
    if (from == null || target == null) return;
    final valid =
        listEquals(_keyboardOrder, _ids) &&
        widget.canReorder(widget.items[from]);
    setState(() => _from = _target = _movingId = null);
    if (!valid) return;
    // As in the official sortable example, finishing announces the resulting
    // position even when it equals the starting one.
    _announcement(SeedLabel.reorderDropped, _name(from), target)();
    if (target != from) {
      widget.onReorder(from, target > from ? target + 1 : target);
    }
  }

  void _startPointerDrag(int index) {
    final name = _name(_actual(index));
    _pointerName = name;
    _pointerIndex = index;
    _announcement(SeedLabel.reorderStarted, name, index)();
    // Reset can run while the sliver is being disposed.
    _announcePointerCancel = _announcement(
      SeedLabel.reorderCanceled,
      name,
      index,
    );
    // The sliver has already picked up the tile at its displayed index.
    // Keep that layout until it removes the proxy and resets the gaps.
    _pointerDrag = true;
    if (_from != null) setState(() {});
  }

  void _endPointerDrag(int insertion) {
    _announcePointerCancel = null;
    final display = _pointerIndex!;
    final destination = insertion > display ? insertion - 1 : insertion;
    final target = _originalDestination(display, destination);
    _announcement(SeedLabel.reorderDropped, _pointerName!, target)();
  }

  void _resetPointerDrag() {
    _announcePointerCancel?.call();
    _announcePointerCancel = null;
    // The sliver rebuilds its children after resetting the drag.
    _pointerDrag = false;
    _from = _target = _movingId = null;
  }

  int _originalDestination(int display, int destination) {
    final from = _actual(display);
    if (display == destination) return from;
    var to = destination;
    final previewFrom = _from, previewTo = _target;
    if (previewFrom != null && previewTo != null && from != previewFrom) {
      // Translate the destination among the unaffected items, then put the
      // keyboard-previewed item back in its original position. A shared gap
      // uses the side of the previewed item where the pointer dropped.
      final previewPosition = previewTo - (display < previewTo ? 1 : 0);
      final originalPosition = previewFrom - (from < previewFrom ? 1 : 0);
      final afterPreview = previewPosition < destination;
      if (afterPreview) to--;
      if (originalPosition < to || (originalPosition == to && afterPreview)) {
        to++;
      }
    }
    return to;
  }

  void _reorderDisplayedItem(int display, int destination) {
    final from = _actual(display);
    final to = _originalDestination(display, destination);
    if (!_pointerDrag) _cancel(announce: false);
    if (from != to && widget.canReorder(widget.items[from])) {
      widget.onReorder(from, to > from ? to + 1 : to);
    }
  }

  // The official item recipe has no drop shadow while dragging: the whole
  // item shrinks by the standard SEED Scale Feedback
  // (`:is([aria-grabbed=true], [data-dragging])` uses createScaleFeedbackStyles
  // with FEEDBACK_SCALE_TRANSITION). Material's ReorderableListView default
  // instead lifts the proxy with elevation, so replace it with that feedback
  // and mark the copy as dragging for the item's `dragging` state.
  //
  // The proxy builds in the overlay, which only captures inherited themes,
  // so the input's own reduced-motion setting is read here and passed on.
  bool _disableAnimations = false;

  Widget _proxyDecorator(Widget child, int index, Animation<double> animation) {
    return _AttachmentDragProxyScope(
      child: _AttachmentDragFeedback(
        animation: animation,
        disableAnimations: _disableAnimations,
        child: child,
      ),
    );
  }

  KeyedSubtree _buildItem(
    BuildContext context,
    int display,
    Map<CustomSemanticsAction, VoidCallback> moveActions,
  ) {
    final actual = _actual(display);
    final item = widget.items[actual];
    final movable = widget.canReorder(item);
    final moving = !_pointerDrag && _from == actual;
    final preview = widget.itemBuilder(item, moving, movable ? actual : null);
    final gap = _hasHeader || display > 0 ? 8.0 : 0.0;
    final content = SeedSafeAreaXFocusReveal(
      insets: widget.revealInsets,
      startGap: gap,
      child: Padding(
        key: ValueKey(item.id),
        // Keep the inter-item gap outside the focus ring and drag listener.
        padding: EdgeInsetsDirectional.only(start: gap),
        child: movable
            ? _AttachmentKeyboardReorder(
                position: display,
                count: widget.items.length,
                moving: moving,
                isMoving: () => !_pointerDrag && _movingId == item.id,
                onStart: () => _start(actual),
                onMove: _move,
                onCommit: _commit,
                onCancel: _cancel,
                child: SeedReorderableDragStartListener(
                  index: display,
                  axis: Axis.horizontal,
                  touchHold: (delay: Duration(milliseconds: 250), tolerance: 5),
                  child: preview,
                ),
              )
            : preview,
      ),
    );
    final itemKey = _AttachmentItemGlobalKey(ValueKey(item.id), this);
    return KeyedSubtree(
      // Give a moved handle a fresh semantics node. On web, reparenting the
      // old DOM node blurs it, and an unchanged focused flag won't refocus it.
      key: kIsWeb ? ValueKey((item.id, display)) : itemKey,
      child: Builder(
        // Resolve actions in the preview's context, including the drag proxy.
        builder: (context) => Semantics(
          container: true,
          customSemanticsActions: {
            ...moveActions,
            ...widget.itemActions(context, item, moving),
          },
          // Keep the FocusNode and preview state with the item, below the
          // semantics boundary. The overlay builds a separate copy.
          child: kIsWeb && !_AttachmentDragProxyScope.draggingOf(context)
              ? KeyedSubtree(key: itemKey, child: content)
              : content,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    return FocusTraversalGroup(
      policy: WidgetOrderTraversalPolicy(),
      child: CustomScrollView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        shrinkWrap: true,
        clipBehavior: Clip.none,
        slivers: [
          if (_hasHeader)
            SliverPadding(
              padding: _headerPadding,
              sliver: SliverToBoxAdapter(child: widget.header),
            ),
          _boundary(false),
          FocusTraversalGroup(
            child: SliverPadding(
              padding: _listPadding,
              sliver: SeedSliverReorderableList(
                itemCount: widget.items.length,
                itemId: (index) {
                  final actual = _actual(index);
                  return actual < widget.items.length
                      ? widget.items[actual].id
                      : null;
                },
                itemExtentBuilder: (index, _) => _extent(index),
                itemBuilder: _buildItem,
                canReorderItem: (index) =>
                    widget.canReorder(widget.items[_actual(index)]),
                proxyDecorator: _proxyDecorator,
                onReorderStart: _startPointerDrag,
                onReorderEnd: _endPointerDrag,
                onDragReset: _resetPointerDrag,
                onReorderItem: _reorderDisplayedItem,
              ),
            ),
          ),
          _boundary(true),
        ],
      ),
    );
  }
}

/// Marks the drag proxy's subtree so [SeedAttachmentInput] builds its copy in
/// the item's `dragging` state, like React's `[data-dragging]` root. The
/// consumer-facing [SeedAttachmentItem.isDragging] keeps its own meaning.
class _AttachmentDragProxyScope extends InheritedWidget {
  const _AttachmentDragProxyScope({required super.child});

  /// Whether [context] is inside a drag proxy.
  static bool draggingOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AttachmentDragProxyScope>() !=
      null;

  @override
  bool updateShouldNotify(_AttachmentDragProxyScope oldWidget) => false;
}

/// Applies the official drag feedback to the dragged proxy: Scale Feedback
/// derived from the item's rendered size, animated with the pressed-scale
/// transition. The official item has no elevation while dragging.
///
/// The reorderable list's proxy animation runs 0 → 1 when the drag starts and
/// reverses to 0 when it is dropped, so it doubles as the enter/exit progress.
class _AttachmentDragFeedback extends StatelessWidget {
  const _AttachmentDragFeedback({
    required this.animation,
    required this.disableAnimations,
    required this.child,
  });

  final Animation<double> animation;
  final bool disableAnimations;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) => _AttachmentDragScale(
        // FEEDBACK_SCALE_TRANSITION in the official createScaleFeedbackStyles.
        progress: SeedCurves.pressedScale.transform(animation.value),
        disableAnimations: disableAnimations,
        child: child!,
      ),
      child: child,
    );
  }
}

/// Scales [child] around its center by the standard SEED Scale Feedback.
///
/// The scale is computed in paint from this box's own laid-out size, the size
/// React measures from the dragged element, so no post-frame measurement is
/// needed. `scale = 1 - (1 - target) * progress`, with the target from
/// [SeedScaleCalculator]; reduced motion stays at 1.
class _AttachmentDragScale extends SingleChildRenderObjectWidget {
  const _AttachmentDragScale({
    required this.progress,
    required this.disableAnimations,
    required Widget super.child,
  });

  final double progress;
  final bool disableAnimations;

  @override
  _RenderAttachmentDragScale createRenderObject(BuildContext context) =>
      _RenderAttachmentDragScale(progress, disableAnimations);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderAttachmentDragScale renderObject,
  ) {
    renderObject
      ..progress = progress
      ..disableAnimations = disableAnimations;
  }
}

class _RenderAttachmentDragScale extends RenderProxyBox {
  _RenderAttachmentDragScale(this._progress, this._disableAnimations);

  double get progress => _progress;
  double _progress;
  set progress(double value) {
    if (_progress == value) return;
    _progress = value;
    markNeedsPaint();
  }

  bool get disableAnimations => _disableAnimations;
  bool _disableAnimations;
  set disableAnimations(bool value) {
    if (_disableAnimations == value) return;
    _disableAnimations = value;
    markNeedsPaint();
  }

  double get _scale {
    if (_disableAnimations) return 1;
    final target = SeedScaleCalculator.calculateScale(
      width: size.width,
      height: size.height,
    );
    return 1 - (1 - target) * _progress;
  }

  // T(center) * S * T(-center), as RenderTransform does for Alignment.center.
  Matrix4 get _transform {
    final scale = _scale;
    return Matrix4.diagonal3Values(scale, scale, 1)..setTranslationRaw(
      size.width * (1 - scale) / 2,
      size.height * (1 - scale) / 2,
      0,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    if (_scale == 1) {
      super.paint(context, offset);
      layer = null;
      return;
    }
    final Layer? oldLayer = layer;
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _transform,
      super.paint,
      oldLayer: oldLayer is TransformLayer ? oldLayer : null,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.multiply(_transform);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return result.addWithPaintTransform(
      transform: _transform,
      position: position,
      hitTest: (BoxHitTestResult result, Offset position) =>
          super.hitTestChildren(result, position: position),
    );
  }
}

class _AttachmentItemGlobalKey extends GlobalObjectKey {
  const _AttachmentItemGlobalKey(this.subKey, this.state) : super(subKey);

  final Key subKey;
  final State state;

  @override
  bool operator ==(Object other) =>
      other is _AttachmentItemGlobalKey &&
      other.subKey == subKey &&
      other.state == state;

  @override
  int get hashCode => Object.hash(subKey, state);
}

// The keyboard reorder handle of one movable item: Space picks the item up
// and drops it, the arrow keys move it and Escape cancels.
class _AttachmentKeyboardReorder extends StatefulWidget {
  const _AttachmentKeyboardReorder({
    required this.position,
    required this.count,
    required this.moving,
    required this.isMoving,
    required this.onStart,
    required this.onMove,
    required this.onCommit,
    required this.onCancel,
    required this.child,
  });

  final int position;
  final int count;
  final bool moving;
  final bool Function() isMoving;
  final VoidCallback onStart;
  final ValueChanged<int> onMove;
  final VoidCallback onCommit;
  final VoidCallback onCancel;
  final Widget child;

  @override
  State<_AttachmentKeyboardReorder> createState() =>
      _AttachmentKeyboardReorderState();
}

class _AttachmentKeyboardReorderState
    extends State<_AttachmentKeyboardReorder> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!node.hasPrimaryFocus ||
        (event is! KeyDownEvent && event is! KeyRepeatEvent)) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.space && event is KeyDownEvent) {
      widget.isMoving() ? widget.onCommit() : widget.onStart();
      return KeyEventResult.handled;
    }
    if (!widget.isMoving()) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      widget.onCancel();
      return KeyEventResult.handled;
    }
    final isRight = event.logicalKey == LogicalKeyboardKey.arrowRight;
    final isLeft = event.logicalKey == LogicalKeyboardKey.arrowLeft;
    if (!isRight && !isLeft) return KeyEventResult.ignored;
    final forward =
        isRight == (Directionality.of(context) == TextDirection.ltr);
    widget.onMove(forward ? 1 : -1);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final moving =
        widget.moving && !_AttachmentDragProxyScope.draggingOf(context);
    final hint = moving
        ? SeedLocalizations.label(
            context,
            SeedLabel.reorderMovingHint,
          ).replaceAll('{position}', '${widget.position + 1}')
        : SeedLocalizations.label(context, SeedLabel.reorderStartHint);
    return Focus(
      focusNode: _focusNode,
      onKeyEvent: _onKey,
      onFocusChange: (focused) {
        if (!focused && widget.isMoving()) widget.onCancel();
        setState(() {});
      },
      child: Semantics(
        hint: hint,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: SeedBorderRadius.r3,
            border: _focusNode.hasPrimaryFocus
                ? Border.all(
                    color: context.seedColor.stroke.focusRing,
                    width: 2,
                    strokeAlign: 3,
                  )
                : null,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              widget.child,
              if (moving)
                PositionedDirectional(
                  bottom: 0,
                  end: 0,
                  child: ExcludeSemantics(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: context.seedColor.bg.neutralSolid,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          '${widget.position + 1} / ${widget.count}',
                          style: TextStyle(
                            color: context.seedColor.fg.onNeutralSolid,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lets a remove button's overhang receive pointers. React positions the
/// button 4px past the item's top-right corner, and the browser hit tests that
/// overhang because the item does not clip it. Flutter stops at the item's
/// bounds, so this list-level scope routes those points to the button.
class _RemoveButtonHitScope extends SingleChildRenderObjectWidget {
  const _RemoveButtonHitScope({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRemoveButtonHitScope();
}

class _RenderRemoveButtonHitScope extends RenderProxyBox {
  final Set<_RenderRemoveButtonHitTarget> _targets = {};

  Offset? _toLocal(RenderBox box, Offset position) {
    final inverse = Matrix4.tryInvert(box.getTransformTo(this));
    return inverse == null
        ? null
        : MatrixUtils.transformPoint(inverse, position);
  }

  // Whether the ordinary hit test reaches [target] through every ancestor box.
  bool _reachable(_RenderRemoveButtonHitTarget target, Offset position) {
    for (
      var node = target.parent;
      node != null && node != this;
      node = node.parent
    ) {
      if (node is! RenderBox || !node.hasSize) continue;
      final local = _toLocal(node, position);
      if (local == null || !node.size.contains(local)) return false;
    }
    return true;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final overhang = Rect.fromLTRB(
      0,
      -SeedDimension.x1,
      size.width + SeedDimension.x1,
      size.height,
    );
    if (overhang.contains(position)) {
      for (final target in _targets) {
        if (!target.hasSize) continue;
        final local = _toLocal(target, position);
        if (local == null ||
            !target.size.contains(local) ||
            _reachable(target, position)) {
          continue;
        }
        final hit = result.addWithPaintTransform(
          transform: target.getTransformTo(this),
          position: position,
          hitTest: (result, local) => target.hitTest(result, position: local),
        );
        if (hit) {
          result.add(BoxHitTestEntry(this, position));
          return true;
        }
      }
    }
    return super.hitTest(result, position: position);
  }
}

class _RemoveButtonHitTarget extends SingleChildRenderObjectWidget {
  const _RemoveButtonHitTarget({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRemoveButtonHitTarget();
}

class _RenderRemoveButtonHitTarget extends RenderProxyBox {
  _RenderRemoveButtonHitScope? _scope;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var node = parent;
    while (node != null && node is! _RenderRemoveButtonHitScope) {
      node = node.parent;
    }
    _scope = node as _RenderRemoveButtonHitScope?;
    _scope?._targets.add(this);
  }

  @override
  void detach() {
    _scope?._targets.remove(this);
    _scope = null;
    super.detach();
  }
}

/// The official removeButtonMask: a 24px hole, 6px past the top-right corner,
/// so the gap around the button shows whatever lies behind the item.
class _RemoveButtonNotch extends CustomClipper<Path> {
  const _RemoveButtonNotch();

  @override
  Path getClip(Size size) => Path.combine(
    PathOperation.difference,
    Path()..addRect(Offset.zero & size),
    Path()..addOval(
      Rect.fromCircle(center: Offset(size.width + 6 - 12, -6 + 12), radius: 12),
    ),
  );

  @override
  bool shouldReclip(_RemoveButtonNotch oldClipper) => false;
}

/// Fits two lines while keeping the extension visible, as the official
/// `AttachmentInput.ItemName` does with `MiddleTruncate`.
class _SeedAttachmentFileName extends StatelessWidget {
  const _SeedAttachmentFileName({required this.name, required this.style});
  final String name;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    // The official splitFileName: the last dot starts the extension unless it
    // is the first character (a dotfile).
    final characters = name.characters.toList();
    final dot = characters.lastIndexOf('.');
    return SeedMiddleTruncate(
      name,
      end: dot > 0 ? characters.length - dot : 0,
      maxLines: 2,
      style: style,
    );
  }
}

// Official AttachmentInput/AttachmentDisplay ItemDurationBadge
// (attachment-input-item.yaml typeImage.enabled.durationBadge, React 3.5.0).
class _SeedAttachmentDurationBadge extends StatelessWidget {
  const _SeedAttachmentDurationBadge({
    this.duration,
    this.label,
    this.semanticsLabel,
    this.child,
  });

  final Duration? duration;
  final String? label;
  final String? semanticsLabel;
  final Widget? child;

  static final _blur = ui.ImageFilter.blur(
    sigmaX: _attachmentBadgeBackdropBlur,
    sigmaY: _attachmentBadgeBackdropBlur,
  );

  @override
  Widget build(BuildContext context) {
    final value = duration;
    final spoken =
        semanticsLabel ??
        (value == null
            ? label
            : SeedLocalizations.attachmentDurationLabel(context, value) ??
                  _attachmentDurationPhrase(context, value));
    final style = context.seedTypography.t1Medium.copyWith(
      color: SeedPalette.staticWhite,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final content = child;
    final badge = ClipRRect(
      borderRadius: SeedBorderRadius.full,
      child: BackdropFilter(
        filter: _blur,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: SeedDimension.x1_5,
            vertical: SeedDimension.x0_5,
          ),
          color: SeedPalette.staticBlackAlpha800,
          child: content == null
              ? Text(
                  label ?? _formatAttachmentDuration(value!),
                  maxLines: 1,
                  softWrap: false,
                  style: style,
                )
              : DefaultTextStyle.merge(
                  style: style,
                  child: IconTheme.merge(
                    data: const IconThemeData(color: SeedPalette.staticWhite),
                    child: content,
                  ),
                ),
        ),
      ),
    );
    if (spoken == null) return badge;

    // The registry snippet gives the badge role="img" with this phrase, so
    // the visible digits are not read separately.
    return Semantics(
      container: true,
      image: true,
      label: spoken,
      excludeSemantics: true,
      child: badge,
    );
  }
}

// Whole seconds of [duration]; negative durations count as zero, like the
// registry's formatDuration in production.
({int hours, int minutes, int seconds}) _attachmentDurationParts(
  Duration duration,
) {
  final total = duration.isNegative ? 0 : duration.inSeconds;
  return (
    hours: total ~/ 3600,
    minutes: total % 3600 ~/ 60,
    seconds: total % 60,
  );
}

// `m:ss` below an hour and `h:mm:ss` from an hour on (CLDR `en`
// durationUnit, as the rootage durationBadgeLabel describes).
String _formatAttachmentDuration(Duration duration) {
  final parts = _attachmentDurationParts(duration);
  String pad(int value) => value.toString().padLeft(2, '0');
  if (parts.hours == 0) return '${parts.minutes}:${pad(parts.seconds)}';
  return '${parts.hours}:${pad(parts.minutes)}:${pad(parts.seconds)}';
}

// "1시간 2분 5초": zero units are left out and a zero duration reads "0초",
// like the registry's formatDurationLabel.
String _attachmentDurationPhrase(BuildContext context, Duration duration) {
  final parts = _attachmentDurationParts(duration);
  String unit(SeedLabel key, int count) =>
      SeedLocalizations.label(context, key).replaceAll('{count}', '$count');
  final units = [
    if (parts.hours > 0) unit(SeedLabel.durationHours, parts.hours),
    if (parts.minutes > 0) unit(SeedLabel.durationMinutes, parts.minutes),
    if (parts.seconds > 0) unit(SeedLabel.durationSeconds, parts.seconds),
  ];
  final amount = units.isEmpty
      ? unit(SeedLabel.durationSeconds, 0)
      : units.join(' ');
  return SeedLocalizations.label(
    context,
    SeedLabel.playbackDuration,
  ).replaceAll('{duration}', amount);
}
