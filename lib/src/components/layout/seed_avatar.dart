import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../foundations/radius/seed_radius.dart';
import '../../theme/seed_theme.dart';
import '../avatar/avatar_stack_size_scope.dart';
import 'seed_identity_placeholder.dart';

/// Size options for [SeedAvatar] corresponding to SEED Design specifications.
enum SeedAvatarSize {
  /// 20 logical pixels; badge attachments are omitted at this size.
  size20,

  /// 24 logical pixels.
  size24,

  /// 36 logical pixels.
  size36,

  /// Legacy alias for the 36-pixel size.
  small,

  /// 42 logical pixels.
  size42,

  /// Legacy alias for the 42-pixel size.
  medium,

  /// 48 logical pixels; the default for [SeedAvatar].
  size48,

  /// 56 logical pixels.
  size56,

  /// Legacy alias for the 56-pixel size.
  large,

  /// 64 logical pixels.
  size64,

  /// 80 logical pixels.
  size80,

  /// Legacy alias for the 80-pixel size.
  xlarge,

  /// 96 logical pixels.
  size96,

  /// 108 logical pixels.
  size108;

  /// Avatar diameter in logical pixels, including the legacy named aliases.
  double get dimension {
    switch (this) {
      case SeedAvatarSize.size20:
        return 20.0;
      case SeedAvatarSize.size24:
        return 24.0;
      case SeedAvatarSize.size36:
      case SeedAvatarSize.small:
        return 36.0;
      case SeedAvatarSize.size42:
      case SeedAvatarSize.medium:
        return 42.0;
      case SeedAvatarSize.size48:
        return 48.0;
      case SeedAvatarSize.size56:
      case SeedAvatarSize.large:
        return 56.0;
      case SeedAvatarSize.size64:
        return 64.0;
      case SeedAvatarSize.size80:
      case SeedAvatarSize.xlarge:
        return 80.0;
      case SeedAvatarSize.size96:
        return 96.0;
      case SeedAvatarSize.size108:
        return 108.0;
    }
  }

  /// Default icon extent, half of [dimension].
  double get iconSize => dimension * 0.5;

  // badge size, badge offset, mask size, mask offset from Rootage.
  (double, double, double, double) get _badgeGeometry => switch (dimension) {
    24 => (10, 15, 12, 14),
    36 => (14, 22, 18, 20),
    42 => (16, 26, 20, 24),
    48 => (18, 30, 22, 28),
    56 => (20, 36, 24, 34),
    64 => (22, 42, 26, 40),
    80 => (28, 54, 32, 52),
    96 => (32, 65, 38, 62),
    108 => (36, 74, 44, 70),
    _ => (0, 0, 0, 0),
  };
}

/// Cutout shapes around an attached [SeedAvatar.badge].
/// [SeedAvatarBadgeMask.circle] is circular, [SeedAvatarBadgeMask.flower]
/// has a scalloped outline, and [SeedAvatarBadgeMask.shield] is shield-shaped.
enum SeedAvatarBadgeMask {
  /// Circular cutout.
  circle,

  /// Scalloped floral cutout.
  flower,

  /// Shield-shaped cutout.
  shield,
}

/// Loading status of the current [SeedAvatar.image].
enum SeedAvatarImageLoadingStatus {
  /// Waiting for the first frame.
  loading,

  /// The image has a frame available to display.
  loaded,

  /// The source is missing or failed to load.
  error,
}

/// Avatar component of SEED Design System.
///
/// Displays user profile pictures, store logos, or default placeholder graphics.
/// Supports 10 official sizes (20..108px) and badge attachments.
class SeedAvatar extends StatelessWidget {
  /// Image displayed with cover fitting; failures display [placeholder].
  final ImageProvider? image;

  /// Content shown for missing, pending, or failed [image] loads.
  final Widget? placeholder;

  /// Accessible description of the loaded [image]. An empty string marks it decorative.
  final String? semanticLabel;

  /// Reports changes for the current [image] after the frame is built.
  /// A synchronously available image reports
  /// [SeedAvatarImageLoadingStatus.loaded] after its first build. Each image
  /// replacement starts a new sequence, and a missing image reports
  /// [SeedAvatarImageLoadingStatus.error].
  final ValueChanged<SeedAvatarImageLoadingStatus>? onLoadingStatusChange;

