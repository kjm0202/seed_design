import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

void main() {
  testWidgets('all six list frames identify the decoded shared source', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(440, 1300);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const StackflowSpaApp());
    await tester.pumpAndSettle();
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .pushNamed('/list-image-frame');
    await tester.pumpAndSettle();

    final frames = find.byType(SeedImageFrame);
    expect(frames, findsNWidgets(6));
    expect(List.generate(6, (index) => tester.getSize(frames.at(index))), [
      const Size(96, 96),
      const Size(120, 90),
      const Size(160, 90),
      const Size(160, 120),
      const Size(120, 80),
      const Size(120, 160),
    ]);

    final providers = tester
        .widgetList<SeedImageFrame>(frames)
        .map((frame) => frame.imageProvider)
        .toSet();
    expect(providers.single, isA<AssetImage>());
    final source = providers.single! as AssetImage;
    final sourceSize = await tester.runAsync(() async {
      final data = await rootBundle.load(source.assetName);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      try {
        final frame = await codec.getNextFrame();
        try {
          return '${frame.image.width}×${frame.image.height}';
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    });
    expect(sourceSize, '800×600');
    expect(find.text('Shared source: $sourceSize px'), findsNWidgets(6));
  });
}
