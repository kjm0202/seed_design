import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

const _title = 'A long title that will exceed the remaining centered space';
const _subtitle = 'A long subtitle that will also need to be shortened';
const _safeInsets = EdgeInsets.only(left: 24, right: 8);

Future<void> _pumpBar(
  WidgetTester tester, {
  required SeedTopNavigation bar,
  double width = 360,
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view.physicalSize = Size(width, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: SeedThemeData.light().toThemeData().copyWith(
        platform: TargetPlatform.iOS,
      ),
      home: Directionality(
        textDirection: direction,
        child: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 640),
            padding: _safeInsets,
            viewPadding: _safeInsets,
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(appBar: bar),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'Cupertino centers 44px buttons and insets a plain action by 16px',
    (tester) async {
      const action = Key('plain');
      await _pumpBar(
        tester,
        bar: SeedTopNavigation(
          leading: SeedTopNavigationIconButton(
            icon: const Icon(Icons.close),
            onPressed: () {},
          ),
          titleText: 'Title',
          actions: [
            SeedTopNavigationIconButton(
              icon: const Icon(Icons.search),
              onPressed: () {},
            ),
            const SizedBox(key: action, width: 32, height: 24),
          ],
        ),
      );
      final buttons = find.byType(SeedTopNavigationIconButton);
      for (final button in [buttons.first, buttons.last]) {
        expect(tester.getSize(button), const Size(44, 44));
        expect(tester.getCenter(button).dy, 28);
      }
      expect(tester.getRect(find.byKey(action)).right, 352 - 16);
      expect(tester.getRect(buttons.first).left, 24 + 6);
    },
  );

  testWidgets('Cupertino distinguishes grouped icons from plain leading rows', (
    tester,
  ) async {
    const button = SeedTopNavigationIconButton(
      icon: Icon(Icons.close),
      onPressed: null,
    );
    for (final plain in [false, true]) {
      await _pumpBar(
        tester,
        bar: SeedTopNavigation(
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (plain) const SizedBox(width: 24) else button,
              button,
            ],
          ),
          titleText: _title,
        ),
      );
      final row = find.ancestor(
        of: find.byType(SeedTopNavigationIconButton).last,
        matching: find.byType(Row),
      );
      expect(tester.getRect(row).left, 24 + (plain ? 16 : 6));
      expect(tester.getCenter(find.text(_title)).dx, 188);
    }
  });

  testWidgets(
    'custom title inherits the transparent tone and preserves explicit color',
    (tester) async {
      for (final color in [null, const Color(0xff123456)]) {
        await _pumpBar(
          tester,
          bar: SeedTopNavigation(
            tone: SeedTopNavigationButtonTone.transparent,
            title: Text('Title', style: TextStyle(color: color)),
          ),
        );
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text('Title'),
        );
        expect(paragraph.text.style?.color, color ?? SeedPalette.staticWhite);
      }
    },
  );

  testWidgets('empty subtitle keeps the title-only typography', (tester) async {
    await _pumpBar(
      tester,
      bar: const SeedTopNavigation(titleText: 'Title', subtitle: ''),
    );
    final title = find.text('Title');
    expect(
      tester.widget<Text>(title).style!.fontSize,
      tester.element(title).seedTypography.t6Bold.fontSize,
    );
    expect(find.text(''), findsNothing);
  });

  for (final direction in TextDirection.values) {
    testWidgets(
      'Cupertino title and subtitle keep the safe center in $direction',
      (tester) async {
        var taps = 0;
        const leadingKey = Key('leading');
        const searchKey = Key('search');
        const moreKey = Key('more');
        await _pumpBar(
          tester,
          direction: direction,
          bar: SeedTopNavigation(
            titleText: _title,
            subtitle: _subtitle,
            leading: SeedTopNavigationIconButton(
              key: leadingKey,
              icon: const Icon(Icons.close),
              onPressed: () => taps++,
            ),
            actions: [
              SeedTopNavigationIconButton(
                key: searchKey,
                icon: const Icon(Icons.search),
                onPressed: () => taps++,
              ),
              SeedTopNavigationIconButton(
                key: moreKey,
                icon: const Icon(Icons.more_horiz),
                onPressed: () => taps++,
              ),
            ],
          ),
        );

        const safeLeft = 24.0;
        const safeRight = 352.0;
        const safeCenter = (safeLeft + safeRight) / 2;
        final search = tester.getRect(find.byKey(searchKey));
        final trailingExtent = direction == TextDirection.ltr
            ? safeRight - search.left
            : search.right - safeLeft;
        const titleGap = 8.0;
        final titleWidth =
            safeRight - safeLeft - 2 * (trailingExtent + titleGap);
        for (final text in [_title, _subtitle]) {
          final finder = find.text(text);
          final rect = tester.getRect(finder);
          expect(rect.center.dx, closeTo(safeCenter, 0.01), reason: text);
          expect(rect.left, greaterThanOrEqualTo(safeLeft + trailingExtent));
          expect(rect.right, lessThanOrEqualTo(safeRight - trailingExtent));
          expect(rect.width, closeTo(titleWidth, 0.01));
          final paragraph = tester.renderObject<RenderParagraph>(finder);
          expect(paragraph.didExceedMaxLines, isTrue);
          expect(paragraph.overflow, TextOverflow.ellipsis);
          expect(paragraph.textAlign, TextAlign.center);
          expect(paragraph.textScaler.scale(10), closeTo(12, 0.01));
        }

        for (final key in [leadingKey, searchKey, moreKey]) {
          await tester.tap(find.byKey(key));
        }
        expect(taps, 3);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('an over-half leading area leaves zero centered title width', (
    tester,
  ) async {
    await _pumpBar(
      tester,
      width: 320,
      bar: const SeedTopNavigation(
        platform: SeedTopNavigationPlatform.cupertino,
        titleText: _title,
        leading: SizedBox(width: 160),
      ),
    );

    final title = tester.getRect(find.text(_title));
    expect(title.width, 0);
    expect(title.center.dx, 168);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a Cupertino start-alignment override keeps the leading layout', (
    tester,
  ) async {
    await _pumpBar(
      tester,
      bar: const SeedTopNavigation(
        platform: SeedTopNavigationPlatform.cupertino,
        centerTitle: false,
        titleText: _title,
        subtitle: _subtitle,
        leading: SizedBox(width: 44),
      ),
    );

    final title = tester.getRect(find.text(_title));
    final subtitle = tester.getRect(find.text(_subtitle));
    expect(title.left, 80);
    expect(subtitle.left, title.left);
    expect(title.center.dx, isNot(188));
    expect(tester.takeException(), isNull);
  });
}
