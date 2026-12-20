import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/iacvt_pages.dart';

Future<void> _show(
  WidgetTester tester,
  String name, {
  double width = 360,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 800);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(body: buildIacvtPage('ActivityIacvt$name')!)),
  );
}

void main() {
  test('ignores unrelated activities', () {
    expect(buildIacvtPage('ActivityIacvt'), isNull);
    expect(buildIacvtPage('ActivitySidePanel'), isNull);
  });

  for (final (name, count) in [
    ('Leak', 12),
    ('Margin', 4),
    ('Experiment', 4),
  ]) {
    testWidgets('$name shows all cases without fabricated native verdicts', (
      tester,
    ) async {
      await _show(tester, name, width: 320);
      expect(
        find.textContaining(
          name == 'Experiment' ? '구형 WebKit 기대:' : '기대값(fix 적용):',
        ),
        findsNWidgets(count),
      );
      if (!kIsWeb) {
        expect(find.textContaining('웹 전용'), findsWidgets);
        expect(find.text('OK — 기대값'), findsNothing);
        expect(find.text('LEAK — 구형 WebKit 상속 버그'), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'browser resolves recipe resets, negative margins and empty custom properties',
    (tester) async {
      await _show(tester, 'Leak');
      expect(find.text('OK — 기대값'), findsNWidgets(12));
      expect(find.text('computed --seed-grid-columns: none'), findsOneWidget);
      await _show(tester, 'Margin');
      expect(find.text('computed margin-top: -16px'), findsNWidgets(2));
      expect(find.text('computed margin-top: 0px'), findsNWidgets(2));
      await _show(tester, 'Experiment');
      expect(find.text('--mv: (guaranteed-invalid / 빈값)'), findsNWidgets(4));
      expect(find.text('resolved margin-top: 0px'), findsNWidgets(3));
      expect(find.text('resolved margin-top: -16px'), findsOneWidget);
    },
    skip: !kIsWeb,
  );

  testWidgets('opens SEED sheet and bubble with distinct CSS readouts', (
    tester,
  ) async {
    await _show(tester, 'Overlay');
    expect(
      find.text('--seed-box-max-width: 280px (기대 280px)'),
      kIsWeb ? findsOneWidget : findsNothing,
    );
    await tester.tap(find.text('바텀시트 열기'));
    await tester.pumpAndSettle();
    expect(find.byType(SeedBottomSheet), findsWidgets);
    expect(find.text('.seed-bottom-sheet__body 리셋 검증'), findsOneWidget);
    expect(find.text('OK — 기대값'), kIsWeb ? findsNWidgets(4) : findsNothing);
    Navigator.of(tester.element(find.text('BottomSheet IACVT'))).pop();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('말풍선 열기'));
    await tester.tap(find.text('말풍선 열기'));
    await tester.pumpAndSettle();
    expect(find.text('HelpBubble IACVT'), findsOneWidget);
    expect(
      find.text('--seed-box-max-width: 280px (기대 280px)'),
      kIsWeb ? findsOneWidget : findsNothing,
    );
  });

  testWidgets(
    'panel reads live content constraints and respects both overrides',
    (tester) async {
      await _show(tester, 'SidePanel', width: 1000);
      Future<void> tap(String text) async {
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
      }

      await tap('패널 열기');
      expect(find.text('computed content width: 720px'), findsOneWidget);
      tester.view.physicalSize = const Size(400, 800);
      await tester.pumpAndSettle();
      expect(find.text('computed content width: 320px'), findsOneWidget);
      await tap('닫기');
      tester.view.physicalSize = const Size(1000, 800);
      await tester.pumpAndSettle();
      await tap('left');
      await tap('small');
      await tap('width=500px');
      await tap('패널 열기');
      expect(
        tester.widget<SeedSidePanel>(find.byType(SeedSidePanel)).fromRight,
        isFalse,
      );
      expect(find.text('size: small (token 480px)'), findsOneWidget);
      expect(find.text('computed content width: 500px'), findsOneWidget);
      await tap('닫기');
      await tap('maxWidth=200px');
      await tap('패널 열기');
      expect(find.text('computed content width: 200px'), findsOneWidget);
      expect(find.text('기대값(fix 적용): ≈ 200px'), findsOneWidget);
      if (kIsWeb) expect(find.textContaining('): 200px'), findsOneWidget);
      await tap('닫기');
      expect(find.byType(SeedSidePanel), findsNothing);
    },
  );
}
