import 'dart:ui' show SemanticsAction;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

void main() {
  testWidgets('magic callout fits decorative icons and rounds its focus ring', (
    tester,
  ) async {
    final manager = FocusManager.instance;
    final previousStrategy = manager.highlightStrategy;
    manager.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() => manager.highlightStrategy = previousStrategy);
    await tester.pumpWidget(
      seedAppTopLeft(
        SeedCallout(
          description: 'Banner',
          tone: SeedCalloutTone.magic,
          onTap: () {},
          prefixIcon: const Icon(
            Icons.add,
            size: 24,
            semanticLabel: 'Decorative',
          ),
        ),
      ),
    );
    final icon = find.byIcon(Icons.add);
    expect(
      tester.getSize(
        find.ancestor(of: icon, matching: find.byType(FittedBox)).first,
      ),
      const Size.square(16),
    );
    expect(find.bySemanticsLabel(RegExp('Decorative')), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    final ring = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(SeedCallout),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final decoration = ring.foregroundDecoration! as BoxDecoration;
    expect(decoration.borderRadius, BorderRadius.circular(10));
    expect(
      (decoration.border! as Border).top.color,
      const SeedColorScheme.light().stroke.focusRing,
    );
    expect(ring.duration, const Duration(milliseconds: 150));
    final gradient = tester
        .widgetList<Container>(
          find.descendant(
            of: find.byType(SeedCallout),
            matching: find.byType(Container),
          ),
        )
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .map((d) => d.gradient)
        .whereType<LinearGradient>()
        .single;
    expect(
      (gradient.transform! as GradientRotation).radians,
      closeTo(-0.0349066, 0.000001),
    );
  });

  group('inline action', () {
    testWidgets('navigation exposes one named link with its URI and tap', (
      tester,
    ) async {
      final destination = Uri.parse('/guide?from=callout#start');
      final opened = <Uri>[];

      await tester.pumpWidget(
        seedAppTopLeft(
          SeedCallout(
            description: 'Message',
            linkText: 'Read guide',
            linkUrl: destination,
            onLinkTap: () => opened.add(destination),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(opened, isEmpty);

      final namedLinks = tester.semantics
          .simulatedAccessibilityTraversal()
          .where((node) => node.label.contains('Read guide'));
      expect(namedLinks, hasLength(1));
      final link = namedLinks.single;
      final data = link.getSemanticsData();
      expect(link.label, 'Read guide');
      expect(data.flagsCollection.isLink, isTrue);
      expect(data.flagsCollection.isButton, isFalse);
      expect(data.linkUrl, destination);
      expect(data.hasAction(SemanticsAction.tap), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(opened, [destination]);

      tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
        link.id,
        SemanticsAction.tap,
      );
      await tester.pumpAndSettle();
      expect(opened, [destination, destination]);

      final label = find.text('Read guide');
      final rect = tester.getRect(label);
      final gesture = await tester.startGesture(rect.center);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(tester.getRect(label), rect);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(opened, [destination, destination, destination]);
    });

    testWidgets('callback without a destination has button semantics', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        seedAppTopLeft(
          SeedCallout(
            description: 'Message',
            linkText: 'Try again',
            onLinkTap: () => taps++,
          ),
        ),
      );

      final action = tester.getSemantics(find.bySemanticsLabel('Try again'));
      final data = action.getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isLink, isFalse);
      expect(data.linkUrl, isNull);
      expect(data.hasAction(SemanticsAction.tap), isTrue);

      tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
        action.id,
        SemanticsAction.tap,
      );
      expect(taps, 1);
    });
  });

  group('dismissal', () {
    testWidgets('callout can dismiss without requiring an observer', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppTopLeft(
          const SeedCallout(description: 'Message', showCloseButton: true),
        ),
      );
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.close_rounded), findsNothing);
    });

    testWidgets('controlled dismissal stays independent of the link', (
      tester,
    ) async {
      var visits = 0;
      var dismissals = 0;
      final destination = Uri.parse('/guide');

      Widget callout({VoidCallback? onDismiss}) => seedAppTopLeft(
        SeedCallout(
          description: 'Message',
          linkText: 'Read guide',
          linkUrl: destination,
          onLinkTap: () => visits++,
          open: true,
          showCloseButton: true,
          onDismiss: onDismiss,
        ),
      );

      await tester.pumpWidget(callout());
      final close = find.byIcon(Icons.close_rounded);
      final closeLabel = find.bySemanticsLabel('Close');
      final disabledClose = tester.getSemantics(closeLabel).getSemanticsData();
      expect(disabledClose.flagsCollection.isButton, isTrue);
      expect(disabledClose.hasAction(SemanticsAction.tap), isFalse);
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(find.text('Read guide'), findsOneWidget);
      expect(visits, 0);

      await tester.pumpWidget(callout(onDismiss: () => dismissals++));
      final enabledClose = tester.getSemantics(closeLabel).getSemanticsData();
      expect(enabledClose.hasAction(SemanticsAction.tap), isTrue);
      await tester.tap(close);
      await tester.pumpAndSettle();
      expect(dismissals, 1);
      expect(visits, 0);
      expect(find.text('Read guide'), findsOneWidget);
    });
  });

  group('Inline link activation', () {
    testWidgets(
      'inline link keeps its position during a press and responds to tap and Enter',
      (tester) async {
        var taps = 0;
        await tester.pumpWidget(
          koreanAppCentered(
            SeedCallout(
              description: 'Details',
              linkText: 'Read more',
              onLinkTap: () => taps++,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final link = find.text('Read more');
        final before = tester.getRect(link);
        final gesture = await tester.startGesture(before.center);
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pumpAndSettle();
        expect(tester.getRect(link), before);
        await gesture.up();
        await tester.pump();
        expect(taps, 1);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(Focus.of(tester.element(link)).hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(taps, 2);
      },
    );
  });

  group('Text scaling', () {
    setUpAll(loadSeedTestFonts);

    testWidgets('Callout inline link scales once, matching the body', (
      tester,
    ) async {
      var taps = 0;
      final heights = <double>[];
      for (final scale in [1.0, 2.0, 3.0]) {
        await tester.pumpWidget(
          scaledApp(
            SizedBox(
              width: 700,
              child: Column(
                children: [
                  SeedCallout(
                    description: 'A',
                    linkText: 'Link',
                    onLinkTap: () => taps++,
                  ),
                  const SeedCallout(
                    key: ValueKey('body-only'),
                    description: 'Link',
                  ),
                ],
              ),
            ),
            scale: scale,
          ),
        );

        final link = find.descendant(
          of: find.byType(SeedCallout).first,
          matching: find.text('Link'),
        );
        final body = find.descendant(
          of: find.byKey(const ValueKey('body-only')),
          matching: find.text('Link'),
        );
        final linkBounds = tester.getRect(link);
        final bodyHeight = tester.getRect(body).height;
        heights.add(linkBounds.height);

        if (scale == 2.0) {
          final press = await tester.startGesture(linkBounds.center);
          await tester.pumpAndSettle();
          expect(tester.getRect(link), linkBounds);
          await press.up();
          await tester.pumpAndSettle();
        } else {
          await tester.tap(link);
        }

        // The paragraph and the inline box may round font metrics differently.
        expect(
          linkBounds.height,
          closeTo(bodyHeight, 2),
          reason: 'Scale $scale',
        );
      }

      expect(heights[1], closeTo(heights[0] * 2, 0.01));
      expect(heights[2], closeTo(heights[0] * 3, 0.01));
      expect(taps, 3);
    });
  });
}
