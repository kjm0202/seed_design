import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

const _surface = Color(0xff803481);
const _boundary = Key('surface');

Widget _onSurface(Widget child) => seedAppSized(
  RepaintBoundary(
    key: _boundary,
    child: ColoredBox(color: _surface, child: child),
  ),
);

Future<Color?> _pixel(WidgetTester tester, Offset point) {
  final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(_boundary));
  final local = box.globalToLocal(point);
  return tester.runAsync(() async {
    final image = await box.toImage();
    try {
      final bytes = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      final i = (local.dy.floor() * image.width + local.dx.floor()) * 4;
      return Color.fromARGB(
        255,
        bytes.getUint8(i),
        bytes.getUint8(i + 1),
        bytes.getUint8(i + 2),
      );
    } finally {
      image.dispose();
    }
  });
}

void main() {
  testWidgets(
    'separated cards keep their color transition under reduced motion',
    (tester) async {
      await tester.pumpWidget(
        _onSurface(
          const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: SeedAccordionItem(
              title: 'Card',
              variant: SeedAccordionVariant.separated,
              content: SizedBox(),
            ),
          ),
        ),
      );
      final surface = find.descendant(
        of: find.byType(SeedAccordionItem),
        matching: find.byType(AnimatedContainer),
      );
      expect(
        tester.widget<AnimatedContainer>(surface.first).duration,
        SeedDuration.colorTransition,
      );
    },
  );

  for (final accordion in [false, true]) {
    testWidgets(
      'Space without mouse hover leaves the ${accordion ? "accordion" : "list"} background idle',
      (tester) async {
        await tester.pumpWidget(
          _onSurface(
            accordion
                ? const SeedAccordionItem(title: 'Header', content: SizedBox())
                : SeedListItem(titleText: 'Button', onTap: () {}),
          ),
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(1, 1));
        addTearDown(mouse.removePointer);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
        await tester.pump();
        final row = find.byType(accordion ? SeedAccordionItem : SeedListItem);
        final surface = find.descendant(
          of: row,
          matching: find.byType(AnimatedContainer),
        );
        final decoration =
            tester.widget<AnimatedContainer>(surface.first).decoration!
                as BoxDecoration;
        expect(decoration.color!.a, 0);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
      },
    );
  }

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.stylus]) {
    testWidgets(
      'list keeps $kind transitions until release with a mouse attached',
      (tester) async {
        var taps = 0;
        await tester.pumpWidget(
          _onSurface(SeedListItem(titleText: 'row', onTap: () => taps++)),
        );
        const outside = Offset(790, 590);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: outside);
        addTearDown(mouse.removePointer);
        final center = tester.getCenter(find.text('row'));
        AnimatedContainer highlight() => tester.widget<AnimatedContainer>(
          find
              .descendant(
                of: find.byType(SeedListItem),
                matching: find.byType(AnimatedContainer),
              )
              .first,
        );
        final press = await tester.startGesture(center, kind: kind);
        await tester.pump(const Duration(milliseconds: 120));
        expect(highlight().margin, const EdgeInsets.symmetric(horizontal: 6));
        expect(highlight().duration, SeedDuration.colorTransition);
        await press.up();
        // A pen can remain in hover range after the tip lifts.
        if (kind == PointerDeviceKind.stylus) await press.removePointer();
        await tester.pump();
        expect(taps, 1);
        expect(highlight().margin, EdgeInsets.zero);
        expect(highlight().duration, SeedDuration.colorTransition);
        await tester.pumpAndSettle();
        await mouse.moveTo(center);
        await tester.pump();
        expect(highlight().duration, Duration.zero);
        await mouse.moveTo(outside);
        await tester.pump();
        expect(highlight().duration, Duration.zero);
      },
    );
  }

  testWidgets('list hover moves between rows with no fading trail', (
    tester,
  ) async {
    await tester.pumpWidget(
      _onSurface(
        SeedList(
          itemBorderRadius: 8,
          children: [
            SeedListItem(titleText: 'one', onTap: () {}),
            SeedListItem(titleText: 'two', onTap: () {}),
          ],
        ),
      ),
    );
    final rows = find.byType(SeedListItem);
    final first = tester.getCenter(rows.first);
    final second = tester.getCenter(rows.last);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    addTearDown(mouse.removePointer);
    await mouse.moveTo(first);
    await tester.pump();
    expect(await _pixel(tester, first), isNot(_surface));
    final surface = find.descendant(
      of: rows.first,
      matching: find.byType(AnimatedContainer),
    );
    final decoration =
        tester.widget<AnimatedContainer>(surface.first).decoration!
            as BoxDecoration;
    expect(decoration.borderRadius, BorderRadius.circular(8));
    await mouse.moveTo(second);
    await tester.pump();
    expect(await _pixel(tester, first), _surface);
    expect(await _pixel(tester, second), isNot(_surface));
  });

  testWidgets('reduced motion skips the touch highlight transition', (
    tester,
  ) async {
    await tester.pumpWidget(
      _onSurface(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: SeedListItem(titleText: 'row', onTap: () {}),
        ),
      ),
    );
    final center = tester.getCenter(find.byType(SeedListItem));
    final touch = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 105));
    expect(await _pixel(tester, center), isNot(_surface));
    await touch.up();
    await tester.pump();
    expect(await _pixel(tester, center), _surface);
  });

  testWidgets(
    'List shows the parent surface and paints highlighted and pressed rows',
    (tester) async {
      await tester.pumpWidget(
        _onSurface(
          SeedList(
            children: [
              SeedListItem(titleText: 'plain', onTap: () {}),
              const SeedListItem(titleText: 'highlight', highlighted: true),
            ],
          ),
        ),
      );
      final rows = find.byType(SeedListItem);
      Offset sample(int i) => tester.getCenter(rows.at(i));
      expect(await _pixel(tester, sample(0)), _surface);
      expect(await _pixel(tester, sample(1)), isNot(_surface));
      final press = await tester.startGesture(sample(0));
      await tester.pumpAndSettle();
      expect(await _pixel(tester, sample(0)), isNot(_surface));
      await press.up();
      await tester.pumpAndSettle();
      expect(await _pixel(tester, sample(0)), _surface);
    },
  );

  for (final variant in SeedAccordionVariant.values) {
    testWidgets(
      '$variant accordion body fills its row and paints the expected surface',
      (tester) async {
        const body = Key('body');
        await tester.pumpWidget(
          _onSurface(
            SeedAccordionItem(
              title: 'Header',
              initiallyExpanded: true,
              variant: variant,
              showDivider: false,
              content: const SizedBox(key: body, height: 30),
            ),
          ),
        );
        final row = tester.getRect(find.byType(SeedAccordionItem));
        final content = tester.getRect(find.byKey(body));
        expect(content.left, row.left);
        expect(content.right, row.right);
        expect(content.bottom, row.bottom);
        expect(await _pixel(tester, content.center), _surface);
        expect(
          await _pixel(tester, row.topCenter + const Offset(0, 6)),
          _surface,
        );
      },
    );
  }
}
