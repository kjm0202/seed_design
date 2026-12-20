import 'dart:ui' show Tristate;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../support/seed_test_host.dart';

Widget _host(Widget child) => MaterialApp(
  supportedLocales: const [Locale('en'), Locale('ko')],
  locale: const Locale('ko'),
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: SeedThemeData.light().toThemeData(),
  home: Scaffold(
    body: Align(alignment: Alignment.topLeft, child: child),
  ),
);

List<SeedAttachmentItem> _items(SeedAttachmentType type, int count) => [
  for (var i = 0; i < count; i++)
    SeedAttachmentItem(
      id: 'item-$i',
      name: 'An exceptionally long uploaded report file name $i — 2026-11-03',
      sizeText: '9.2 MB',
      type: type,
    ),
];

List<SeedAttachmentItem> items(SeedAttachmentType type, int count) => [
  for (var i = 0; i < count; i++)
    SeedAttachmentItem(
      id: 'entry-$i',
      name: 'Very long file name for attachment $i 2026-11-03 document.pdf',
      sizeText: '12.3 MB',
      type: type,
    ),
];

class AttachmentHarness extends StatefulWidget {
  const AttachmentHarness({
    super.key,
    required this.type,
    required this.initialCount,
    this.showTrigger = true,
    this.readOnly = false,
  });
  final SeedAttachmentType type;
  final int initialCount;
  final bool showTrigger;
  final bool readOnly;
  @override
  State<AttachmentHarness> createState() => AttachmentHarnessState();
}

class AttachmentHarnessState extends State<AttachmentHarness> {
  late List<SeedAttachmentItem> entries = items(
    widget.type,
    widget.initialCount,
  );
  final List<(int, int)> reorderCalls = [];
  int sequence = 100;
  void add() {
    setState(() {
      entries = [
        ...entries,
        SeedAttachmentItem(
          id: 'entry-${sequence++}',
          name: 'Additional long filename specimen',
          type: widget.type,
        ),
      ];
    });
  }

  void remove(String id) {
    setState(() {
      entries = entries.where((entry) => entry.id != id).toList();
    });
  }

  void reorder(int from, int to) {
    reorderCalls.add((from, to));
    setState(() {
      final list = List<SeedAttachmentItem>.of(entries);
      list.insert(to > from ? to - 1 : to, list.removeAt(from));
      entries = list;
    });
  }

  @override
  Widget build(BuildContext context) => SeedAttachmentInput(
    items: entries,
    maxCount: 25,
    showTrigger: widget.showTrigger,
    readOnly: widget.readOnly,
    scrollPadding: const EdgeInsets.symmetric(horizontal: 16),
    onReorder: reorder,
    onAdd: add,
    onRemove: (entry) => remove(entry.id),
  );
}

Widget host(Widget child, {required double width, double scale = 1}) =>
    MaterialApp(
      supportedLocales: const [Locale('en'), Locale('ko')],
      locale: const Locale('ko'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: SeedThemeData.light().toThemeData(),
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 540),
            textScaler: TextScaler.linear(scale),
          ),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    );

Future<ScrollPosition> position(WidgetTester tester) async {
  final scrollable = find
      .descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      )
      .first;
  return tester.state<ScrollableState>(scrollable).position;
}

Future<void> holdDragAtEdge(
  WidgetTester tester,
  Offset start,
  double edgeX, {
  int frames = 70,
  double frameMs = 16,
}) async {
  final gesture = await tester.startGesture(start);
  await tester.pump(const Duration(milliseconds: 250));
  await gesture.moveTo(Offset(edgeX, start.dy));
  await tester.pump(const Duration(milliseconds: 160));
  for (var i = 0; i < frames; i++) {
    await tester.pump(Duration(milliseconds: frameMs.toInt()));
  }
  await gesture.up();
  await tester.pumpAndSettle();
}

// Official Stackflow attachment-field-reorderable.tsx registers dnd-kit's
// horizontal AutoScroller with threshold {x: 0.2, y: 0}. This harness drives
// genuine pointer gestures and observes the scroll position and consumer order.
class _DragConsumer extends StatefulWidget {
  const _DragConsumer({
    super.key,
    required this.type,
    required this.count,
    required this.showTrigger,
  });

  final SeedAttachmentType type;
  final int count;
  final bool showTrigger;

  @override
  State<_DragConsumer> createState() => _DragConsumerState();
}

class _DragConsumerState extends State<_DragConsumer> {
  late List<SeedAttachmentItem> entries = [
    for (var i = 0; i < widget.count; ++i)
      SeedAttachmentItem(
        id: 'file-$i',
        name:
            'A long descriptive filename for attachment $i in gallery 2026.pdf',
        type: widget.type,
        sizeText: '12.4 MB',
      ),
  ];
  final List<(int, int)> reorders = [];

  void append() {
    setState(() {
      entries.add(
        SeedAttachmentItem(
          id: 'file-new',
          type: widget.type,
          name: 'New extra long document filename for dynamic insertion.pdf',
          sizeText: '32 MB',
        ),
      );
    });
  }

  void reorder(int from, int to) {
    reorders.add((from, to));
    setState(() {
      final moved = entries.removeAt(from);
      entries.insert(to > from ? to - 1 : to, moved);
    });
  }

  @override
  Widget build(BuildContext context) => SeedAttachmentInput(
    items: entries,
    maxCount: 30,
    showTrigger: widget.showTrigger,
    scrollPadding: const EdgeInsets.symmetric(horizontal: 16),
    onReorder: reorder,
  );
}

