import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seed_design_example/main.dart' as app;
import 'package:seed_design_example/stackflow_spa/spa_history_browser_stub.dart'
    if (dart.library.js_interop) 'package:seed_design_example/stackflow_spa/spa_history_browser_web.dart'
    as browser;
import 'package:seed_design_example/stackflow_spa/spa_routes.dart';
import 'package:seed_design_example/stackflow_spa/stackflow_spa.dart';
import 'package:flutter/widgets.dart';

void main() {
  // Official app-screen.css: `seed-app-screen__dim` is part of the entering
  // AppScreen and sits under its layer. A modal Activity (BottomSheet) has no
  // AppScreen, so nothing may darken the page under its own backdrop.
  testWidgets('AppScreen dim belongs to the entering Activity', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const StackflowSpaApp());
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pushNamed('/tabs');
    await tester.pumpAndSettle();
    navigator.pushNamed('/bottom-sheet');
    await tester.pumpAndSettle();

    final dims = find.byType(SpaActivityDim, skipOffstage: false);
    expect(dims, findsWidgets);
    final owners = dims.evaluate().map((e) => ModalRoute.of(e)!.settings.name);
    expect(owners, contains('/tabs'));
    expect(owners, isNot(contains('/bottom-sheet')));
    for (final element in dims.evaluate()) {
      final dim = element.widget as SpaActivityDim;
      final route = ModalRoute.of(element)!;
      // Pushing a modal must leave the settled Activity's dim unchanged.
      expect(route.animation!.isCompleted, isTrue);
      expect(dim.animation.value, 1);
      // The page is painted over the dim, so a settled Activity hides it.
      final stack = tester.widget<Stack>(
        find
            .descendant(
              of: find.byWidget(dim, skipOffstage: false),
              matching: find.byType(Stack, skipOffstage: false),
            )
            .first,
      );
      expect(stack.children.first, isA<Positioned>());
      expect(stack.children.last, isNot(isA<Positioned>()));
    }
    expect(tester.takeException(), isNull);
  });
  for (final agent in ['Android', 'iPhone']) {
    testWidgets(
      'Android fade follows its own timing and viewport offsets on $agent',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          StackflowSpaApp(debugBrowserUserAgentOverride: agent),
        );
        await tester.pumpAndSettle();
        final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
        nav.pushNamed(
          '/tabs',
          arguments: {'transitionStyle': 'fadeFromBottomAndroid'},
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1));
        final dim = find.byElementPredicate(
          (e) =>
              e.widget is SpaActivityDim &&
              ModalRoute.of(e)?.settings.name == '/tabs',
        );
        final fades = find.descendant(
          of: dim,
          matching: find.byType(FadeTransition),
        );
        final gradient = find
            .descendant(of: fades.first, matching: find.byType(DecoratedBox))
            .first;
        void checkFrame(double opacity) {
          expect(
            tester.widget<SpaActivityDim>(dim).animation.value,
            closeTo(opacity, 0.003),
          );
          expect(
            tester.widget<FadeTransition>(fades.at(1)).opacity.value,
            closeTo(opacity, 0.003),
          );
          expect(tester.getRect(gradient).height, 160);
          expect(
            tester.getTopLeft(gradient).dy,
            closeTo(-844 * .08 * (1 - opacity), .25),
          );
          expect(
            tester.getTopLeft(fades.at(1)).dy,
            closeTo(844 * .08 * (1 - opacity), .25),
          );
        }

        checkFrame(const Cubic(.23, .1, .32, 1).transform(1 / 300));
        await tester.pump(const Duration(milliseconds: 149));
        checkFrame(const Cubic(.23, .1, .32, 1).transform(.5));
        await tester.pumpAndSettle();
        checkFrame(1);
        nav.pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 75));
        checkFrame(.5);
        await tester.pump(const Duration(milliseconds: 75));
        expect(
          dim.evaluate().isEmpty ||
              tester.widget<SpaActivityDim>(dim).animation.value == 0,
          isTrue,
        );
        await tester.pumpAndSettle();
        expect(dim, findsNothing);
        expect(find.text('Home'), findsOneWidget);
      },
    );
  }

  testWidgets('fadeIn exits in 150ms without a dim or slide', (tester) async {
    await tester.pumpWidget(
      const StackflowSpaApp(debugBrowserUserAgentOverride: 'iPhone'),
    );
    await tester.pumpAndSettle();
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.pushNamed('/tabs', arguments: {'transitionStyle': 'fadeIn'});
    await tester.pumpAndSettle();
    final fades = find.byElementPredicate(
      (e) =>
          e.widget is FadeTransition &&
          ModalRoute.of(e)?.settings.name == '/tabs',
    );
    final fade = fades.first;
    final layer = tester.widget<FadeTransition>(fade);
    final original = tester.getRect(fade);
    nav.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(layer.opacity.value, closeTo(1 - Curves.easeIn.transform(.5), .001));
    expect(tester.getRect(fade), original);
    expect(
      find
          .byType(SpaActivityDim)
          .evaluate()
          .map((e) => ModalRoute.of(e)?.settings.name),
      isNot(contains('/tabs')),
    );
    await tester.pump(const Duration(milliseconds: 75));
    expect(layer.opacity.value, 0);
    await tester.pumpAndSettle();
    expect(fades, findsNothing);
    expect(find.text('Home'), findsOneWidget);
  });

  for (final width in [390.0, 800.0]) {
    testWidgets(
      'ordinary Activity scrollport respects both side safe insets $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(left: 24, right: 32);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const StackflowSpaApp());
        await tester.pumpAndSettle();
        tester
            .state<NavigatorState>(find.byType(Navigator).first)
            .pushNamed('/list-item');
        await tester.pumpAndSettle();
        final list = tester.getRect(
          find
              .ancestor(
                of: find.text('none-title-none'),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(list.left, closeTo(24, 1));
        expect(list.right, closeTo(width - 32, 1));
        expect(tester.takeException(), isNull);
      },
    );
  }
  group('entrypoint', () {
    testWidgets(
      browser.supportsBrowserBack
          ? 'browser callbacks launch the Stackflow SPA without changing the test URL'
          : 'default entrypoint launches the Stackflow SPA',
      (tester) async {
        final initialUrl = Uri.base;
        if (browser.supportsBrowserBack) {
          // The test iframe has no deployment base href. Leave its URL strategy
          // alone and launch the same root with the real browser integrations.
          runApp(
            StackflowSpaApp(
              onBrowserBack: browser.goBack,
              previewObserver: browser.createPreviewObserver(),
            ),
          );
        } else {
          app.main();
        }
        await tester.pumpAndSettle();

        expect(Uri.base, initialUrl);
        expect(find.byType(StackflowSpaApp), findsOneWidget);
        expect(find.text('Home'), findsOneWidget);
        expect(find.text('App Bar 슬롯과 긴 제목'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  // Android reports a 0x0 view for the first frame(s) before the surface is
  // sized. The Home grid must survive that frame and lay out normally after.
  testWidgets('Home builds through a zero-size first frame', (tester) async {
    tester.view.physicalSize = Size.zero;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const StackflowSpaApp());
    await tester.pump();
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(852, 883);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Home'), findsWidgets);
  });
}
