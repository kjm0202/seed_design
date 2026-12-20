import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

// React 3.6.2 / CSS 3.7.1: AttachmentInput·AttachmentDisplay ItemDurationBadge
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

  // A thumbnail of 2px black and white vertical stripes. A badge that only
  // tints it keeps a fraction of the stripes' contrast; a 2px backdrop blur
  // smooths them out.
  Future<ImageProvider> stripes(WidgetTester tester) async {
    final bytes = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)
        ..drawColor(const Color(0xFFFFFFFF), BlendMode.src);
      for (var x = 0; x < 80; x += 4) {
        canvas.drawRect(
          Rect.fromLTWH(x.toDouble(), 0, 2, 80),
          Paint()..color = const Color(0xFF000000),
        );
      }
      final picture = recorder.endRecording();
      final image = await picture.toImage(80, 80);
      picture.dispose();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    // Start the decode outside fake async before Image resolves the provider.
    final provider = MemoryImage(bytes!);
    await precacheTestImage(provider);
    return provider;
  }

  const boundaryKey = Key('boundary');

  // Renders [item] on a striped thumbnail and returns the rendered pixels.
  Future<_Pixels> render(WidgetTester tester, SeedAttachmentItem item) async {
    await tester.pumpWidget(
      koreanAppCentered(
        RepaintBoundary(
          key: boundaryKey,
          child: SeedAttachmentInput(items: [item], maxCount: 10),
        ),
      ),
    );
    await tester.pump();
    final origin = tester.getTopLeft(find.byKey(boundaryKey));
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(boundaryKey),
    );
    final pixels = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData();
      final pixels = _Pixels(data!, image.width, origin);
      image.dispose();
      return pixels;
    });
    return pixels!;
  }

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
      final badge = tester.getRect(find.bySemanticsLabel('재생시간 1분 5초'));
      expect(badge.topLeft - thumbnail.topLeft, const Offset(6, 6));
      // paddingX x1_5 and paddingY x0_5 around the t1 label.
      final label = tester.getRect(find.text('1:05'));
      expect(label.left - badge.left, 6);
      expect(label.top - badge.top, 2);
      expect(badge.right - label.right, 6);
      expect(badge.bottom - label.bottom, 2);
    });

    testWidgets('blurs the thumbnail inside its rounded pill only', (
      tester,
    ) async {
      final image = await stripes(tester);
      final plain = await render(
        tester,
        SeedAttachmentItem(id: 'video', imageProvider: image),
      );
      final badged = await render(
        tester,
        SeedAttachmentItem(
          id: 'video',
          imageProvider: image,
          duration: const Duration(seconds: 65),
        ),
      );
      final badge = tester.getRect(find.bySemanticsLabel('재생시간 1분 5초'));
      // The first row, above the label, from the end of the left padding.
      final row = Rect.fromLTWH(badge.left + 6, badge.top + 1, 12, 1);
      expect(badged.mean(row), lessThan(plain.mean(row)));
      expect(badged.contrast(row), lessThan(plain.contrast(row) * .1));
      // The rounded corner and the thumbnail beside the pill are untouched.
      expect(badged.at(badge.topLeft), plain.at(badge.topLeft));
      final beside = Offset(badge.left, badge.bottom + 4);
      expect(badged.at(beside), plain.at(beside));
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
    final image = await stripes(tester);
    final plain = await render(
      tester,
      SeedAttachmentItem(id: 'cover', imageProvider: image),
    );
    final badged = await render(
      tester,
      SeedAttachmentItem(
        id: 'cover',
        imageProvider: image,
        isRepresentative: true,
      ),
    );
    expect(find.text('대표'), findsOneWidget);
    // The badge covers the bottom x6 (24px) of the thumbnail, full width.
    final thumbnail = tester.getRect(thumbnailOf);
    final top = thumbnail.bottom - 24;
    final row = Rect.fromLTWH(thumbnail.left + 14, top + 1, 16, 1);
    expect(badged.mean(row), lessThan(plain.mean(row)));
    expect(badged.contrast(row), lessThan(plain.contrast(row) * .1));
    final above = row.shift(const Offset(0, -3));
    expect(badged.mean(above), plain.mean(above));
    expect(badged.contrast(above), plain.contrast(above));
  });

  group('Duration formatting', () {
    testWidgets(
      'updates duration badge content and its accessible name across item changes',
      (tester) async {
        const item = SeedAttachmentItem(
          id: 'preview',
          duration: Duration(seconds: 125),
          durationLabel: 'Play teaser',
        );
        const custom = SeedAttachmentItem(
          id: 'video',
          duration: Duration(seconds: 125),
          durationLabel: 'unused duration text',
          durationBadge: Row(
            mainAxisSize: MainAxisSize.min,
            children: [Icon(Icons.play_arrow), Text('Clip')],
          ),
          durationSemanticsLabel: 'Teaser, two minutes and five seconds',
        );
        const file = SeedAttachmentItem(
          id: 'file',
          type: SeedAttachmentType.file,
          durationBadge: Text('File duration'),
        );
        final controller = SeedAttachmentController(
          items: const [item, custom, file],
          maxCount: 3,
        );
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          seedAppCentered(
            SeedAttachmentDisplayField(controller: controller, maxEntries: 3),
          ),
        );
        const name = 'Teaser, two minutes and five seconds';
        expect(find.text('Play teaser'), findsOneWidget);
        expect(find.bySemanticsLabel('Duration 2 min 5 sec'), findsOneWidget);
        expect(find.text('Clip'), findsOneWidget);
        expect(find.text('unused duration text'), findsNothing);
        expect(find.text('File duration'), findsNothing);
        expect(find.bySemanticsLabel('Clip'), findsNothing);
        expect(
          tester.getSemantics(find.bySemanticsLabel(name)),
          matchesSemantics(label: name, isImage: true),
        );

        controller.updateStatus(
          'video',
          SeedAttachmentStatus.loading,
          progress: .5,
        );
        await tester.pump();
        expect(controller.items[1].durationBadge, same(custom.durationBadge));
        expect(controller.items[1].durationSemanticsLabel, name);
        controller.updateStatus('video', SeedAttachmentStatus.completed);
        await tester.pump();
        expect(find.bySemanticsLabel(name), findsOneWidget);

        controller.replaceItems([
          item,
          custom.copyWith(clearDuration: true),
          file,
        ]);
        await tester.pump();
        expect(find.text('Clip'), findsNothing);
        expect(find.bySemanticsLabel(name), findsNothing);
      },
    );

    testWidgets(
      'renders duration badge content independently of its accessible name',
      (tester) async {
        await tester.pumpWidget(
          seedAppCentered(
            const SeedAttachmentInput(
              items: [
                SeedAttachmentItem(
                  id: 'indicator',
                  durationBadge: Text('Short clip'),
                ),
                SeedAttachmentItem(
                  id: 'name-only',
                  durationSemanticsLabel: 'Hidden name',
                ),
                SeedAttachmentItem(
                  id: 'label-only',
                  durationLabel: 'Label only',
                ),
              ],
              maxCount: 3,
              showTrigger: false,
            ),
          ),
        );
        expect(find.text('Short clip'), findsOneWidget);
        expect(find.bySemanticsLabel('Short clip'), findsOneWidget);
        expect(find.bySemanticsLabel('Label only'), findsOneWidget);
        expect(find.bySemanticsLabel('Hidden name'), findsNothing);
      },
    );
  });
}

class _Pixels {
  _Pixels(this._data, this._width, this._origin);

  final ByteData _data;
  final int _width;
  final Offset _origin;

  // RGBA of the pixel under the global [point].
  int at(Offset point) {
    final local = point - _origin;
    return _data.getUint32((local.dy.floor() * _width + local.dx.floor()) * 4);
  }

  double _luminance(Offset point) {
    final rgba = at(point);
    return ((rgba >> 24 & 0xFF) + (rgba >> 16 & 0xFF) + (rgba >> 8 & 0xFF)) / 3;
  }

  Iterable<double> _row(Rect row) => [
    for (var x = row.left; x < row.right; x++)
      _luminance(Offset(x + .5, row.top + .5)),
  ];

  double mean(Rect row) => _row(row).reduce((a, b) => a + b) / row.width;

  double contrast(Rect row) {
    final values = _row(row);
    return values.reduce(math.max) - values.reduce(math.min);
  }
}
