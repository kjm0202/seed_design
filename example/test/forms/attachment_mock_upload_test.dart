import 'dart:typed_data';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mime/mime.dart';
import 'package:seed_design/seed_design.dart';

import '../support/attachment_showcase.dart';

class _ObservedFile extends DropItemFile {
  _ObservedFile(super.path, this.byteCount, {this.contents});

  final int byteCount;
  final Uint8List? contents;
  final ranges = <(int?, int?)>[];
  int lengthCalls = 0;
  int fullReads = 0;
  int bytesReturned = 0;

  @override
  Future<int> length() async {
    lengthCalls++;
    return byteCount;
  }

  @override
  Stream<Uint8List> openRead([int? start, int? end]) async* {
    ranges.add((start, end));
    final bytes = contents == null
        ? Uint8List((end ?? byteCount) - (start ?? 0))
        : Uint8List.sublistView(contents!, start ?? 0, end ?? byteCount);
    bytesReturned += bytes.length;
    yield bytes;
  }

  @override
  Future<Uint8List> readAsBytes() async {
    fullReads++;
    final bytes = contents ?? Uint8List(byteCount);
    bytesReturned += bytes.length;
    return bytes;
  }
}

class _Picker extends FileSelectorPlatform {
  late XFile file;
  List<XTypeGroup>? requestedTypes;

  @override
  Future<List<XFile>> openFiles({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    requestedTypes = acceptedTypeGroups;
    return [file];
  }
}

Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is SeedAttachmentField && widget.label == label,
);

const _allFiles = 'AttachmentInput (all files)';

Finder _input(String label) => find.descendant(
  of: _field(label),
  matching: find.byType(SeedAttachmentInput),
);

SeedAttachmentController _controller(WidgetTester tester, String label) =>
    tester.widget<SeedAttachmentField>(_field(label)).controller!;

Future<_Picker> _openAttachmentDemo(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(440, 1600);
  addTearDown(tester.view.reset);
  final previous = FileSelectorPlatform.instance;
  final picker = _Picker();
  FileSelectorPlatform.instance = picker;
  addTearDown(() => FileSelectorPlatform.instance = previous);
  await openShowcaseRoute(tester, '/attachment-field');
  return picker;
}

Future<void> _chooseFile(WidgetTester tester) async {
  final trigger = find
      .descendant(of: _input(_allFiles), matching: find.byType(SeedPressable))
      .first;
  await tester.tap(trigger);
  await tester.pump();
  await tester.pump();
}

void _expectHeaderRead(_ObservedFile file) {
  expect(file.lengthCalls, 1);
  expect(file.fullReads, 0);
  expect(file.ranges, [(0, defaultMagicNumbersMaxLength)]);
  expect(file.bytesReturned, defaultMagicNumbersMaxLength);
}

