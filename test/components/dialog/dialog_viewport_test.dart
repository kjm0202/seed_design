import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';

const _open = 'Open dialog';
const _confirm = 'Confirm';
const _bodyAction = 'Body action';

Future<void> _mount(
  WidgetTester tester,
  Widget child, {
  required Size size,
  double textScale = 1,
  double top = 0,
  double bottom = 0,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = FakeViewPadding(top: top, bottom: bottom);
  tester.view.viewPadding = tester.view.padding;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: SeedThemeData.light(fontFamily: seedTestFontFamily).toThemeData(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(body: Center(child: child)),
    ),
  );
  await tester.tap(find.text(_open));
  await tester.pumpAndSettle();
}

Widget _route(Widget dialog) => Builder(
  builder: (context) => TextButton(
    onPressed: () => showSeedDialog<void>(context: context, child: dialog),
    child: const Text(_open),
  ),
);

Finder _surface<T extends Widget>() =>
    find.descendant(of: find.byType(T), matching: find.byType(Material)).first;

Future<void> _showIme(WidgetTester tester, double inset) async {
  await tester.enterText(find.byType(EditableText), 'Retained input');
  tester.view.padding = FakeViewPadding(top: tester.view.viewPadding.top);
  tester.view.viewInsets = FakeViewPadding(bottom: inset);
  await tester.pumpAndSettle();
}

Future<void> _scrollTo(
  WidgetTester tester,
  Finder surface,
  Finder target, {
  bool towardTop = false,
}) async {
  final rect = tester.getRect(surface);
  for (var i = 0; i < 24; i++) {
    if (target.hitTestable().evaluate().isNotEmpty) {
      final targetRect = tester.getRect(target);
      if (targetRect.top >= rect.top && targetRect.bottom <= rect.bottom) {
        return;
      }
    }
    await tester.dragFrom(
      Offset(rect.left + 8, rect.top + rect.height * (towardTop ? .15 : .85)),
      Offset(0, rect.height * (towardTop ? .4 : -.4)),
    );
    await tester.pumpAndSettle();
  }
  fail('$target did not scroll fully into $rect');
}