Widget _hostRtl(
  Widget child, {
  required TextDirection direction,
  required double width,
  required double textScale,
}) => MaterialApp(
  theme: SeedThemeData.light().toThemeData(),
  home: Scaffold(
    body: MediaQuery(
      data: MediaQueryData(
        size: Size(width, 560),
        textScaler: TextScaler.linear(textScale),
      ),
      child: Directionality(
        textDirection: direction,
        child: SizedBox(width: width, child: child),
      ),
    ),
  ),
);

ScrollPosition _scrollPosition(WidgetTester tester) {
  final scrollable = find
      .descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      )
      .first;
  return tester.state<ScrollableState>(scrollable).position;
}

Future<void> _dragToEdge(
  WidgetTester tester, {
  required String itemId,
  required double edgeX,
}) async {
  final start = tester.getCenter(find.byKey(ValueKey(itemId)));
  final gesture = await tester.startGesture(start);
  await tester.pump(const Duration(milliseconds: 250));
  await gesture.moveTo(Offset(edgeX, start.dy));
  await tester.pump(const Duration(milliseconds: 160));
  for (var frame = 0; frame < 75; ++frame) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await tester.pumpAndSettle();
}

Widget _reorderMotionHost(Widget child, {bool reduceMotion = false}) => seedApp(
  MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Center(child: child),
  ),
);

Widget _reorderableImages({double width = 320, ReorderCallback? onReorder}) {
  final entries = [
    for (var i = 0; i < 10; i++)
      SeedAttachmentItem(id: 'item-$i', type: SeedAttachmentType.image),
  ];
  return SizedBox(
    width: width,
    child: StatefulBuilder(
      builder: (context, setState) => SeedAttachmentInput(
        items: entries,
        showTrigger: false,
        onReorder: (from, to) {
          onReorder?.call(from, to);
          setState(() {
            entries.insert(to > from ? to - 1 : to, entries.removeAt(from));
          });
        },
      ),
    ),
  );
}

Finder _imageTile(int i) => find.byKey(ValueKey('item-$i'));

Future<TestGesture> _holdImageTile(WidgetTester tester, Offset at) async {
  final gesture = await tester.startGesture(at);
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 250));
  return gesture;
}

