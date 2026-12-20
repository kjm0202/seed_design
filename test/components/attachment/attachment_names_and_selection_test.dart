import 'dart:convert';
import 'dart:ui' show SemanticsAction, Tristate, SemanticsValidationResult;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';
import 'pending_thumbnail.dart';

void main() {
  final photo = SeedAttachmentItem(
    id: 'preview',
    name: 'preview.gif',
    imageProvider: MemoryImage(
      base64Decode('R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw=='),
    ),
  );
  const fallbackA = SeedAttachmentItem(id: 'a', name: 'fallback-a.png');
  const fallbackB = SeedAttachmentItem(id: 'b', name: 'fallback-b.png');

  testWidgets('upload thumbnails and fallback icons announce each name once', (
    tester,
  ) async {
    const file = SeedAttachmentItem(
      id: 'file',
      name: 'report.pdf',
      type: SeedAttachmentType.file,
    );
    await precacheTestImage(photo.imageProvider!);
    for (final reorderable in [false, true]) {
      await tester.pumpWidget(
        seedAppCentered(
          SeedAttachmentInput(
            showTrigger: false,
            items: [photo, fallbackA, fallbackB, file],
            onReorder: reorderable ? (_, _) {} : null,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.widget<Image>(find.byType(Image)).semanticLabel,
        photo.name,
      );
      for (final name in [photo.name!, fallbackA.name!, fallbackB.name!]) {
        final label = find.bySemanticsLabel(name);
        expect(label, findsOneWidget, reason: 'reorderable=$reorderable');
        expect(tester.getSemantics(label).flagsCollection.isImage, isTrue);
      }
      expect(find.bySemanticsLabel(file.name!), findsOneWidget);
      expect(find.byIcon(Icons.broken_image_outlined), findsNothing);
    }
  });

  testWidgets('a failed upload thumbnail still announces its name once', (
    tester,
  ) async {
    final thumbnail = PendingThumbnail();
    await tester.pumpWidget(
      seedAppCentered(
        SeedAttachmentInput(
          showTrigger: false,
          items: [photo.copyWith(imageProvider: thumbnail)],
        ),
      ),
    );
    expect(find.byIcon(Icons.broken_image_outlined), findsNothing);
    thumbnail.fail();
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    final label = find.bySemanticsLabel(photo.name!);
    expect(label, findsOneWidget);
    expect(tester.getSemantics(label).flagsCollection.isImage, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('display images preserve the existing unnamed preview policy', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppCentered(SeedAttachmentDisplayField(entries: [photo, fallbackA])),
    );

    expect(find.byType(Image), findsOneWidget);
    expect(find.byIcon(Icons.insert_drive_file_outlined), findsOneWidget);
    expect(find.bySemanticsLabel(photo.name!), findsNothing);
    expect(find.bySemanticsLabel(fallbackA.name!), findsNothing);
  });

  testWidgets(
    'the file trigger announces description and current error together',
    (tester) async {
      for (final invalid in [true, false]) {
        await tester.pumpWidget(
          seedAppCentered(
            SeedAttachmentDisplayField(
              onTrigger: (_) {},
              description: 'Select a PDF',
              invalid: invalid,
              errorMessage: 'File too large',
            ),
          ),
        );
        final data = tester
            .getSemantics(find.bySemanticsLabel('Choose files'))
            .getSemanticsData();
        expect(data.flagsCollection.isButton, isTrue);
        expect(
          data.hint,
          invalid ? 'Select a PDF\nFile too large' : 'Select a PDF',
        );
        expect(
          data.validationResult,
          invalid
              ? SemanticsValidationResult.invalid
              : SemanticsValidationResult.none,
        );
      }
    },
  );

  for (final dropzone in [false, true]) {
    for (final legacy in [false, true]) {
      testWidgets(
        'file selection follows callback availability (dropzone=$dropzone, legacy=$legacy)',
        (tester) async {
          final controller = SeedAttachmentController();
          addTearDown(controller.dispose);
          var calls = 0;
          final label = find.bySemanticsLabel('Choose files');
          for (final hasCallback in [false, true, false]) {
            await tester.pumpWidget(
              seedAppCentered(
                legacy
                    ? SeedAttachmentField(
                        showDropzone: dropzone,
                        controller: controller,
                        onAdd: hasCallback ? () => calls++ : null,
                      )
                    : SeedAttachmentDisplayField(
                        showDropzone: dropzone,
                        controller: controller,
                        onTrigger: hasCallback
                            ? (active) {
                                expect(active, same(controller));
                                calls++;
                              }
                            : null,
                      ),
              ),
            );
            await tester.pumpAndSettle();
            expect(label, findsOneWidget);
            final trigger = tester.getSemantics(label);
            final data = trigger.getSemanticsData();
            expect(data.flagsCollection.isButton, isTrue);
            expect(
              data.flagsCollection.isEnabled,
              hasCallback ? Tristate.isTrue : Tristate.isFalse,
            );
            expect(
              data.flagsCollection.isFocused != Tristate.none,
              hasCallback,
            );
            expect(data.hasAction(SemanticsAction.tap), hasCallback);

            final before = calls;
            if (hasCallback) {
              trigger.owner!.performAction(trigger.id, SemanticsAction.tap);
              await tester.pumpAndSettle();
              expect(calls, before + 1);
            }
            await tester.tap(label);
            await tester.pumpAndSettle();
            expect(calls, before + (hasCallback ? 2 : 0));
          }
        },
      );
    }
  }

  for (final korean in [false, true]) {
    testWidgets('representative getter and badge text in Korean=$korean', (
      tester,
    ) async {
      const item = SeedAttachmentItem(id: 'cover', isRepresentative: true);
      for (final custom in [null, 'Photo']) {
        final input = SeedAttachmentInput(
          items: const [item],
          showTrigger: false,
          representativeLabel: custom,
        );
        final field = SeedAttachmentDisplayField(
          entries: const [item],
          representativeLabel: custom,
        );
        final legacy = SeedAttachmentField(
          items: const [item],
          representativeLabel: custom,
        );
        expect(input.representativeLabel, custom ?? '대표');
        expect(field.representativeLabel, custom ?? '대표');
        expect(legacy.representativeLabel, custom ?? '대표');
        for (final widget in [input, field, legacy]) {
          await tester.pumpWidget(
            korean ? koreanAppCentered(widget) : seedAppCentered(widget),
          );
          expect(
            find.text(custom ?? (korean ? '대표' : 'Cover')),
            findsOneWidget,
          );
        }
      }
    });
  }

  testWidgets('attachment duration accepts a complete scoped translation', (
    tester,
  ) async {
    const badges = SeedAttachmentInput(
      showTrigger: false,
      items: [
        SeedAttachmentItem(id: 'hour', duration: Duration(hours: 1)),
        SeedAttachmentItem(
          id: 'long',
          duration: Duration(hours: 2, minutes: 3, seconds: 4),
        ),
        SeedAttachmentItem(id: 'live', durationLabel: 'En direct'),
      ],
    );
    String frenchDuration(BuildContext context, Duration duration) {
      expect(Localizations.localeOf(context), const Locale('fr'));
      return duration.inHours == 1
          ? 'Durée : 1 heure'
          : 'Durée : ${duration.inHours} heures, '
                '${duration.inMinutes.remainder(60)} minutes et '
                '${duration.inSeconds.remainder(60)} secondes';
    }

    Future<void> showWith(String Function(BuildContext, Duration)? formatter) =>
        tester.pumpWidget(
          MaterialApp(
            locale: const Locale('fr'),
            supportedLocales: const [Locale('fr')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: SeedThemeData.light().toThemeData(),
            home: Scaffold(
              body: SeedLocalizations(
                labels: const {
                  SeedLabel.playbackDuration: 'Durée : {duration}',
                  SeedLabel.durationHours: '{count} heure',
                  SeedLabel.durationMinutes: '{count} minutes',
                  SeedLabel.durationSeconds: '{count} secondes',
                },
                attachmentDurationFormatter: formatter,
                child: const SeedLocalizations(labels: {}, child: badges),
              ),
            ),
          ),
        );

    await showWith(null);
    const legacy = 'Durée : 2 heure 3 minutes 4 secondes';
    expect(find.bySemanticsLabel(legacy), findsOneWidget);
    await showWith(frenchDuration);
    expect(find.bySemanticsLabel(legacy), findsNothing);
    expect(find.bySemanticsLabel('Durée : 1 heure'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Durée : 2 heures, 3 minutes et 4 secondes'),
      findsOneWidget,
    );
    expect(find.text('1:00:00'), findsOneWidget);
    expect(find.text('2:03:04'), findsOneWidget);
    expect(find.bySemanticsLabel('2:03:04'), findsNothing);
    expect(find.bySemanticsLabel('En direct'), findsOneWidget);
  });

  testWidgets('attachment duration formatter survives dialog theme capture', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppCentered(
        SeedLocalizations(
          labels: const {},
          attachmentDurationFormatter: (_, duration) =>
              'Clip: ${duration.inSeconds}s',
          child: Builder(
            builder: (context) => SeedButton(
              label: 'Open clip',
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const Dialog(
                  child: SeedAttachmentInput(
                    showTrigger: false,
                    items: [
                      SeedAttachmentItem(
                        id: 'clip',
                        duration: Duration(seconds: 5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open clip'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Clip: 5s'), findsOneWidget);
    expect(find.text('0:05'), findsOneWidget);
  });
}
