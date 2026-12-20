import 'dart:async';

import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsValidationResult;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seed_design/seed_design.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';
import 'package:seed_design_example/stackflow_spa/showcase_grid.dart';

import '../support/attachment_showcase.dart';
import '../support/showcase_route.dart';

Future<void> _open(
  WidgetTester tester,
  String route, {
  double width = 390,
}) async {
  tester.view.physicalSize = Size(width, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pump();
  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  navigator.pushNamed(route);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

Future<void> openFormsRoute(
  WidgetTester tester, {
  required String route,
  required double width,
  double textScale = 1,
}) async {
  final size = Size(width, width == 390 ? 844 : 800);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    textScale == 1
        ? const StackflowSpaApp()
        : MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: TextScaler.linear(textScale),
            ),
            child: const StackflowSpaApp(),
          ),
  );
  await tester.pumpAndSettle();
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .pushReplacementNamed(route);
  await tester.pumpAndSettle();
}

Future<void> openForm(WidgetTester tester, {required double width}) =>
    openAttachmentForm(tester, Size(width, width == 800 ? 900 : 844));

Future<void> openAttachmentForm(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .pushReplacementNamed('/form');
  await tester.pumpAndSettle();
}

Finder textInputAt(int index) => find.descendant(
  of: find.byType(SeedTextField).at(index),
  matching: find.byType(EditableText),
);

String submissionSummary(WidgetTester tester) =>
    tester.widget<SeedSnackbar>(find.byType(SeedSnackbar).last).message;

Future<void> selectContact(WidgetTester tester, String label) async {
  FocusManager.instance.primaryFocus?.unfocus();
  tester.testTextInput.hide();
  await tester.pumpAndSettle();
  final selected = find.descendant(
    of: find.byType(SeedRadioGroup<String>),
    matching: find.text(label),
  );
  await tester.ensureVisible(selected);
  await tester.pumpAndSettle();
  expect(selected.hitTestable(), findsOneWidget);
  await tester.tap(selected);
  await tester.pumpAndSettle();
}

Future<void> submitForm(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(SeedButton, '제출'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _openRoute(
  WidgetTester tester, {
  required String route,
  required double width,
  required double scale,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: Size(width, 900),
        textScaler: TextScaler.linear(scale),
      ),
      child: const StackflowSpaApp(),
    ),
  );
  await tester.pumpAndSettle();
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .pushReplacementNamed(route);
  await tester.pumpAndSettle();
}

ScrollPosition _position(WidgetTester tester, Finder list) {
  final scrollable = find
      .descendant(of: list, matching: find.byType(Scrollable))
      .first;
  return tester.state<ScrollableState>(scrollable).position;
}

Future<void> _dragEdge(
  WidgetTester tester, {
  required String id,
  required double edgeX,
}) async {
  final center = tester.getCenter(find.byKey(ValueKey(id)));
  final gesture = await tester.startGesture(center);
  await tester.pump(const Duration(milliseconds: 250));
  await gesture.moveTo(Offset(edgeX, center.dy));
  await tester.pump(const Duration(milliseconds: 160));
  for (var frame = 0; frame < 75; ++frame) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await tester.pumpAndSettle();
}

Future<NavigatorState> _openScreenRoutes(
  WidgetTester tester,
  String path,
  double width,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, width == 390 ? 844 : 800);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  final nav = tester.state<NavigatorState>(find.byType(Navigator));
  nav.pushNamed(path);
  await tester.pumpAndSettle();
  return nav;
}