Future<void> _pumpAutoscrollFrames(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  group('pointer reorder', () {
    testWidgets('Holding a tile then dragging reorders the images', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 540);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var entries = _items(SeedAttachmentType.image, 4);
      var reorderCallbacks = 0;
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 390,
            child: StatefulBuilder(
              builder: (context, setState) => SeedAttachmentInput(
                items: entries,
                maxCount: 5,
                scrollPadding: const EdgeInsets.symmetric(horizontal: 16),
                onReorder: (from, to) {
                  reorderCallbacks++;
                  setState(() {
                    final reordered = List<SeedAttachmentItem>.of(entries);
                    final moved = reordered.removeAt(from);
                    reordered.insert(to > from ? to - 1 : to, moved);
                    entries = reordered;
                  });
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(entries.first.id, 'item-0');
      final firstItem = find.byKey(const ValueKey('item-0'));
      final gesture = await tester.startGesture(tester.getCenter(firstItem));
      await tester.pump(const Duration(milliseconds: 250));
      await gesture.moveBy(const Offset(190, 0));
      await tester.pump();
      expect(firstItem, findsOneWidget);
      expect(
        find.ancestor(of: firstItem, matching: find.byType(CustomScrollView)),
        findsNothing,
      );
      expect(reorderCallbacks, 0);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        reorderCallbacks,
        greaterThan(0),
        reason: 'Actual drag, not direct callback invocation',
      );
      expect(entries.first.id, isNot('item-0'));
      expect(tester.getRect(find.byType(CustomScrollView)).width, 390);
      expect(tester.takeException(), isNull);
    });
  });

  group('dropzone and edge autoscroll', () {
    testWidgets('dropzone keeps exact 120px height at normal scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 540);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        host(const SeedAttachmentDropzone(onTap: null), width: 390),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(SeedAttachmentDropzone)).height, 120);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'dropzone maintains 120px minimum but expands for 2x accessibility text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 540);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          host(const SeedAttachmentDropzone(onTap: null), width: 320, scale: 2),
        );
        await tester.pumpAndSettle();
        expect(find.text('또는 여기로 드래그해서 업로드'), findsOneWidget);
        expect(
          tester.getSize(find.byType(SeedAttachmentDropzone)).height,
          greaterThanOrEqualTo(120),
        );
        expect(tester.takeException(), isNull);
      },
    );

    for (final width in [320.0, 390.0, 800.0]) {
      for (final type in [SeedAttachmentType.image, SeedAttachmentType.file]) {
        testWidgets(
          '$type drag at right edge autoscrolls and reorders at $width',
          (tester) async {
            tester.view.physicalSize = Size(width, 540);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final key = GlobalKey<AttachmentHarnessState>();
            await tester.pumpWidget(
              host(
                AttachmentHarness(key: key, type: type, initialCount: 16),
                width: width,
              ),
            );
            await tester.pumpAndSettle();
            final scroll = await position(tester);
            expect(scroll.pixels, 0);
            expect(scroll.maxScrollExtent, greaterThan(0));
            final firstItem = find.byKey(const ValueKey('entry-0'));
            final start = tester.getCenter(firstItem);
            await holdDragAtEdge(tester, start, width - 8);
            expect(
              scroll.pixels,
              greaterThan(0),
              reason: 'Official AutoScroller threshold x=0.2 pans during horizontal reorder',
            );
            expect(key.currentState!.reorderCalls, isNotEmpty);
            expect(
              key.currentState!.entries.map((entry) => entry.id),
              contains('entry-0'),
            );
            expect(key.currentState!.entries.first.id, isNot('entry-0'));
            expect(
              tester.getRect(find.byType(CustomScrollView)).right,
              closeTo(width, .01),
            );
            expect(tester.takeException(), isNull);
          },
        );
      }

      testWidgets(
        'left edge drag returns toward zero after scrolling right at $width',
        (tester) async {
          tester.view.physicalSize = Size(width, 540);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final key = GlobalKey<AttachmentHarnessState>();
          await tester.pumpWidget(
            host(
              AttachmentHarness(
                key: key,
                type: SeedAttachmentType.image,
                initialCount: 17,
              ),
              width: width,
            ),
          );
          await tester.pumpAndSettle();
          final scroll = await position(tester);
          scroll.jumpTo(scroll.maxScrollExtent);
          await tester.pumpAndSettle();
          final startOffset = scroll.pixels;
          final lastItem = find.byKey(const ValueKey('entry-16'));
          expect(lastItem, findsOneWidget);
          final start = tester.getCenter(lastItem);
          await holdDragAtEdge(tester, start, 8);
          expect(
            scroll.pixels,
            lessThan(startOffset),
            reason:
                'Drag at left bleed boundary should scroll toward beginning',
          );
          expect(key.currentState!.reorderCalls, isNotEmpty);
          expect(key.currentState!.entries.last.id, isNot('entry-16'));
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'empty/full, long filenames, scaling, dynamic add/delete and scroll boundaries',
      (tester) async {
        tester.view.physicalSize = const Size(320, 540);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final key = GlobalKey<AttachmentHarnessState>();
        await tester.pumpWidget(
          host(
            AttachmentHarness(
              key: key,
              type: SeedAttachmentType.file,
              initialCount: 0,
            ),
            width: 320,
            scale: 2,
          ),
        );
        await tester.pumpAndSettle();
        expect(key.currentState!.entries, isEmpty);
        final list = find.byType(CustomScrollView);
        expect(list, findsOneWidget);
        expect(tester.getRect(list).width, 320);
        for (var i = 0; i < 22; i++) {
          key.currentState!.add();
          await tester.pump();
        }
        expect(key.currentState!.entries.length, 22);
        final scroll = await position(tester);
        scroll.jumpTo(scroll.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(scroll.pixels, closeTo(scroll.maxScrollExtent, .01));
        final last = key.currentState!.entries.last.id;
        expect(
          tester.getRect(find.byKey(ValueKey(last))).right,
          closeTo(304, .01),
        );
        for (final entry in key.currentState!.entries.reversed.toList()) {
          key.currentState!.remove(entry.id);
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(key.currentState!.entries, isEmpty);
        expect(scroll.pixels, closeTo(0, .01));
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('pointer edge autoscroll', () {
    testWidgets(
      'autoscroll starts when the pointer enters the 24px edge band',
      (tester) async {
        await tester.pumpWidget(_reorderMotionHost(_reorderableImages()));
        final edge = tester.getRect(find.byType(CustomScrollView)).right;
        final position = tester
            .state<ScrollableState>(find.byType(Scrollable))
            .position;
        final rect = tester.getRect(_imageTile(1));
        final start = Offset(rect.right - 4, rect.center.dy);
        final gesture = await _holdImageTile(tester, start);
        await gesture.moveTo(Offset(edge - 24, start.dy));
        await _pumpAutoscrollFrames(tester);
        expect(position.pixels, 0);
        await gesture.moveTo(Offset(edge - 23.5, start.dy));
        await _pumpAutoscrollFrames(tester);
        expect(position.pixels, greaterThan(0));
        await gesture.up();
        await tester.pumpAndSettle();
      },
    );

    testWidgets('tile overflow alone leaves the scroll position unchanged', (
      tester,
    ) async {
      await tester.pumpWidget(_reorderMotionHost(_reorderableImages()));
      final edge = tester.getRect(find.byType(CustomScrollView)).right;
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      final start = tester.getCenter(_imageTile(1));
      final gesture = await _holdImageTile(tester, start);
      await gesture.moveTo(Offset(edge - 25, start.dy));
      await _pumpAutoscrollFrames(tester);
      expect(position.pixels, 0);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a drag toward the center ignores its starting edge', (
      tester,
    ) async {
      await tester.pumpWidget(_reorderMotionHost(_reorderableImages()));
      final edge = tester.getRect(find.byType(CustomScrollView)).right;
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      final y = tester.getCenter(_imageTile(3)).dy;
      final gesture = await _holdImageTile(tester, Offset(edge - 5, y));
      // Pick up the tile with horizontal movement before probing inside the band.
      await gesture.moveTo(Offset(edge - 30, y));
      await gesture.moveTo(Offset(edge - 10, y));
      await _pumpAutoscrollFrames(tester);
      expect(position.pixels, 0);
      await gesture.moveTo(Offset(edge - 3, y));
      await _pumpAutoscrollFrames(tester);
      expect(position.pixels, greaterThan(0));
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('reorder gap and drop motion', () {
    for (final reduced in [true, false]) {
      testWidgets('reorder gap and drop honor disableAnimations=$reduced', (
        tester,
      ) async {
        final calls = <(int, int)>[];
        await tester.pumpWidget(
          _reorderMotionHost(
            _reorderableImages(
              width: 500,
              onReorder: (from, to) => calls.add((from, to)),
            ),
            reduceMotion: reduced,
          ),
        );
        final from = tester.getCenter(_imageTile(1));
        final to = tester.getCenter(_imageTile(2));
        final gesture = await _holdImageTile(tester, from);
        await gesture.moveBy((to - from) * 0.8);
        await tester.pump();
        expect(tester.getCenter(_imageTile(2)), reduced ? from : to);
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.getCenter(_imageTile(2)), from);
        await gesture.up();
        await tester.pump();
        expect(calls, [(1, 3)]);
        if (reduced) expect(tester.getCenter(_imageTile(1)), to);
        await tester.pumpAndSettle();
        expect(calls, [(1, 3)]);
        expect(tester.getCenter(_imageTile(1)), to);
      });
    }
  });

  group('RTL edge autoscroll', () {
    for (final width in [320.0, 390.0, 800.0]) {
      for (final type in [SeedAttachmentType.image, SeedAttachmentType.file]) {
        testWidgets(
          'RTL $type at $width: left-edge pointer scrolls and reorders',
          (tester) async {
            tester.view.physicalSize = Size(width, 560);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final key = GlobalKey<_DragConsumerState>();
            await tester.pumpWidget(
              _hostRtl(
                _DragConsumer(
                  key: key,
                  type: type,
                  count: 17,
                  showTrigger: true,
                ),
                direction: TextDirection.rtl,
                width: width,
                textScale: width == 320 ? 2 : 1,
              ),
            );
            await tester.pumpAndSettle();

            final scroll = _scrollPosition(tester);
            expect(scroll.pixels, 0);
            expect(scroll.maxScrollExtent, greaterThan(0));
            expect(tester.getRect(find.byType(CustomScrollView)).width, width);

            await _dragToEdge(tester, itemId: 'file-0', edgeX: 8);
            expect(
              scroll.pixels,
              greaterThan(0),
              reason: 'RTL horizontal end sits at the physical left edge',
            );
            expect(key.currentState!.reorders, isNotEmpty);
            expect(key.currentState!.entries.first.id, isNot('file-0'));
            expect(
              key.currentState!.entries.map((item) => item.id).toSet().length,
              17,
              reason: 'A drag must preserve every consumer entry exactly once',
            );
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    for (final width in [320.0, 390.0, 800.0]) {
      testWidgets(
        'RTL file at $width: right-edge pointer returns toward start',
        (tester) async {
          tester.view.physicalSize = Size(width, 560);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final key = GlobalKey<_DragConsumerState>();
          await tester.pumpWidget(
            _hostRtl(
              _DragConsumer(
                key: key,
                type: SeedAttachmentType.file,
                count: 19,
                showTrigger: false,
              ),
              direction: TextDirection.rtl,
              width: width,
              textScale: 1.5,
            ),
          );
          await tester.pumpAndSettle();
          final scroll = _scrollPosition(tester);
          scroll.jumpTo(scroll.maxScrollExtent);
          await tester.pumpAndSettle();
          final before = scroll.pixels;
          await _dragToEdge(tester, itemId: 'file-18', edgeX: width - 8);
          expect(scroll.pixels, lessThan(before));
          expect(key.currentState!.reorders, isNotEmpty);
          expect(key.currentState!.entries.last.id, isNot('file-18'));
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('dynamic RTL file insert still reaches left drag boundary', (
      tester,
    ) async {
      const width = 390.0;
      tester.view.physicalSize = const Size(width, 560);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final key = GlobalKey<_DragConsumerState>();
      await tester.pumpWidget(
        _hostRtl(
          _DragConsumer(
            key: key,
            type: SeedAttachmentType.file,
            count: 12,
            showTrigger: true,
          ),
          direction: TextDirection.rtl,
          width: width,
          textScale: 2,
        ),
      );
      await tester.pumpAndSettle();
      final scroll = _scrollPosition(tester);
      final beforeMax = scroll.maxScrollExtent;
      key.currentState!.append();
      await tester.pumpAndSettle();
      expect(scroll.maxScrollExtent, greaterThan(beforeMax));

      await _dragToEdge(tester, itemId: 'file-0', edgeX: 8);
      expect(scroll.pixels, greaterThan(0));
      expect(key.currentState!.reorders, isNotEmpty);
      scroll.jumpTo(scroll.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(scroll.pixels, closeTo(scroll.maxScrollExtent, .01));
      expect(find.byKey(const ValueKey('file-new')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('reorder accessibility', () {
    Widget host(Widget child) => MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      home: Scaffold(
        body: Center(child: SizedBox(width: 600, child: child)),
      ),
    );
    testWidgets('all immovable entries expose no reorder actions', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        host(
          SeedAttachmentInput(
            showTrigger: false,
            items: const [
              SeedAttachmentItem(
                id: 'a',
                name: 'a.pdf',
                type: SeedAttachmentType.file,
                enabled: false,
              ),
              SeedAttachmentItem(
                id: 'b',
                name: 'b.pdf',
                type: SeedAttachmentType.file,
                readOnly: true,
              ),
            ],
            onReorder: (_, _) => fail('Immovable entries cannot reorder'),
          ),
        ),
      );
      expect(find.byType(CustomScrollView), findsNothing);
      for (final name in ['a.pdf', 'b.pdf']) {
        expect(
          tester
              .getSemantics(find.text(name))
              .getSemanticsData()
              .customSemanticsActionIds,
          anyOf(isNull, isEmpty),
        );
      }
      semantics.dispose();
    });

    for (final direction in TextDirection.values) {
      testWidgets('keyboard reorder commits and cancels in $direction', (
        tester,
      ) async {
        var entries = const [
          SeedAttachmentItem(
            id: 'a',
            name: 'a.pdf',
            type: SeedAttachmentType.file,
          ),
          SeedAttachmentItem(
            id: 'b',
            name: 'b.pdf',
            type: SeedAttachmentType.file,
          ),
          SeedAttachmentItem(
            id: 'c',
            name: 'c.pdf',
            type: SeedAttachmentType.file,
          ),
        ];
        final calls = <(int, int)>[];
        await tester.pumpWidget(
          host(
            Directionality(
              textDirection: direction,
              child: StatefulBuilder(
                builder: (context, setState) => SeedAttachmentInput(
                  items: entries,
                  showTrigger: false,
                  onReorder: (from, to) {
                    calls.add((from, to));
                    setState(() {
                      final copy = entries.toList();
                      copy.insert(to > from ? to - 1 : to, copy.removeAt(from));
                      entries = copy;
                    });
                  },
                ),
              ),
            ),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.sendKeyEvent(
          direction == TextDirection.ltr
              ? LogicalKeyboardKey.arrowRight
              : LogicalKeyboardKey.arrowLeft,
        );
        await tester.pump();
        expect(find.text('2 / 3'), findsOneWidget);
        expect(calls, isEmpty);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expect(find.text('2 / 3'), findsNothing);
        expect(calls, isEmpty);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.sendKeyEvent(
          direction == TextDirection.ltr
              ? LogicalKeyboardKey.arrowRight
              : LogicalKeyboardKey.arrowLeft,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(calls, [(0, 2)]);
        expect(entries.map((entry) => entry.id), ['b', 'a', 'c']);
      });
    }

    testWidgets(
      'accessibility reorder changes entries using the existing index convention',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final controller = SeedAttachmentController(
          items: const [
            SeedAttachmentItem(
              id: 'a',
              name: 'a.pdf',
              type: SeedAttachmentType.file,
            ),
            SeedAttachmentItem(
              id: 'b',
              name: 'b.pdf',
              type: SeedAttachmentType.file,
            ),
          ],
          maxCount: 2,
        );
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          host(
            SeedAttachmentDisplayField(
              controller: controller,
              maxEntries: 2,
              reorderable: true,
            ),
          ),
        );
        final node = tester.getSemantics(find.text('a.pdf'));
        final action = CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: 'Move right'),
        );
        expect(
          node.getSemanticsData().customSemanticsActionIds,
          contains(action),
        );
        tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
          node.id,
          SemanticsAction.customAction,
          action,
        );
        await tester.pumpAndSettle();
        expect(controller.items.map((item) => item.id), ['b', 'a']);
        semantics.dispose();
      },
    );

    testWidgets(
      'disabled list has no reorder semantics, disabled items cannot reorder',
      (tester) async {
        final semantics = tester.ensureSemantics();
        const items = [
          SeedAttachmentItem(
            id: 'a',
            name: 'a.pdf',
            type: SeedAttachmentType.file,
            enabled: false,
          ),
          SeedAttachmentItem(
            id: 'b',
            name: 'b.pdf',
            type: SeedAttachmentType.file,
          ),
        ];
        var calls = 0;
        await tester.pumpWidget(
          host(
            SeedAttachmentInput(
              items: items,
              enabled: false,
              onReorder: (_, _) => calls++,
            ),
          ),
        );
        expect(find.byType(CustomScrollView), findsNothing);
        expect(
          tester
              .getSemantics(find.text('a.pdf'))
              .getSemanticsData()
              .customSemanticsActionIds,
          anyOf(isNull, isEmpty),
        );
        await tester.pumpWidget(
          host(SeedAttachmentInput(items: items, onReorder: (_, _) => calls++)),
        );
        final node = tester.getSemantics(find.text('a.pdf'));
        final action = CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: 'Move right'),
        );
        tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
          node.id,
          SemanticsAction.customAction,
          action,
        );
        await tester.pump();
        expect(calls, 0);
        semantics.dispose();
      },
    );
  });

  group('keyboard reorder and announcements', () {
    // SEED React 3.3.0 keeps reorder controls only on items that can move
    // (AttachmentInput.ItemReorderHandle) and announces start, cancel and drop.

    Widget host(
      Widget child, {
      double width = 600,
      TextDirection direction = TextDirection.ltr,
      Locale locale = const Locale('en'),
    }) => MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ko')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Directionality(
        textDirection: direction,
        child: Scaffold(
          body: Center(
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    );

    SeedAttachmentItem file(
      String id, {
      bool enabled = true,
      bool readOnly = false,
    }) => SeedAttachmentItem(
      id: id,
      name: '$id.pdf',
      type: SeedAttachmentType.file,
      enabled: enabled,
      readOnly: readOnly,
    );

    for (final direction in TextDirection.values) {
      testWidgets(
        'Tab reenters the strip at the correct offscreen end in $direction',
        (tester) async {
          final before = FocusNode();
          final after = FocusNode();
          addTearDown(before.dispose);
          addTearDown(after.dispose);
          await tester.pumpWidget(
            host(
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    focusNode: before,
                    onPressed: () {},
                    child: const Text('Before'),
                  ),
                  SeedAttachmentInput(
                    items: [for (var i = 0; i < 8; i++) file('f$i')],
                    showTrigger: false,
                    onReorder: (_, _) {},
                  ),
                  TextButton(
                    focusNode: after,
                    onPressed: () {},
                    child: const Text('After'),
                  ),
                ],
              ),
              width: 320,
              direction: direction,
            ),
          );
          await tester.pumpAndSettle();
          final viewport = find.byType(CustomScrollView);
          final rect = tester.getRect(viewport);

          Future<void> enter(int index, {required bool reverse}) async {
            (reverse ? after : before).requestFocus();
            await tester.pumpAndSettle();
            if (reverse) {
              await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
            }
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            if (reverse) {
              await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
            }
            await tester.pumpAndSettle();
            final item = find.byKey(ValueKey('f$index'));
            expect(
              find.descendant(
                of: item,
                matching: find.byElementPredicate(
                  (e) => e == primaryFocus?.context,
                ),
              ),
              findsOneWidget,
            );
            expect(primaryFocus!.rect.left, greaterThanOrEqualTo(rect.left));
            expect(primaryFocus!.rect.right, lessThanOrEqualTo(rect.right));
          }

          await enter(7, reverse: true);
          await enter(0, reverse: false);
        },
      );
    }

    testWidgets('Tab crosses disabled gaps without building the entire strip', (
      tester,
    ) async {
      final after = FocusNode();
      addTearDown(after.dispose);
      await tester.pumpWidget(
        host(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SeedAttachmentInput(
                items: [
                  for (var i = 0; i < 40; i++)
                    file('f$i', enabled: const {1, 15, 20, 37}.contains(i)),
                ],
                showTrigger: false,
                onRemove: (_) {},
                onReorder: (_, _) {},
              ),
              TextButton(
                focusNode: after,
                onPressed: () {},
                child: const Text('After'),
              ),
            ],
          ),
          width: 300,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('f20'), skipOffstage: false),
        findsNothing,
      );
      Future<void> step(int index, bool action, {bool reverse = false}) async {
        if (reverse) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        if (reverse) {
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        }
        await tester.pumpAndSettle();
        final current = find.byElementPredicate(
          (e) => e == primaryFocus?.context,
        );
        expect(
          find.descendant(
            of: find.byKey(ValueKey('f$index')),
            matching: current,
          ),
          findsOneWidget,
          reason: '$index, remove $action, reverse $reverse',
        );
        expect(
          primaryFocus!.context
                  ?.findAncestorWidgetOfExactType<SeedPressable>() !=
              null,
          action,
        );
      }

      const active = [1, 15, 20, 37];
      for (final index in active) {
        await step(index, false);
        await step(index, true);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(after.hasPrimaryFocus, isTrue);
      for (final index in active.reversed) {
        await step(index, true, reverse: true);
        await step(index, false, reverse: true);
      }
    });

    List<int>? customActions(WidgetTester tester, String text) => tester
        .getSemantics(find.text(text))
        .getSemanticsData()
        .customSemanticsActionIds;

    List<String> recordAnnouncements(WidgetTester tester) {
      final messages = <String>[];
      tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<dynamic>(SystemChannels.accessibility, (
            message,
          ) async {
            final map = (message as Map).cast<String, dynamic>();
            if (map['type'] == 'announce') {
              messages.add((map['data'] as Map)['message'] as String);
            }
            return null;
          });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockDecodedMessageHandler<dynamic>(
              SystemChannels.accessibility,
              null,
            ),
      );
      return messages;
    }

    testWidgets('moving an unnamed image keeps its name and hides removal', (
      tester,
    ) async {
      final announcements = recordAnnouncements(tester);
      final calls = <(int, int)>[];
      await tester.pumpWidget(
        host(
          SeedAttachmentInput(
            showTrigger: false,
            items: const [
              SeedAttachmentItem(id: 'a'),
              SeedAttachmentItem(id: 'b'),
            ],
            onRemove: (_) {},
            onReorder: (from, to) => calls.add((from, to)),
          ),
        ),
      );
      final tile = find.byKey(const ValueKey('a'));
      final removeId = CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Remove file'),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(
        tester.getSemantics(tile).getSemanticsData().customSemanticsActionIds,
        contains(removeId),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(
        find.descendant(of: tile, matching: find.byIcon(Icons.close_rounded)),
        findsNothing,
      );
      expect(
        tester.getSemantics(tile).getSemanticsData().customSemanticsActionIds,
        isNot(contains(removeId)),
      );
      expect(
        tester
            .widgetList<Opacity>(
              find.descendant(of: tile, matching: find.byType(Opacity)),
            )
            .map((o) => o.opacity),
        contains(.5),
      );
      final ring = find.descendant(
        of: tile,
        matching: find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.position == DecorationPosition.foreground &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).border != null,
        ),
      );
      expect(tester.getSize(ring).width, 80);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(announcements, [
        'Started reordering Image 1.',
        'Moved Image 1 to position 2.',
      ]);
      expect(calls, [(0, 2)]);
      expect(find.byIcon(Icons.close_rounded), findsNWidgets(2));
    });

    testWidgets('pointer pickup, cancel and drop announce the original image', (
      tester,
    ) async {
      final announcements = recordAnnouncements(tester);
      await tester.pumpWidget(
        host(
          SeedAttachmentInput(
            showTrigger: false,
            items: const [
              SeedAttachmentItem(id: 'a'),
              SeedAttachmentItem(id: 'b'),
            ],
            onReorder: (_, _) {},
          ),
        ),
      );
      final from = tester.getCenter(find.byKey(const ValueKey('a')));
      final first = await _holdImageTile(tester, from);
      await first.moveBy(const Offset(70, 0));
      await tester.pump();
      await first.cancel();
      await tester.pumpAndSettle();
      final second = await _holdImageTile(tester, from);
      await second.moveBy(const Offset(92, 0));
      await tester.pump();
      await second.up();
      await tester.pumpAndSettle();
      expect(announcements, [
        'Started reordering Image 1.',
        'Canceled reordering Image 1.',
        'Started reordering Image 1.',
        'Moved Image 1 to position 2.',
      ]);
    });

    testWidgets(
      'a changed neighbor cancels a still in-range keyboard destination',
      (tester) async {
        final entries = [file('a'), file('b'), file('c'), file('d')];
        final calls = <(int, int)>[];
        Future<void> show() => tester.pumpWidget(
          host(
            SeedAttachmentInput(
              showTrigger: false,
              items: entries,
              onReorder: (from, to) => calls.add((from, to)),
            ),
          ),
        );
        await show();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(find.text('3 / 4'), findsOneWidget);
        entries.removeAt(1);
        await show();
        expect(find.text('3 / 3'), findsNothing);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(calls, isEmpty);
      },
    );

    testWidgets('parent removal cancels a provisional keyboard reorder', (
      tester,
    ) async {
      var entries = [file('a'), file('b'), file('c')];
      late StateSetter update;
      final calls = <(int, int)>[];
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return SeedAttachmentInput(
                items: entries,
                showTrigger: false,
                onReorder: (from, to) => calls.add((from, to)),
              );
            },
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(find.text('3 / 3'), findsOneWidget);

      update(() => entries = [entries[0], entries[1]]);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('a.pdf'), findsOneWidget);
      expect(find.text('b.pdf'), findsOneWidget);
      expect(find.text('3 / 3'), findsNothing);
      expect(calls, isEmpty);
    });

    testWidgets(
      'moving and restoring a file keeps its handle focused across frames',
      (tester) async {
        var entries = [file('a'), file('b'), file('c')];
        final calls = <(int, int)>[];
        await tester.pumpWidget(
          host(
            StatefulBuilder(
              builder: (context, setState) => SeedAttachmentInput(
                items: entries,
                showTrigger: false,
                extendSafeAreaX: true,
                onReorder: (from, to) {
                  calls.add((from, to));
                  setState(() {
                    final next = entries.toList();
                    next.insert(to > from ? to - 1 : to, next.removeAt(from));
                    entries = next;
                  });
                },
              ),
            ),
            width: 360,
          ),
        );

        Future<void> press(LogicalKeyboardKey key) async {
          await tester.sendKeyEvent(key);
          await tester.pumpAndSettle();
        }

        await press(LogicalKeyboardKey.tab);
        final handle = FocusManager.instance.primaryFocus;
        int focusedId() {
          expect(FocusManager.instance.primaryFocus, same(handle));
          final node = tester.getSemantics(find.byKey(const ValueKey('a')));
          expect(
            node.getSemanticsData().flagsCollection.isFocused,
            Tristate.isTrue,
          );
          return node.id;
        }

        // Web must send a new focus request when the DOM parent changes.
        Matcher afterMove(int id) => kIsWeb ? isNot(id) : equals(id);

        await press(LogicalKeyboardKey.space);
        final initial = focusedId();
        await press(LogicalKeyboardKey.arrowLeft);
        expect(focusedId(), initial);
        await press(LogicalKeyboardKey.arrowRight);
        final second = focusedId();
        expect(second, afterMove(initial));
        expect(find.text('2 / 3'), findsOneWidget);
        await press(LogicalKeyboardKey.arrowRight);
        final third = focusedId();
        expect(third, afterMove(second));
        expect(find.text('3 / 3'), findsOneWidget);
        await press(LogicalKeyboardKey.escape);
        expect(focusedId(), afterMove(third));
        expect(find.text('3 / 3'), findsNothing);
        expect(calls, isEmpty);

        await press(LogicalKeyboardKey.space);
        await press(LogicalKeyboardKey.arrowRight);
        final preview = focusedId();
        await press(LogicalKeyboardKey.space);
        expect(focusedId(), preview);
        expect(calls, [(0, 2)]);
        expect(entries.map((item) => item.id), ['b', 'a', 'c']);
      },
    );

    testWidgets('leaving the handle cancels a keyboard preview', (
      tester,
    ) async {
      final outside = FocusNode();
      addTearDown(outside.dispose);
      await tester.pumpWidget(
        host(
          Column(
            children: [
              SeedAttachmentInput(
                items: [file('a'), file('b'), file('c')],
                showTrigger: false,
                onReorder: (_, _) => fail('Blur must not commit the preview'),
              ),
              Focus(focusNode: outside, child: const Text('Outside')),
            ],
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final handle = FocusManager.instance.primaryFocus!;
      for (final tab in [true, false]) {
        handle.requestFocus();
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(find.text('2 / 3'), findsOneWidget);
        if (tab) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        } else {
          outside.requestFocus();
        }
        await tester.pumpAndSettle();
        expect(handle.hasFocus, isFalse);
        if (!tab) expect(outside.hasPrimaryFocus, isTrue);
        expect(find.text('2 / 3'), findsNothing);
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('a'))).dx,
          lessThan(tester.getTopLeft(find.byKey(const ValueKey('b'))).dx),
        );
      }
    });

    testWidgets(
      'rapid arrow keys keep the moving item focused past the viewport',
      (tester) async {
        var entries = [for (var i = 0; i < 8; i++) file('f$i')];
        await tester.pumpWidget(
          host(
            StatefulBuilder(
              builder: (context, setState) => SeedAttachmentInput(
                items: entries,
                showTrigger: false,
                onReorder: (from, to) {
                  setState(() {
                    final next = entries.toList();
                    next.insert(to > from ? to - 1 : to, next.removeAt(from));
                    entries = next;
                  });
                },
              ),
            ),
            width: 360,
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        for (var i = 0; i < 7; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        }
        await tester.pumpAndSettle();
        expect(find.text('8 / 8'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(entries.last.id, 'f0');
        expect(find.text('8 / 8'), findsNothing);
      },
    );

    testWidgets(
      'mixed list: immovable items expose no move actions but keep remove',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final removed = <String>[];
        var calls = 0;
        await tester.pumpWidget(
          host(
            SeedAttachmentInput(
              showTrigger: false,
              items: [
                file('a'),
                file('b', enabled: false),
                file('c', readOnly: true),
                file('d'),
              ],
              onReorder: (_, _) => calls++,
              onRemove: (item) => removed.add(item.id),
            ),
          ),
        );
        final moveLeft = CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: 'Move left'),
        );
        final moveRight = CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: 'Move right'),
        );
        expect(customActions(tester, 'a.pdf'), contains(moveRight));
        expect(customActions(tester, 'd.pdf'), contains(moveLeft));
        expect(customActions(tester, 'b.pdf'), anyOf(isNull, isEmpty));
        expect(customActions(tester, 'c.pdf'), anyOf(isNull, isEmpty));

        // Keyboard focus skips the immovable items' reorder handles too.
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(find.text('1 / 4'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();

        // The independent remove action stays on a movable neighbour.
        await tester.tap(find.bySemanticsLabel(RegExp('Remove file')).first);
        await tester.pump();
        expect(removed, ['a']);
        expect(calls, 0);
        semantics.dispose();
      },
    );

    for (final locale in const [Locale('en'), Locale('ko')]) {
      testWidgets(
        'keyboard reorder announces start, cancel and drop in $locale',
        (tester) async {
          final announced = recordAnnouncements(tester);
          const name = '사진{position}{name}.png';
          var entries = [
            SeedAttachmentItem(
              id: 'a',
              name: name,
              type: SeedAttachmentType.file,
            ),
            file('b'),
            file('c'),
          ];
          final calls = <(int, int)>[];
          await tester.pumpWidget(
            host(
              locale: locale,
              StatefulBuilder(
                builder: (context, setState) => SeedAttachmentInput(
                  items: entries,
                  showTrigger: false,
                  onReorder: (from, to) {
                    calls.add((from, to));
                    setState(() {
                      final copy = entries.toList();
                      copy.insert(to > from ? to - 1 : to, copy.removeAt(from));
                      entries = copy;
                    });
                  },
                ),
              ),
            ),
          );
          final ko = locale.languageCode == 'ko';
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pump();
          expect(
            announced.last,
            ko ? '$name 항목 순서 변경을 시작했어요.' : 'Started reordering $name.',
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          expect(
            announced.last,
            ko ? '$name 항목 순서 변경을 취소했어요.' : 'Canceled reordering $name.',
          );
          expect(calls, isEmpty);

          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pumpAndSettle();
          expect(
            announced.last,
            ko ? '$name 항목을 3번째에 놓았어요.' : 'Moved $name to position 3.',
          );
          expect(calls, [(0, 3)]);
          expect(entries.map((entry) => entry.id), ['b', 'c', 'a']);
          expect(announced, hasLength(4));
        },
      );
    }

    for (final direction in TextDirection.values) {
      testWidgets(
        'keyboard move scrolls the target position into view in $direction',
        (tester) async {
          final entries = [for (var i = 0; i < 12; i++) file('f$i')];
          final calls = <(int, int)>[];
          await tester.pumpWidget(
            host(
              width: 320,
              direction: direction,
              SeedAttachmentInput(
                items: entries,
                showTrigger: false,
                onReorder: (from, to) => calls.add((from, to)),
              ),
            ),
          );
          final position = tester
              .state<ScrollableState>(
                find.descendant(
                  of: find.byType(SeedAttachmentInput),
                  matching: find.byType(Scrollable),
                ),
              )
              .position;
          expect(position.pixels, 0);
          final forward = direction == TextDirection.ltr
              ? LogicalKeyboardKey.arrowRight
              : LogicalKeyboardKey.arrowLeft;
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          for (var i = 0; i < 11; i++) {
            await tester.sendKeyEvent(forward);
            await tester.pumpAndSettle();
          }
          expect(find.text('12 / 12'), findsOneWidget);
          expect(position.pixels, closeTo(position.maxScrollExtent, 0.5));
          expect(position.pixels, greaterThan(0));

          // Canceling returns to the item's own, unchanged position.
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(position.pixels, 0);
          expect(calls, isEmpty);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
