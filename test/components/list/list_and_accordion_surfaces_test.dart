import 'dart:ui' as ui;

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
        final layer = tester
            .element(find.byKey(body))
            .seedColor
            .bg
            .layerDefault;
        expect(
          await _pixel(tester, content.center),
          variant == SeedAccordionVariant.inline ? _surface : layer,
        );
        expect(await _pixel(tester, row.topCenter + const Offset(0, 6)), layer);
      },
    );
  }
}
