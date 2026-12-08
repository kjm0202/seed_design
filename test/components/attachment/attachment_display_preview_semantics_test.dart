import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  final photo = SeedAttachmentItem(
    id: 'photo',
    name: 'photo.gif',
    thumbnailUrl: 'https://fixture.test/photo.gif',
    imageProvider: MemoryImage(
      base64Decode('R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw=='),
    ),
  );
  const fallback = SeedAttachmentItem(id: 'fallback', name: 'fallback.png');

  for (final reorderable in [false, true]) {
    testWidgets(
      'display previews are decorative by default (reorderable=$reorderable)',
      (tester) async {
        await tester.pumpWidget(
          seedAppCentered(
            SeedAttachmentDisplayField(
              entries: [photo, fallback],
              maxEntries: 2,
              reorderable: reorderable,
            ),
          ),
        );

        expect(find.image(photo.imageProvider!), findsOneWidget);
        expect(find.byIcon(Icons.insert_drive_file_outlined), findsOneWidget);
        expect(find.bySemanticsLabel('photo.gif'), findsNothing);
        expect(find.bySemanticsLabel('fallback.png'), findsNothing);
        expect(_imageLabels(tester), isEmpty);
      },
    );

    testWidgets(
      'display previews have one name each (reorderable=$reorderable)',
      (tester) async {
        final failed = photo.copyWith(status: SeedAttachmentStatus.error);
        final controller = SeedAttachmentController(
          items: [failed, fallback.copyWith(removeEnabled: false)],
        );
        addTearDown(controller.dispose);
        final retried = <String>[];
        await tester.pumpWidget(
          seedAppCentered(
            SeedAttachmentDisplayField(
              controller: controller,
              maxEntries: 2,
              reorderable: reorderable,
              previewSemanticLabelBuilder: (entry) =>
                  entry.id == photo.id ? entry.name : 'View of the storefront',
              onRetry: (entry, activeController) {
                expect(activeController, same(controller));
                retried.add(entry.id);
              },
            ),
          ),
        );

        final expectedLabels = unorderedEquals([
          'photo.gif',
          'View of the storefront',
        ]);
        expect(_imageLabels(tester), expectedLabels);
        final named = _semanticsNodes(tester)
            .singleWhere((node) => node.label == 'photo.gif');
        if (reorderable) {
          final move = _customActionId('Move right');
          expect(
            named.getSemanticsData().customSemanticsActionIds,
            containsAll([
              move,
              _customActionId('Retry'),
              _customActionId('Remove file'),
            ]),
          );
          named.owner!.performAction(
            named.id,
            SemanticsAction.customAction,
            move,
          );
          await tester.pumpAndSettle();
          expect(controller.items.map((item) => item.id), [
            'fallback',
            'photo',
          ]);
          expect(_imageLabels(tester), expectedLabels);
        }

        SemanticsNode button(String label) => _semanticsNodes(tester)
            .singleWhere(
              (node) => node.label == label && node.flagsCollection.isButton,
            );
        final retry = button('Retry');
        expect(retry.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
        retry.owner!.performAction(retry.id, SemanticsAction.tap);
        await tester.pump();
        expect(retried, ['photo']);
        final remove = button('Remove file');
        expect(
          remove.getSemanticsData().hasAction(SemanticsAction.tap),
          isTrue,
        );
        remove.owner!.performAction(remove.id, SemanticsAction.tap);
        await tester.pumpAndSettle();
        expect(controller.items.single.id, 'fallback');
        expect(_imageLabels(tester), ['View of the storefront']);
      },
    );
  }

  testWidgets(
    'legacy field updates the preview name after an image load failure',
    (tester) async {
      final broken = photo.copyWith(imageProvider: MemoryImage(Uint8List(0)));
      Future<void> showWith(
        String? Function(SeedAttachmentItem)? labelBuilder,
      ) => tester.pumpWidget(
        seedAppCentered(
          SeedAttachmentField(
            items: [broken],
            previewSemanticLabelBuilder: labelBuilder,
          ),
        ),
      );

      await showWith((entry) => entry.name);
      expect(_imageLabels(tester), ['photo.gif']);
      await tester.runAsync(() async {
        await precacheImage(
          broken.imageProvider!,
          tester.element(find.byType(Image)),
          onError: (_, _) {},
        );
      });
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
      expect(_imageLabels(tester), ['photo.gif']);

      await showWith((_) => 'Replacement description');
      expect(_imageLabels(tester), ['Replacement description']);
      await showWith((_) => '  ');
      expect(_imageLabels(tester), isEmpty);
      await showWith((_) => null);
      expect(_imageLabels(tester), isEmpty);
      await showWith(null);
      expect(_imageLabels(tester), isEmpty);
    },
  );

  testWidgets('custom lists keep the semantics supplied by their builder', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppCentered(
        SeedAttachmentDisplayField(
          entries: [photo],
          previewSemanticLabelBuilder: (_) => throw StateError('Custom list'),
          itemBuilder: (_, controller) =>
              SeedAttachmentInput(items: controller.items, showTrigger: false),
        ),
      ),
    );

    expect(_imageLabels(tester), ['photo.gif']);
  });
}

int _customActionId(String label) =>
    CustomSemanticsAction.getIdentifier(CustomSemanticsAction(label: label));

Iterable<String> _imageLabels(WidgetTester tester) =>
    _semanticsNodes(tester)
        .where((node) => node.flagsCollection.isImage)
        .map((node) => node.label);

List<SemanticsNode> _semanticsNodes(WidgetTester tester) {
  final nodes = <SemanticsNode>[];
  bool collect(SemanticsNode node) {
    nodes.add(node);
    node.visitChildren(collect);
    return true;
  }

  final owner = tester.binding.renderViews.single.owner!.semanticsOwner!;
  collect(owner.rootSemanticsNode!);
  return nodes;
}
