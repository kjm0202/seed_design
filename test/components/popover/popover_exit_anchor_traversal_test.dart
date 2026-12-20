import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _host(Widget child) => MaterialApp(
  theme: SeedThemeData.light().toThemeData(),
  home: Scaffold(body: Center(child: child)),
);

Widget _trigger(BuildContext context, bool open, VoidCallback toggle) =>
    TextButton(onPressed: toggle, child: const Text('Open popover'));

void main() {
  testWidgets(
    'open popover repositions after padding or safe area changes without resizing',
    (tester) async {
      const popup = Key('card');
      final geometry = ValueNotifier((safe: 0.0, gap: 16.0));
      addTearDown(geometry.dispose);
      await tester.pumpWidget(
        _host(
          Align(
            alignment: Alignment.centerLeft,
            child: ValueListenableBuilder(
              valueListenable: geometry,
              builder: (context, value, _) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(padding: EdgeInsets.only(left: value.safe)),
                child: SeedPopoverTrigger(
                  defaultOpen: true,
                  autoFocus: false,
                  overflowPadding: value.gap,
                  triggerBuilder: (_, _, _) =>
                      const SizedBox(width: 90, height: 40),
                  builder: (_) =>
                      const SizedBox(key: popup, width: 100, height: 30),
                ),
              ),
            ),
          ),
        ),
      );
      for (final value in [
        (safe: 0.0, gap: 16.0),
        (safe: 0.0, gap: 30.0),
        (safe: 44.0, gap: 30.0),
      ]) {
        geometry.value = value;
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(find.byKey(popup)).dx, value.safe + value.gap);
      }
    },
  );

  testWidgets('closing popover follows its scrolling anchor until exit', (
    tester,
  ) async {
    final scroll = ScrollController();
    final controller = SeedOverlayController()..open();
    addTearDown(scroll.dispose);
    addTearDown(controller.dispose);
    const popup = Key('card');
    await tester.pumpWidget(
      _host(
        SingleChildScrollView(
          controller: scroll,
          child: Column(
            children: [
              const SizedBox(height: 200),
              SeedPopoverTrigger(
                controller: controller,
                autoFocus: false,
                triggerBuilder: _trigger,
                builder: (_) =>
                    const SizedBox(key: popup, width: 100, height: 30),
              ),
              const SizedBox(height: 800),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final initial = tester.getCenter(find.byKey(popup)).dy;
    controller.close();
    await tester.pump();
    scroll.jumpTo(60);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.getCenter(find.byKey(popup)).dy, closeTo(initial - 60, 2));
    expect(find.byKey(popup).hitTestable(), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byKey(popup), findsNothing);
  });

  testWidgets('exiting action stays mounted without input or semantics', (
    tester,
  ) async {
    final controller = SeedOverlayController();
    addTearDown(controller.dispose);
    final dismissals = <SeedOverlayDismissReason>[];
    late void Function(SeedOverlayDismissReason) close;
    var submissions = 0;
    await tester.pumpWidget(
      _host(
        SeedPopoverTrigger(
          controller: controller,
          triggerBuilder: _trigger,
          closeOnInteractOutside: false,
          onOpenChange: (open, reason) {
            if (!open) dismissals.add(reason);
          },
          builder: (context) {
            close = SeedOverlayScope.maybeOf(context)!.close;
            return SeedPopoverAction(
              label: 'Submit once',
              onPressed: () => submissions++,
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Open popover'));
    await tester.pumpAndSettle();
    final action = find.text('Submit once');
    final accessibleAction = find.semantics.byLabel('Submit once');
    expect(accessibleAction, findsOneWidget);
    final position = tester.getCenter(action);

    await tester.tapAt(position);
    expect(controller.isOpen, isFalse);
    await tester.tapAt(position);
    close(SeedOverlayDismissReason.action);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(action, findsOneWidget);
    expect(action.hitTestable(), findsNothing);
    expect(accessibleAction, findsNothing);
    await tester.tapAt(position);
    await tester.pumpAndSettle();

    expect(submissions, 1);
    expect(dismissals, [SeedOverlayDismissReason.action]);
    expect(action, findsNothing);
    expect(find.text('Submit once', skipOffstage: false), findsOneWidget);

    await tester.tap(find.text('Open popover'));
    await tester.pumpAndSettle();
    expect(action.hitTestable(), findsOneWidget);
    expect(accessibleAction, findsOneWidget);
  });

  testWidgets('a maxWidth below the default minimum caps both paths', (
    tester,
  ) async {
    const card = ValueKey('narrow popover');
    for (final body in <Widget>[const Text('Short body'), const SizedBox()]) {
      await tester.pumpWidget(
        _host(
          SeedPopover(key: card, titleText: 'Short', maxWidth: 240, body: body),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byKey(card)).width, 240);
    }

    await tester.pumpWidget(
      _host(const SeedPopover(key: card, titleText: 'Short', maxWidth: 360)),
    );
    expect(tester.getSize(find.byKey(card)).width, 320);
  });

  testWidgets('rejected closes keep routing Escape without a rebuild', (
    tester,
  ) async {
    final outside = FocusNode();
    addTearDown(outside.dispose);
    final changes = <(bool, SeedOverlayDismissReason)>[];
    var builds = 0;
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SeedPopoverTrigger(
              open: true,
              autoFocus: false,
              closeOnFocusOut: false,
              triggerBuilder: _trigger,
              // ignore: deprecated_member_use
              onOpenChanged: (open, reason) => changes.add((open, reason)),
              builder: (_) {
                builds++;
                return const SeedPopover(titleText: 'Controlled popup');
              },
            ),
            const SizedBox(height: 120),
            TextButton(
              focusNode: outside,
              onPressed: () {},
              child: const Text('Outside focus'),
            ),
          ],
        ),
      ),
    );
    outside.requestFocus();
    await tester.pumpAndSettle();
    final settledBuilds = builds;

    for (final count in [1, 2]) {
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(
        changes,
        List.filled(count, (false, SeedOverlayDismissReason.escapeKey)),
      );
      expect(find.text('Controlled popup').hitTestable(), findsOneWidget);
      expect(outside.hasPrimaryFocus, isTrue);
      expect(builds, settledBuilds);
    }
  });

  testWidgets('open popover follows scaled and rotated anchor bounds', (
    tester,
  ) async {
    const anchor = ValueKey('transformed anchor');
    const popup = ValueKey('positioned popover');
    final transform = ValueNotifier(Matrix4.identity());
    addTearDown(transform.dispose);
    await tester.pumpWidget(
      _host(
        ValueListenableBuilder(
          valueListenable: transform,
          builder: (_, matrix, child) => Transform(
            transform: matrix,
            alignment: Alignment.topLeft,
            child: child,
          ),
          child: SeedPopoverTrigger(
            defaultOpen: true,
            autoFocus: false,
            side: SeedOverlaySide.bottom,
            align: SeedOverlayAlign.start,
            flip: false,
            slide: false,
            anchor: const SizedBox(key: anchor, width: 100, height: 40),
            triggerBuilder: (_, _, _) => const SizedBox.shrink(),
            builder: (_) => const SizedBox(key: popup, width: 100, height: 30),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final origin = tester.getTopLeft(find.byKey(anchor));
    for (final (matrix, expectedLeft, expectedBottom) in [
      (Matrix4.identity(), 0.0, 40.0),
      (Matrix4.diagonal3Values(2, 2, 1), 0.0, 80.0),
      (Matrix4.rotationZ(math.pi / 4), -40 / math.sqrt2, 140 / math.sqrt2),
    ]) {
      transform.value = matrix;
      await tester.pumpAndSettle();
      final topLeft = tester.getTopLeft(find.byKey(popup));
      expect(topLeft.dx - origin.dx, closeTo(expectedLeft, .01));
      expect(topLeft.dy - origin.dy, closeTo(expectedBottom + 8, .01));
    }
  });

  testWidgets('scrolled body shows a divider only below a header', (
    tester,
  ) async {
    for (final hasHeader in [false, true]) {
      await tester.pumpWidget(
        _host(
          SeedPopover(
            key: ValueKey(hasHeader),
            titleText: hasHeader ? 'Header' : null,
            maxHeight: 240,
            body: const SizedBox(height: 600),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final area = find.byType(SeedScrollArea);
      final divider = find.descendant(
        of: area,
        matching: find.byType(SeedDivider),
      );
      expect(divider, findsNothing);
      expect(
        tester.widget<SeedScrollFog>(find.byType(SeedScrollFog)).linear,
        isTrue,
      );
      await tester.drag(area, const Offset(0, -60));
      await tester.pumpAndSettle();
      final scrollable = find.descendant(
        of: area,
        matching: find.byType(Scrollable),
      );
      expect(
        tester.state<ScrollableState>(scrollable).position.pixels,
        greaterThan(0),
      );
      expect(divider, hasHeader ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('footerless card adds one bottom fog band on overflow', (
    tester,
  ) async {
    const card = ValueKey('footerless popover');
    const body = ValueKey('popover body');
    final height = ValueNotifier(20.0);
    addTearDown(height.dispose);
    for (final scrollBody in [true, false]) {
      await tester.pumpWidget(
        _host(
          SeedPopover(
            key: card,
            maxHeight: 120,
            scrollBody: scrollBody,
            body: ValueListenableBuilder(
              valueListenable: height,
              builder: (_, value, _) => SizedBox(key: body, height: value),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.byKey(card)).dy,
        tester.getBottomLeft(find.byKey(body)).dy,
      );
      expect(find.byType(SeedScrollFog), findsNothing);
    }

    await tester.pumpWidget(
      _host(
        SeedPopover(
          key: card,
          maxHeight: 120,
          body: ValueListenableBuilder(
            valueListenable: height,
            builder: (_, value, _) => SizedBox(key: body, height: value),
          ),
        ),
      ),
    );
    final inner = find.descendant(
      of: find.byType(SeedScrollArea),
      matching: find.byType(Scrollable),
    );
    double maxScrollExtent() =>
        tester.state<ScrollableState>(inner).position.maxScrollExtent;
    height.value = 200;
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(card)).height, 120);
    expect(find.byType(SeedScrollFog), findsOneWidget);
    expect(maxScrollExtent(), 200 - 120 + 48);

    height.value = 120;
    await tester.pumpAndSettle();
    expect(maxScrollExtent(), 0);
    expect(find.byType(SeedScrollFog), findsNothing);
  });

  testWidgets('Tab follows traversal policy and skips excluded nodes', (
    tester,
  ) async {
    final skipped = FocusNode(skipTraversal: true);
    final blocked = FocusNode();
    final disabled = FocusNode();
    final first = FocusNode();
    final last = FocusNode();
    final outside = FocusNode();
    for (final node in [skipped, blocked, disabled, first, last, outside]) {
      addTearDown(node.dispose);
    }
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SeedPopoverTrigger(
              triggerBuilder: _trigger,
              builder: (_) => SeedPopover(
                body: FocusTraversalGroup(
                  policy: OrderedTraversalPolicy(),
                  child: Column(
                    children: [
                      Focus.withExternalFocusNode(
                        focusNode: skipped,
                        child: const Text('Programmatic focus only'),
                      ),
                      ExcludeFocus(
                        child: TextButton(
                          focusNode: blocked,
                          onPressed: () {},
                          child: const Text('Excluded by ancestor'),
                        ),
                      ),
                      TextButton(
                        focusNode: disabled,
                        onPressed: null,
                        child: const Text('Disabled'),
                      ),
                      FocusTraversalOrder(
                        order: const NumericFocusOrder(2),
                        child: TextButton(
                          focusNode: last,
                          onPressed: () {},
                          child: const Text('Last in keyboard order'),
                        ),
                      ),
                      FocusTraversalOrder(
                        order: const NumericFocusOrder(1),
                        child: TextButton(
                          focusNode: first,
                          onPressed: () {},
                          child: const Text('First in keyboard order'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 200),
            TextButton(
              focusNode: outside,
              onPressed: () {},
              child: const Text('After the popover'),
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Open popover'));
    await tester.pumpAndSettle();
    expect(skipped.canRequestFocus, isTrue);
    expect(blocked.canRequestFocus, isFalse);
    expect(disabled.canRequestFocus, isFalse);

    Future<void> tabTo(FocusNode target) async {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(target.hasPrimaryFocus, isTrue);
    }

    await tabTo(first);
    await tabTo(last);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tabTo(first);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tabTo(last);
    await tabTo(outside);
  });
}