  /// Configured diameter preset, before layout constraints are applied.
  ///
  /// [SeedAvatar.inheritSize] stores [SeedAvatarSize.size48] here as a fallback.
  /// For example, in a 24dp stack it still reports [SeedAvatarSize.size48]
  /// while rendering at 24dp. `SeedAvatar(size: SeedAvatarSize.size48)` requests
  /// 48dp even inside that stack.
  final SeedAvatarSize size;
  final bool _inheritSize;

  /// Shape of the image clip; null uses [SeedBorderRadius.full].
  final BorderRadius? borderRadius;

  /// Overlay attached to the avatar, except at [SeedAvatarSize.size20].
  final Widget? badge;

  /// Position of [badge]; defaults to [Alignment.bottomRight].
  final AlignmentGeometry badgeAlignment;

  /// Optional cutout at the badge position, even when [badge] is absent.
  final SeedAvatarBadgeMask? badgeMask;

  /// Overrides the official badge dimensions, subject to the avatar's bounds
  /// when the parent constrains it below its requested diameter.
  final double? badgeSize;

  /// Uses the official size-specific gap by default. A non-default value
  /// overrides the gap; custom [badgeSize] uses this value directly.
  final double badgeMaskPadding;

  /// Creates an avatar with an optional badge and a 48dp default diameter.
  const SeedAvatar({
    super.key,
    this.image,
    this.placeholder,
    this.semanticLabel,
    this.onLoadingStatusChange,
    this.size = SeedAvatarSize.size48,
    this.borderRadius,
    this.badge,
    this.badgeAlignment = Alignment.bottomRight,
    this.badgeMask,
    this.badgeSize,
    this.badgeMaskPadding = 2,
  }) : _inheritSize = false;

  /// Uses the nearest avatar stack's size, with a 48dp fallback outside a stack.
  const SeedAvatar.inheritSize({
    super.key,
    this.image,
    this.placeholder,
    this.semanticLabel,
    this.onLoadingStatusChange,
    this.borderRadius,
    this.badge,
    this.badgeAlignment = Alignment.bottomRight,
    this.badgeMask,
    this.badgeSize,
    this.badgeMaskPadding = 2,
  }) : size = SeedAvatarSize.size48,
       _inheritSize = true;

  @override
  Widget build(BuildContext context) {
    final size =
        (_inheritSize ? AvatarStackSizeScope.maybeOf(context) : null) ??
        this.size;
    final diameter = size.dimension;
    final colors = context.seedColor;
    final effectiveRadius = borderRadius ?? SeedBorderRadius.full;

    final avatarBody = ClipRRect(
      borderRadius: effectiveRadius,
      child: Container(
        width: diameter,
        height: diameter,
        foregroundDecoration: BoxDecoration(
          borderRadius: effectiveRadius,
          border: Border.all(color: colors.stroke.neutralSubtle),
        ),
        alignment: Alignment.center,
        child: _SeedAvatarImage(
          provider: image,
          placeholder: placeholder,
          diameter: diameter,
          borderRadius: effectiveRadius,
          semanticLabel: semanticLabel,
          onLoadingStatusChange: onLoadingStatusChange,
        ),
      ),
    );

    // Keep the image mounted across badge and cutout changes.
    final supportsBadge = size != SeedAvatarSize.size20;
    final mask = supportsBadge ? badgeMask : null;
    final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
    final (tokenSize, tokenOffset, maskSize, maskOffset) = size._badgeGeometry;
    final layout = _SeedAvatarBadgeLayout(
      avatarDiameter: diameter,
      badgeExtent: badgeSize ?? tokenSize,
      alignment: badgeAlignment.resolve(direction),
      outset: badgeSize == null ? tokenOffset + tokenSize - diameter : 0.0,
    );
    final padding = badgeSize == null && badgeMaskPadding == 2
        ? tokenOffset - maskOffset
        : badgeMaskPadding;
    assert(maskSize == tokenSize + (tokenOffset - maskOffset) * 2);
    return SizedBox.square(
      dimension: diameter,
      child: Stack(
        textDirection: direction,
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          ClipPath(
            clipBehavior: mask == null ? Clip.none : Clip.antiAlias,
            clipper: mask == null
                ? null
                : _SeedAvatarMask(mask, layout, padding),
            child: avatarBody,
          ),
          if (supportsBadge && badge != null)
            Positioned.fill(
              child: CustomSingleChildLayout(
                delegate: layout,
                child: Center(child: badge),
              ),
            ),
        ],
      ),
    );
  }
}

