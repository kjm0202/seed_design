import 'package:material_ui/material_ui.dart';

import '../../foundations/dimensions/seed_dimension.dart';
import '../../theme/seed_theme.dart';
import 'seed_divider.dart';
import '../../foundations/feedback/seed_scale_feedback.dart';
import '../../foundations/motion/seed_motion.dart';

/// Typography sizes for [SeedFooterLinkText]: [SeedFooterLinkTextSize.medium]
/// uses the smaller link style and [SeedFooterLinkTextSize.large] the larger.
enum SeedFooterLinkTextSize {
  /// Smaller t4 link text.
  medium,

  /// Larger t5 link text.
  large,
}

/// SEED Footer.LinkText, independent of the full page [SeedFooter] layout.
/// The caller handles navigation in [onTap]; [uri] exposes the link destination
/// to accessibility services without imposing a URL launcher dependency.
class SeedFooterLinkText extends StatelessWidget {
  /// Creates a footer link label with optional suffix and URI semantics.
  const SeedFooterLinkText({
    super.key,
    required this.label,
    this.onTap,
    this.uri,
    this.suffixIcon,
    this.size = SeedFooterLinkTextSize.medium,
  });

  /// Visible link text and its accessible label.
  final String label;

  /// Application-provided navigation callback; omitted when noninteractive.
  final VoidCallback? onTap;

  /// Destination exposed in link semantics; no navigation occurs automatically.
  final Uri? uri;

  /// Optional icon after the link text.
  final Widget? suffixIcon;

  /// Link typography variant, defaulting to [SeedFooterLinkTextSize.medium].
  final SeedFooterLinkTextSize size;

