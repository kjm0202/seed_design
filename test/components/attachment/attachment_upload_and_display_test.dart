import 'dart:convert';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  final photo = SeedAttachmentItem(
    id: 'photo',
    name: 'photo.gif',
    imageProvider: MemoryImage(
      base64Decode('R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw=='),
    ),
  );
  const file = SeedAttachmentItem(
    id: 'file',
    type: SeedAttachmentType.file,
    name: 'a.pdf',
    sizeText: '2 KB',
  );

  testWidgets(
    'general upload metadata is visible unless an image is requested',
    (tester) async {
      const item = SeedAttachmentItem(
        id: 'one',
        name: 'report.pdf',
        sizeText: '4 KB',
      );
      const image = SeedAttachmentItem(
        id: 'two',
        name: 'photo.jpg',
        sizeText: '6 KB',
        type: SeedAttachmentType.image,
      );
      for (final reorder in [false, true]) {
        await tester.pumpWidget(
          seedAppCentered(
            SeedAttachmentInput(
              items: [
                item.copyWith(status: SeedAttachmentStatus.completed),
                image,
              ],
              showTrigger: false,
              onReorder: reorder ? (_, _) {} : null,
            ),
          ),
        );
        expect(find.text('report.pdf'), findsOneWidget);
        expect(find.text('4 KB'), findsOneWidget);
        expect(find.text('6 KB'), findsNothing);
        expect(find.bySemanticsLabel('photo.jpg'), findsOneWidget);
        expect(tester.getSize(find.byKey(const ValueKey('one'))).width, 160);
      }
      await tester.pumpWidget(
        seedAppCentered(const SeedAttachmentDisplayField(entries: [item])),
      );
      expect(find.text('4 KB'), findsNothing);
    },
  );

  testWidgets('only upload previews use the file name as the image label', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppCentered(SeedAttachmentInput(items: [photo], showTrigger: false)),
    );
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('photo.gif'))
          .flagsCollection
          .isImage,
      isTrue,
    );
    await tester.pumpWidget(
      seedAppCentered(SeedAttachmentDisplayField(entries: [photo])),
    );
    expect(find.byType(Image), findsOneWidget);
    expect(find.bySemanticsLabel('photo.gif'), findsNothing);
  });

  testWidgets(
    'display field ignores full additions, duplicate entries, and no-op reorders',
    (tester) async {
      final controller = SeedAttachmentController(items: [photo, file]);
      addTearDown(controller.dispose);
      final changes = <List<SeedAttachmentItem>>[];
      await tester.pumpWidget(
        seedAppCentered(
          SeedAttachmentDisplayField(
            controller: controller,
            maxEntries: 2,
            onEntriesChange: changes.add,
          ),
        ),
      );
      controller.addEntries(const [SeedAttachmentItem(id: 'overflow')]);
      controller.reorder(0, 0);
      controller.reorder(0, 1); // Destination index before removal.
      expect(changes, isEmpty);
      expect(controller.items, [photo, file]);
      controller.reorder(0, 2);
      expect(changes.single, [file, photo]);
      controller.remove('photo');
      controller.addEntries([file]); // No new ID to append.
      expect(changes, hasLength(2));
      controller.addEntries([photo]);
      expect(changes, hasLength(3));
      expect(changes.last, [file, photo]);
    },
  );

  for (final display in [false, true]) {
    testWidgets(
      'keeps original image and file info when errors have no retry action (display=$display)',
      (tester) async {
        final items = [photo, file]
            .map((item) => item.copyWith(status: SeedAttachmentStatus.error))
            .toList();
        await tester.pumpWidget(
          koreanAppCentered(
            display
                ? SeedAttachmentDisplayField(entries: items)
                : SeedAttachmentInput(items: items),
          ),
        );
        expect(find.image(photo.imageProvider!), findsOneWidget);
        expect(find.text('a.pdf'), findsOneWidget);
        expect(find.text('2 KB'), findsOneWidget);
        expect(find.byIcon(Icons.refresh), findsNothing);
        expect(find.text('재시도'), findsNothing);
        expect(find.byTooltip('재시도'), findsNothing);
      },
    );
  }

  for (final (type, status) in [
    (SeedAttachmentType.file, SeedAttachmentStatus.completed),
    (SeedAttachmentType.image, SeedAttachmentStatus.loading),
    (SeedAttachmentType.image, SeedAttachmentStatus.error),
  ]) {
    testWidgets(
      'remove button cuts a notch into the $type $status tile surface',
      (tester) async {
        const boundaryKey = Key('tile');
        final item = SeedAttachmentItem(
          id: 'one',
          type: type,
          status: status,
          progress: .5,
        );
        for (final (removable, readOnly) in [
          (false, false),
          (true, false),
          (true, true),
        ]) {
          await tester.pumpWidget(
            seedAppCentered(
              RepaintBoundary(
                key: boundaryKey,
                child: SeedAttachmentInput(
                  items: [item],
                  readOnly: readOnly,
                  showTrigger: false,
                  onRetry: (_) {},
                  onRemove: removable ? (_) {} : null,
                ),
              ),
            ),
          );
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(boundaryKey),
          );
          final alpha = await tester.runAsync(() async {
            final image = await boundary.toImage();
            try {
              final pixels = (await image.toByteData())!;
              // Right border, between the 10px button and its 12px cutout.
              return pixels.getUint8(
                (15 * image.width + image.width - 1) * 4 + 3,
              );
            } finally {
              image.dispose();
            }
          });
          expect(alpha, removable ? isZero : greaterThan(0));
        }
      },
    );
  }

  testWidgets('read-only tiles mute file metadata and dim image previews', (
    tester,
  ) async {
    final disabled = const SeedColorScheme.light().fg.disabled;
    for (final readOnlyAtRoot in [false, true]) {
      await tester.pumpWidget(
        seedAppCentered(
          SeedAttachmentInput(
            readOnly: readOnlyAtRoot,
            showTrigger: false,
            items: [
              for (final item in [photo, file])
                item.copyWith(readOnly: !readOnlyAtRoot),
            ],
          ),
        ),
      );
      final icon = find.byIcon(Icons.insert_drive_file_outlined);
      expect(tester.widget<Icon>(icon).color, disabled);
      expect(tester.widget<Text>(find.text('a.pdf')).style!.color, disabled);
      expect(tester.widget<Text>(find.text('2 KB')).style!.color, disabled);
      Iterable<double> opacities(Finder child) => tester
          .widgetList<Opacity>(
            find.ancestor(of: child, matching: find.byType(Opacity)),
          )
          .map((widget) => widget.opacity);
      expect(opacities(icon), everyElement(1.0));
      expect(opacities(find.image(photo.imageProvider!)), contains(.5));
    }
  });
}
