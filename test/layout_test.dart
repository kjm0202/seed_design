import 'dart:convert';
import 'dart:ui' show SemanticsAction;

import 'package:flutter/rendering.dart' show ShaderMaskLayer;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import 'support/seed_test_fonts.dart';
import 'support/seed_test_host.dart';

void main() {
  testWidgets('SeedText pairs sizes with line heights before scaling', (
    tester,
  ) async {
    await tester.pumpWidget(
      scaledApp(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SeedText('token', fontSize: SeedFontSize.t14),
            SeedText('numeric', fontSize: 20),
            SeedText('custom', fontSize: 17),
            SeedText('raw', fontSize: 20, lineHeight: 1),
            SeedText('style', fontSize: 20, style: TextStyle(height: 1.6)),
          ],
        ),
        scale: 1.5,
      ),
    );
    TextStyle style(String text) => tester.widget<Text>(find.text(text)).style!;
    expect(style('token').height, SeedLineHeight.t14 / SeedFontSize.t14);
    expect(style('numeric').height, SeedLineHeight.t7 / SeedFontSize.t7);
    expect(style('custom').height, 1);
    expect(style('raw').height, 1);
    expect(style('style').height, 1.6);
    expect(tester.getSize(find.text('token')).height, closeTo(90, 1));
  });

  testWidgets('SeedText keeps both sides of a single-line break', (
    tester,
  ) async {
    const source = 'A \r\n\t B';
    await tester.pumpWidget(
      seedAppCentered(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SeedText(source, maxLines: 1, selectable: true),
            SeedText(source, maxLines: 2),
          ],
        ),
      ),
    );
    final single = tester.widget<Text>(find.text('A B'));
    expect(single.semanticsLabel, source);
    expect(single.overflow, TextOverflow.ellipsis);
    expect(find.text(source), findsOneWidget);
  });

  testWidgets('visually hidden content keeps heading and button semantics', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      seedAppCentered(
        SeedVisuallyHidden(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                container: true,
                header: true,
                child: const Text('Panel'),
              ),
              Semantics(
                container: true,
                button: true,
                child: GestureDetector(
                  onTap: () => taps++,
                  child: const Text('Dismiss'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(SeedVisuallyHidden)), Size.zero);
    expect(tester.renderObject(find.byType(SeedVisuallyHidden)), paintsNothing);
    final heading = tester.getSemantics(find.bySemanticsLabel('Panel'));
    expect(heading.getSemanticsData().flagsCollection.isHeader, isTrue);
    final button = tester.getSemantics(find.bySemanticsLabel('Dismiss'));
    expect(button.id, isNot(heading.id));
    expect(button.getSemanticsData().flagsCollection.isButton, isTrue);
    expect(button.rect.isEmpty, isFalse);
    button.owner!.performAction(button.id, SemanticsAction.tap);
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('hidden controls cannot intercept pointer or keyboard focus', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var taps = 0;
    await tester.pumpWidget(
      seedAppCentered(
        SizedBox.square(
          dimension: 100,
          child: SeedVisuallyHidden(
            child: Focus(
              focusNode: focus,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tapAt(tester.getCenter(find.byType(SeedVisuallyHidden)));
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasFocus, isFalse);
    expect(taps, 0);
  });

  group('Directional layout', () {
    for (final direction in TextDirection.values) {
      final rtl = direction == TextDirection.rtl;
      Widget host(Widget child) => seedAppSized(
        Directionality(textDirection: direction, child: child),
        width: 320,
      );

      testWidgets('divider indent follows the axis in ${direction.name}', (
        tester,
      ) async {
        const horizontal = Key('Horizontal divider');
        const vertical = Key('Vertical divider');
        await tester.pumpWidget(
          host(
            const Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SeedDivider(
                  key: horizontal,
                  color: Colors.red,
                  indent: 32,
                  endIndent: 7,
                ),
                SizedBox(
                  height: 100,
                  child: Center(
                    child: SeedDivider.vertical(
                      key: vertical,
                      color: Colors.red,
                      indent: 32,
                      endIndent: 7,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

        Rect line(Key key) => tester.getRect(
          find.descendant(
            of: find.byKey(key),
            matching: find.byType(ColoredBox),
          ),
        );
        final bounds = tester.getRect(find.byKey(horizontal));
        final horizontalLine = line(horizontal);
        expect(horizontalLine.width, 281);
        expect(horizontalLine.left - bounds.left, rtl ? 7 : 32);
        expect(bounds.right - horizontalLine.right, rtl ? 32 : 7);

        final verticalBounds = tester.getRect(find.byKey(vertical));
        final verticalLine = line(vertical);
        expect(verticalLine.height, 61);
        expect(verticalLine.top - verticalBounds.top, 32);
        expect(verticalBounds.bottom - verticalLine.bottom, 7);
      });
    }
  });

  group('layout API', () {
    setUpAll(loadSeedTestFonts);

    testWidgets('Footer has no default copyright and uses link text', (
      tester,
    ) async {
      await tester.pumpWidget(
        fontApp(
          const SeedFooter(
            policyLinks: [SeedFooterLink(label: 'Terms', uri: null)],
          ),
        ),
      );
      expect(find.textContaining('Danggeun'), findsNothing);
      expect(find.byType(InkWell), findsNothing);
      expect(find.byType(SeedFooterLinkText), findsOneWidget);
    });
    testWidgets('divider inset uses 16 logical pixels on both ends', (
      tester,
    ) async {
      for (final axis in Axis.values) {
        await tester.pumpWidget(
          fontApp(
            SizedBox.square(
              dimension: 100,
              child: Center(child: SeedDivider(direction: axis, inset: true)),
            ),
          ),
        );
        final line = find.descendant(
          of: find.byType(SeedDivider),
          matching: find.byType(ColoredBox),
        );
        expect(
          tester.getSize(line),
          axis == Axis.horizontal ? const Size(68, 1) : const Size(1, 68),
        );
      }
    });

    testWidgets('Box can cancel its padding without shifting content', (
      tester,
    ) async {
      const inset = EdgeInsetsDirectional.fromSTEB(6, 4, 18, 8);
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(
          seedAppCentered(
            Directionality(
              textDirection: direction,
              child: const Padding(
                key: Key('parent'),
                padding: inset,
                child: SeedBox(
                  padding: inset,
                  bleed: inset,
                  color: Color(0xff008080),
                  child: SizedBox(key: Key('content'), width: 100, height: 40),
                ),
              ),
            ),
          ),
        );
        final parent = tester.getRect(find.byKey(const Key('parent')));
        final box = find.byType(SeedBox);
        expect(parent.size, const Size(124, 52));
        expect(
          tester.getRect(box),
          inset.resolve(direction).deflateRect(parent),
        );
        expect(
          tester.getRect(find.byKey(const Key('content'))),
          tester.getRect(box),
        );
        expect(
          tester.getRect(
            find.descendant(of: box, matching: find.byType(DecoratedBox)),
          ),
          parent,
        );
      }
    });

    testWidgets('Box forwards hits throughout the extended surface', (
      tester,
    ) async {
      const inset = EdgeInsets.fromLTRB(8, 4, 20, 12);
      final hits = <Offset>[];
      await tester.pumpWidget(
        seedAppCentered(
          SizedBox(
            width: 160,
            height: 80,
            child: Padding(
              key: const Key('parent'),
              padding: inset,
              child: SeedBox(
                bleed: inset,
                hideFrom: SeedBreakpoint.lg,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (event) => hits.add(event.localPosition),
                ),
              ),
            ),
          ),
        ),
      );
      final parent = tester.getRect(find.byKey(const Key('parent')));
      final points = [
        const Offset(1, 1),
        const Offset(159, 79),
        const Offset(90, 42),
      ];
      for (final point in points) {
        await tester.tapAt(parent.topLeft + point);
      }
      await tester.tapAt(parent.topLeft - const Offset(1, 1));
      expect(hits, points);
    });

    testWidgets('Box passes shadow layers to its decoration', (tester) async {
      final shadows = const SeedShadows.light().s2;
      await tester.pumpWidget(
        fontApp(SeedBox(width: 100, height: 20, boxShadow: shadows)),
      );
      final box = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(SeedBox),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect((box.decoration as BoxDecoration).boxShadow, shadows);
    });

    testWidgets('AspectRatio centers direct text content', (tester) async {
      for (final child in const [Text('ratio'), SeedText('ratio')]) {
        await tester.pumpWidget(
          fontApp(SizedBox(width: 160, child: SeedAspectRatio(child: child))),
        );
        expect(
          tester.getCenter(find.text('ratio')),
          tester.getCenter(find.byType(SeedAspectRatio)),
        );
      }
    });

    testWidgets(
      'AspectRatio defaults direct images to cover and honors explicit fits',
      (tester) async {
        final bytes = base64Decode(
          'R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==',
        );
        for (final fit in [null, BoxFit.contain]) {
          await tester.pumpWidget(
            fontApp(
              SizedBox(
                width: 160,
                child: SeedAspectRatio(
                  child: Image.memory(
                    bytes,
                    fit: fit,
                    semanticLabel: 'preview',
                  ),
                ),
              ),
            ),
          );
          final image = tester.widget<Image>(find.byType(Image));
          expect(
            tester.widget<RawImage>(find.byType(RawImage)).fit,
            fit ?? BoxFit.cover,
          );
          expect(image.semanticLabel, 'preview');
        }
      },
    );

    testWidgets(
      'LayoutContent aligns narrow children to the limited region start',
      (tester) async {
        addTearDown(tester.view.reset);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1000, 600);
        for (final direction in TextDirection.values) {
          await tester.pumpWidget(
            fontApp(
              Directionality(
                textDirection: direction,
                child: const SeedLayoutContent(
                  child: SizedBox(key: Key('body'), width: 100, height: 20),
                ),
              ),
            ),
          );
          final body = tester.getRect(find.byKey(const Key('body')));
          expect(body.width, 100);
          expect(body.left, direction == TextDirection.ltr ? 140 : 760);
        }
      },
    );

    testWidgets('AspectRatio defaults to 4 / 3', (tester) async {
      await tester.pumpWidget(
        fontApp(const SizedBox(width: 400, child: SeedAspectRatio())),
      );
      expect(tester.getSize(find.byType(SeedAspectRatio)).height, 300);
    });

    testWidgets('LayoutContent follows official density widths', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1;
      Future<double> widthAt(double viewport, SeedLayoutDensity density) async {
        tester.view.physicalSize = Size(viewport, 800);
        await tester.pumpWidget(
          fontApp(
            SeedLayoutContent(
              density: density,
              child: const SizedBox(key: Key('c'), width: 5000, height: 1),
            ),
          ),
        );
        return tester.getSize(find.byKey(const Key('c'))).width;
      }

      expect(await widthAt(500, SeedLayoutDensity.medium), 500);
      expect(await widthAt(800, SeedLayoutDensity.medium), 720);
      expect(await widthAt(1300, SeedLayoutDensity.medium), 1040);
      expect(await widthAt(1300, SeedLayoutDensity.low), 720);
      expect(await widthAt(1300, SeedLayoutDensity.high), 1300);
    });

    testWidgets('GridItem takes official one-based lines and full span', (
      tester,
    ) async {
      await tester.pumpWidget(
        fontApp(
          const SizedBox(
            width: 300,
            child: SeedGrid(
              columns: 3,
              children: [
                SeedGridItem(
                  colStart: 2,
                  colEnd: 4,
                  child: SizedBox(key: Key('lines'), height: 10),
                ),
                SeedGridItem(
                  colSpan: SeedGridItem.full,
                  child: SizedBox(key: Key('full'), height: 10),
                ),
              ],
            ),
          ),
        ),
      );
      final origin = tester.getTopLeft(find.byType(SeedGrid)).dx;
      expect(
        tester.getTopLeft(find.byKey(const Key('lines'))).dx - origin,
        100,
      );
      expect(tester.getSize(find.byKey(const Key('lines'))).width, 200);
      expect(tester.getSize(find.byKey(const Key('full'))).width, 300);
    });

    testWidgets('ScrollFogMask masks its child without a surface color', (
      tester,
    ) async {
      await tester.pumpWidget(
        fontApp(
          const SeedScrollFogMask(
            placement: {SeedScrollFogPlacement.bottom},
            sizes: {SeedScrollFogPlacement.bottom: 40},
            child: SizedBox(width: 100, height: 100),
          ),
        ),
      );
      final masks = tester.layers.whereType<ShaderMaskLayer>();
      expect(masks, hasLength(1));
      expect(masks.single.blendMode, BlendMode.dstIn);
    });
  });

  group('Grid, ResponsivePair and Flex', () {
    setUpAll(loadSeedTestFonts);
    Widget cell(String label, {int span = 1}) => SeedGridItem(
      columnSpan: span,
      child: SizedBox(height: 20, child: Text(label)),
    );

    Future<Offset Function(String)> grid(
      WidgetTester tester,
      SeedGrid child,
    ) async {
      await tester.pumpWidget(fontApp(SizedBox(width: 300, child: child)));
      return (label) =>
          tester.getTopLeft(find.text(label)) -
          tester.getTopLeft(find.byType(SeedGrid));
    }

    testWidgets('Grid auto-placement does not go back to fill holes', (
      tester,
    ) async {
      final at = await grid(
        tester,
        SeedGrid(
          columns: 3,
          children: [cell('A'), cell('B', span: 3), cell('C')],
        ),
      );
      expect(at('A'), Offset.zero);
      expect(at('B'), const Offset(0, 20));
      expect(at('C'), const Offset(0, 40));
    });

    testWidgets('Grid keeps auto items flowing after explicit items', (
      tester,
    ) async {
      final at = await grid(
        tester,
        SeedGrid(
          columns: 2,
          children: [
            cell('A'),
            const SeedGridItem(
              row: 0,
              column: 0,
              child: SizedBox(height: 20, child: Text('X')),
            ),
            cell('B'),
          ],
        ),
      );
      expect(at('X'), Offset.zero);
      expect(at('A'), const Offset(150, 0));
      expect(at('B'), const Offset(0, 20));
    });

    testWidgets('Grid with only rows in row flow uses one column', (
      tester,
    ) async {
      final at = await grid(
        tester,
        SeedGrid(
          rows: 2,
          children: [cell('A'), cell('B'), cell('C'), cell('D')],
        ),
      );
      expect(at('A'), Offset.zero);
      expect(at('B'), const Offset(0, 20));
      expect(at('D'), const Offset(0, 60));
    });

    testWidgets('Grid column flow fills rows first', (tester) async {
      final at = await grid(
        tester,
        SeedGrid(
          rows: 2,
          autoFlow: Axis.vertical,
          children: [cell('A'), cell('B'), cell('C'), cell('D')],
        ),
      );
      expect(at('B'), const Offset(0, 20));
      expect(at('C'), const Offset(150, 0));
      expect(at('D'), const Offset(150, 20));
    });

    testWidgets('Grid column flow keeps an item on its given row', (
      tester,
    ) async {
      final at = await grid(
        tester,
        SeedGrid(
          rows: 2,
          autoFlow: Axis.vertical,
          children: [
            cell('A'),
            const SeedGridItem(
              row: 0,
              child: SizedBox(height: 20, child: Text('B')),
            ),
            cell('C'),
          ],
        ),
      );
      expect(at('A'), Offset.zero);
      expect(at('B'), const Offset(150, 0));
      expect(at('C'), const Offset(150, 20));
    });

    testWidgets('ResponsivePair shares the row equally', (tester) async {
      await tester.pumpWidget(
        fontApp(
          SizedBox(
            width: 300,
            child: SeedResponsivePair(
              gap: 8,
              children: [
                SeedButton(label: 'A', onPressed: () {}),
                SeedButton(label: 'B', onPressed: () {}),
              ],
            ),
          ),
        ),
      );
      final first = tester.getRect(find.byType(SeedButton).first);
      final second = tester.getRect(find.byType(SeedButton).last);
      expect(first.width, 146);
      expect(second.width, 146);
      expect(second.left - first.right, 8);
    });

    testWidgets('ResponsivePair stacks in reverse at full width', (
      tester,
    ) async {
      await tester.pumpWidget(
        fontApp(
          SizedBox(
            width: 200,
            child: SeedResponsivePair(
              gap: 8,
              children: [
                SeedButton(label: 'A long first label', onPressed: () {}),
                SeedButton(label: 'B', onPressed: () {}),
              ],
            ),
          ),
        ),
      );
      final first = tester.getRect(find.byType(SeedButton).first);
      final second = tester.getRect(find.byType(SeedButton).last);
      expect(first.top, greaterThan(second.top));
      expect(first.width, 200);
      expect(second.width, 200);
    });

    testWidgets('SeedFlex applies its alignment when wrapping', (tester) async {
      await tester.pumpWidget(
        fontApp(
          const SizedBox(
            width: 300,
            child: SeedFlex(
              wrap: true,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [SizedBox(key: ValueKey('box'), width: 50, height: 50)],
            ),
          ),
        ),
      );
      expect(
        tester.getTopRight(find.byKey(const ValueKey('box'))).dx,
        tester.getTopRight(find.byType(SeedFlex)).dx,
      );
    });
  });
  group('grid RTL', () {
    testWidgets(
      'grid spans and intrinsic rows place children without overlaps in RTL',
      (tester) async {
        await tester.pumpWidget(
          koreanApp(
            Directionality(
              textDirection: TextDirection.rtl,
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 320,
                  child: SeedGrid(
                    columns: 3,
                    gap: 10,
                    children: const [
                      SeedGridItem(
                        columnSpan: 2,
                        child: SizedBox(key: ValueKey('wide'), height: 30),
                      ),
                      SizedBox(key: ValueKey('short'), height: 50),
                      SeedGridItem(
                        columnSpan: 3,
                        child: SizedBox(key: ValueKey('full'), height: 40),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.getSize(find.byKey(const ValueKey('wide'))).width, 210);
        expect(tester.getSize(find.byKey(const ValueKey('wide'))).height, 50);
        expect(tester.getTopLeft(find.byKey(const ValueKey('wide'))).dx, 110);
        expect(tester.getTopLeft(find.byKey(const ValueKey('full'))).dy, 60);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('footer', () {
    testWidgets('footer fits a phone with long branding and social links', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        koreanAppCentered(
          SeedFooter(
            brandName: 'A long service brand name',
            sitemapColumns: const [
              SeedFooterColumn(title: 'Company', links: []),
            ],
            socialLinks: List.generate(
              5,
              (_) => const SizedBox(width: 48, height: 48),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('ImageFrame', () {
    testWidgets(
      'SeedImageFrame renders fallback placeholder when image is absent',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: SeedThemeData.light().toThemeData(),
            home: const Scaffold(body: SeedImageFrame(badge: '대표사진')),
          ),
        );

        expect(find.text('대표사진'), findsOneWidget);
        expect(find.byType(SeedContentPlaceholder), findsOneWidget);
      },
    );
  });

  group('scroll focus and grid lines', () {
    testWidgets('default ScrollArea leaves child arrow keys to ancestors', (
      tester,
    ) async {
      final controller = ScrollController();
      final childFocus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(childFocus.dispose);
      var shortcutCalls = 0;
      const down = LogicalKeyboardKey.arrowDown;

      await tester.pumpWidget(
        seedAppCentered(
          CallbackShortcuts(
            bindings: {const SingleActivator(down): () => shortcutCalls++},
            child: SizedBox(
              height: 100,
              child: SeedScrollArea(
                controller: controller,
                child: Focus(
                  focusNode: childFocus,
                  autofocus: true,
                  child: const SizedBox(height: 200),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(childFocus.hasPrimaryFocus, isTrue);
      expect(controller.position.maxScrollExtent, greaterThan(0));

      await tester.sendKeyEvent(down);

      expect(controller.offset, 0);
      expect(shortcutCalls, 1);
    });

    testWidgets('focused ScrollArea passes no-op scroll keys to ancestors', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      const up = LogicalKeyboardKey.arrowUp;
      const down = LogicalKeyboardKey.arrowDown;
      const pageDown = LogicalKeyboardKey.pageDown;
      const home = LogicalKeyboardKey.home;
      final shortcuts = <LogicalKeyboardKey>[];

      await tester.pumpWidget(
        seedAppCentered(
          CallbackShortcuts(
            bindings: {
              for (final key in [up, down, pageDown, home])
                SingleActivator(key): () => shortcuts.add(key),
            },
            child: SizedBox(
              height: 100,
              child: SeedScrollArea(
                controller: controller,
                showFog: false,
                focusableWhenScrollable: true,
                child: const SizedBox(height: 160),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();

      await tester.sendKeyDownEvent(down);
      expect(controller.offset, 40);
      await tester.sendKeyRepeatEvent(down);
      expect(controller.offset, 60);
      expect(shortcuts, isEmpty);

      await tester.sendKeyRepeatEvent(down);
      await tester.sendKeyUpEvent(down);
      await tester.sendKeyEvent(pageDown);
      expect(controller.offset, 60);

      await tester.sendKeyEvent(up);
      expect(controller.offset, 20);
      await tester.sendKeyEvent(up);
      expect(controller.offset, 0);

      await tester.sendKeyEvent(up);
      await tester.sendKeyEvent(home);
      expect(controller.offset, 0);
      expect(shortcuts, [down, pageDown, up, home]);
    });

    testWidgets('scroll focus responds when the viewport grows', (
      tester,
    ) async {
      final height = ValueNotifier<double>(100);
      addTearDown(height.dispose);
      await tester.pumpWidget(
        seedAppTopLeft(
          ValueListenableBuilder(
            valueListenable: height,
            builder: (_, value, _) => SizedBox(
              height: value,
              width: 200,
              child: const SeedScrollArea(
                focusableWhenScrollable: true,
                fogOnlyWhenScrollable: true,
                child: SizedBox(height: 140),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Focus focus() => tester.widget(
        find
            .descendant(
              of: find.byType(SeedScrollArea),
              matching: find.byType(Focus),
            )
            .first,
      );
      expect(focus().canRequestFocus, isTrue);
      height.value = 160;
      await tester.pumpAndSettle();
      expect(focus().canRequestFocus, isFalse);
    });

    testWidgets('grid honors end-only lines and full-span precedence', (
      tester,
    ) async {
      const grid = Key('grid');
      const end = Key('end');
      const full = Key('full');
      await tester.pumpWidget(
        seedAppTopLeft(
          const SizedBox(
            width: 300,
            child: SeedGrid(
              key: grid,
              columns: 3,
              children: [
                SeedGridItem(
                  colEnd: 4,
                  rowEnd: 2,
                  child: SizedBox(key: end, height: 30),
                ),
                SeedGridItem(
                  colSpan: SeedGridItem.full,
                  colStart: 2,
                  colEnd: 3,
                  rowStart: 2,
                  child: SizedBox(key: full, height: 30),
                ),
              ],
            ),
          ),
        ),
      );
      final gridRect = tester.getRect(find.byKey(grid));
      expect(tester.getRect(find.byKey(end)).right, gridRect.right);
      expect(tester.getRect(find.byKey(full)).width, gridRect.width);
    });
  });
}