  @override
  Widget build(BuildContext context) {
    final large = size == SeedFooterLinkTextSize.large;
    final colors = context.seedColor;
    return SeedPressable(
      semanticButton: false,
      semanticsLinkUrl: uri,
      enableScale: false,
      onTap: onTap,
      // Contribute the link properties to the pressable's action node.
      builder: (context, engaged) => Semantics(
        label: label,
        link: uri == null,
        excludeSemantics: true,
        child: AnimatedDefaultTextStyle(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : SeedDuration.colorTransition,
          curve: SeedCurves.easing,
          style:
              (large
                      ? context.seedTypography.t5Medium
                      : context.seedTypography.t4Medium)
                  .copyWith(
                    color: engaged
                        ? (large ? colors.fg.neutralSubtle : colors.fg.neutral)
                        : (large ? colors.fg.neutral : colors.fg.neutralMuted),
                  ),
          child: Wrap(
            spacing: SeedDimension.x1,
            crossAxisAlignment: WrapCrossAlignment.center,
            runAlignment: WrapAlignment.center,
            children: [
              Text(label),
              if (suffixIcon != null)
                IconTheme(
                  data: IconThemeData(
                    size: large ? 14 : 12,
                    color: large ? colors.fg.neutral : colors.fg.neutralMuted,
                  ),
                  child: suffixIcon!,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A link item in [SeedFooter].
class SeedFooterLink {
  /// Creates link data for policy, contact, or sitemap sections.
  const SeedFooterLink({required this.label, this.onTap, this.uri});

  /// Text shown for the link.
  final String label;

  /// Called when the link is activated; navigation is the caller's responsibility.
  final VoidCallback? onTap;

  /// Link destination exposed to accessibility services.
  final Uri? uri;
}

/// A sitemap column of links in [SeedFooter].
class SeedFooterColumn {
  /// Creates a titled group of footer navigation links.
  const SeedFooterColumn({required this.title, required this.links});

  /// Section heading.
  final String title;

  /// Ordered links belonging to this section.
  final List<SeedFooterLink> links;
}

/// A SEED Design Footer component for pages and websites.
///
/// Organized into an optional top navigation/sitemap area and a bottom
/// notice/company information area separated by a divider.
/// This full-page layout and its link data models are Flutter composition
/// helpers; official React exposes the standalone Footer.LinkText primitive.
class SeedFooter extends StatelessWidget {
  /// Creates an optional-brand, sitemap, policy, and company footer.
  const SeedFooter({
    super.key,
    this.brandLogo,
    this.brandName,
    this.sitemapColumns,
    this.policyLinks,
    this.companyInfo,
    this.copyright,
    this.socialLinks,
    this.countrySelector,
    this.contactLinks,
  });

  /// Optional brand logo widget.
  final Widget? brandLogo;

  /// Optional brand name text.
  final String? brandName;

  /// Optional sitemap navigation columns.
  final List<SeedFooterColumn>? sitemapColumns;

  /// List of policy/terms links (e.g. Terms of Service, Privacy Policy).
  final List<SeedFooterLink>? policyLinks;

  /// Multi-line or formatted business and company information string.
  final String? companyInfo;

  /// Copyright statement text.
  final String? copyright;

  /// Custom selector shown alongside brand information when provided.
  final Widget? countrySelector;

  /// Contact navigation links in the footer bottom area.
  final List<SeedFooterLink>? contactLinks;

  /// Optional row of social/SNS link icon buttons.
  final List<Widget>? socialLinks;

  @override
  Widget build(BuildContext context) {
    final colors = context.seedColor;
    final typography = context.seedTypography;

    final hasTopArea =
        brandLogo != null ||
        brandName != null ||
        countrySelector != null ||
        (sitemapColumns != null && sitemapColumns!.isNotEmpty);

    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            !constraints.hasBoundedWidth ||
            constraints.maxWidth < 600 ||
            MediaQuery.textScalerOf(context).scale(14) > 21;
        final hasBrand = brandLogo != null || brandName != null;
        final brandRow = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ?brandLogo,
            if (brandLogo != null && brandName != null)
              const SizedBox(width: SeedDimension.x2),
            if (brandName != null)
              Flexible(
                child: Text(
                  brandName!,
                  style: typography.t6Bold.copyWith(color: colors.fg.neutral),
                ),
              ),
          ],
        );
        // The official navigation area: logo, country selector, then sitemap.
        final brand = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasBrand) brandRow,
            if (hasBrand && countrySelector != null)
              const SizedBox(height: SeedDimension.x3),
            ?countrySelector,
          ],
        );
        final sitemap = Wrap(
          spacing: SeedDimension.x6,
          runSpacing: SeedDimension.x4,
          children: [
            for (final col in sitemapColumns ?? <SeedFooterColumn>[])
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    col.title,
                    style: typography.t4Bold.copyWith(color: colors.fg.neutral),
                  ),
                  const SizedBox(height: SeedDimension.x2),
                  for (final link in col.links)
                    Padding(
                      padding: const EdgeInsets.only(bottom: SeedDimension.x1),
                      child: SeedFooterLinkText(
                        label: link.label,
                        onTap: link.onTap,
                        uri: link.uri,
                      ),
                    ),
                ],
              ),
          ],
        );
        final copyrightText = copyright == null
            ? const SizedBox.shrink()
            : Text(
                copyright!,
                style: typography.t2Regular.copyWith(
                  color: colors.fg.neutralMuted,
                ),
              );
        final socials = Wrap(
          runSpacing: SeedDimension.x1,
          children: socialLinks ?? [],
        );

        return Container(
          color: colors.bg.neutralWeak,
          padding: const EdgeInsets.symmetric(
            horizontal: SeedDimension.x4,
            vertical: SeedDimension.x6,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top navigation area
              if (hasTopArea) ...[
                if (stacked)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (hasBrand || countrySelector != null) brand,
                      if (sitemapColumns?.isNotEmpty ?? false) ...[
                        const SizedBox(height: SeedDimension.x4),
                        sitemap,
                      ],
                    ],
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (hasBrand || countrySelector != null)
                        Expanded(flex: 2, child: brand),
                      if (sitemapColumns?.isNotEmpty ?? false)
                        Expanded(flex: 3, child: sitemap),
                    ],
                  ),
                const SizedBox(height: SeedDimension.x6),
                const SeedDivider(),
                const SizedBox(height: SeedDimension.x6),
              ],

              // Policy Links
              if (policyLinks != null && policyLinks!.isNotEmpty) ...[
                Wrap(
                  spacing: SeedDimension.x3,
                  runSpacing: SeedDimension.x2,
                  children: policyLinks!.map((link) {
                    return SeedFooterLinkText(
                      label: link.label,
                      onTap: link.onTap,
                      uri: link.uri,
                    );
                  }).toList(),
                ),
                const SizedBox(height: SeedDimension.x3),
              ],

              // Business / Company Info
              if (companyInfo != null) ...[
                Text(
                  companyInfo!,
                  style: typography.t2Regular.copyWith(
                    color: colors.fg.neutralMuted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: SeedDimension.x3),
              ],

              if (contactLinks != null)
                Wrap(
                  spacing: 12,
                  children: [
                    for (final link in contactLinks!)
                      SeedFooterLinkText(
                        label: link.label,
                        onTap: link.onTap,
                        uri: link.uri,
                      ),
                  ],
                ),
              // Bottom row: Copyright & Social links
              if (stacked)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    copyrightText,
                    if (socialLinks?.isNotEmpty ?? false) ...[
                      const SizedBox(height: SeedDimension.x3),
                      socials,
                    ],
                  ],
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: copyrightText),
                    if (socialLinks?.isNotEmpty ?? false)
                      Flexible(child: socials),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}
