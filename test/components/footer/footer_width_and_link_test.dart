import 'dart:ui' show SemanticsAction;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  testWidgets('copyright-only Footer fits a non-flex child of Row', (
    tester,
  ) async {
    const notice = '2026';
    const footer = SeedFooter(copyright: notice);

    await tester.pumpWidget(
      seedAppTopLeft(const SizedBox(width: 600, child: footer)),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(SeedFooter)).width, 600);

    await tester.pumpWidget(
      seedAppTopLeft(const Row(children: [footer, Text('Next')])),
    );
    expect(tester.takeException(), isNull);
    final footerRect = tester.getRect(find.byType(SeedFooter));
    expect(footerRect.width, lessThan(600));
    expect(footerRect.contains(tester.getCenter(find.text(notice))), isTrue);
    expect(tester.getTopLeft(find.text('Next')).dx, footerRect.right);
  });

  testWidgets('Footer uses the stacked layout when width is unbounded', (
    tester,
  ) async {
    const socialKey = ValueKey('footer-social');
    const footer = SeedFooter(
      brandName: 'Service',
      sitemapColumns: [SeedFooterColumn(title: 'Company', links: [])],
      copyright: '2026',
      socialLinks: [SizedBox(key: socialKey, width: 24, height: 24)],
    );
    final brand = find.text('Service');
    final sitemap = find.text('Company');
    final copyright = find.text('2026');
    final social = find.byKey(socialKey);

    await tester.pumpWidget(
      seedAppTopLeft(const SizedBox(width: 600, child: footer)),
    );
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(sitemap).dx,
      greaterThan(tester.getTopRight(brand).dx),
    );
    expect(tester.getCenter(social).dy, tester.getCenter(copyright).dy);

    await tester.pumpWidget(seedAppTopLeft(const Row(children: [footer])));
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(sitemap).dy,
      greaterThan(tester.getBottomLeft(brand).dy),
    );
    expect(
      tester.getTopLeft(social).dy,
      greaterThan(tester.getBottomLeft(copyright).dy),
    );
  });

  testWidgets('a narrow footer link keeps its name and action with a suffix', (
    tester,
  ) async {
    var taps = 0;
    for (final (size, width, icon) in [
      (SeedFooterLinkTextSize.large, 16.0, const Icon(Icons.open_in_new)),
      (SeedFooterLinkTextSize.medium, 14.0, const Icon(Icons.open_in_new)),
      (
        SeedFooterLinkTextSize.medium,
        48.0,
        const SizedBox(width: 64, height: 12),
      ),
    ]) {
      await tester.pumpWidget(
        seedAppTopLeft(
          SizedBox(
            width: width,
            child: SeedFooterLinkText(
              label: 'Go',
              size: size,
              suffixIcon: icon,
              onTap: () => taps++,
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel('Go'), findsOneWidget);
      expect(tester.getSize(find.text('Go')).width, greaterThan(0));
      await tester.tap(find.byType(SeedFooterLinkText));
      await tester.pump();
    }
    expect(taps, 3);
  });

  testWidgets(
    'Footer link names, activates and identifies one destination node',
    (tester) async {
      final uri = Uri.parse('https://example.test/policy');
      var taps = 0;
      await tester.pumpWidget(
        seedAppTopLeft(
          SeedFooterLinkText(
            label: 'Policy',
            uri: uri,
            onTap: () => taps++,
            suffixIcon: const Icon(Icons.open_in_new, semanticLabel: 'Open'),
          ),
        ),
      );

      final label = find.bySemanticsLabel('Policy');
      expect(label, findsOneWidget);
      expect(find.bySemanticsLabel('Open'), findsNothing);
      final node = tester.getSemantics(label);
      final data = node.getSemanticsData();
      expect(data.flagsCollection.isLink, isTrue);
      expect(data.flagsCollection.isButton, isFalse);
      expect(data.linkUrl, uri);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(node.parent!.getSemanticsData().flagsCollection.isLink, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(taps, 1);

      node.owner!.performAction(node.id, SemanticsAction.tap);
      expect(taps, 2);

      await tester.tap(find.text('Policy'));
      await tester.pumpAndSettle();
      expect(taps, 3);
    },
  );

  testWidgets(
    'Footer link data preserves optional URI and callback semantics',
    (tester) async {
      final uri = Uri.parse('https://example.test/contact');
      var taps = 0;
      await tester.pumpWidget(
        seedAppTopLeft(
          SeedFooter(
            policyLinks: [SeedFooterLink(label: 'Terms', onTap: () => taps++)],
            contactLinks: [SeedFooterLink(label: 'Contact', uri: uri)],
          ),
        ),
      );

      final terms = tester.getSemantics(find.bySemanticsLabel('Terms'));
      expect(terms.getSemanticsData().linkUrl, isNull);
      expect(terms.getSemanticsData().flagsCollection.isLink, isTrue);
      expect(terms.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      terms.owner!.performAction(terms.id, SemanticsAction.tap);
      expect(taps, 1);

      final contact = tester.getSemantics(find.bySemanticsLabel('Contact'));
      expect(contact.getSemanticsData().linkUrl, uri);
      expect(contact.getSemanticsData().flagsCollection.isLink, isTrue);
      expect(
        contact.getSemanticsData().hasAction(SemanticsAction.tap),
        isFalse,
      );
    },
  );
}