class _SeedAvatarImage extends StatefulWidget {
  const _SeedAvatarImage({
    required this.provider,
    required this.placeholder,
    required this.diameter,
    required this.borderRadius,
    this.semanticLabel,
    this.onLoadingStatusChange,
  });

  final ImageProvider? provider;
  final Widget? placeholder;
  final double diameter;
  final BorderRadius borderRadius;
  final String? semanticLabel;
  final ValueChanged<SeedAvatarImageLoadingStatus>? onLoadingStatusChange;

  @override
  State<_SeedAvatarImage> createState() => _SeedAvatarImageState();
}

class _SeedAvatarImageState extends State<_SeedAvatarImage> {
  SeedAvatarImageLoadingStatus? _status;
  int _statusRevision = 0;

  Widget get _placeholder =>
      widget.placeholder ?? SeedIdentityPlaceholder(size: widget.diameter);

  @override
  void didUpdateWidget(_SeedAvatarImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.provider != widget.provider) {
      _statusRevision++;
      _status = null;
    }
  }

  void _report(SeedAvatarImageLoadingStatus status) {
    if (_status == status) return;
    _status = status;
    final revision = ++_statusRevision;
    if (widget.onLoadingStatusChange == null) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && revision == _statusRevision) {
        widget.onLoadingStatusChange?.call(status);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    if (provider == null) {
      _report(SeedAvatarImageLoadingStatus.error);
      return _placeholder;
    }
    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: Image(
        // Image can retain its last error across source changes until a frame
        // arrives. Mount each provider independently so it starts cleanly.
        key: ValueKey(provider),
        image: provider,
        width: widget.diameter,
        height: widget.diameter,
        fit: BoxFit.cover,
        semanticLabel: widget.semanticLabel,
        excludeFromSemantics: widget.semanticLabel == '',
        frameBuilder: (context, child, frame, synchronous) {
          final loaded = synchronous || frame != null;
          _report(
            loaded
                ? SeedAvatarImageLoadingStatus.loaded
                : SeedAvatarImageLoadingStatus.loading,
          );
          return loaded ? child : _placeholder;
        },
        errorBuilder: (context, error, stackTrace) {
          _report(SeedAvatarImageLoadingStatus.error);
          return _placeholder;
        },
      ),
    );
  }
}

class _SeedAvatarBadgeLayout extends SingleChildLayoutDelegate {
  const _SeedAvatarBadgeLayout({
    required this.avatarDiameter,
    required this.badgeExtent,
    required this.alignment,
    required this.outset,
  });

  final double avatarDiameter;
  final double badgeExtent;
  final Alignment alignment;
  final double outset;

  Size _badgeSize(Size size) => Size.square(
    size.shortestSide < avatarDiameter
        ? math.min(badgeExtent, size.shortestSide)
        : badgeExtent,
  );

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tight(_badgeSize(constraints.biggest));

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final origin =
        alignment.inscribe(childSize, Offset.zero & size).topLeft +
        Offset(alignment.x * outset, alignment.y * outset);
    if (size.shortestSide >= avatarDiameter) return origin;

    // Keep the badge inside the hit-test bounds when the avatar is compressed.
    return Offset(
      origin.dx.clamp(0.0, size.width - childSize.width),
      origin.dy.clamp(0.0, size.height - childSize.height),
    );
  }

  Rect badgeRect(Size size) {
    final badgeSize = _badgeSize(size);
    return getPositionForChild(size, badgeSize) & badgeSize;
  }

  @override
  bool shouldRelayout(_SeedAvatarBadgeLayout oldDelegate) =>
      avatarDiameter != oldDelegate.avatarDiameter ||
      badgeExtent != oldDelegate.badgeExtent ||
      alignment != oldDelegate.alignment ||
      outset != oldDelegate.outset;
}

class _SeedAvatarMask extends CustomClipper<Path> {
  const _SeedAvatarMask(this.mask, this.layout, this.padding);
  final SeedAvatarBadgeMask mask;
  final _SeedAvatarBadgeLayout layout;
  final double padding;

