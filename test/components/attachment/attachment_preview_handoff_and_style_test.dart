import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _host(Widget child, {bool dark = false}) => MaterialApp(
  theme: (dark ? SeedThemeData.dark() : SeedThemeData.light()).toThemeData(),
  home: Scaffold(
    body: Align(alignment: Alignment.topLeft, child: child),
  ),
);

Finder _tile(String id) => find.byKey(ValueKey(id));

void main() {
  for (final dark in [false, true]) {
    testWidgets('add trigger keeps its stroke with dark=$dark', (tester) async {
      for (final mode in ['enabled', 'disabled', 'readOnly', 'full', 'noAdd']) {
        const iconKey = ValueKey('trigger-icon');
        var adds = 0;
        await tester.pumpWidget(
          _host(
            SeedAttachmentInput(
              items: [if (mode == 'full') const SeedAttachmentItem(id: 'a')],
              maxCount: 1,
              enabled: mode != 'disabled',
              readOnly: mode == 'readOnly',
              onAdd: mode == 'noAdd' ? null : () => adds++,
              triggerIcon: const Icon(Icons.attach_file, key: iconKey),
            ),
            dark: dark,
          ),
        );
        final icon = find.byKey(iconKey);
        final trigger = find.ancestor(
          of: icon,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).border is Border,
          ),
        );
        final rendered = tester.renderObject<RenderDecoratedBox>(trigger);
        final border = (rendered.decoration as BoxDecoration).border! as Border;
        final colors = tester.element(icon).seedColor;
        expect(border.top.color, colors.stroke.neutralWeak, reason: mode);
        expect(border.top.width, 1);
        await tester.tap(icon);
        expect(adds, mode == 'enabled' ? 1 : 0);
      }
    });

    testWidgets('dropzone renders a 14 px label with dark=$dark', (
      tester,
    ) async {
      for (final enabled in [true, false]) {
        for (final draggingOver in [true, false]) {
          await tester.pumpWidget(
            _host(
              SeedAttachmentDropzone(
                label: 'Drop files here',
                enabled: enabled,
                isDraggingOver: draggingOver,
                onTap: () {},
              ),
              dark: dark,
            ),
          );
          final label = tester.renderObject<RenderParagraph>(
            find.text('Drop files here'),
          );
          expect(label.text.style!.fontSize, 14);
          expect(label.size.height, 14);
        }
      }
    });
  }

  for (final (id, action) in [
    ('a', 'drop'),
    ('b', 'drop'),
    ('c', 'drop at start'),
    ('b', 'drop with reduced motion'),
    ('a', 'cancel'),
    ('b', 'parent accepts the preview order during drag'),
  ]) {
    testWidgets('mouse takes over a keyboard preview on $id: $action', (
      tester,
    ) async {
      if (action == 'drop with reduced motion') {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
      }
      var items = [
        for (final id in ['a', 'b', 'c', 'd']) SeedAttachmentItem(id: id),
      ];
      final moves = <(int, int, String)>[];
      late StateSetter update;
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 420,
            child: StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return SeedAttachmentInput(
                  items: items,
                  showTrigger: false,
                  onReorder: (from, to) => setState(() {
                    moves.add((from, to, items[from].id));
                    items = [...items];
                    items.insert(to > from ? to - 1 : to, items.removeAt(from));
                  }),
                );
              },
            ),
          ),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(moves, isEmpty);
      expect(
        tester.getCenter(_tile('c')).dx,
        lessThan(tester.getCenter(_tile('a')).dx),
      );
      expect(find.text('3 / 4'), findsOneWidget);

      final start = tester.getCenter(_tile(id));
      final input = tester.getRect(find.byType(SeedAttachmentInput));
      final end = action == 'drop at start' ? input.left + 1 : input.right - 1;
      final mouse = await tester.startGesture(
        start,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(const Duration(milliseconds: 650));
      for (var step = 1; step <= 6; step++) {
        await mouse.moveTo(
          Offset(start.dx + (end - start.dx) * step / 6, start.dy),
        );
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull);
      }
      expect(find.text('3 / 4'), findsNothing);
      expect(
        find.descendant(of: find.byType(CustomScrollView), matching: _tile(id)),
        findsNothing,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(moves, isEmpty);

      if (action == 'parent accepts the preview order during drag') {
        update(() => items = [items[1], items[2], items[0], items[3]]);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      if (action == 'cancel') {
        await mouse.cancel();
      } else {
        await mouse.up();
      }
      await tester.pumpAndSettle();

      final expectedOrder = switch (action) {
        'cancel' => 'abcd',
        'drop at start' => 'cabd',
        'parent accepts the preview order during drag' => 'bcad',
        _ => id == 'a' ? 'bcda' : 'acdb',
      };
      if (action == 'drop at start') {
        expect(moves, [(2, 0, id)]);
      } else if (action.startsWith('drop')) {
        expect(moves, [(id == 'a' ? 0 : 1, 4, id)]);
      } else {
        expect(moves, isEmpty);
      }
      expect(items.map((item) => item.id).join(), expectedOrder);
      final rendered = expectedOrder
          .split('')
          .map((id) => tester.getCenter(_tile(id)).dx);
      expect(rendered, orderedEquals(rendered.toList()..sort()));
      for (final id in ['a', 'b', 'c', 'd']) {
        expect(_tile(id), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