void main() {
  testWidgets('chooser and drop render files after header-only reads', (
    tester,
  ) async {
    final picker = await _openAttachmentDemo(tester);
    final picked = _ObservedFile('picked.mp4', 8 * 1024 * 1024);
    picker.file = picked;
    await _chooseFile(tester);

    expect(picker.requestedTypes, isEmpty);
    _expectHeaderRead(picked);
    final chosenEntry = tester
        .widget<SeedAttachmentInput>(_input(_allFiles))
        .items
        .single;
    expect(chosenEntry.type, SeedAttachmentType.file);
    expect(chosenEntry.imageProvider, isNull);
    expect(chosenEntry.name, 'picked.mp4');
    expect(chosenEntry.sizeText, '8192.0 KB');

    const dropLabel = 'AttachmentDropzone (all files)';
    final dropped = _ObservedFile('dropped.mp4', 4 * 1024 * 1024);
    final target = tester.widget<DropTarget>(
      find.ancestor(of: _field(dropLabel), matching: find.byType(DropTarget)),
    );
    expect(target.enable, isTrue);
    target.onDragDone!(
      DropDoneDetails(
        files: [dropped],
        localPosition: Offset.zero,
        globalPosition: Offset.zero,
      ),
    );
    await tester.pump();
    await tester.pump();

    _expectHeaderRead(dropped);
    final droppedEntry = tester
        .widget<SeedAttachmentInput>(_input(dropLabel))
        .items
        .single;
    expect(droppedEntry.type, SeedAttachmentType.file);
    expect(droppedEntry.imageProvider, isNull);
    expect(droppedEntry.name, 'dropped.mp4');
    expect(droppedEntry.sizeText, '4096.0 KB');
    expect(find.byType(SeedProgressCircle), findsNWidgets(2));

    await tester.pump(const Duration(milliseconds: 1400));
    // Show the successful file tiles independently of the simulated outcome.
    _controller(
      tester,
      _allFiles,
    ).updateStatus(chosenEntry.id, SeedAttachmentStatus.success);
    _controller(
      tester,
      dropLabel,
    ).updateStatus(droppedEntry.id, SeedAttachmentStatus.success);
    await tester.pump();
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Text && widget.semanticsLabel == 'picked.mp4',
      ),
      findsOneWidget,
    );
    expect(find.text('8192.0 KB'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Text && widget.semanticsLabel == 'dropped.mp4',
      ),
      findsOneWidget,
    );
    expect(find.text('4096.0 KB'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('previews small images and keeps oversized image entries', (
    tester,
  ) async {
    final picker = await _openAttachmentDemo(tester);
    // Magic bytes still override a misleading filename extension.
    final small = _ObservedFile(
      'preview.txt',
      attachmentPng.length,
      contents: attachmentPng,
    );
    picker.file = small;
    await _chooseFile(tester);
    final input = _input(_allFiles);
    final smallEntry = tester.widget<SeedAttachmentInput>(input).items.single;
    expect(smallEntry.type, SeedAttachmentType.image);
    expect(smallEntry.imageProvider, isA<MemoryImage>());
    expect((smallEntry.imageProvider! as MemoryImage).bytes, attachmentPng);
    expect(find.descendant(of: input, matching: find.byType(Image)), findsOne);

    final large = _ObservedFile('large.png', 10 * 1024 * 1024 + 1);
    picker.file = large;
    await _chooseFile(tester);
    _expectHeaderRead(large);
    final largeEntry = tester.widget<SeedAttachmentInput>(input).items.last;
    expect(largeEntry.name, 'large.png');
    expect(largeEntry.type, SeedAttachmentType.image);
    expect(largeEntry.imageProvider, isNull);
    expect(
      find.descendant(
        of: input,
        matching: find.byIcon(Icons.insert_drive_file_outlined),
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('forgets completed and cancelled timers each cycle', (
    tester,
  ) async {
    final picker = await _openAttachmentDemo(tester);
    final field = _field(_allFiles);
    final controller = _controller(tester, _allFiles);
    // The historical reproduction observes the private demo's retained timers.
    final dynamic demo = tester
        .element(field)
        .findAncestorStateOfType<State<StatefulWidget>>();
    final Object timers = demo.timers as Object;
    SeedAttachmentInput input() => tester.widget(_input(_allFiles));
    var notifications = 0;
    controller.addListener(() => notifications++);

    expect(timers, isEmpty);
    for (var cycle = 0; cycle < 12; cycle++) {
      picker.file = _ObservedFile('cycle-$cycle.txt', 2048);
      await _chooseFile(tester);
      expect(input().items.single.status, SeedAttachmentStatus.uploading);
      expect(input().items.single.progress, 0);
      expect(timers, hasLength(1));

      if (cycle.isEven) {
        await tester.pump(const Duration(milliseconds: 280));
        expect(input().items.single.progress, .2);
        await tester.pump(const Duration(milliseconds: 1120));
        expect(
          input().items.single.status,
          isNot(SeedAttachmentStatus.uploading),
        );
        expect(input().items.single.progress, 1);
        expect(timers, isEmpty, reason: 'completed upload $cycle');
      }

      await tester.tap(
        find.descendant(
          of: _input(_allFiles),
          matching: find.byIcon(Icons.close_rounded),
        ),
      );
      expect(timers, isEmpty, reason: 'removed upload $cycle');
      expect(controller.items, isEmpty);
      final afterRemoval = notifications;
      await tester.pump(const Duration(milliseconds: 280));
      expect(input().items, isEmpty);
      expect(notifications, afterRemoval);
    }

    picker.file = _ObservedFile('leave-page.txt', 2048);
    await _chooseFile(tester);
    expect(timers, hasLength(1));
    final id = input().items.single.id;
    await tester.pump(const Duration(milliseconds: 140));
    controller.updateStatus(id, SeedAttachmentStatus.error);
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: _input(_allFiles),
        matching: find.byIcon(Icons.refresh),
      ),
    );
    expect(controller.items.single.status, SeedAttachmentStatus.uploading);
    expect(timers, hasLength(1));
    await tester.pump(const Duration(milliseconds: 140));
    expect(input().items.single.progress, 0);
    await tester.pump(const Duration(milliseconds: 140));
    expect(input().items.single.progress, .2);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(timers, isEmpty);
    await tester.pump(const Duration(milliseconds: 1400));
    expect(tester.takeException(), isNull);
  });
}