  @override
  Path getClip(Size size) {
    final rect = layout.badgeRect(size).inflate(padding);
    // Official SVG mask paths, expressed in their original 32 x 32 viewBox.
    final Path hole;
    switch (mask) {
      case SeedAvatarBadgeMask.circle:
        hole = Path()..addOval(rect);
      case SeedAvatarBadgeMask.flower:
        final source = Path()
          ..moveTo(29.9115, 8)
          ..cubicTo(28.4089, 5.42609, 25.682, 4.02087, 22.8994, 4.10435)
          ..cubicTo(21.5637, 1.68348, 19.0037, 0, 15.9985, 0)
          ..cubicTo(12.9933, 0, 10.4333, 1.65565, 9.09762, 4.10435)
          ..cubicTo(6.32893, 4.03478, 3.60197, 5.42609, 2.09936, 8)
          ..cubicTo(0.596754, 10.5739, 0.76371, 13.6348, 2.19675, 16)
          ..cubicTo(0.749797, 18.3652, 0.596754, 21.4261, 2.09936, 24)
          ..cubicTo(3.60197, 26.5739, 6.32893, 27.9791, 9.11154, 27.8957)
          ..cubicTo(10.4472, 30.3165, 13.0072, 32, 16.0124, 32)
          ..cubicTo(19.0176, 32, 21.5776, 30.3443, 22.9133, 27.8957)
          ..cubicTo(25.682, 27.9652, 28.4089, 26.5739, 29.9115, 24)
          ..cubicTo(31.4141, 21.4261, 31.2472, 18.3652, 29.8141, 16)
          ..cubicTo(31.2611, 13.6348, 31.4141, 10.5739, 29.9115, 8)
          ..close();
        hole = source.transform(
          Float64List.fromList([
            rect.width / 32,
            0,
            0,
            0,
            0,
            rect.height / 32,
            0,
            0,
            0,
            0,
            1,
            0,
            rect.left,
            rect.top,
            0,
            1,
          ]),
        );
      case SeedAvatarBadgeMask.shield:
        final source = Path()
          ..moveTo(18.137, 31.4527)
          ..cubicTo(18.1171, 31.4616, 18.0943, 31.4721, 18.0531, 31.491)
          ..cubicTo(18.046, 31.4943, 18.0356, 31.4994, 18.0221, 31.5059)
          ..cubicTo(17.8282, 31.5996, 16.9959, 32.0019, 16.0001, 32)
          ..cubicTo(15.0096, 32.002, 14.1895, 31.6075, 13.986, 31.5096)
          ..lineTo(13.8629, 31.4527)
          ..cubicTo(13.5452, 31.3105, 13.1039, 31.1059, 12.5795, 30.8436)
          ..cubicTo(11.541, 30.3242, 10.1273, 29.554, 8.68691, 28.5676)
          ..cubicTo(7.2706, 27.5976, 5.67543, 26.3154, 4.39746, 24.7323)
          ..cubicTo(3.12739, 23.159, 1.92743, 20.9794, 1.92743, 18.3179)
          ..lineTo(1.92743, 7.77468)
          ..cubicTo(1.92743, 6.02645, 3.02031, 4.4647, 4.66276, 3.86583)
          ..lineTo(14.5747, 0.25173)
          ..cubicTo(15.4953, -0.0839101, 16.5047, -0.0839101, 17.4252, 0.25173)
          ..lineTo(27.3372, 3.86583)
          ..cubicTo(28.9796, 4.4647, 30.0725, 6.02646, 30.0725, 7.77468)
          ..lineTo(30.0725, 18.3179)
          ..cubicTo(30.0725, 20.9794, 28.8726, 23.159, 27.6025, 24.7323)
          ..cubicTo(26.3245, 26.3154, 24.7294, 27.5976, 23.313, 28.5676)
          ..cubicTo(21.8727, 29.554, 20.4589, 30.3242, 19.4205, 30.8436)
          ..cubicTo(18.8961, 31.1059, 18.4547, 31.3106, 18.137, 31.4527)
          ..close();
        hole = source.transform(
          Float64List.fromList([
            rect.width / 32,
            0,
            0,
            0,
            0,
            rect.height / 32,
            0,
            0,
            0,
            0,
            1,
            0,
            rect.left,
            rect.top,
            0,
            1,
          ]),
        );
    }
    return Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      hole,
    );
  }

  @override
  bool shouldReclip(_SeedAvatarMask oldClipper) =>
      oldClipper.mask != mask ||
      oldClipper.padding != padding ||
      layout.shouldRelayout(oldClipper.layout);
}