void main() {
  setUpAll(loadSeedTestFonts);

  testWidgets('responsive landscape dialog at 2× reaches all actions', (
    tester,
  ) async {
    var bodyTaps = 0;
    var footerTaps = 0;
    await _mount(
      tester,
      SeedDialogTrigger(
        triggerBuilder: (_, _, toggle) =>
            TextButton(onPressed: toggle, child: const Text(_open)),
        builder: (_) => SeedDialog(
          title: 'Responsive Dialog in landscape',
          description:
              '가로 화면에서도 제목과 설명을 모두 표시합니다. '
              '글자 크기가 두 배일 때도 본문과 하단 버튼을 조작합니다. '
              '화면 높이가 부족하면 마지막 조작까지 스크롤합니다.',
          content: SeedButton(label: _bodyAction, onPressed: () => bodyTaps++),
          footer: LayoutBuilder(
            builder: (_, _) =>
                SeedButton(label: _confirm, onPressed: () => footerTaps++),
          ),
        ),
      ),
      size: const Size(970, 443),
      textScale: 2,
    );
    expect(find.byType(SeedBottomSheet), findsNothing);
    expect(tester.takeException(), isNull);
    final surface = _surface<SeedDialog>();
    expect(tester.getSize(surface).height, lessThanOrEqualTo(443 * .8 + .01));
    expect(find.byTooltip('Close').hitTestable(), findsOneWidget);
    final body = find.widgetWithText(SeedButton, _bodyAction);
    await _scrollTo(tester, surface, body);
    await tester.tap(body);
    final confirm = find.widgetWithText(SeedButton, _confirm);
    await _scrollTo(tester, surface, confirm);
    await tester.tap(confirm);
    expect((bodyTaps, footerTaps), (1, 1));
  });

  for (final managed in [false, true]) {
    testWidgets('clears asymmetric safe areas and centers ($managed)', (
      tester,
    ) async {
      const dialog = SeedDialog(
        title: 'Centered title',
        content: SizedBox(height: 520),
        maxHeight: 600,
      );
      await _mount(
        tester,
        managed
            ? SeedDialogTrigger(
                triggerBuilder: (_, _, toggle) =>
                    TextButton(onPressed: toggle, child: const Text(_open)),
                builder: (_) => dialog,
              )
            : _route(dialog),
        size: const Size(800, 600),
        top: 60,
      );
      final surface = _surface<SeedDialog>();
      var rect = tester.getRect(surface);
      expect(rect.center.dy, closeTo(300, .01));
      expect(rect.top, greaterThanOrEqualTo(60));
      expect(rect.bottom, lessThanOrEqualTo(540));

      tester.view.padding = const FakeViewPadding(bottom: 72);
      tester.view.viewPadding = tester.view.padding;
      await tester.pumpAndSettle();
      rect = tester.getRect(surface);
      expect(rect.center.dy, closeTo(300, .01));
      expect(rect.top, greaterThanOrEqualTo(72));
      expect(rect.bottom, lessThanOrEqualTo(528));
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, ime) in [
    (const Size(850, 430), 280.0),
    (const Size(970, 443), 261.0),
  ]) {
    testWidgets('enlarged AlertDialog CTA clears the IME at $size', (
      tester,
    ) async {
      var confirmed = 0;
      await _mount(
        tester,
        _route(
          SeedAlertDialog(
            title: 'A long alert title should still leave the action reachable',
            body: const SizedBox(height: 60, child: TextField()),
            footer: SizedBox(
              height: 56,
              child: SeedButton(label: _confirm, onPressed: () => confirmed++),
            ),
          ),
        ),
        size: size,
        textScale: 2,
      );
      await _showIme(tester, ime);
      final keyboardTop = size.height - ime;
      expect(tester.takeException(), isNull);
      final surface = _surface<SeedAlertDialog>();
      expect(tester.getRect(surface).bottom, lessThanOrEqualTo(keyboardTop));
      final confirm = find.widgetWithText(SeedButton, _confirm);
      await _scrollTo(tester, surface, confirm);
      expect(tester.getRect(confirm).bottom, lessThanOrEqualTo(keyboardTop));
      await tester.tap(confirm);
      expect(confirmed, 1);
    });
  }

  for (final (size, top, bottom, ime) in [
    (const Size(850, 430), 0.0, 0.0, 280.0),
    (const Size(970, 443), 52.0, 32.0, 261.0),
    (const Size(970, 443), 52.0, 32.0, 310.0),
  ]) {
    testWidgets('dialog remains operable at $size with IME $ime', (
      tester,
    ) async {
      var confirmed = 0;
      await _mount(
        tester,
        _route(
          SeedDialog(
            title: 'Dialog title',
            content: SizedBox(
              height: top == 0 ? 60 : 220,
              child: const Align(
                alignment: Alignment.topCenter,
                child: TextField(),
              ),
            ),
            footer: SizedBox(
              height: top == 0 ? 56 : 64,
              child: SeedButton(label: _confirm, onPressed: () => confirmed++),
            ),
          ),
        ),
        size: size,
        top: top,
        bottom: bottom,
      );
      expect(tester.takeException(), isNull);
      final editor = find.byType(EditableText);
      final initialEditor = tester.state(editor);
      await _showIme(tester, ime);
      expect(tester.takeException(), isNull);
      expect(tester.state(editor), same(initialEditor));
      expect(
        tester.widget<EditableText>(editor).controller.text,
        'Retained input',
      );
      expect(tester.widget<EditableText>(editor).focusNode.hasFocus, isTrue);
      final surface = _surface<SeedDialog>();
      final keyboardTop = size.height - ime;
      expect(tester.getRect(surface).top, greaterThanOrEqualTo(top));
      expect(tester.getRect(surface).bottom, lessThanOrEqualTo(keyboardTop));
      await _scrollTo(
        tester,
        surface,
        find.text('Dialog title'),
        towardTop: true,
      );

      await _scrollTo(tester, surface, editor);
      await tester.tap(editor);
      final confirm = find.widgetWithText(SeedButton, _confirm);
      await _scrollTo(tester, surface, confirm);
      expect(tester.getRect(confirm).bottom, lessThanOrEqualTo(keyboardTop));
      await tester.tap(confirm);
      expect(confirmed, 1);

      tester.view.resetViewInsets();
      tester.view.padding = tester.view.viewPadding;
      await tester.pumpAndSettle();
      expect(tester.state(editor), same(initialEditor));
      expect(confirm.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
