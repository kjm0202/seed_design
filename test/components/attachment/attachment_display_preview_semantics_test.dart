import 'dart:convert';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';
import 'pending_thumbnail.dart';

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

  testWidgets('default reorder actions distinguish decorative images', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppCentered(
        const SeedAttachmentDisplayField(
          entries: [
            SeedAttachmentItem(id: 'a'),
            SeedAttachmentItem(id: 'b'),
          ],
          maxEntries: 3,
          reorderable: true,
        ),
      ),
    );
    for (final (name, action) in [
      ('Image 1', 'Move right'),
      ('Image 2', 'Move left'),
    ]) {
      final data = tester
          .getSemantics(find.bySemanticsLabel(name))
          .getSemanticsData();
      expect(data.customSemanticsActionIds, contains(_customActionId(action)));
      expect(data.hint, contains('Space'));
    }
    expect(_imageLabels(tester), isEmpty);
  });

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
      final thumbnail = PendingThumbnail();
      final broken = photo.copyWith(imageProvider: thumbnail);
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
      expect(find.byIcon(Icons.broken_image_outlined), findsNothing);
      thumbnail.fail();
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

  testWidgets('custom tiles retain status, move and removal actions', (
    tester,
  ) async {
    final controller = SeedAttachmentController(
      items: [
        photo.copyWith(status: SeedAttachmentStatus.uploading, progress: .4),
        fallback,
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      seedAppCentered(
        SeedAttachmentDisplayField(
          controller: controller,
          maxEntries: 2,
          reorderable: true,
          tileBuilder: (_, item) => item.id == 'photo'
              ? const Center(child: Text('custom thumbnail'))
              : null,
          previewSemanticLabelBuilder: (item) => item.name,
          onRetry: (item, active) =>
              active.updateStatus(item.id, SeedAttachmentStatus.completed),
        ),
      ),
    );
    expect(find.text('custom thumbnail'), findsOneWidget);
    expect(find.byIcon(Icons.insert_drive_file_outlined), findsOneWidget);
    expect(
      tester.widget<SeedProgressCircle>(find.byType(SeedProgressCircle)).value,
      .4,
    );
    controller.updateStatus('photo', SeedAttachmentStatus.error);
    await tester.pumpAndSettle();
    void perform(String label) {
      final node = _semanticsNodes(tester)
          .singleWhere((node) => node.label == 'photo.gif');
      final action = _customActionId(label);
      expect(
        node.getSemanticsData().customSemanticsActionIds,
        contains(action),
      );
      node.owner!.performAction(node.id, SemanticsAction.customAction, action);
    }

    perform('Retry');
    await tester.pumpAndSettle();
    expect(controller.items.first.status, SeedAttachmentStatus.completed);
    perform('Move right');
    await tester.pumpAndSettle();
    expect(controller.items.last.id, 'photo');
    perform('Remove file');
    await tester.pumpAndSettle();
    expect(controller.items.single.id, 'fallback');
    expect(find.text('custom thumbnail'), findsNothing);
  });

  testWidgets('file reorder actions retain names during upload and retry', (
    tester,
  ) async {
    final controller = SeedAttachmentController(
      items: [
        for (final id in ['one', 'two'])
          SeedAttachmentItem(
            id: id,
            type: SeedAttachmentType.file,
            name: '$id.pdf',
            status: SeedAttachmentStatus.error,
          ),
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      seedAppCentered(
        SeedAttachmentField(
          controller: controller,
          maxCount: 2,
          reorderable: true,
          onRetry: (item, active) => active.updateStatus(
            item.id,
            SeedAttachmentStatus.uploading,
            progress: .4,
          ),
        ),
      ),
    );

    SemanticsNode file(String name) =>
        _semanticsNodes(tester).singleWhere((node) => node.label == name);
    void perform(String name, String action) {
      final node = file(name);
      final id = _customActionId(action);
      expect(node.getSemanticsData().customSemanticsActionIds, contains(id));
      node.owner!.performAction(node.id, SemanticsAction.customAction, id);
    }

    expect(find.text('one.pdf'), findsNothing);
    expect(find.bySemanticsLabel('one.pdf'), findsOneWidget);
    expect(find.bySemanticsLabel('two.pdf'), findsOneWidget);
    perform('one.pdf', 'Move right');
    await tester.pumpAndSettle();
    expect(controller.items.map((item) => item.id), ['two', 'one']);
    perform('one.pdf', 'Retry');
    await tester.pump();
    expect(controller.items.last.status, SeedAttachmentStatus.uploading);
    expect(find.byType(SeedProgressCircle), findsOneWidget);
    final progress = _semanticsNodes(tester)
        .singleWhere((node) => node.label == 'Uploading attachment');
    expect(progress.value, '40');
    expect(progress.getSemanticsData().customSemanticsActionIds, isEmpty);
    expect(
      file('one.pdf').getSemanticsData().customSemanticsActionIds,
      contains(_customActionId('Move left')),
    );
    expect(find.bySemanticsLabel('two.pdf'), findsOneWidget);
    controller.updateStatus('one', SeedAttachmentStatus.completed);
    await tester.pumpAndSettle();
    expect(find.text('one.pdf'), findsOneWidget);
    expect(find.bySemanticsLabel('one.pdf'), findsOneWidget);
    perform('two.pdf', 'Remove file');
    await tester.pumpAndSettle();
    expect(controller.items.single.id, 'one');
  });

  testWidgets('custom file previews yield to progress and retry', (
    tester,
  ) async {
    final controller = SeedAttachmentController(
      items: const [
        SeedAttachmentItem(id: 'doc', type: SeedAttachmentType.file),
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      seedAppCentered(
        SeedAttachmentField(
          controller: controller,
          tileBuilder: (_, item) => Center(child: Text(item.id)),
          onRetry: (item, active) =>
              active.updateStatus(item.id, SeedAttachmentStatus.completed),
        ),
      ),
    );
    expect(find.text('doc'), findsOneWidget);
    controller.updateStatus('doc', SeedAttachmentStatus.uploading);
    await tester.pump();
    expect(find.text('doc'), findsNothing);
    expect(find.byType(SeedProgressCircle), findsOneWidget);
    controller.updateStatus('doc', SeedAttachmentStatus.error);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(find.text('doc'), findsOneWidget);
  });

  testWidgets('custom lists keep the semantics supplied by their builder', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppCentered(
        SeedAttachmentDisplayField(
          entries: [photo],
          previewSemanticLabelBuilder: (_) => throw StateError('Custom list'),
          tileBuilder: (_, item) => throw StateError('Custom list'),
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
