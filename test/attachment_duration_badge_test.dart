import 'dart:ui' as ui show ImageFilter;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import 'support/seed_test_host.dart';

// React 3.5.0 / CSS 3.5.0: AttachmentInput·AttachmentDisplay ItemDurationBadge
// and the representative badge's backdrop blur.
void main() {
  Widget input(List<SeedAttachmentItem> items, {bool english = false}) {
    final child = SeedAttachmentInput(items: items, maxCount: 10);
    return english ? seedAppCentered(child) : koreanAppCentered(child);
  }

  // The image thumbnail clips its picture; the 80px trigger does not.
  final thumbnailOf = find.byWidgetPredicate(
    (widget) =>
        widget is Container &&
        widget.clipBehavior == Clip.antiAlias &&
        widget.constraints == BoxConstraints.tight(const Size(80, 80)),
  );

  Finder blurOf(Finder badge) =>
      find.descendant(of: badge, matching: find.byType(BackdropFilter));

  group('duration badge', () {
    testWidgets('formats m:ss below an hour and h:mm:ss from an hour', (
      tester,
    ) async {
      const cases = [
        (Duration(seconds: 125), '2:05'),
        (Duration(seconds: 3725), '1:02:05'),
        (Duration(milliseconds: 59999), '0:59'),
        (Duration.zero, '0:00'),
        (Duration(seconds: -5), '0:00'),
        (Duration(hours: 25), '25:00:00'),
      ];
      for (final (duration, text) in cases) {
        await tester.pumpWidget(
          input([SeedAttachmentItem(id: 'video', duration: duration)]),
        );
        expect(find.text(text), findsOneWidget, reason: '$duration');
      }
    });

    testWidgets('reads a spoken phrase instead of the digits', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        input(const [
          SeedAttachmentItem(id: 'a', duration: Duration(seconds: 125)),
          SeedAttachmentItem(id: 'b', duration: Duration(seconds: 3605)),
          SeedAttachmentItem(id: 'c', duration: Duration.zero),
        ]),
      );
      expect(find.bySemanticsLabel('재생시간 2분 5초'), findsOneWidget);
      expect(find.bySemanticsLabel('재생시간 1시간 5초'), findsOneWidget);
      expect(find.bySemanticsLabel('재생시간 0초'), findsOneWidget);
      expect(find.bySemanticsLabel('2:05'), findsNothing);
      expect(
        tester.getSemantics(find.bySemanticsLabel('재생시간 2분 5초')),
        matchesSemantics(label: '재생시간 2분 5초', isImage: true),
      );

      await tester.pumpWidget(
        input(const [
          SeedAttachmentItem(id: 'a', duration: Duration(seconds: 3725)),
        ], english: true),
      );
      expect(
        find.bySemanticsLabel('Duration 1 hr 2 min 5 sec'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('sits 6px from the top-left of the image thumbnail', (
      tester,
    ) async {
      await tester.pumpWidget(
        input(const [
          SeedAttachmentItem(id: 'video', duration: Duration(seconds: 65)),
        ]),
      );
      final thumbnail = tester.getRect(thumbnailOf);
      final text = find.text('1:05');
      final badge = find.ancestor(of: text, matching: find.byType(ClipRRect));
      final badgeRect = tester.getRect(badge.first);
      expect(badgeRect.topLeft - thumbnail.topLeft, const Offset(6, 6));
      // paddingX x1_5 and paddingY x0_5 around the t1 label.
      final label = tester.getRect(text);
      expect(label.left - badgeRect.left, 6);
      expect(label.top - badgeRect.top, 2);

      final box = tester.widget<ClipRRect>(badge.first);
      expect(box.borderRadius, SeedBorderRadius.full);
      final style = tester.widget<Text>(text).style!;
      expect(style.color, SeedPalette.staticWhite);
      expect(style.fontWeight, FontWeight.w500);
      expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
      expect(
        tester.widget<BackdropFilter>(blurOf(badge.first)).filter,
        ui.ImageFilter.blur(sigmaX: 2, sigmaY: 2),
      );
    });

    testWidgets('a custom label replaces the text but keeps the phrase', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        input(const [
          SeedAttachmentItem(
            id: 'a',
            duration: Duration(seconds: 5),
            durationLabel: 'LIVE',
          ),
          SeedAttachmentItem(id: 'b', durationLabel: 'GIF'),
        ]),
      );
      expect(find.text('LIVE'), findsOneWidget);
      expect(find.text('0:05'), findsNothing);
      expect(find.bySemanticsLabel('재생시간 5초'), findsOneWidget);
      expect(find.text('GIF'), findsOneWidget);
      expect(find.bySemanticsLabel('GIF'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('file items and items without a duration show no badge', (
      tester,
    ) async {
      await tester.pumpWidget(
        input(const [
          SeedAttachmentItem(id: 'photo'),
          SeedAttachmentItem(
            id: 'file',
            name: 'clip.mp4',
            type: SeedAttachmentType.file,
            duration: Duration(seconds: 30),
          ),
        ]),
      );
      expect(find.text('0:30'), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('the display field shows entry durations', (tester) async {
      await tester.pumpWidget(
        koreanAppCentered(
          const SeedAttachmentDisplayField(
            maxEntries: 3,
            entries: [
              SeedAttachmentItem(id: '1'),
              SeedAttachmentItem(id: '2', duration: Duration(seconds: 125)),
              SeedAttachmentItem(id: '3', duration: Duration(seconds: 3725)),
            ],
          ),
          width: 360,
        ),
      );
      expect(find.text('2:05'), findsOneWidget);
      expect(find.text('1:02:05'), findsOneWidget);
    });

    test('copyWith keeps, replaces and clears the duration', () {
      const item = SeedAttachmentItem(
        id: 'v',
        duration: Duration(seconds: 10),
        durationLabel: 'LIVE',
      );
      expect(item.copyWith(name: 'x').duration, const Duration(seconds: 10));
      expect(item.copyWith(name: 'x').durationLabel, 'LIVE');
      expect(
        item.copyWith(duration: const Duration(seconds: 20)).duration,
        const Duration(seconds: 20),
      );
      final cleared = item.copyWith(clearDuration: true);
      expect(cleared.duration, isNull);
      expect(cleared.durationLabel, isNull);
    });
  });

  testWidgets('the representative badge blurs the thumbnail behind it', (
    tester,
  ) async {
    await tester.pumpWidget(
      input(const [SeedAttachmentItem(id: 'cover', isRepresentative: true)]),
    );
    final label = find.text('대표');
    final clip = find.ancestor(of: label, matching: find.byType(ClipRRect));
    expect(
      tester.widget<ClipRRect>(clip.first).borderRadius,
      const BorderRadius.only(
        bottomLeft: Radius.circular(SeedRadius.r3),
        bottomRight: Radius.circular(SeedRadius.r3),
      ),
    );
    expect(
      tester.widget<BackdropFilter>(blurOf(clip.first)).filter,
      ui.ImageFilter.blur(sigmaX: 2, sigmaY: 2),
    );
    // Badge geometry is unchanged: full width, x6 tall, flush with the bottom.
    final thumbnail = tester.getRect(thumbnailOf);
    final badge = tester.getRect(clip.first);
    expect(badge.size, const Size(80, 24));
    expect(badge.bottomLeft, thumbnail.bottomLeft);
  });
}
