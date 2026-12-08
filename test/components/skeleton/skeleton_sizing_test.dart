import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

class _NonlinearTextScaler extends TextScaler {
  const _NonlinearTextScaler();

  @override
  double scale(double fontSize) => fontSize < 16 ? fontSize * 2 : fontSize;

  @override
  double get textScaleFactor => 1;
}

void main() {
  testWidgets(
    'skeleton scales a typography token alongside fixed and circular sizes',
    (tester) async {
      const scalable = SeedSkeleton(
        width: 80,
        lineHeight: SeedSkeletonLineHeight.t3,
      );
      const fixed = SeedSkeleton(width: 80, height: 18);
      const staticToken = SeedSkeleton(
        width: 80,
        height: SeedLineHeight.t4Static,
      );
      const fixedOverride = SeedSkeleton(
        width: 80,
        height: 20,
        lineHeight: SeedSkeletonLineHeight.t3,
      );
      const circle = SeedSkeleton.circle(size: 24);

      Future<void> show(TextScaler scaler) => tester.pumpWidget(
        seedAppCentered(
          MediaQuery(
            data: MediaQueryData(textScaler: scaler, disableAnimations: true),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [scalable, fixed, staticToken, fixedOverride, circle],
            ),
          ),
        ),
      );

      Size sizeOf(SeedSkeleton widget) => tester.getSize(find.byWidget(widget));

      await show(TextScaler.noScaling);
      expect(sizeOf(scalable), const Size(80, 18));
      expect(sizeOf(fixed), const Size(80, 18));

      await show(TextScaler.linear(2));
      expect(sizeOf(scalable), const Size(80, 36));
      expect(sizeOf(fixed), const Size(80, 18));
      expect(sizeOf(staticToken), const Size(80, 19));
      expect(sizeOf(fixedOverride), const Size(80, 20));
      expect(sizeOf(circle), const Size.square(24));

      await show(const _NonlinearTextScaler());
      expect(sizeOf(scalable), const Size(80, 36));
      expect(sizeOf(fixed), const Size(80, 18));
    },
  );
}
