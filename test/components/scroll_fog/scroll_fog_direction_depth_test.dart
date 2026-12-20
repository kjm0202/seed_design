import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

const _imageKey = ValueKey('fog pixels');

Future<List<int>> _sampleAlpha(WidgetTester tester, List<Offset> points) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_imageKey),
  );
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final pixels = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      return [
        for (final point in points)
          pixels.getUint8(
            (point.dy.toInt() * image.width + point.dx.toInt()) * 4 + 3,
          ),
      ];
    } finally {
      image.dispose();
    }
  }))!;
}

void main() {
  testWidgets('scroll body bottom fog has a linear midpoint', (tester) async {
    await tester.pumpWidget(
      seedAppCentered(
        const RepaintBoundary(
          key: _imageKey,
          child: SizedBox(
            width: 100,
            height: 100,
            child: SeedScrollArea(
              color: Colors.white,
              fogSize: 48,
              child: SizedBox(height: 200),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final samples = await _sampleAlpha(tester, const [Offset(50, 76)]);
    expect(samples.single, closeTo(128, 5));
  });

  testWidgets('keeps keyed draft and focus as fog edges change', (
    tester,
  ) async {
    const editorKey = ValueKey('editor');
    const top = SeedScrollFogPlacement.top;
    const bottom = SeedScrollFogPlacement.bottom;
    const left = SeedScrollFogPlacement.left;
    const right = SeedScrollFogPlacement.right;
    Future<void> show(Set<SeedScrollFogPlacement> edges, double depth) =>
        tester.pumpWidget(
          seedAppSized(
            SeedScrollFogMask(
              placement: edges,
              size: depth,
              child: const TextField(key: editorKey),
            ),
          ),
        );

    await show({top}, 10);
    await tester.enterText(find.byKey(editorKey), 'draft');
    const editingValue = TextEditingValue(
      text: 'draft',
      selection: TextSelection.collapsed(offset: 3),
      composing: TextRange(start: 0, end: 3),
    );
    tester.testTextInput.updateEditingValue(editingValue);
    await tester.pump();

    final editor = find.byType(EditableText);
    final state = tester.state<EditableTextState>(editor);
    final field = tester.element(find.byKey(editorKey));
    final initial = tester.widget<EditableText>(editor);
    expect(initial.focusNode.hasPrimaryFocus, isTrue);
    expect(initial.controller.value, editingValue);

    for (final (edges, depth) in <(Set<SeedScrollFogPlacement>, double)>[
      ({top}, 20),
      ({top, bottom}, 20),
      ({top, bottom, left, right}, 20),
      ({}, 20),
      ({right}, 20),
    ]) {
      await show(edges, depth);
      final current = tester.widget<EditableText>(editor);
      expect(current.controller.value, editingValue, reason: '$edges');
      expect(current.focusNode.hasPrimaryFocus, isTrue, reason: '$edges');
      expect(current.focusNode, same(initial.focusNode));
      expect(tester.state<EditableTextState>(editor), same(state));
      expect(tester.element(find.byKey(editorKey)), same(field));
      expect(
        tester.layers.whereType<ShaderMaskLayer>(),
        hasLength(edges.length),
      );
    }

    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'draft kept editing',
        selection: TextSelection.collapsed(offset: 18),
      ),
    );
    await tester.pump();
    expect(find.text('draft kept editing'), findsOneWidget);
  });

  for (final side in SeedScrollFogPlacement.values) {
    testWidgets('preserves the ${side.name} ramp in a short viewport', (
      tester,
    ) async {
      final vertical =
          side == SeedScrollFogPlacement.top ||
          side == SeedScrollFogPlacement.bottom;
      Future<List<int>> sample(int extent, List<int> distances) async {
        final width = vertical ? 32 : extent;
        final height = vertical ? extent : 32;
        await tester.pumpWidget(
          seedAppTopLeft(
            Directionality(
              textDirection: TextDirection.rtl,
              child: RepaintBoundary(
                key: _imageKey,
                child: SeedScrollFogMask(
                  placement: {side},
                  size: 20,
                  sizes: {side: 100},
                  child: RepaintBoundary(
                    child: SizedBox(
                      width: width.toDouble(),
                      height: height.toDouble(),
                      child: const ColoredBox(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        return _sampleAlpha(tester, [
          for (final distance in distances)
            switch (side) {
              SeedScrollFogPlacement.top => Offset(16, distance.toDouble()),
              SeedScrollFogPlacement.bottom => Offset(
                16,
                (height - 1 - distance).toDouble(),
              ),
              SeedScrollFogPlacement.left => Offset(distance.toDouble(), 16),
              SeedScrollFogPlacement.right => Offset(
                (width - 1 - distance).toDouble(),
                16,
              ),
            },
        ]);
      }

      final full = await sample(120, [0, 8, 16, 19, 47, 92, 101]);
      final short = await sample(20, [0, 8, 16, 19]);
      expect(full, [
        closeTo(0, 1),
        closeTo(3, 1),
        closeTo(6, 1),
        closeTo(10, 1),
        closeTo(66, 1),
        closeTo(229, 1),
        255,
      ]);
      expect(short, [for (final alpha in full.take(4)) closeTo(alpha, 1)]);
    });
  }

  testWidgets('intersects opposing and adjacent fades', (tester) async {
    Future<List<int>> sample(Set<SeedScrollFogPlacement> edges) async {
      await tester.pumpWidget(
        seedAppTopLeft(
          RepaintBoundary(
            key: _imageKey,
            child: SeedScrollFogMask(
              placement: edges,
              size: 24,
              child: const ColoredBox(
                color: Colors.white,
                child: SizedBox(width: 20, height: 36),
              ),
            ),
          ),
        ),
      );
      return _sampleAlpha(tester, [const Offset(8, 13), const Offset(10, 21)]);
    }

    const top = SeedScrollFogPlacement.top;
    const bottom = SeedScrollFogPlacement.bottom;
    const left = SeedScrollFogPlacement.left;
    const right = SeedScrollFogPlacement.right;
    final topAlpha = await sample({top});
    final bottomAlpha = await sample({bottom});
    final leftAlpha = await sample({left});
    final rightAlpha = await sample({right});
    expect(await sample({top, bottom, left, right}), [
      for (var i = 0; i < topAlpha.length; i++)
        closeTo(
          topAlpha[i] *
              bottomAlpha[i] *
              leftAlpha[i] *
              rightAlpha[i] /
              (255 * 255 * 255),
          1,
        ),
    ]);
    expect(await sample({}), [255, 255]);
  });

  group('Mask depth', () {
    testWidgets(
      'a zero per-edge fog depth uses the shared depth on enabled edges',
      (tester) async {
        const imageKey = Key('mask image');
        Future<List<int>> sample(double size) async {
          await tester.pumpWidget(
            seedAppTopLeft(
              RepaintBoundary(
                key: imageKey,
                child: SeedScrollFogMask(
                  placement: const {
                    SeedScrollFogPlacement.top,
                    SeedScrollFogPlacement.left,
                  },
                  size: size,
                  sizes: const {
                    SeedScrollFogPlacement.left: 0,
                    SeedScrollFogPlacement.bottom: 20,
                  },
                  child: const ColoredBox(
                    color: Colors.white,
                    child: SizedBox.square(dimension: 64),
                  ),
                ),
              ),
            ),
          );
          final samples = await tester.runAsync(() async {
            final image = await tester
                .renderObject<RenderRepaintBoundary>(find.byKey(imageKey))
                .toImage();
            try {
              final bytes = (await image.toByteData(
                format: ui.ImageByteFormat.rawRgba,
              ))!;
              int alpha(int x, int y) =>
                  bytes.getUint8((y * image.width + x) * 4 + 3);
              return [alpha(9, 32), alpha(32, 9), alpha(32, 63)];
            } finally {
              image.dispose();
            }
          });
          return samples!;
        }

        final [left, top, bottom] = await sample(20);
        expect(top, inExclusiveRange(0, 255));
        expect(left, closeTo(top, 1));
        expect(bottom, 255);
        expect(await sample(0), [255, 255, 255]);
      },
    );
  });
}