Future<NavigatorState> open(
  WidgetTester tester,
  String route, {
  Size size = const Size(440, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  navigator.pushNamed(route);
  await tester.pumpAndSettle();
  return navigator;
}

Future<void> _openDirect(
  WidgetTester tester,
  String path, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.binding.platformDispatcher.defaultRouteNameTestValue = path;
  addTearDown(tester.binding.platformDispatcher.clearDefaultRouteNameTestValue);
  await tester.pumpWidget(const StackflowSpaApp());
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  group('Form, Select, Quantity and Attachment display', () {
    testWidgets('budget range announces both adjustable amounts in won', (
      tester,
    ) async {
      await _open(tester, '/form');
      await tester.ensureVisible(find.text('예산 범위'));
      await tester.pumpAndSettle();

      void expectThumb(String label, String value) {
        final thumb = find.semantics.byLabel(label);
        expect(thumb, findsOne);
        expect(
          thumb.evaluate().single,
          isSemantics(
            isSlider: true,
            isEnabled: true,
            value: value,
            hasIncreaseAction: true,
            hasDecreaseAction: true,
          ),
        );
      }

      expectThumb('최소', '200000원');
      expectThumb('최대', '500000원');
      tester.semantics.increase(find.semantics.byLabel('최소'));
      await tester.pumpAndSettle();
      expectThumb('최소', '250000원');
      expectThumb('최대', '500000원');
      await submitForm(tester);
      expect(
        submissionSummary(tester),
        contains('"budget-range":["250000","500000"]'),
      );
    });

    for (final width in [390.0, 800.0]) {
      testWidgets('shipping stays in two columns at ${width.toInt()}px', (
        tester,
      ) async {
        await _open(tester, '/form', width: width);
        final group = tester.widget<SeedSelectBoxGroup>(
          find.byType(SeedSelectBoxGroup),
        );
        expect(group.columns, 2);
        final boxes = find.descendant(
          of: find.byType(SeedSelectBoxGroup),
          matching: find.byType(SeedSelectBox),
        );
        expect(boxes, findsNWidgets(4));
        final first = tester.getTopLeft(boxes.at(0));
        final second = tester.getTopLeft(boxes.at(1));
        expect((first.dy - second.dy).abs(), lessThan(1));
        expect(second.dx, greaterThan(first.dx));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
      'Select paired fields shrink side-by-side within 390px viewport',
      (tester) async {
        await _open(tester, '/select', width: 390);
        final fields = find.byType(SeedSelect<String>);
        expect(
          tester.widget<SeedSelect<String>>(fields.at(3)).placeholder,
          '배송 방법',
        );
        final first = tester.getRect(fields.at(0));
        final second = tester.getRect(fields.at(1));
        final third = tester.getRect(fields.at(2));
        final fourth = tester.getRect(fields.at(3));
        expect(first.width, inInclusiveRange(165, 180));
        expect(second.top, closeTo(first.top, 1));
        expect(second.right, lessThanOrEqualTo(375));
        expect(third.width, inInclusiveRange(160, 180));
        expect(fourth.top, closeTo(third.top, 1));
        expect(fourth.right, lessThanOrEqualTo(375));
        final firstMultiple = tester.getRect(fields.at(10));
        final secondMultiple = tester.getRect(fields.at(11));
        expect(firstMultiple.width, inInclusiveRange(160, 180));
        expect(secondMultiple.top, closeTo(firstMultiple.top, 1));
        expect(secondMultiple.right, lessThanOrEqualTo(375));
        expect(tester.takeException(), isNull);
      },
    );

    for (final width in [390.0, 800.0]) {
      testWidgets(
        'Select prefix examples retain official React explanations $width',
        (tester) async {
          await _open(tester, '/select', width: width);
          for (final label in ['prefix 우선순위', '다중 아이콘', '트랙 높이 제한', '과일 제어']) {
            final trigger = find.byWidgetPredicate(
              (w) => w is SeedSelect<String> && w.semanticsLabel == label,
            );
            expect(
              tester.getSize(trigger).width,
              label == '과일 제어'
                  ? 200.0
                  : width == 390
                  ? closeTo(152, 1)
                  : 220.0,
              reason: label,
            );
          }
          expect(
            find.text(
              '미선택: star · 사과/바나나: 각 item 아이콘이 star를 이김 · 체리(무아이콘): static star로 fallback',
            ),
            findsOneWidget,
          );
          expect(
            find.text('1개 선택: 그 item 아이콘 미러 · 2개 이상: static star로 복귀'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('Quantity groups keep separate actions and live values', (
      tester,
    ) async {
      await _open(tester, '/quantity-picker');
      tester.view.physicalSize = const Size(390, 2200);
      await tester.pumpAndSettle();

      final byLabel = find.semantics.byLabel;
      SemanticsFinder inGroup(String group, String label) =>
          find.semantics.byPredicate(
            (node) => node.label == label && node.parent?.label == group,
          );
      const decrease = '수량 줄이기';
      const increase = '수량 늘리기';
      const removable = '삭제 가능한 수량';
      const allLoading = '전체 로딩 수량';
      const incrementLoading = '증가 로딩 수량';
      const controlled = '제어되는 수량';
      for (final entry in const {
        '최소 수량': 1,
        '중간 수량': 10,
        '최대 수량': 999,
        controlled: 2,
        removable: 1,
        allLoading: 2,
        incrementLoading: 2,
        '비활성 수량': 2,
        '읽기 전용 수량': 2,
        '오류 수량': 2,
      }.entries) {
        final group = entry.key;
        expect(byLabel(group), findsOne);
        expect(
          inGroup(group, '${entry.value}개').evaluate().single,
          isSemantics(isLiveRegion: true),
        );
        for (final action in [
          group == removable ? '상품 삭제' : decrease,
          increase,
        ]) {
          expect(
            inGroup(group, action).evaluate().single,
            isSemantics(isButton: true),
          );
        }
      }
      expect(
        byLabel('비활성 수량').evaluate().single,
        isSemantics(isEnabled: false),
      );
      expect(
        byLabel('오류 수량').evaluate().single,
        isSemantics(validationResult: SemanticsValidationResult.invalid),
      );

      for (final label in ['구매 수량', '제출할 수량']) {
        final field = byLabel(RegExp(label)).evaluate().single;
        expect(label.allMatches(field.label), hasLength(1));
      }

      tester.semantics.tap(inGroup(controlled, increase));
      await tester.pumpAndSettle();
      expect(inGroup(controlled, '7개'), findsOne);
      expect(find.text('현재 수량: 7개'), findsOne);

      tester.semantics.tap(inGroup(removable, '상품 삭제'));
      await tester.pumpAndSettle();
      expect(byLabel(removable), findsNothing);
      await _tapText(tester, '다시 추가');
      expect(inGroup(removable, '상품 삭제'), findsOne);
      expect(inGroup(removable, '1개'), findsOne);

      await tester.tap(find.text('로딩 시작'));
      await tester.pump();
      for (final group in [allLoading, incrementLoading]) {
        expect(
          inGroup(group, increase).evaluate().single,
          isSemantics(isEnabled: false),
        );
        expect(
          inGroup(group, decrease).evaluate().single,
          isSemantics(isEnabled: group == incrementLoading),
        );
      }
      tester.semantics.tap(inGroup(incrementLoading, decrease));
      await tester.pump();
      expect(inGroup(incrementLoading, '1개'), findsOne);
      expect(inGroup(allLoading, '2개'), findsOne);
      await _tapText(tester, '로딩 해제');
      tester.semantics.tap(inGroup(incrementLoading, increase));
      await tester.pumpAndSettle();
      expect(inGroup(incrementLoading, '2개'), findsOne);
    });

    testWidgets('Quantity Form owns FormField state', (tester) async {
      await _open(tester, '/quantity-picker');
      expect(find.byType(Form), findsWidgets);
      expect(find.byType(FormField<int>), findsOneWidget);
      final quantity = tester.state<FormFieldState<int>>(
        find.byType(FormField<int>),
      );
      quantity.didChange(5);
      await tester.pump();
      final submit = find.widgetWithText(SeedButton, '제출');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      expect(find.text('제출한 수량: 5개'), findsOneWidget);
    });

    testWidgets('Select sheet keeps the handle and puts Select in footer', (
      tester,
    ) async {
      await _open(tester, '/select');
      final button = find.widgetWithText(SeedButton, 'BottomSheet 열기');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump(const Duration(milliseconds: 400));
      final sheet = tester.widget<SeedBottomSheet>(
        find.byType(SeedBottomSheet),
      );
      expect(sheet.showHandle, true);
      expect(sheet.title, 'Select in BottomSheet');
      expect(sheet.footer, isNotNull);
      expect(
        find.descendant(
          of: find.byType(SeedBottomSheet),
          matching: find.byType(SeedSelect<String>),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'Attachment display integration opts into invalid and required APIs',
      (tester) async {
        await _open(tester, '/attachment-display-field');
        final display = tester
            .widgetList<SeedAttachmentDisplayField>(
              find.byType(SeedAttachmentDisplayField),
            )
            .toList();
        expect(display.map((field) => field.label).skip(3), [
          'Disabled',
          'Read Only',
          'Field Integration',
          'Video Duration (재생시간 배지)',
        ]);
        expect(find.byIcon(Icons.camera_alt), findsWidgets);
        final integration = display.singleWhere(
          (field) => field.label == 'Field Integration',
        );
        expect(integration.invalid, isTrue);
        expect(integration.showRequiredIndicator, isTrue);
        expect(integration.errorMessage, '사진을 1장 이상 등록해 주세요.');
        final field = tester
            .widgetList<SeedField>(find.byType(SeedField))
            .singleWhere((candidate) => candidate.label == 'Field Integration');
        expect(field.required, isTrue);
        expect(field.invalid, isTrue);
      },
    );
    testWidgets('direct URL keeps Read Only removal disabled', (tester) async {
      await _openDirect(tester, '/attachment-display-field');
      for (final (label, count) in [('Disabled', 2), ('Read Only', 3)]) {
        final field = find.byWidgetPredicate(
          (widget) =>
              widget is SeedAttachmentDisplayField && widget.label == label,
        );
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        final controller = tester
            .widget<SeedAttachmentDisplayField>(field)
            .controller!;
        final buttons = find.descendant(
          of: field,
          matching: find.byType(SeedPressable),
        );
        final trigger = buttons.first;
        expect(tester.widget<SeedPressable>(trigger).enabled, isFalse);
        await tester.tap(trigger);
        await tester.pump();
        expect(controller.items, hasLength(count));
        final remove = find.descendant(
          of: field,
          matching: find.bySemanticsLabel(
            SeedLocalizations.label(
              tester.element(field),
              SeedLabel.deleteFile,
            ),
          ),
        );
        expect(remove, findsNWidgets(count));
        await tester.tap(remove.first);
        await tester.pumpAndSettle();
        expect(controller.items, hasLength(label == 'Disabled' ? 1 : 3));
        expect(tester.takeException(), isNull);
      }
    });

    group('short viewports and reorderable display', () {
      testWidgets('Display reorderable keeps add / reorder / remove at 390px', (
        tester,
      ) async {
        await openFormsRoute(
          tester,
          route: '/attachment-display-field',
          width: 390,
        );
        SeedAttachmentInput reorderable() => tester.widget<SeedAttachmentInput>(
          find.byType(SeedAttachmentInput).at(1),
        );
        expect(reorderable().onReorder, isNotNull);
        for (var i = 0; i < 5; i++) {
          reorderable().onAdd!();
        }
        await tester.pump();
        expect(reorderable().items.length, 5);
        expect(reorderable().items.first.name, isNull);
        expect(reorderable().items.first.progress, isNull);
        expect(
          reorderable().items.first.status,
          SeedAttachmentStatus.uploading,
        );
        final originalFirstId = reorderable().items.first.id;
        reorderable().onReorder!(0, 5);
        await tester.pump();
        expect(reorderable().items.last.id, originalFirstId);
        reorderable().onRemove!(reorderable().items.last);
        await tester.pump();
        expect(reorderable().items.length, 4);
        expect(tester.takeException(), isNull);
      });

      testWidgets('Checkbox controls remain scrollable on a short viewport', (
        tester,
      ) async {
        await openFormsRoute(tester, route: '/checkbox', width: 390);
        tester.view.physicalSize = const Size(390, 260);
        await tester.pumpAndSettle();
        final panelScroll = find
            .ancestor(
              of: find.byType(DropdownButton<String>).first,
              matching: find.byType(SingleChildScrollView),
            )
            .first;
        expect(tester.getSize(panelScroll).height, lessThan(312));
        expect(find.text('disabled'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });

    group('scroll end and fixed submit', () {
      for (final width in [320.0, 390.0, 800.0]) {
        testWidgets(
          '/form ScrollFog preserves scroll end and fixed submit at $width',
          (tester) async {
            await openForm(tester, width: width);
            final mask = find.byType(SeedScrollFogMask);
            final scrollable = find
                .descendant(of: mask, matching: find.byType(Scrollable))
                .first;
            final position = tester.state<ScrollableState>(scrollable).position;
            expect(position.maxScrollExtent, greaterThan(0));

            final submit = find.widgetWithText(SeedButton, '제출');
            final pinnedY = tester.getRect(submit).top;
            position.jumpTo(position.maxScrollExtent);
            await tester.pumpAndSettle();
            expect(position.pixels, closeTo(position.maxScrollExtent, .01));
            expect(tester.getRect(submit).top, closeTo(pinnedY, .01));
            expect(find.text('마케팅 수신 동의 (선택)'), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    });
  });

  group('Form submission summaries and attachment fields', () {
    testWidgets(
      'Mobile Next advances and address Done submits the form',
      (tester) async {
        await openForm(tester, width: 390);
        await tester.tap(textInputAt(0));
        await tester.pumpAndSettle();
        final ime = tester.testTextInput;

        Future<void> edit(
          int index,
          String value,
          String hint,
          TextInputAction action, {
          TextInputType keyboard = TextInputType.text,
        }) async {
          final field = tester.widget<EditableText>(textInputAt(index));
          expect(field.focusNode.hasPrimaryFocus, isTrue);
          expect(ime.isVisible, isTrue);
          expect(ime.setClientArgs!['inputAction'], action.toString());
          expect(field.keyboardType, keyboard);
          expect(field.autofillHints, [hint]);
          ime.enterText(value);
          await tester.pump();
          await ime.receiveAction(action);
          await tester.pumpAndSettle();
        }

        await edit(0, '김하늘', AutofillHints.name, TextInputAction.next);
        expect(find.byType(SeedSnackbar), findsNothing);
        await edit(
          1,
          'foo@bar.baz',
          AutofillHints.email,
          TextInputAction.next,
          keyboard: TextInputType.emailAddress,
        );
        expect(find.byType(SeedSnackbar), findsNothing);
        await edit(
          2,
          '서울시',
          AutofillHints.fullStreetAddress,
          TextInputAction.done,
        );
        expect(ime.isVisible, isFalse);
        final summary = submissionSummary(tester);
        expect(summary, contains('"name":["김하늘"]'));
        expect(summary, contains('"email":["foo@bar.baz"]'));
        expect(summary, contains('"address":["서울시"]'));
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );

    testWidgets(
      'Mobile Next keeps the next input visible after the keyboard resizes the page',
      (tester) async {
        await _openDirect(tester, '/form', size: const Size(402, 778));
        await tester.enterText(textInputAt(0), '가');
        tester.view.physicalSize = const Size(402, 416);
        await tester.pumpAndSettle();

        for (final index in [1, 2]) {
          await tester.testTextInput.receiveAction(TextInputAction.next);
          await tester.pumpAndSettle();
          final input = textInputAt(index);
          expect(
            tester.widget<EditableText>(input).focusNode.hasPrimaryFocus,
            isTrue,
            reason: 'Next should reach field $index',
          );
          expect(input.hitTestable(), findsOneWidget);
          expect(tester.testTextInput.isVisible, isTrue);
          expect(find.byType(SeedSnackbar), findsNothing);
        }
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );

    testWidgets('Desktop Enter submits from each single-line field', (
      tester,
    ) async {
      await openForm(tester, width: 800);
      for (final (index, value) in ['김하늘', 'foo@bar.baz', '서울시'].indexed) {
        final input = textInputAt(index);
        await tester.ensureVisible(input);
        await tester.enterText(input, value);
        await tester.pumpAndSettle();
        final ime = tester.testTextInput;
        expect(
          ime.setClientArgs!['inputAction'],
          TextInputAction.done.toString(),
        );
        await ime.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        final summary = submissionSummary(tester);
        expect(summary, contains('"name":["김하늘"]'));
        if (index >= 1) expect(summary, contains('"email":["foo@bar.baz"]'));
        if (index == 2) expect(summary, contains('"address":["서울시"]'));
      }
    }, variant: TargetPlatformVariant.desktop());

    testWidgets(
      'Hiding the keyboard and blurring keep address edits unsubmitted',
      (tester) async {
        await openForm(tester, width: 390);
        final address = textInputAt(2);
        await tester.enterText(address, '서울시');
        tester.testTextInput.hide();
        await tester.pumpAndSettle();
        expect(find.byType(SeedSnackbar), findsNothing);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        expect(find.byType(SeedSnackbar), findsNothing);
        expect(tester.widget<EditableText>(address).controller.text, '서울시');
        await submitForm(tester);
        final summary = submissionSummary(tester);
        expect(summary, contains('"address":["서울시"]'));
        await tester.ensureVisible(address);
        await tester.enterText(address, '부산시');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        expect(submissionSummary(tester), summary);
        expect(tester.widget<EditableText>(address).controller.text, '부산시');
      },
    );

    for (final size in [const Size(390, 844), const Size(800, 800)]) {
      testWidgets('form phone then sms: both summaries and fresh entry $size', (
        tester,
      ) async {
        await openAttachmentForm(tester, size);
        final group = tester.widget<SeedRadioGroup<String>>(
          find.byType(SeedRadioGroup<String>),
        );
        expect(group.value, 'email');
        expect(
          tester
              .widget<SeedSelectBoxGroup>(find.byType(SeedSelectBoxGroup))
              .value,
          'standard',
        );

        await tester.enterText(textInputAt(0), 'First Ext');
        await tester.enterText(textInputAt(1), 'first.ext@example.test');
        await selectContact(tester, '전화');
        await submitForm(tester);
        final first = submissionSummary(tester);
        expect(first, contains('"contact":["phone"]'));
        expect(first, contains('"name":["First Ext"]'));
        expect(first, contains('"email":["first.ext@example.test"]'));

        await tester.ensureVisible(textInputAt(0));
        await tester.pumpAndSettle();
        await tester.enterText(textInputAt(0), 'Second Ext');
        await tester.enterText(textInputAt(1), 'second.ext@example.test');
        await selectContact(tester, '문자');
        await submitForm(tester);
        final second = submissionSummary(tester);
        expect(second, contains('"contact":["sms"]'));
        expect(second, contains('"name":["Second Ext"]'));
        expect(second, contains('"email":["second.ext@example.test"]'));
        expect(second, isNot(contains('First Ext')));

        final nav = tester.state<NavigatorState>(find.byType(Navigator));
        nav.pushReplacementNamed('/');
        await tester.pumpAndSettle();
        nav.pushNamed('/form');
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<SeedRadioGroup<String>>(
                find.byType(SeedRadioGroup<String>),
              )
              .value,
          'email',
        );
        expect(
          tester
              .widget<SeedSelectBoxGroup>(find.byType(SeedSelectBoxGroup))
              .value,
          'standard',
        );
        expect(
          tester.widget<EditableText>(textInputAt(0)).controller.text,
          isEmpty,
        );
        expect(
          tester.widget<EditableText>(textInputAt(1)).controller.text,
          isEmpty,
        );
      });

      testWidgets(
        'form invalid draft blur then corrected email in the summary $size',
        (tester) async {
          await openAttachmentForm(tester, size);
          await tester.enterText(textInputAt(0), '테스트 사용자');
          await tester.enterText(textInputAt(1), 'not-an-email');
          tester.testTextInput.hide();
          await tester.pump();
          expect(
            tester.widget<EditableText>(textInputAt(1)).controller.text,
            'not-an-email',
          );
          await tester.enterText(textInputAt(1), 'qa@example.test');
          expect(
            tester.widget<EditableText>(textInputAt(1)).controller.text,
            'qa@example.test',
          );
          await submitForm(tester);
          final summary = submissionSummary(tester);
          expect(summary, contains('"name":["테스트 사용자"]'));
          expect(summary, contains('"email":["qa@example.test"]'));
        },
      );
    }

    testWidgets('attachment failed entry retry resets only its upload state', (
      tester,
    ) async {
      final controller = SeedAttachmentController(
        maxCount: 5,
        items: [
          const SeedAttachmentItem(
            id: 'first',
            name: 'image_1.png',
            type: SeedAttachmentType.image,
            status: SeedAttachmentStatus.error,
          ),
          const SeedAttachmentItem(
            id: 'second',
            name: 'image_2.png',
            type: SeedAttachmentType.image,
            status: SeedAttachmentStatus.success,
          ),
          const SeedAttachmentItem(
            id: 'third',
            name: 'image_3.png',
            type: SeedAttachmentType.image,
            status: SeedAttachmentStatus.success,
          ),
        ],
      );
      addTearDown(controller.dispose);
      var retries = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SeedAttachmentField(
              controller: controller,
              maxCount: 5,
              label: 'AttachmentInput (image/*)',
              onRetry: (item, target) {
                retries++;
                target.updateStatus(
                  item.id,
                  SeedAttachmentStatus.uploading,
                  progress: 0,
                );
              },
            ),
          ),
        ),
      );
      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(retries, 1);
      expect(find.text('Retry'), findsNothing);
      expect(controller.items.map((item) => item.id), [
        'first',
        'second',
        'third',
      ]);
      expect(controller.items.first.status, SeedAttachmentStatus.uploading);
      expect(
        controller.items
            .skip(1)
            .every((item) => item.status == SeedAttachmentStatus.success),
        isTrue,
      );
    });
    group('drag reorder on real routes', () {
      for (final (route, label) in [
        ('/attachment-field', 'AttachmentInputReorderable (all files)'),
        ('/attachment-field', 'AttachmentDropzoneReorderable (all files)'),
        ('/attachment-display-field', 'AttachmentDisplayReorderable'),
      ]) {
        testWidgets(
          '$label keeps order and focus across keyboard cancel/drop',
          (tester) async {
            await _open(tester, route);
            final fieldFinder = find.byWidgetPredicate(
              (widget) =>
                  widget is SeedAttachmentDisplayField && widget.label == label,
            );
            final field = tester.widget<SeedAttachmentDisplayField>(
              fieldFinder,
            );
            final controller = field.controller!;
            controller.addEntries([
              for (var i = 0; i < 3; i++)
                SeedAttachmentItem(
                  id: 'keyboard-$i',
                  name: 'keyboard-$i.pdf',
                  type: SeedAttachmentType.file,
                ),
            ]);
            await tester.pumpAndSettle();
            final item = find.byKey(const ValueKey('keyboard-0'));
            await tester.ensureVisible(item);
            await tester.pumpAndSettle();
            final node = keyboardReorderNode(tester, item);
            await tabUntilFocused(tester, node);
            final filename = find.bySemanticsLabel('keyboard-0.pdf');
            final semantics = tester.ensureSemantics();
            await tester.pump();
            expect(filename, findsOneWidget);
            final start = SeedLocalizations.label(
              tester.element(item),
              SeedLabel.reorderStartHint,
            );
            String moving(int position) => SeedLocalizations.label(
              tester.element(item),
              SeedLabel.reorderMovingHint,
            ).replaceAll('{position}', '$position');
            expect(reorderHint(tester, item).hint, start);
            expect(
              semanticsText(reorderHint(tester, item)),
              contains('keyboard-0.pdf'),
            );
            await tester.sendKeyEvent(LogicalKeyboardKey.space);
            await tester.pumpAndSettle();
            expect(reorderHint(tester, item).hint, moving(1));
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
            await tester.pumpAndSettle();
            expect(find.text('2 / 3'), findsOneWidget);
            expect(reorderHint(tester, item).hint, moving(2));
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await tester.pumpAndSettle();
            expect(controller.items.first.id, 'keyboard-0');
            expect(find.text('2 / 3'), findsNothing);
            expect(node.hasPrimaryFocus, isTrue);
            expect(reorderHint(tester, item).hint, start);

            await tester.sendKeyEvent(LogicalKeyboardKey.space);
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
            await tester.sendKeyEvent(LogicalKeyboardKey.space);
            await tester.pumpAndSettle();
            expect(controller.items.map((item) => item.id), [
              'keyboard-1',
              'keyboard-0',
              'keyboard-2',
            ]);
            expect(node.hasPrimaryFocus, isTrue);
            expect(reorderHint(tester, item).hint, start);
            semantics.dispose();
            expect(tester.takeException(), isNull);
          },
        );

        testWidgets(
          '$label skips disabled and readOnly items for keyboard reorder',
          (tester) async {
            await _open(tester, route);
            final fieldFinder = find.byWidgetPredicate(
              (widget) =>
                  widget is SeedAttachmentDisplayField && widget.label == label,
            );
            final controller = tester
                .widget<SeedAttachmentDisplayField>(fieldFinder)
                .controller!;
            final before = controller.items.map((item) => item.id).toList();
            controller.addEntries([
              const SeedAttachmentItem(
                id: 'b1-movable',
                name: 'b1-movable.pdf',
                type: SeedAttachmentType.file,
                status: SeedAttachmentStatus.error,
              ),
              const SeedAttachmentItem(
                id: 'b1-disabled',
                name: 'b1-disabled.pdf',
                type: SeedAttachmentType.file,
                enabled: false,
              ),
              const SeedAttachmentItem(
                id: 'b1-readonly',
                name: 'b1-readonly.pdf',
                type: SeedAttachmentType.file,
                readOnly: true,
              ),
              const SeedAttachmentItem(
                id: 'b1-tail',
                name: 'b1-tail.pdf',
                type: SeedAttachmentType.file,
              ),
            ]);
            await tester.pumpAndSettle();
            List<String> ids() =>
                controller.items.map((item) => item.id).toList();
            final added = [
              'b1-movable',
              'b1-disabled',
              'b1-readonly',
              'b1-tail',
            ];
            expect(ids(), [...before, ...added]);
            Finder item(String id) => find.descendant(
              of: fieldFinder,
              matching: find.byKey(ValueKey(id)),
            );
            await tester.ensureVisible(item('b1-movable'));
            await tester.pumpAndSettle();
            final startHint = SeedLocalizations.label(
              tester.element(fieldFinder),
              SeedLabel.reorderStartHint,
            );
            for (final id in ['b1-disabled', 'b1-readonly']) {
              expect(item(id), findsOneWidget);
              expect(keyboardReorderHandle(item(id)), findsNothing);
              expect(
                find.descendant(
                  of: item(id),
                  matching: find.byWidgetPredicate(
                    (widget) =>
                        widget is Semantics &&
                        widget.properties.hint == startHint,
                  ),
                ),
                findsNothing,
              );
            }

            final movable = keyboardReorderNode(tester, item('b1-movable'));
            // The lazy list builds the tail only once it scrolls into view.
            bool tailFocused() =>
                item('b1-tail').evaluate().isNotEmpty &&
                keyboardReorderNode(tester, item('b1-tail')).hasPrimaryFocus;
            await tabUntilFocused(tester, movable);
            // Real Tab presses from the movable item reach the tail without
            // stopping inside the locked items.
            for (var i = 0; i < 10 && !tailFocused(); i++) {
              await tester.sendKeyEvent(LogicalKeyboardKey.tab);
              await tester.pumpAndSettle();
              final focused = FocusManager.instance.primaryFocus!.context!;
              for (final id in ['b1-disabled', 'b1-readonly']) {
                var inside = false;
                focused.visitAncestorElements((element) {
                  if (element.widget.key == ValueKey(id)) inside = true;
                  return !inside;
                });
                expect(inside, isFalse, reason: 'Tab skips $id');
              }
            }
            expect(tailFocused(), isTrue);
            expect(ids(), [...before, ...added]);

            // The movable neighbour still reorders past the locked items.
            await tester.sendKeyEvent(LogicalKeyboardKey.space);
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
            await tester.sendKeyEvent(LogicalKeyboardKey.space);
            await tester.pumpAndSettle();
            expect(ids(), [
              ...before,
              'b1-movable',
              'b1-disabled',
              'b1-tail',
              'b1-readonly',
            ]);

            // Retry and removal still work on the movable item.
            final strip = find.descendant(
              of: fieldFinder,
              matching: find.byType(CustomScrollView),
            );
            final position = _position(tester, strip);
            while (item('b1-movable').evaluate().isEmpty &&
                position.pixels > position.minScrollExtent) {
              // Bring the off-screen tile into the cache before requesting reveal.
              final before = position.pixels;
              await tester.sendEventToBinding(
                PointerScrollEvent(
                  position: tester.getCenter(strip),
                  scrollDelta: Offset(-position.viewportDimension / 2, 0),
                ),
              );
              await tester.pumpAndSettle();
              expect(position.pixels, lessThan(before));
            }
            await tester.ensureVisible(item('b1-movable'));
            await tester.pumpAndSettle();
            final retry = find.descendant(
              of: item('b1-movable'),
              matching: find.bySemanticsLabel(
                SeedLocalizations.label(
                  tester.element(item('b1-movable')),
                  SeedLabel.retryUpload,
                ),
              ),
            );
            final semantics = tester.ensureSemantics();
            await tester.pump();
            await tester.tap(retry);
            await tester.pump();
            if (route == '/attachment-display-field') {
              expect(
                controller.items
                    .firstWhere((entry) => entry.id == 'b1-movable')
                    .status,
                SeedAttachmentStatus.error,
              );
              await tester.pump(const Duration(milliseconds: 280));
              expect(
                controller.items
                    .firstWhere((entry) => entry.id == 'b1-movable')
                    .progress,
                .2,
              );
            }
            expect(
              controller.items
                  .firstWhere((entry) => entry.id == 'b1-movable')
                  .status,
              SeedAttachmentStatus.uploading,
            );
            // Let the simulated upload finish.
            await tester.pump(const Duration(seconds: 2));
            await tester.pumpAndSettle();
            final remove = find.descendant(
              of: item('b1-movable'),
              matching: find.bySemanticsLabel(
                SeedLocalizations.label(
                  tester.element(item('b1-movable')),
                  SeedLabel.deleteFile,
                ),
              ),
            );
            await tester.tap(remove.first);
            await tester.pumpAndSettle();
            expect(ids(), [...before, 'b1-disabled', 'b1-tail', 'b1-readonly']);
            // Locked items keep no remove action.
            for (final id in ['b1-disabled', 'b1-readonly']) {
              expect(
                find.descendant(
                  of: item(id),
                  matching: find.bySemanticsLabel(
                    SeedLocalizations.label(
                      tester.element(item(id)),
                      SeedLabel.deleteFile,
                    ),
                  ),
                ),
                findsNothing,
              );
            }
            semantics.dispose();
            expect(tester.takeException(), isNull);
          },
        );
      }

      for (final width in [320.0, 390.0, 800.0]) {
        testWidgets(
          'real /attachment-field file list drag pans, reorders, keeps bleed at $width',
          (tester) async {
            await _openRoute(
              tester,
              route: '/attachment-field',
              width: width,
              scale: width == 320 ? 2 : 1,
            );
            final fieldFinder = find.byType(SeedAttachmentField).at(5);
            final field = tester.widget<SeedAttachmentField>(fieldFinder);
            final controller = field.controller!;
            controller.addEntries([
              for (var index = 0; index < 5; index++)
                SeedAttachmentItem(
                  id: 'route-file-$index',
                  type: SeedAttachmentType.file,
                  name:
                      'Long filename that must preserve the document extension $index.pdf',
                  sizeText: '9.8 MB',
                ),
            ]);
            await tester.pumpAndSettle();
            await tester.ensureVisible(fieldFinder);
            await tester.pumpAndSettle();

            final input = find
                .ancestor(
                  of: find.byKey(const ValueKey('route-file-0')),
                  matching: find.byType(SeedAttachmentInput),
                )
                .first;
            final list = find.descendant(
              of: input,
              matching: find.byType(CustomScrollView),
            );
            final rect = tester.getRect(list);
            expect(rect.left, closeTo(0, .01));
            expect(rect.right, closeTo(width, .01));

            final scroll = _position(tester, list);
            expect(scroll.maxScrollExtent, greaterThan(0));
            await _dragEdge(tester, id: 'route-file-0', edgeX: width - 8);
            expect(scroll.pixels, greaterThan(0));
            expect(controller.items.first.id, isNot('route-file-0'));
            expect(controller.items.map((item) => item.id).toSet().length, 5);
            expect(tester.takeException(), isNull);
          },
        );
      }

      for (final width in [320.0, 390.0]) {
        testWidgets(
          'real /attachment-display-field image list pointer drag reorders at $width',
          (tester) async {
            await _openRoute(
              tester,
              route: '/attachment-display-field',
              width: width,
              scale: 1,
            );
            final fieldFinder = find.byType(SeedAttachmentDisplayField).at(1);
            final field = tester.widget<SeedAttachmentDisplayField>(
              fieldFinder,
            );
            final controller = field.controller!;
            controller.addEntries([
              for (var index = 0; index < 5; index++)
                SeedAttachmentItem(
                  id: 'route-display-$index',
                  type: SeedAttachmentType.image,
                ),
            ]);
            await tester.pumpAndSettle();
            await tester.ensureVisible(fieldFinder);
            await tester.pumpAndSettle();

            final list = find.descendant(
              of: find
                  .ancestor(
                    of: find.byKey(const ValueKey('route-display-0')),
                    matching: find.byType(SeedAttachmentInput),
                  )
                  .first,
              matching: find.byType(CustomScrollView),
            );
            final scroll = _position(tester, list);
            expect(scroll.maxScrollExtent, greaterThan(0));
            expect(tester.getRect(list).right, closeTo(width, .01));
            await _dragEdge(tester, id: 'route-display-0', edgeX: width - 8);
            expect(scroll.pixels, greaterThan(0));
            expect(controller.items.first.id, isNot('route-display-0'));
            expect(controller.items.map((item) => item.id).toSet().length, 5);
            expect(tester.takeException(), isNull);
          },
        );
      }
    });
  });

  group('E2E textarea autoresize', () {
    testWidgets(
      'reverse traversal reveals the post button after a long draft',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1080, 800);
        tester.platformDispatcher.defaultRouteNameTestValue =
            '/e2e/textarea-autoresize-scroll';
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        final post = find.widgetWithText(SeedButton, '게시');
        final field = tester.widget<EditableText>(find.byType(EditableText));
        final draft = field.controller.text;
        for (final reverse in [false, true, false]) {
          if (reverse) {
            await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          }
          for (var i = 0; i < 4; i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            if (i.isEven) {
              expect(field.focusNode.hasPrimaryFocus, isTrue);
            } else {
              expect(
                FocusManager.instance.primaryFocus?.context
                    ?.findAncestorWidgetOfExactType<SeedButton>(),
                same(tester.widget(post)),
              );
              expect(post.hitTestable(), findsOneWidget);
            }
          }
          if (reverse) {
            await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          }
        }
        expect(field.controller.text, draft);
      },
    );

    for (final width in [390.0, 800.0]) {
      testWidgets(
        'E2E textarea autoresize scroll renders official React 40 lines $width',
        (tester) async {
          await _openScreenRoutes(
            tester,
            '/e2e/textarea-autoresize-scroll',
            width,
          );
          expect(find.text('E2E Textarea Autoresize Scroll'), findsOneWidget);
          expect(find.text('구현되지 않은 예제입니다.'), findsNothing);
          final field = tester.widget<SeedTextField>(
            find.byType(SeedTextField),
          );
          expect(field.autoResize, isTrue);
          expect(field.maxLines, isNull);
          expect(field.label, '본문');
          final input = tester.widget<EditableText>(find.byType(EditableText));
          expect(input.controller.text.split('\n'), hasLength(40));
          expect(input.controller.text, startsWith('1번째 줄'));
          expect(input.controller.text, endsWith('40번째 줄'));
          final post = find.widgetWithText(SeedButton, '게시');
          await tester.ensureVisible(post);
          await tester.pumpAndSettle();
          expect(post.hitTestable(), findsOneWidget);
          expect(find.widgetWithText(SeedButton, '게시'), findsOneWidget);
          final editor = find.byType(EditableText);
          final originalHeight = tester.getSize(editor).height;
          final expanded = '${input.controller.text}\n41번째 줄';
          await tester.enterText(editor, '짧은 글');
          await tester.pumpAndSettle();
          expect(editor.hitTestable(), findsOneWidget);
          expect(
            find.widgetWithText(SeedButton, '게시').hitTestable(),
            findsOneWidget,
          );
          await tester.tap(editor);
          await tester.pump();
          expect(input.focusNode.hasFocus, isTrue);
          tester.testTextInput.enterText(expanded);
          await tester.pumpAndSettle();
          expect(tester.widget<EditableText>(editor).controller.text, expanded);
          expect(tester.getSize(editor).height, greaterThan(originalHeight));
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('WheelPicker and Checkbox', () {
    for (final width in [390.0, 800.0]) {
      for (final dismiss in ['done', 'close', 'escape', 'scrim']) {
        testWidgets(
          'WheelPicker deep-link root retains date after $dismiss at $width',
          (tester) async {
            tester.view.physicalSize = Size(width, width == 390 ? 844 : 800);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            await tester.pumpWidget(const StackflowSpaApp());
            await tester.pumpAndSettle();
            final done = Completer<void>();
            tester.binding.defaultBinaryMessenger.handlePlatformMessage(
              SystemChannels.navigation.name,
              SystemChannels.navigation.codec.encodeMethodCall(
                const MethodCall('pushRouteInformation', {
                  'location': '/wheel-picker',
                  'state': null,
                }),
              ),
              (_) => done.complete(),
            );
            await tester.pump();
            await done.future;
            await tester.pumpAndSettle();
            expect(find.byType(SeedBottomSheet), findsOneWidget);
            expect(find.byType(SeedTopNavigation), findsNothing);
            final originalSheetRoute = ModalRoute.of(
              tester.element(find.byType(SeedWheelPicker)),
            );
            await tester.tap(find.text('다음 날로 변경'));
            await tester.pumpAndSettle();
            expect(find.text('2026년 8월 21일'), findsOneWidget);
            switch (dismiss) {
              case 'done':
                await tester.tap(find.text('완료'));
              case 'close':
                await tester.tap(find.byIcon(Icons.close_rounded).last);
              case 'escape':
                await tester.sendKeyEvent(LogicalKeyboardKey.escape);
              case 'scrim':
                await tester.tapAt(const Offset(8, 80));
            }
            await tester.pumpAndSettle();
            expect(find.byType(SeedBottomSheet), findsOneWidget);
            expect(find.text('2026년 8월 21일'), findsOneWidget);
            expect(
              ModalRoute.of(tester.element(find.byType(SeedWheelPicker))),
              same(originalSheetRoute),
              reason:
                  'React root pop() is a no-op: keep the existing sheet '
                  'route, not a dismissed/reopened replacement',
            );
          },
        );
      }
    }

    testWidgets(
      'Grid preference follows navigation and All retains the brand checkbox',
      (tester) async {
        await _open(tester, '/checkbox', width: 800);
        final boxes = find.byType(SeedCheckbox);
        await tester.tap(boxes);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('tone')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('All').last);
        await tester.pumpAndSettle();
        expect(tester.getSemantics(boxes.first), isSemantics(isChecked: false));
        expect(tester.getSemantics(boxes.last), isSemantics(isChecked: true));
        await tester.tap(find.byType(SeedSwitch));
        await tester.pumpAndSettle();
        final grid = find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is ShowcaseGridPainter,
        );
        expect(grid, findsOneWidget);
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.pop();
        await tester.pumpAndSettle();
        navigator.pushNamed('/radio-group');
        await tester.pumpAndSettle();
        expect(grid, findsOneWidget);
        expect(
          tester.widget<SeedSwitch>(find.byType(SeedSwitch)).checked,
          isTrue,
        );
        final radios = find.byType(SeedRadio<String>);
        expect(
          tester.getRect(radios.at(1)).top -
              tester.getRect(radios.first).bottom,
          4,
        );
      },
    );

    testWidgets('React ALL choices enumerate checkbox size variants', (
      tester,
    ) async {
      await tester.pumpWidget(const StackflowSpaApp());
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .pushNamed('/checkbox');
      await tester.pumpAndSettle();

      await tester.tap(find.byType(DropdownButton<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('All').last);
      await tester.pumpAndSettle();

      expect(find.text('그리드 표시'), findsOneWidget);
      expect(find.text('ALL'), findsNothing);
      expect(
        tester
            .widgetList<SeedCheckbox>(find.byType(SeedCheckbox))
            .map((box) => box.size),
        [SeedCheckboxSize.large, SeedCheckboxSize.medium],
      );
    });

    for (final width in [390.0, 800.0]) {
      testWidgets(
        'WheelPicker sheet has no host AppBar at $width and advances day',
        (tester) async {
          final height = width == 390 ? 844.0 : 800.0;
          tester.view.physicalSize = Size(width, height);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(const StackflowSpaApp());
          tester
              .state<NavigatorState>(find.byType(Navigator))
              .pushNamed('/wheel-picker');
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          await tester.pumpAndSettle();

          // The sheet overlays Home. Its transparent host adds no second bar.
          final bar = find.byType(SeedTopNavigation);
          expect(bar, findsOneWidget);
          expect(tester.widget<SeedTopNavigation>(bar).titleText, 'Home');
          expect(ModalRoute.of(tester.element(bar))!.settings.name, '/');
          expect(find.byType(SeedBottomSheet), findsOneWidget);
          expect(find.text('2026년 8월 20일'), findsOneWidget);
          expect(
            tester.getSemantics(find.text('2026년 8월 20일')),
            isSemantics(isLiveRegion: true),
          );

          // Official React <Text> defaults to t5Regular (16px/22px). The
          // summary's 22px line box determines the sheet's intrinsic height.
          final summary = tester.widget<Text>(find.text('2026년 8월 20일').first);
          expect(summary.style?.fontSize, 16);
          expect(summary.style?.height, closeTo(22 / 16, 0.001));

          // React WheelPicker CSS uses max-content column widths, not three
          // equally expanded thirds. CDP 390: year=118.73, month=83.09,
          // day=86.97, centered as a group in the 360px root.
          final datePicker = tester.widget<SeedWheelPicker>(
            find.byType(SeedWheelPicker),
          );
          final columnWidths = [
            for (final column in datePicker.columns) column.width,
          ];
          expect(columnWidths, everyElement(isNotNull));
          expect(columnWidths[0], closeTo(119, 10));
          expect(columnWidths[1], closeTo(83, 10));
          expect(columnWidths[2], closeTo(87, 10));

          // The official medium WheelPicker uses t10Medium (26px, w500) for
          // all three wheels, not the default 14px example body text.
          for (final label in ['2026년', '8월', '20일']) {
            final item = tester.widget<Text>(find.text(label).first);
            expect(item.style?.fontSize, 26, reason: '$label font size');
            expect(
              item.style?.fontWeight,
              FontWeight.w500,
              reason: '$label font weight',
            );
          }

          // The sheet component already applies its own footer x16 inset.
          final nextButton = find.widgetWithText(SeedButton, '다음 날로 변경');
          expect(
            tester.getTopLeft(nextButton).dx,
            closeTo(width == 390 ? 16 : 176, 1),
          );
          // React sheet begins y376 (390x844) / y332 (800x800), with its
          // 220px wheel 70px below the sheet's top edge.
          expect(
            tester.getTopLeft(find.byType(SeedWheelPicker)).dy,
            closeTo(width == 390 ? 446 : 402, 1),
          );
          await tester.tap(find.text('다음 날로 변경'));
          await tester.pumpAndSettle();
          expect(find.text('2026년 8월 21일'), findsOneWidget);

          await tester.tap(find.text('완료'));
          await tester.pumpAndSettle();
          expect(find.text('Home'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });

  group('Form, Select, TimePicker and attachment', () {
    for (final width in [390.0, 800.0]) {
      for (final route in ['/time-picker', '/wheel-picker']) {
        testWidgets(
          'Root $route initial Tab focuses first wheel column $width',
          (tester) async {
            tester.view.physicalSize = Size(width, width == 390 ? 844 : 800);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            await tester.pumpWidget(const StackflowSpaApp());
            await tester.pumpAndSettle();
            final done = Completer<void>();
            tester.binding.defaultBinaryMessenger.handlePlatformMessage(
              SystemChannels.navigation.name,
              SystemChannels.navigation.codec.encodeMethodCall(
                MethodCall('pushRouteInformation', {
                  'location': route,
                  'state': null,
                }),
              ),
              (_) => done.complete(),
            );
            await tester.pump();
            await done.future;
            await tester.pumpAndSettle();
            expect(find.byType(SeedWheelPicker), findsOneWidget);

            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            expect(
              FocusManager.instance.primaryFocus?.context
                  ?.findAncestorWidgetOfExactType<SeedWheelPicker>(),
              isNotNull,
              reason: 'React first Tab targets picker rather than header close/Home',
            );
            await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
            await tester.pumpAndSettle();
            final reverseFocus = FocusManager.instance.primaryFocus?.context;
            if (route == '/time-picker') {
              expect(
                reverseFocus
                    ?.findAncestorWidgetOfExactType<
                      SeedTopNavigationIconButton
                    >(),
                isNotNull,
                reason: 'React first column reverse Tab returns to Home',
              );
            } else {
              var reverseClose = false;
              reverseFocus?.visitAncestorElements((element) {
                if (element.widget.runtimeType.toString() ==
                    '_SeedBottomSheetCloseButton') {
                  reverseClose = true;
                  return false;
                }
                return true;
              });
              expect(
                reverseClose,
                isTrue,
                reason: 'React first year column reverse Tab returns to Close',
              );
            }
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            expect(
              FocusManager.instance.primaryFocus?.context
                  ?.findAncestorWidgetOfExactType<SeedWheelPicker>(),
              isNotNull,
            );
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pumpAndSettle();
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
            await tester.pumpAndSettle();
            expect(
              find.text(
                route == '/time-picker' ? '선택한 시간: 13:00' : '2026년 8월 19일',
              ),
              findsOneWidget,
            );
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
            await tester.pumpAndSettle();
            expect(
              find.text(
                route == '/time-picker' ? '선택한 시간: 13:10' : '2026년 8월 20일',
              ),
              findsOneWidget,
            );

            for (var i = 0; i < (route == '/time-picker' ? 1 : 3); i++) {
              await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            }
            await tester.pumpAndSettle();
            final focusedContext = FocusManager.instance.primaryFocus?.context;
            if (route == '/time-picker') {
              expect(
                focusedContext
                    ?.findAncestorWidgetOfExactType<
                      SeedTopNavigationIconButton
                    >(),
                isNotNull,
                reason:
                    'Header Home must remain reachable after picker columns',
              );
            } else {
              var closeButtonFocused = false;
              focusedContext?.visitAncestorElements((element) {
                if (element.widget.runtimeType.toString() ==
                    '_SeedBottomSheetCloseButton') {
                  closeButtonFocused = true;
                  return false;
                }
                return true;
              });
              expect(
                closeButtonFocused,
                isTrue,
                reason:
                    'Sheet Close must remain reachable after picker actions',
              );
            }
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets(
      'Multiple Selects share controlled values and keep independent formatting',
      (tester) async {
        await open(tester, '/select');
        Finder control(String label) => find.byWidgetPredicate(
          (widget) =>
              widget is SeedSelect<String> && widget.semanticsLabel == label,
        );
        final first = control('과일 다중');
        final second = control('과일 다중 포맷');
        await tester.ensureVisible(first);
        await tester.pumpAndSettle();
        await tester.tap(first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('체리').last);
        await tester.pumpAndSettle();
        for (final trigger in [first, second]) {
          expect(tester.widget<SeedSelect<String>>(trigger).value, [
            'apple',
            'banana',
            'cherry',
          ]);
        }
        expect(
          find.descendant(of: second, matching: find.text('3개 선택됨')),
          findsOneWidget,
        );
      },
    );

    testWidgets('required Select blocks empty submit then accepts a fruit', (
      tester,
    ) async {
      await open(tester, '/select');
      final submit = find.widgetWithText(SeedButton, '제출');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.textContaining('제출됨:'), findsNothing);
      expect(find.text('과일을 선택해주세요.'), findsOneWidget);
      final select = find.descendant(
        of: find.byType(FormField<String>),
        matching: find.byType(SeedSelect<String>),
      );
      expect(
        tester
            .widget<SeedField>(
              find.ancestor(of: select, matching: find.byType(SeedField)),
            )
            .focusNode!
            .hasFocus,
        isTrue,
      );
      await tester.ensureVisible(select);
      await tester.tap(select);
      await tester.pumpAndSettle();
      await tester.tap(find.text('바나나').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('제출됨: banana'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Form submits empty text values and default controls without blocking',
      (tester) async {
        await open(tester, '/form');
        await tester.tap(find.widgetWithText(SeedButton, '제출'));
        await tester.pumpAndSettle();
        expect(
          submissionSummary(tester),
          '{"name":[""],"email":[""],"address":[""],"shipping":["standard"],"attachments":[{}],"like-level":["5"],"budget-range":["200000","500000"],"contact":["email"]}',
        );
        expect(find.byType(SeedCallout), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'deleting the featured attachment promotes the current first entry',
      (tester) async {
        await open(tester, '/attachment-display-field');
        final field = find.byWidgetPredicate(
          (w) =>
              w is SeedAttachmentDisplayField &&
              w.label == 'Customizing Items (대표사진 배지)',
        );
        await tester.ensureVisible(field);
        await tester.tap(
          find
              .descendant(of: field, matching: find.bySemanticsLabel('파일 제거'))
              .first,
        );
        await tester.pumpAndSettle();
        final input = tester.widget<SeedAttachmentInput>(
          find.descendant(
            of: field,
            matching: find.byType(SeedAttachmentInput),
          ),
        );
        expect(input.items.length, 1);
        expect(input.items.single.isRepresentative, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets('the video duration demo shows duration badges', (
      tester,
    ) async {
      await open(tester, '/attachment-display-field');
      final field = find.byWidgetPredicate(
        (w) =>
            w is SeedAttachmentDisplayField &&
            w.label == 'Video Duration (재생시간 배지)',
      );
      await tester.ensureVisible(field);
      final input = tester.widget<SeedAttachmentInput>(
        find.descendant(of: field, matching: find.byType(SeedAttachmentInput)),
      );
      expect(input.items.map((item) => item.duration), [
        null,
        const Duration(seconds: 125),
        const Duration(seconds: 3725),
      ]);
      expect(
        find.descendant(of: field, matching: find.text('2:05')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: field, matching: find.text('1:02:05')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Form layout and result', () {
    testWidgets(
      'Form keeps email and address side by side and reports selected options',
      (tester) async {
        await pushShowcaseRoute(tester, '/form', width: 390);
        expect(find.text('Form Components'), findsOneWidget);
        expect(find.byIcon(Icons.home_outlined), findsNothing);
        final name = find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is SeedTextField && w.label == '이름',
          ),
          matching: find.byType(SeedTextInput),
        );
        expect(tester.getSize(name).height, 56);
        final email = find.byWidgetPredicate(
          (w) => w is SeedTextField && w.label == '이메일',
        );
        final address = find.byWidgetPredicate(
          (w) => w is SeedTextField && w.label == '주소',
        );
        expect(tester.getTopLeft(email).dy, tester.getTopLeft(address).dy);
        expect(
          tester.getTopLeft(email).dx,
          lessThan(tester.getTopLeft(address).dx),
        );
        await tester.tap(find.widgetWithText(SeedButton, '제출'));
        await tester.pumpAndSettle();
        final summary = submissionSummary(tester);
        expect(summary, contains('"attachments":[{}]'));
        for (final label in ['category', 'extra', 'fruit', 'agreement']) {
          expect(summary, isNot(contains('"$label":')));
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  });

  group('category sheet over Form', () {
    testWidgets('the category sheet keeps its Form visible behind it', (
      tester,
    ) async {
      await _openDirect(tester, '/form');
      await tester.tap(find.text('카테고리를 선택해주세요'));
      await tester.pumpAndSettle();
      expect(find.byType(SeedBottomSheet), findsOneWidget);
      expect(find.text('Form Components'), findsOneWidget);
    });
  });

  group('category route result', () {
    testWidgets(
      'Form category uses Stackflow route and returns selected value',
      (tester) async {
        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();

        tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/form');
        await tester.pumpAndSettle();

        final select = find.byType(SeedFieldButton);
        await tester.ensureVisible(select);
        await tester.tap(select);
        await tester.pumpAndSettle();

        expect(find.text('전자기기'), findsOneWidget);
        await tester.tap(find.text('전자기기'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('완료'));
        await tester.pumpAndSettle();

        expect(find.text('전자기기'), findsOneWidget);
        expect(find.text('카테고리 선택'), findsWidgets);
        await submitForm(tester);
        expect(
          submissionSummary(tester),
          contains('"category":["electronics"]'),
        );
      },
    );
  });

  testWidgets('segmented number previews advance and toggle registry formats', (
    tester,
  ) async {
    await open(tester, '/segmented-text-input', size: const Size(440, 960));
    final fields = find.byType(SeedSegmentedTextInput);
    List<SeedSegmentedTextInputSegment> segments(int index) => tester
        .widget<SeedSegmentedTextInput>(fields.at(index))
        .children
        .whereType<SeedSegmentedTextInputSegment>()
        .toList();
    expect(segments(0).map((part) => part.length), [4, 4, 4, 4]);
    expect(segments(0).map((part) => part.masked), [false, true, true, false]);
    final editors = find.byType(EditableText);
    await tester.enterText(editors.first, '1234');
    await tester.pumpAndSettle();
    expect(
      tester.widget<EditableText>(editors.at(1)).focusNode.hasFocus,
      isTrue,
    );
    await _tapText(tester, '공식 카드 조합 보기');
    expect(segments(0).map((part) => part.masked), [false, false, true, true]);
    expect(segments(1).map((part) => part.masked), [false, false, false, true]);
    expect(find.byType(SeedSegmentedTextInputSuffix), findsOneWidget);
    expect(segments(2).map((part) => part.length), [6, 1]);
    expect(
      (segments(2).last.staticSuffix as SeedSegmentedTextInputDots).count,
      6,
    );
    await _tapText(tester, '6자리');
    expect(find.byType(EditableText), findsNWidgets(9));
    await _tapText(tester, '13자리');
    expect(segments(2).last.length, 7);
    expect(segments(2).last.masked, isTrue);
  });

  group('Two-week date picker', () {
    testWidgets('two-week calendar crosses the year and retains selection', (
      tester,
    ) async {
      await open(tester, '/date-picker-two-weeks', size: const Size(440, 960));
      expect(find.text('2026년 12월'), findsOneWidget);
      expect(find.text('30'), findsOneWidget);
      await _tapText(tester, '30');
      await tester.tap(find.byTooltip('다음 2주'));
      await tester.pumpAndSettle();
      expect(find.text('2027년 1월'), findsOneWidget);
      expect(find.text('30'), findsNothing);
      expect(find.text('선택: 2026-12-30'), findsOneWidget);
      await tester.tap(find.byTooltip('이전 2주'));
      await tester.pumpAndSettle();
      expect(find.text('2026년 12월'), findsOneWidget);
      expect(find.text('30'), findsOneWidget);
      expect(find.text('선택: 2026-12-30'), findsOneWidget);
    });

    testWidgets('two-week calendar centers its guidance and selected date', (
      tester,
    ) async {
      await open(tester, '/date-picker-two-weeks', size: const Size(951, 960));
      final calendar = find.byType(SeedDatePicker);

      void expectCenteredStatus(String message) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(message),
        );
        final bounds = paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: message.length),
            )
            .map((box) => box.toRect())
            .reduce((bounds, box) => bounds.expandToInclude(box));
        expect(
          paragraph.localToGlobal(bounds.center).dx,
          closeTo(tester.getCenter(calendar).dx, 1),
        );
      }

      expect(tester.getSize(calendar).width, 358);
      expectCenteredStatus('날짜를 선택하세요.');
      await _tapText(tester, '30');
      expectCenteredStatus('선택: 2026-12-30');

      tester.view.physicalSize = const Size(360, 960);
      await tester.pumpAndSettle();
      expect(tester.getSize(calendar).width, 328);
      expectCenteredStatus('선택: 2026-12-30');
    });

    testWidgets('two-week selected day cell stays selected after moving back', (
      tester,
    ) async {
      await open(tester, '/date-picker-two-weeks', size: const Size(440, 960));
      final semantics = tester.ensureSemantics();
      await _tapText(tester, '30');
      expect(
        tester.getSemantics(find.text('30')),
        isSemantics(isSelected: true),
      );
      expect(
        tester.getSemantics(find.text('29')),
        isNot(isSemantics(isSelected: true)),
      );
      await tester.tap(find.byTooltip('다음 2주'));
      await tester.pumpAndSettle();
      expect(find.text('30'), findsNothing);
      await tester.tap(find.byTooltip('이전 2주'));
      await tester.pumpAndSettle();
      expect(
        tester.getSemantics(find.text('30')),
        isSemantics(isSelected: true),
      );
      expect(
        tester.getSemantics(find.text('29')),
        isNot(isSemantics(isSelected: true)),
      );
      expect(find.text('선택: 2026-12-30'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('two-week route respects reduced motion during a view change', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await open(tester, '/date-picker-two-weeks', size: const Size(440, 960));
      await tester.tap(find.byTooltip('다음 2주'));
      await tester.pump();
      final day = find.text('12');
      final enteringCenter = tester.getCenter(day);
      await tester.pumpAndSettle();
      expect(tester.getCenter(day), enteringCenter);
      expect(find.text('2027년 1월'), findsOneWidget);
    });
  });

  testWidgets('accordion slots expand and fieldset clears its error', (
    tester,
  ) async {
    await open(tester, '/accordion-fieldset', size: const Size(440, 960));
    expect(find.text('자세한 안내'), findsOneWidget);
    expect(find.byIcon(Icons.expand_more), findsOneWidget);
    final content = find.text('배송 예정일은 주문 화면에서 확인할 수 있습니다.');
    expect(content.hitTestable(), findsNothing);
    await _tapText(tester, '배송 정보와 일정');
    expect(content.hitTestable(), findsOneWidget);
    expect(find.text('연락처를 확인해 주세요.'), findsOneWidget);
    await _tapText(tester, '오류 지우기');
    expect(find.text('연락처를 확인해 주세요.'), findsNothing);
  });

  testWidgets('normal pushes release the Fold form text input client', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(top: 30, left: 45);
    await _openDirect(tester, '/form', size: const Size(840, 680));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    final editor = find.byType(EditableText).first;
    expect(tester.testTextInput.isVisible, isFalse);
    for (final target in [
      '/alert-dialog-step',
      '/animated-tabs',
      '/avatar',
      '/badge',
    ]) {
      await tester.ensureVisible(editor);
      await tester.enterText(editor, '유지할 입력');
      await tester.pumpAndSettle();
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      final field = tester.widget<EditableText>(editor);
      navigator.pushNamed(target);
      await tester.pumpAndSettle();
      expect(field.focusNode.hasFocus, isFalse, reason: target);
      expect(tester.testTextInput.hasAnyClients, isFalse, reason: target);
      expect(tester.testTextInput.isVisible, isFalse, reason: target);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsWidgets);
      expect(field.controller.text, '유지할 입력');
    }
    expect(tester.takeException(), isNull);
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));
}
