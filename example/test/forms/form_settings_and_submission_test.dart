import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';

Future<void> _open(WidgetTester tester, String route) async {
  addTearDown(tester.view.reset);
  tester.platformDispatcher.defaultRouteNameTestValue = route;
  addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
}

final _submit = find.widgetWithText(SeedButton, '제출');
final _name = find.descendant(
  of: find.widgetWithText(SeedTextField, '이름'),
  matching: find.byType(EditableText),
);
final _disabled = find.byKey(const ValueKey('disabled'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('WantedSans');
    font.addFont(rootBundle.load('assets/fonts/WantedSansVariable.ttf'));
    await font.load();
  });

  testWidgets('Checkbox bottom settings row clears the Fold gesture area', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2.4375;
    tester.view.physicalSize = const Size(2076, 2152);
    tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
      top: 70,
      bottom: 49,
    );
    await _open(tester, '/checkbox');

    final safeBottom = (2152 - 49) / 2.4375;
    expect(tester.getRect(_disabled).bottom, lessThanOrEqualTo(safeBottom));
    await tester.tap(_disabled);
    await tester.pumpAndSettle();
    await tester.tap(find.text('true').last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<SeedCheckbox>(find.byType(SeedCheckbox)).enabled,
      false,
    );

    tester.view.physicalSize = const Size(1280, 600);
    await tester.pumpAndSettle();
    await tester.ensureVisible(_disabled);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(_disabled).bottom,
      lessThanOrEqualTo((600 - 49) / 2.4375),
    );
    expect(_disabled.hitTestable(), findsOneWidget);
    await tester.tap(_disabled);
    await tester.pumpAndSettle();
    await tester.tap(find.text('false').last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<SeedCheckbox>(find.byType(SeedCheckbox)).enabled,
      true,
    );
    expect(tester.takeException(), isNull);
  });

  for (final route in ['/checkbox', '/radio-group', '/switch']) {
    testWidgets('$route aligns settings values like ActionButton', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 840);
      await _open(tester, '/action-button');
      final referenceSize = find.byWidgetPredicate(
        (widget) =>
            widget is DropdownButton<String> && widget.value == 'xsmall',
      );
      final reference = tester.getRect(referenceSize);
      final referenceValue = find.descendant(
        of: referenceSize,
        matching: find.text('xsmall'),
      );
      final referenceValueEnd = tester.getRect(referenceValue).right;
      tester.state<NavigatorState>(find.byType(Navigator)).pushNamed(route);
      await tester.pumpAndSettle();

      final size = find.byKey(const ValueKey('size'));
      expect(tester.getRect(size).left, closeTo(reference.left, 1));
      expect(tester.getRect(size).width, closeTo(reference.width, 1));
      final selected = tester.widget<DropdownButton<String>>(size).value!;
      final selectedValue = find.descendant(
        of: size,
        matching: find.text(selected),
      );
      expect(
        tester.getRect(selectedValue).right,
        closeTo(referenceValueEnd, 1),
      );
      await tester.tap(size);
      await tester.pumpAndSettle();
      await tester.tap(find.text('All').last);
      await tester.pumpAndSettle();
      expect(tester.widget<DropdownButton<String>>(size).value, 'ALL');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Form reports each submission inline and leaves shipping usable',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(852, 883);
      tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
        bottom: 20,
      );
      await _open(tester, '/form');

      await tester.enterText(_name, '테스트 사용자');
      final shipping = find.widgetWithText(SeedSelectBox, '빠른 배송 (1-2일)');
      await tester.ensureVisible(shipping);
      await tester.pumpAndSettle();
      await tester.tap(shipping);
      final fruit = find.widgetWithText(SeedCheckbox, '사과');
      await tester.ensureVisible(fruit);
      await tester.pumpAndSettle();
      await tester.tap(fruit);
      final submitRect = tester.getRect(_submit);
      await tester.tap(_submit);
      await tester.pumpAndSettle();

      expect(find.byType(SeedSnackbar), findsNothing);
      final result = find.byType(SeedCallout);
      expect(result.hitTestable(), findsOneWidget);
      expect(
        tester.widget<SeedCallout>(result).description,
        contains('테스트 사용자'),
      );
      expect(
        tester.widget<SeedCallout>(result).description,
        contains('빠른 배송 (1-2일)'),
      );
      expect(
        tester.widget<SeedCallout>(result).description,
        contains('좋아하는 과일 · 사과'),
      );
      expect(tester.getRect(result).bottom, lessThanOrEqualTo(submitRect.top));
      expect(tester.getRect(_submit), submitRect);

      final standard = find.widgetWithText(SeedSelectBox, '일반 배송 (3-5일)');
      await tester.ensureVisible(standard);
      await tester.pumpAndSettle();
      expect(standard.hitTestable(), findsOneWidget);
      await tester.tap(standard);
      await tester.ensureVisible(_name);
      await tester.pumpAndSettle();
      expect(_name.hitTestable(), findsOneWidget);
      await tester.enterText(_name, '수정한 이름');
      await tester.pumpAndSettle();
      expect(
        tester.widget<SeedCallout>(result).description,
        contains('테스트 사용자'),
      );
      await tester.tap(_submit);
      await tester.pumpAndSettle();
      expect(
        tester.widget<SeedCallout>(result).description,
        contains('수정한 이름'),
      );
      expect(
        tester.widget<SeedCallout>(result).description,
        contains('일반 배송 (3-5일)'),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Form keeps its draft and scrolls to submit in a shorter window',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(740, 440);
      tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
        bottom: 24,
      );
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _open(tester, '/form');
      await tester.ensureVisible(_name);
      await tester.pumpAndSettle();
      await tester.tap(_name);
      await tester.enterText(_name, '창 크기 변경');
      await tester.pumpAndSettle();

      tester.view.physicalSize = const Size(740, 220);
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(_name).controller.text, '창 크기 변경');
      expect(
        find.ancestor(of: _submit, matching: find.byType(SeedScrollFogMask)),
        findsOneWidget,
      );
      await tester.ensureVisible(_submit);
      await tester.pumpAndSettle();
      expect(_submit.hitTestable(), findsOneWidget);
      expect(tester.getRect(_submit).bottom, lessThanOrEqualTo(196));
      await tester.tap(_submit);
      await tester.pumpAndSettle();
      expect(
        tester.widget<SeedCallout>(find.byType(SeedCallout)).description,
        contains('창 크기 변경'),
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      'Form inputs and submit are reachable in Fold landscape ${brightness.name}',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        tester.view.devicePixelRatio = 2.4375;
        tester.view.physicalSize = const Size(2364, 1080);
        tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
          left: 152,
          top: 127,
          bottom: 59,
        );
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await _open(tester, '/form');

        final scroll = find
            .descendant(
              of: find.byType(SeedScrollFogMask),
              matching: find.byType(Scrollable),
            )
            .first;
        expect(
          tester.state<ScrollableState>(scroll).position.viewportDimension,
          greaterThan(0),
        );
        final toggle = find.byType(SeedSegmentedControl<String>);
        expect(tester.getSize(toggle).width, greaterThan(260));
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Basement'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<SeedSegmentedControl<String>>(toggle).value,
          'basement',
        );

        await tester.ensureVisible(_name);
        await tester.pumpAndSettle();
        expect(_name.hitTestable(), findsOneWidget);
        await tester.tap(_name);
        await tester.enterText(_name, '가로 화면');
        await tester.pumpAndSettle();

        expect(_submit.hitTestable(), findsOneWidget);
        expect(
          tester.getRect(_submit).bottom,
          lessThanOrEqualTo((1080 - 59) / 2.4375),
        );
        await tester.tap(_submit);
        await tester.pumpAndSettle();
        expect(
          tester.widget<SeedCallout>(find.byType(SeedCallout)).description,
          contains('가로 화면'),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
