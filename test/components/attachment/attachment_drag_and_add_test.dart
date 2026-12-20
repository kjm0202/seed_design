import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _app(Widget child) => MaterialApp(
  theme: SeedThemeData.light().toThemeData(),
  home: Scaffold(
    body: Align(alignment: Alignment.topLeft, child: child),
  ),
);

List<SeedAttachmentItem> _entries(String ids) => [
  for (final id in ids.split('')) SeedAttachmentItem(id: id, name: '$id.png'),
];

Finder _tile(String id) => find.byKey(ValueKey(id));

Finder _inList(String id) =>
    find.descendant(of: find.byType(CustomScrollView), matching: _tile(id));

String _ids(List<SeedAttachmentItem> items) =>
    items.map((entry) => entry.id).join();

class _DragHarness extends StatefulWidget {
  const _DragHarness({super.key, this.width = 320});

  final double width;

  @override
  State<_DragHarness> createState() => _DragHarnessState();
}

class _DragHarnessState extends State<_DragHarness> {
  final entries = _entries('ABC');
  final moved = <String>[];

  void replace(String ids) => setState(() {
    // Retain the same list instance to exercise a consumer mutating it in place.
    entries
      ..clear()
      ..addAll(_entries(ids));
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.width,
    child: SeedAttachmentInput(
      items: entries,
      showTrigger: false,
      onReorder: (from, to) => setState(() {
        moved.add(entries[from].id);
        entries.insert(to > from ? to - 1 : to, entries.removeAt(from));
      }),
    ),
  );
}

Future<TestGesture> _pickupA(WidgetTester tester) async {
  final gesture = await tester.startGesture(tester.getCenter(_tile('A')));
  // Verify a live proxy before replacing the entries.
  await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
  await gesture.moveBy(const Offset(28, 0));
  await tester.pump();
  expect(_tile('A'), findsOneWidget);
  expect(_inList('A'), findsNothing);
  return gesture;
}

void main() {
  testWidgets(
    'controlled drop keeps parent status updates and a same-frame addition',
    (tester) async {
      final entries = _entries('AB');
      late StateSetter update;
      final changes = <String>[];
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return SeedAttachmentDisplayField(
                entries: entries,
                reorderable: true,
                maxEntries: 4,
                onEntriesChange: (next) => setState(() {
                  changes.add(_ids(next));
                  entries
                    ..clear()
                    ..addAll(next);
                }),
              );
            },
          ),
        ),
      );
      final gesture = await _pickupA(tester);
      update(
        () => entries[0] = entries[0].copyWith(
          status: SeedAttachmentStatus.success,
        ),
      );
      await tester.pump();
      await gesture.moveBy(const Offset(80, 0));
      await tester.pump(const Duration(milliseconds: 250));
      await gesture.up();
      update(() => entries.addAll(_entries('C')));
      await tester.pumpAndSettle();
      expect(changes, ['BA']);
      expect(_ids(entries), 'BAC');
      expect(entries[1].status, SeedAttachmentStatus.success);
      expect(_inList('C'), findsOneWidget);
    },
  );

  testWidgets(
    'adding immediately after pointer up preserves the completed move',
    (tester) async {
      final key = GlobalKey<_DragHarnessState>();
      await tester.pumpWidget(_app(_DragHarness(key: key)));
      final target = tester.getCenter(_tile('C')) + const Offset(24, 0);
      final gesture = await _pickupA(tester);
      await gesture.moveTo(target);
      await tester.pump(const Duration(milliseconds: 250));
      await gesture.up();
      final state = key.currentState!;
      state.replace('${_ids(state.entries)}D');
      await tester.pumpAndSettle();
      expect(state.moved, ['A']);
      expect(_ids(state.entries), 'BCAD');
      expect(_inList('A'), findsOneWidget);
    },
  );

  testWidgets('stationary drag proxy reflects an upload finishing', (
    tester,
  ) async {
    final controller = SeedAttachmentController(
      items: [
        _entries('A').single
            .copyWith(status: SeedAttachmentStatus.uploading, progress: .5),
        ..._entries('B'),
      ],
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        SeedAttachmentDisplayField(
          controller: controller,
          reorderable: true,
          maxEntries: 3,
        ),
      ),
    );
    final gesture = await _pickupA(tester);
    expect(find.byType(SeedProgressCircle), findsOneWidget);
    controller.updateStatus('A', SeedAttachmentStatus.completed);
    await tester.pump();
    await tester.pump();
    expect(find.byType(SeedProgressCircle), findsNothing);
    expect(_inList('A'), findsNothing);
    await gesture.moveBy(const Offset(100, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_ids(controller.items), 'BA');
    expect(controller.items.last.status, SeedAttachmentStatus.completed);
  });

  testWidgets('an external replacement cannot move the new first item', (
    tester,
  ) async {
    final key = GlobalKey<_DragHarnessState>();
    await tester.pumpWidget(_app(_DragHarness(key: key)));
    final target = tester.getCenter(_tile('C')) + const Offset(24, 0);
    final gesture = await _pickupA(tester);

    key.currentState!.replace('BDC');
    await tester.pump();
    await gesture.moveTo(target);
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(key.currentState!.moved, isEmpty);
    expect(_ids(key.currentState!.entries), 'BDC');
    expect(tester.takeException(), isNull);

    // A new gesture still uses the new list and its current indices.
    final next = await tester.startGesture(tester.getCenter(_tile('B')));
    await tester.pump(const Duration(milliseconds: 250));
    await next.moveTo(target + const Offset(70, 0));
    await tester.pump();
    await next.up();
    await tester.pumpAndSettle();
    expect(key.currentState!.moved, ['B']);
    expect(_ids(key.currentState!.entries), 'DCB');
  });

  testWidgets('an external edit before the drop frame cancels the move', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final key = GlobalKey<_DragHarnessState>();
    await tester.pumpWidget(_app(_DragHarness(key: key)));
    final target = tester.getCenter(_tile('C')) + const Offset(94, 0);
    final gesture = await _pickupA(tester);
    await gesture.moveTo(target);
    await tester.pump();

    key.currentState!.replace('BAC');
    await gesture.up();
    expect(key.currentState!.moved, isEmpty);
    await tester.pumpAndSettle();
    expect(_ids(key.currentState!.entries), 'BAC');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the first external-swap frame has no duplicate GlobalKey', (
    tester,
  ) async {
    final key = GlobalKey<_DragHarnessState>();
    await tester.pumpWidget(_app(_DragHarness(key: key)));
    final gesture = await _pickupA(tester);

    key.currentState!.replace('BAC');
    await tester.pump(const Duration(milliseconds: 16));

    expect(tester.takeException(), isNull);
    expect(_inList('A'), findsOneWidget);
    expect(
      tester.getCenter(_inList('B')).dx,
      lessThan(tester.getCenter(_inList('A')).dx),
    );

    await gesture.moveBy(const Offset(150, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_tile('A'), findsOneWidget);
    expect(key.currentState!.moved, isEmpty);
    expect(_ids(key.currentState!.entries), 'BAC');
    expect(tester.takeException(), isNull);
  });

  testWidgets('deleting a pressed tile disarms the pointer', (tester) async {
    final key = GlobalKey<_DragHarnessState>();
    await tester.pumpWidget(_app(_DragHarness(key: key, width: 210)));
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    scroll.position.jumpTo(scroll.position.maxScrollExtent);
    await tester.pumpAndSettle();

    final gesture = await tester.startGesture(tester.getCenter(_tile('C')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_inList('C'), findsOneWidget);
    key.currentState!.replace('AB');
    await tester.pump(const Duration(milliseconds: 16));
    expect(_tile('C'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pump(kLongPressTimeout);
    await gesture.moveBy(const Offset(64, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(key.currentState!.moved, isEmpty);
    expect(_ids(key.currentState!.entries), 'AB');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a swipe on a movable tile scrolls without reordering', (
    tester,
  ) async {
    final key = GlobalKey<_DragHarnessState>();
    await tester.pumpWidget(_app(_DragHarness(key: key, width: 210)));
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    final gesture = await tester.startGesture(tester.getCenter(_tile('B')));
    // Moving past 5 px just before pickup disarms it even if we pause.
    await tester.pump(const Duration(milliseconds: 249));
    await gesture.moveBy(const Offset(-6, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(const Offset(-100, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, greaterThan(0));
    expect(key.currentState!.moved, isEmpty);
    expect(_ids(key.currentState!.entries), 'ABC');
  });

  testWidgets('a touch pan between tiles scrolls the attachment strip', (
    tester,
  ) async {
    final key = GlobalKey<_DragHarnessState>();
    await tester.pumpWidget(_app(_DragHarness(key: key, width: 210)));
    final first = tester.getRect(_tile('A'));
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    await tester.dragFrom(
      Offset(first.right + 4, first.center.dy),
      const Offset(-85, 0),
    );
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, greaterThan(0));
    expect(key.currentState!.moved, isEmpty);
    expect(_ids(key.currentState!.entries), 'ABC');
  });

  for (final accept in [true, false]) {
    testWidgets('accumulates controlled additions with accept=$accept', (
      tester,
    ) async {
      var committed = <SeedAttachmentItem>[];
      final proposals = <String>[];
      late SeedAttachmentController active;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) => SeedAttachmentDisplayField(
              entries: committed,
              maxEntries: 2,
              showDropzone: true,
              onEntriesChange: (proposal) {
                proposals.add(_ids(proposal));
                if (accept) setState(() => committed = proposal);
              },
              onTrigger: (controller) {
                active = controller;
                controller.addEntries(_entries('A'));
                controller.addEntries(_entries('B'));
                controller.addEntries(_entries('C'));
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Choose files'));
      await tester.pumpAndSettle();
      expect(proposals, ['A', 'AB']);
      final input = tester.widget<SeedAttachmentInput>(
        find.byType(SeedAttachmentInput),
      );
      expect(_ids(input.items), accept ? 'AB' : '');
      expect(_ids(active.items), accept ? 'AB' : '');

      if (!accept) {
        active.addEntries(_entries('D'));
        await tester.pump();
        expect(proposals.last, 'D');
        expect(active.items, isEmpty);
      }
    });
  }

  testWidgets('attachment padding stays inside the scrollport', (tester) async {
    const padding = EdgeInsets.only(left: 24, right: 12);
    for (final reorder in [true, false]) {
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 300,
            child: SeedAttachmentInput(
              items: _entries('ABC'),
              scrollPadding: padding,
              onReorder: reorder ? (_, _) {} : null,
            ),
          ),
        ),
      );
      if (reorder) {
        expect(tester.getSize(find.byType(CustomScrollView)).width, 300);
        expect(
          tester
              .widgetList<SliverPadding>(
                find.descendant(
                  of: find.byType(CustomScrollView),
                  matching: find.byType(SliverPadding),
                ),
              )
              .map((sliver) => sliver.padding),
          [const EdgeInsets.only(left: 24), const EdgeInsets.only(right: 12)],
        );
      } else {
        final scroll = find.byType(SingleChildScrollView);
        expect(tester.getSize(scroll).width, 300);
        expect(tester.widget<SingleChildScrollView>(scroll).padding, padding);
      }
    }
  });
}
