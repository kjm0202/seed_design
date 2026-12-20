import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  group('Content placeholder', () {
    testWidgets('a narrow placeholder clips the centered minimum asset width', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppCentered(
          const SeedContentPlaceholder(
            width: 12,
            height: 80,
            type: SeedContentPlaceholderType.car,
          ),
        ),
      );
      final root = find.byType(SeedContentPlaceholder);
      final asset = find.descendant(of: root, matching: find.byType(FittedBox));
      expect(tester.getSize(root), const Size(12, 80));
      expect(tester.getSize(asset), const Size(16, 40));
      expect(tester.getCenter(asset), tester.getCenter(root));
    });

    testWidgets('the preset outline scales with the illustration', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppCentered(const SeedContentPlaceholder(width: 256, height: 256)),
      );
      final drawing = find.descendant(
        of: find.byType(SeedContentPlaceholder),
        matching: find.byType(CustomPaint),
      );
      expect(
        drawing,
        paints
          ..path(style: PaintingStyle.fill)
          ..path(style: PaintingStyle.stroke, strokeWidth: 1),
      );
    });
  });

  group('Image providers', () {
    testWidgets('an empty description marks a frame image decorative', (
      tester,
    ) async {
      final provider = _ControlledImage();
      await tester.pumpWidget(
        seedAppSized(
          SeedImageFrame(imageProvider: provider, semanticLabel: ''),
        ),
      );
      final pixel = _solidPixel(Colors.red);
      addTearDown(pixel.dispose);
      provider.stream.emit(pixel);
      await tester.pump();
      expect(find.byType(RawImage), findsOneWidget);
      expect(
        tester.widget<Image>(find.byType(Image)).excludeFromSemantics,
        isTrue,
      );
    });

    testWidgets(
      'fallback shows until the first frame unless a loading widget is supplied',
      (tester) async {
        final provider = _PendingImage();
        var loads = 0;
        Widget frame({Widget? loading}) => koreanAppCentered(
          SeedImageFrame(
            imageProvider: provider,
            fallback: const Text('fallback'),
            loading: loading,
            onLoad: () => loads++,
          ),
        );
        await tester.pumpWidget(frame());
        expect(find.text('fallback'), findsOneWidget);
        await tester.pumpWidget(frame(loading: const Text('loading')));
        expect(find.text('loading'), findsOneWidget);
        expect(find.text('fallback'), findsNothing);
        expect(loads, 0);
        final image = await tester.runAsync(() => createTestImage());
        provider.frame.complete(ImageInfo(image: image!));
        await tester.pumpAndSettle();
        expect(find.text('loading'), findsNothing);
        expect(find.text('fallback'), findsNothing);
        expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
        expect(loads, 1);
      },
    );

    testWidgets('a failed ImageFrame starts clean with each provider', (
      tester,
    ) async {
      final a = _ControlledImage();
      final b = _ControlledImage();
      final c = _ControlledImage();
      final events = <String>[];

      Widget subject(String name, ImageProvider provider) => seedAppSized(
        SeedImageFrame(
          imageProvider: provider,
          loading: const Text('Waiting for the first frame'),
          fallback: const Text('Image failed'),
          onLoad: () => events.add('$name loaded'),
          onError: (error, _) => events.add('$name $error'),
        ),
      );
      final loading = find.text('Waiting for the first frame');
      final fallback = find.text('Image failed');

      await tester.pumpWidget(subject('A', a));
      expect(loading, findsOneWidget);
      expect(fallback, findsNothing);
      a.stream.fail('error-A');
      await tester.pump();
      expect(loading, findsNothing);
      expect(fallback, findsOneWidget);
      expect(events, ['A error-A']);

      await tester.pumpWidget(subject('B', b));
      expect(events, ['A error-A']);
      expect(loading, findsOneWidget);
      expect(fallback, findsNothing);
      b.stream.fail('error-B');
      await tester.pump();
      expect(loading, findsNothing);
      expect(fallback, findsOneWidget);
      b.stream.fail('duplicate-B');
      await tester.pumpWidget(subject('B rebuilt', b));
      expect(events, ['A error-A', 'B error-B']);

      await tester.pumpWidget(subject('C', c));
      expect(loading, findsOneWidget);
      expect(fallback, findsNothing);
      final pixel = _solidPixel(Colors.red);
      addTearDown(pixel.dispose);
      c.stream.emit(pixel);
      await tester.pump();
      expect(loading, findsNothing);
      expect(fallback, findsNothing);
      expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
      c.stream.emit(pixel);
      await tester.pumpWidget(subject('C rebuilt', c));
      expect(events, ['A error-A', 'B error-B', 'C loaded']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('loading status follows only the mounted request', (
      tester,
    ) async {
      final a = _ControlledImage();
      final b = _ControlledImage();
      final pending = _ControlledImage();
      final pixel = _solidPixel(Colors.red);
      addTearDown(pixel.dispose);
      final events = <String>[];

      Widget subject(String name, ImageProvider? provider) => seedAppSized(
        SeedImageFrame(
          imageProvider: provider,
          fallback: const Text('Unavailable'),
          onLoadingStatusChange: (status) => events.add('$name ${status.name}'),
          onLoad: () => events.add('$name onLoad'),
          onError: (_, _) => events.add('$name onError'),
        ),
      );

      await tester.pumpWidget(subject('missing', null));
      await tester.pumpWidget(subject('missing', null));
      expect(events, ['missing error']);
      events.clear();

      await tester.pumpWidget(subject('A', a));
      await tester.pumpWidget(subject('B', b));
      await tester.pumpWidget(subject('updated', b));
      a.stream.emit(pixel);
      await tester.pump();
      expect(events, ['A loading', 'B loading']);
      events.clear();

      b.stream.fail('failure');
      await tester.pump();
      b.stream.fail('duplicate');
      await tester.pump();
      expect(events, ['updated onError', 'updated error']);
      events.clear();

      // Returning to A creates a new request with a synchronous cache hit.
      await tester.pumpWidget(subject('cached', a));
      a.stream.emit(pixel);
      await tester.pump();
      expect(events, ['cached onLoad', 'cached loaded']);
      events.clear();

      final fresh = _ControlledImage();
      await tester.pumpWidget(subject('fresh', fresh));
      fresh.stream.emit(pixel);
      await tester.pump();
      expect(events, ['fresh loading', 'fresh onLoad', 'fresh loaded']);
      events.clear();

      await tester.pumpWidget(subject('pending', pending));
      await tester.pumpWidget(const SizedBox.shrink());
      pending.stream.emit(pixel);
      await tester.pump();
      expect(events, ['pending loading']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a replaced stream cannot notify the active ImageFrame', (
      tester,
    ) async {
      final old = _ControlledImage();
      final active = _ControlledImage();
      final events = <String>[];

      Widget subject(ImageProvider provider) => seedAppSized(
        SeedImageFrame(
          imageProvider: provider,
          loading: const Text('Pending'),
          onLoad: () => events.add('loaded'),
          onError: (error, _) => events.add(error.toString()),
        ),
      );

      await tester.pumpWidget(subject(old));
      await tester.pumpWidget(subject(active));
      final pixel = _solidPixel(Colors.blue);
      addTearDown(pixel.dispose);
      old.stream.emit(pixel);
      old.stream.fail('stale error');
      await tester.pump();
      expect(find.text('Pending'), findsOneWidget);
      expect(events, isEmpty);

      active.stream.emit(pixel);
      await tester.pump();
      expect(events, ['loaded']);
      expect(find.text('Pending'), findsNothing);

      await tester.pumpWidget(subject(_ControlledImage()));
      expect(find.text('Pending'), findsOneWidget);
      await tester.pumpWidget(subject(active));
      expect(find.text('Pending'), findsNothing);
      expect(events, ['loaded', 'loaded']);
      expect(tester.takeException(), isNull);
    });
  });

  group('Reaction button', () {
    testWidgets(
      'the reaction focus ring stays inside the frame at an 8dp inset',
      (tester) async {
        await tester.pumpWidget(
          seedAppSized(
            const SeedImageFrame(
              overlay: SeedImageFrameFloater(
                alignment: Alignment.topLeft,
                offsetX: 8,
                offsetY: 8,
                child: SeedImageFrameReactionButton(),
              ),
            ),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        final frame = tester.getRect(find.byType(SeedImageFrame));
        final ring = find.descendant(
          of: find.byType(SeedImageFrameReactionButton),
          matching: find.byWidgetPredicate(
            (w) =>
                w is DecoratedBox &&
                w.decoration is BoxDecoration &&
                (w.decoration as BoxDecoration).border != null,
          ),
        );
        expect(tester.getRect(ring), frame.topLeft & const Size.square(40));
        final decoration =
            tester.widget<DecoratedBox>(ring).decoration as BoxDecoration;
        expect(
          (decoration.border! as Border).top.strokeAlign,
          BorderSide.strokeAlignInside,
        );
      },
    );

    testWidgets('releasing control uses the original reaction default', (
      tester,
    ) async {
      final changes = <bool>[];
      for (final controlled in [true, false]) {
        await tester.pumpWidget(
          seedAppCentered(
            SeedImageFrameReactionButton(
              pressed: controlled ? false : null,
              defaultPressed: !controlled,
              onPressedChange: changes.add,
            ),
          ),
        );
      }
      await tester.tap(find.byType(SeedImageFrameReactionButton));
      expect(changes, [true]);
    });

    testWidgets('image reaction can be tapped without a MediaQuery', (
      tester,
    ) async {
      final changes = <bool>[];
      await tester.pumpWidget(
        // The default test View supplies a MediaQuery.
        RawView(
          view: tester.view,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SeedImageFrameReactionButton(onPressedChange: changes.add),
            ),
          ),
        ),
        wrapWithView: false,
      );
      expect(tester.takeException(), isNull);

      final button = find.byType(SeedImageFrameReactionButton);
      expect(MediaQuery.maybeOf(tester.element(button)), isNull);
      // RawView has no View ancestor for the finder's hit test.
      await tester.tapAt(
        tester.getCenter(button, warnIfMissed: false),
        view: tester.view,
      );
      await tester.pumpAndSettle();
      expect(changes, [true]);
    });

    for (final controlled in [false, true]) {
      testWidgets(
        'image reaction handles two ${controlled ? 'controlled' : 'uncontrolled'} taps before rebuilding',
        (tester) async {
          final changes = <bool>[];
          await tester.pumpWidget(
            seedAppSized(
              SeedImageFrame(
                topTrailing: SeedImageFrameReactionButton(
                  pressed: controlled ? false : null,
                  semanticsLabel: 'Like',
                  onPressedChange: changes.add,
                ),
              ),
            ),
          );
          final button = find.bySemanticsLabel('Like');
          ui.Tristate pressed() => tester
              .getSemantics(button)
              .getSemanticsData()
              .flagsCollection
              .isToggled;

          expect(pressed(), ui.Tristate.isFalse);
          await tester.tap(button);
          await tester.tap(button);
          expect(changes, controlled ? [true, true] : [true, false]);
          await tester.pumpAndSettle();
          expect(pressed(), ui.Tristate.isFalse);

          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(changes.last, isTrue);
          expect(
            pressed(),
            controlled ? ui.Tristate.isFalse : ui.Tristate.isTrue,
          );
        },
      );
    }

    testWidgets('like button exposes a toggle state with no selection state', (
      tester,
    ) async {
      await tester.pumpWidget(
        koreanAppCentered(
          const SeedImageFrameReactionButton(semanticsLabel: 'Like'),
        ),
      );
      final like = find.bySemanticsLabel('Like');
      for (final state in [ui.Tristate.isFalse, ui.Tristate.isTrue]) {
        final flags = tester
            .getSemantics(like)
            .getSemanticsData()
            .flagsCollection;
        expect(flags.isButton, isTrue);
        expect(flags.isToggled, state);
        expect(flags.isSelected, ui.Tristate.none);
        await tester.tap(like);
        await tester.pumpAndSettle();
      }
    });

    testWidgets(
      'pressing near the edge of the 40px target shrinks the heart from 24px to 22px',
      (tester) async {
        var changes = 0;
        await tester.pumpWidget(
          koreanAppCentered(
            SeedImageFrameReactionButton(onPressedChange: (_) => changes++),
          ),
        );
        await tester.pumpAndSettle();
        final button = find.byType(SeedImageFrameReactionButton);
        final heart = find.descendant(
          of: button,
          matching: find.byType(CustomPaint),
        );
        expect(tester.getRect(heart).width, 24);
        final gesture = await tester.startGesture(
          tester.getCenter(button) + const Offset(19, 0),
        );
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pumpAndSettle();
        expect(tester.getRect(heart).width, closeTo(22, 0.001));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(changes, 1);
        expect(tester.getRect(heart).width, 24);
      },
    );

    testWidgets('reduced motion keeps the reaction heart at full size', (
      tester,
    ) async {
      await tester.pumpWidget(
        koreanAppCentered(
          const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: SeedImageFrameReactionButton(),
          ),
        ),
      );
      final button = find.byType(SeedImageFrameReactionButton);
      final heart = find.descendant(
        of: button,
        matching: find.byType(CustomPaint),
      );
      final gesture = await tester.startGesture(tester.getCenter(button));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();
      expect(tester.getRect(heart).width, 24);
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('Indicator and icon', () {
    testWidgets('SeedText uses indicator white only inside the pill', (
      tester,
    ) async {
      const accent = Color(0xFFFFCC00);
      for (final dark in [false, true]) {
        await tester.pumpWidget(
          scaledApp(
            DefaultTextStyle.merge(
              style: const TextStyle(color: SeedPalette.staticWhite),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SeedText('outside'),
                  SeedImageFrameIndicator(
                    child: Center(child: SeedText('1/5')),
                  ),
                  SeedImageFrameIndicator(
                    child: SeedText('2/5', style: TextStyle(color: accent)),
                  ),
                  SeedImageFrameIndicator(
                    child: SeedText('3/5', color: accent),
                  ),
                ],
              ),
            ),
            dark: dark,
          ),
        );
        Color? color(String label) =>
            tester.widget<Text>(find.text(label)).style!.color;
        final context = tester.element(find.text('outside'));
        expect(color('outside'), context.seedColor.fg.neutral);
        expect(color('1/5'), SeedPalette.staticWhite);
        expect(color('2/5'), accent);
        expect(color('3/5'), accent);
      }
    });

    // Official React 3.3.0 exports that had no Flutter counterpart.

    /// A 1x1 transparent PNG.
    final Uint8List transparentImage = Uint8List.fromList(const [
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      0x00,
      0x00,
      0x00,
      0x0D,
      0x49,
      0x48,
      0x44,
      0x52,
      0x00,
      0x00,
      0x00,
      0x01,
      0x00,
      0x00,
      0x00,
      0x01,
      0x08,
      0x06,
      0x00,
      0x00,
      0x00,
      0x1F,
      0x15,
      0xC4,
      0x89,
      0x00,
      0x00,
      0x00,
      0x0A,
      0x49,
      0x44,
      0x41,
      0x54,
      0x78,
      0x9C,
      0x63,
      0x00,
      0x01,
      0x00,
      0x00,
      0x05,
      0x00,
      0x01,
      0x0D,
      0x0A,
      0x2D,
      0xB4,
      0x00,
      0x00,
      0x00,
      0x00,
      0x49,
      0x45,
      0x4E,
      0x44,
      0xAE,
      0x42,
      0x60,
      0x82,
    ]);

    testWidgets('indicator is a static black pill with t1 medium white text', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppSized(
          const Center(child: SeedImageFrameIndicator(child: Text('1/5'))),
          width: 320,
        ),
      );
      final box = tester.widget<DecoratedBox>(
        find.descendant(
          of: find.byType(SeedImageFrameIndicator),
          matching: find.byType(DecoratedBox),
        ),
      );
      final decoration = box.decoration as BoxDecoration;
      expect(decoration.color, SeedPalette.staticBlackAlpha800);
      expect(decoration.borderRadius, SeedBorderRadius.full);
      final text = tester.renderObject<RenderParagraph>(find.text('1/5'));
      final typography = SeedThemeData.light().typography;
      expect(text.text.style!.color, SeedPalette.staticWhite);
      expect(text.text.style!.fontSize, typography.t1Medium.fontSize);
      expect(text.text.style!.fontWeight, typography.t1Medium.fontWeight);
      // paddingX x1_5 and paddingY x0_5 around the label.
      final pill = tester.getRect(find.byType(SeedImageFrameIndicator));
      final label = tester.getRect(find.text('1/5'));
      expect(label.left - pill.left, 6);
      expect(label.top - pill.top, 2);
    });

    testWidgets('the frame badge keeps the indicator appearance', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppSized(
          SeedImageFrame(
            imageProvider: MemoryImage(transparentImage),
            badge: '+9',
          ),
          width: 320,
        ),
      );
      expect(
        find.ancestor(
          of: find.text('+9'),
          matching: find.byType(SeedImageFrameIndicator),
        ),
        findsOneWidget,
      );
    });

    testWidgets('icon is static white in light and dark themes', (
      tester,
    ) async {
      for (final theme in [SeedThemeData.light(), SeedThemeData.dark()]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme.toThemeData(),
            home: const SeedImageFrameIcon(icon: Icon(Icons.play_arrow)),
          ),
        );
        final icon = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.byType(Icon),
            matching: find.byType(RichText),
          ),
        );
        expect(icon.text.style!.color, SeedPalette.staticWhite);
      }
    });
  });

  group('Floater safe area', () {
    testWidgets(
      'bleed extends selected edges while floaters respect safe insets',
      (tester) async {
        const safe = EdgeInsets.fromLTRB(20, 24, 32, 12);
        const bleed = EdgeInsets.only(top: 24, right: 32);
        const surface = Key('surface');
        const trailing = Key('trailing');
        const center = Key('center');
        const edge = Key('edge');
        const corner = Key('corner');
        var presses = 0;

        Widget host(EdgeInsets insets, TextDirection direction) => MaterialApp(
          theme: SeedThemeData.light().toThemeData(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(800, 600),
              padding: safe,
              viewPadding: safe,
            ),
            child: Directionality(
              textDirection: direction,
              child: Align(
                alignment: Alignment.topCenter,
                child: SafeArea(
                  child: SeedImageFrame(
                    customRatio: 2,
                    bleed: insets,
                    fallback: const ColoredBox(
                      key: surface,
                      color: Colors.black,
                    ),
                    bottomTrailing: const SizedBox.square(
                      key: corner,
                      dimension: 12,
                    ),
                    overlay: Stack(
                      fit: StackFit.expand,
                      children: [
                        SeedImageFrameFloater(
                          child: GestureDetector(
                            key: trailing,
                            onTap: () => presses++,
                            behavior: HitTestBehavior.opaque,
                            child: const SizedBox.square(dimension: 12),
                          ),
                        ),
                        const SeedImageFrameFloater(
                          alignment: Alignment.topCenter,
                          offsetX: 0,
                          child: SizedBox.square(key: center, dimension: 12),
                        ),
                        const SeedImageFrameFloater(
                          alignment: Alignment.bottomRight,
                          safeArea: false,
                          child: SizedBox.square(key: edge, dimension: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        Rect bounds(Key key) => tester.getRect(find.byKey(key));

        await tester.pumpWidget(host(EdgeInsets.zero, TextDirection.ltr));
        final original = bounds(surface);
        expect(original.topLeft, const Offset(20, 24));
        expect(original.right, 768);
        expect(bounds(trailing).topRight, const Offset(762, 30));
        await tester.pumpWidget(host(bleed, TextDirection.ltr));
        final expanded = bounds(surface);
        expect(expanded.topLeft, const Offset(20, 0));
        expect(expanded.right, 800);
        expect(expanded.width / expanded.height, 2);
        expect(bounds(trailing).topRight, const Offset(762, 30));
        expect(bounds(center).center.dx, original.center.dx);
        expect(bounds(edge).right, 794);
        expect(bounds(corner).right, 762);
        await tester.tap(find.byKey(trailing));
        expect(presses, 1);

        await tester.pumpWidget(host(bleed, TextDirection.rtl));
        expect(bounds(surface), expanded);
        expect(bounds(trailing).topLeft, const Offset(26, 30));
        expect(bounds(corner).left, 26);
        await tester.tap(find.byKey(trailing));
        expect(presses, 2);
      },
    );
  });

  group('Remove button', () {
    testWidgets('delete glyph contrasts with bright and dark images', (
      tester,
    ) async {
      for (final theme in [SeedThemeData.light(), SeedThemeData.dark()]) {
        for (final backdrop in [Colors.white, Colors.black]) {
          final provider = _ControlledImage();
          final pixel = _solidPixel(backdrop);
          addTearDown(pixel.dispose);
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey(theme.brightness),
              theme: theme.toThemeData(),
              home: Center(
                child: SizedBox(
                  width: 320,
                  child: SeedImageFrame(
                    imageProvider: provider,
                    onRemove: () {},
                  ),
                ),
              ),
            ),
          );
          provider.stream.emit(pixel);
          await tester.pump();
          expect(
            tester.widget<RawImage>(find.byType(RawImage)).image,
            isNotNull,
          );

          final icon = find.byIcon(Icons.close);
          expect(Theme.of(tester.element(icon)).brightness, theme.brightness);
          final glyph = tester.widget<Icon>(icon).color!;
          final circle = tester
              .widgetList<DecoratedBox>(
                find.ancestor(of: icon, matching: find.byType(DecoratedBox)),
              )
              .singleWhere((box) {
                final decoration = box.decoration;
                return decoration is BoxDecoration &&
                    decoration.shape == BoxShape.circle;
              });
          final background = Color.alphaBlend(
            (circle.decoration as BoxDecoration).color!,
            backdrop,
          );
          expect(tester.getSize(find.byWidget(circle)), const Size.square(24));
          expect(glyph, Colors.white);
          expect(
            (glyph.computeLuminance() + .05) /
                (background.computeLuminance() + .05),
            greaterThanOrEqualTo(3),
          );
        }
      }
    });

    testWidgets('removes from a 48dp corner within the original frame', (
      tester,
    ) async {
      var deletes = 0;
      var photoTaps = 0;

      await tester.pumpWidget(
        seedAppSized(
          SeedImageFrame(
            bleed: const EdgeInsets.only(top: 12, right: 18),
            onRemove: () => deletes++,
            overlay: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => photoTaps++,
            ),
          ),
          width: 320,
        ),
      );
      final frame = tester.getRect(find.byType(SeedImageFrame));
      final icon = find.byIcon(Icons.close);
      final target = tester.getRect(find.byType(SeedPressable));
      final node = tester.getSemantics(find.bySemanticsLabel('Delete image'));
      expect(target.size, const Size.square(48));
      expect(target.topRight, frame.topRight);
      expect(node.rect.size, target.size);
      expect(node.getSemanticsData().hasAction(ui.SemanticsAction.tap), isTrue);
      expect(tester.getRect(icon).topRight, frame.topRight.translate(-8, 8));

      // Inside the expanded hit box, 23dp left of the glyph's center.
      await tester.tapAt(tester.getCenter(icon).translate(-23, 0));
      expect(deletes, 1);
      await tester.tapAt(target.centerLeft.translate(-1, 0));
      expect(deletes, 1);
      expect(photoTaps, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(deletes, 2);
    });

    testWidgets('a compact frame bounds the delete target on both axes', (
      tester,
    ) async {
      var deletes = 0;
      await tester.pumpWidget(
        seedAppCentered(
          SizedBox(
            width: 36,
            height: 32,
            child: SeedImageFrame(onRemove: () => deletes++),
          ),
        ),
      );
      final frame = tester.getRect(find.byType(SeedImageFrame));
      expect(tester.getRect(find.byType(SeedPressable)), frame);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Delete image')).rect.size,
        frame.size,
      );
      await tester.tapAt(frame.centerLeft.translate(2, 0));
      await tester.tapAt(frame.centerLeft.translate(-1, 0));
      expect(deletes, 1);
    });
  });
}

class _PendingImage extends ImageProvider<_PendingImage> {
  final frame = Completer<ImageInfo>();

  @override
  Future<_PendingImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _PendingImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(frame.future);
}

class _ControlledImage extends ImageProvider<_ControlledImage> {
  final stream = _ControlledStream();

  @override
  Future<_ControlledImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _ControlledImage key,
    ImageDecoderCallback decode,
  ) => stream;
}

class _ControlledStream extends ImageStreamCompleter {
  void emit(ui.Image pixel) => setImage(ImageInfo(image: pixel.clone()));

  void fail(String error) => reportError(exception: error, silent: true);
}

ui.Image _solidPixel(Color color) {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(color, BlendMode.src);
  final picture = recorder.endRecording();
  try {
    return picture.toImageSync(1, 1);
  } finally {
    picture.dispose();
  }
}
