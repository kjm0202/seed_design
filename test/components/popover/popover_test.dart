import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

import 'package:flutter/semantics.dart';

Future<void> mount(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(900, 700),
  EdgeInsets padding = EdgeInsets.zero,
  bool dark = false,
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  final theme = dark
      ? SeedThemeData.dark(fontFamily: seedTestFontFamily)
      : SeedThemeData.light(fontFamily: seedTestFontFamily);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('ko'),
      supportedLocales: const [Locale('en'), Locale('ko')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: theme.toThemeData(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          padding: padding,
          viewPadding: padding,
          textScaler: TextScaler.linear(scale),
        ),
        child: child!,
      ),
      home: Scaffold(body: child),
    ),
  );
  await tester.pumpAndSettle();
}

class Probe extends StatefulWidget {
  const Probe({super.key, required this.onMount, required this.onDispose});
  final VoidCallback onMount, onDispose;
  @override
  State<Probe> createState() => _ProbeState();
}

class _ProbeState extends State<Probe> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SeedTextField(label: '메모');
}

void main() {
  testWidgets('dialog route supplies close and branded action defaults', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppCentered(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showSeedPopover<void>(
              context: context,
              anchorRect: const Rect.fromLTWH(350, 80, 100, 40),
              builder: (_) => const SeedPopover(
                titleText: 'Route content',
                showCloseButton: true,
                footer: SeedPopoverAction(label: 'Done'),
              ),
            ),
            child: const Text('Launch'),
          ),
        ),
      ),
    );
    for (final target in [
      find.byIcon(Icons.close_rounded),
      find.text('Done'),
    ]) {
      await tester.tap(find.text('Launch'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SeedButton>(find.byType(SeedButton)).variant,
        SeedButtonVariant.brandSolid,
      );
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(find.text('Route content'), findsNothing);
      expect(find.text('Launch'), findsOneWidget);
    }
  });

  testWidgets('narrow popovers retain body and tappable footer bounds', (
    tester,
  ) async {
    var taps = 0;
    for (final width in [44.0, 80.0, 160.0]) {
      await mount(
        tester,
        Center(
          child: SizedBox(
            width: width,
            child: SeedPopover(
              titleText: 'A',
              body: const Text('B'),
              footer: LayoutBuilder(
                builder: (_, constraints) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => taps++,
                  child: const SizedBox(key: ValueKey('footer'), height: 40),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.text('A')).width, greaterThan(0));
      expect(tester.getSize(find.text('B')).width, greaterThan(0));
      final footer = tester.getRect(find.byKey(const ValueKey('footer')));
      expect(footer.width, width == 160 ? 112 : width.clamp(0, 72));
      final before = taps;
      await tester.tapAt(footer.centerLeft + const Offset(2, 0));
      await tester.tapAt(footer.centerRight - const Offset(2, 0));
      expect(taps, before + 2);
    }
  });

  testWidgets('a narrow header leaves room for the close button', (
    tester,
  ) async {
    var closed = false;
    await mount(
      tester,
      Center(
        child: SizedBox(
          width: 80,
          child: SeedPopover(titleText: 'Title', onClose: () => closed = true),
        ),
      ),
      scale: 1.5,
    );
    final icon = find.byIcon(Icons.close_rounded);
    expect(
      tester.getBottomLeft(icon).dy,
      lessThan(tester.getTopLeft(find.text('Title')).dy),
    );
    await tester.tap(icon);
    expect(closed, isTrue);
  });

  testWidgets(
    'footer contributes to auto width and body has its own viewport',
    (tester) async {
      await tester.pumpWidget(
        seedAppCentered(
          SeedPopover(
            titleText: 'Card',
            bodyPaddingX: 10,
            bodyMaxHeight: 80,
            body: Text(List.filled(18, 'line').join('\n')),
            footer: const SizedBox(width: 360, height: 40),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final viewport = find.byType(SeedScrollArea);
      expect(tester.getSize(find.byType(SeedPopover)).width, 408);
      expect(tester.getSize(viewport), const Size(388, 80));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      final scroll = find.descendant(
        of: viewport,
        matching: find.byType(Scrollable),
      );
      expect(
        tester.state<ScrollableState>(scroll).position.pixels,
        greaterThan(0),
      );
    },
  );

  testWidgets('Tab enters the content before controls when autofocus is off', (
    tester,
  ) async {
    final trigger = FocusNode();
    final action = FocusNode();
    addTearDown(trigger.dispose);
    addTearDown(action.dispose);
    await tester.pumpWidget(
      seedAppCentered(
        SeedPopoverTrigger(
          defaultOpen: true,
          autoFocus: false,
          triggerBuilder: (_, _, toggle) => TextButton(
            focusNode: trigger,
            onPressed: toggle,
            child: const Text('Open'),
          ),
          builder: (_) => TextButton(
            focusNode: action,
            onPressed: () {},
            child: const Text('Action'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    trigger.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(trigger.hasFocus, isFalse);
    expect(action.hasFocus, isFalse);
    expect(FocusManager.instance.primaryFocus?.context, isNotNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(action.hasPrimaryFocus, isTrue);
  });

  group('layout', () {
    setUpAll(loadSeedTestFonts);

    testWidgets(
      'popover uses actual dimensions and global anchor coordinates within safe areas',
      (tester) async {
        addTearDown(tester.view.reset);
        const triggerKey = ValueKey('popover-trigger');
        const contentKey = ValueKey('popover-content');
        for (final (screen, padding, anchorOffset, contentSize) in [
          (
            const Size(390, 844),
            const EdgeInsets.only(top: 59, bottom: 34),
            const Offset(20, 150),
            const Size(320, 120),
          ),
          (
            const Size(390, 844),
            const EdgeInsets.only(top: 59, bottom: 34),
            const Offset(240, 650),
            const Size(320, 180),
          ),
          (
            const Size(900, 700),
            const EdgeInsets.only(left: 18, right: 74, top: 24),
            const Offset(700, 200),
            const Size(480, 260),
          ),
          (
            const Size(320, 700),
            const EdgeInsets.only(top: 44, bottom: 24),
            const Offset(20, 300),
            const Size(480, 450),
          ),
        ]) {
          await mount(
            tester,
            Builder(
              builder: (context) => Stack(
                children: [
                  Positioned(
                    left: anchorOffset.dx,
                    top: anchorOffset.dy,
                    child: SizedBox(
                      width: 100,
                      height: 40,
                      child: TextButton(
                        key: triggerKey,
                        onPressed: () {
                          final box = tester.renderObject<RenderBox>(
                            find.byKey(triggerKey),
                          );
                          showSeedPopover<void>(
                            context: context,
                            anchorRect:
                                box.localToGlobal(Offset.zero) & box.size,
                            builder: (_) => SizedBox(
                              key: contentKey,
                              width: contentSize.width,
                              height: contentSize.height,
                            ),
                          );
                        },
                        child: const Text('Open'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            size: screen,
            padding: padding,
          );
          final anchor = tester.getRect(find.byKey(triggerKey));
          await tester.tap(find.byKey(triggerKey));
          await tester.pumpAndSettle();
          final popup = tester.getRect(find.byKey(contentKey));
          final safeBounds = Rect.fromLTRB(
            padding.left + 16,
            padding.top + 16,
            screen.width - padding.right - 16,
            screen.height - padding.bottom - 16,
          );
          final below = safeBounds.bottom - anchor.bottom - 8;
          final above = anchor.top - safeBounds.top - 8;
          if (popup.height <= below || below >= above) {
            expect(popup.top - anchor.bottom, closeTo(8, 0.01));
          } else {
            expect(anchor.top - popup.bottom, closeTo(8, 0.01));
          }
          expect(popup.left, greaterThanOrEqualTo(safeBounds.left));
          expect(popup.right, lessThanOrEqualTo(safeBounds.right));
          expect(popup.top, greaterThanOrEqualTo(safeBounds.top));
          expect(popup.bottom, lessThanOrEqualTo(safeBounds.bottom));
          expect(
            popup.center.dx,
            closeTo(
              anchor.center.dx.clamp(
                safeBounds.left + popup.width / 2,
                safeBounds.right - popup.width / 2,
              ),
              0.01,
            ),
          );
          expect(tester.takeException(), isNull);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(find.byKey(contentKey), findsNothing);
        }
      },
    );
  });

  group('content lifetime', () {
    for (final lazy in [false, true]) {
      for (final unmount in [false, true]) {
        testWidgets(
          'Popover lazy=$lazy unmount=$unmount controls real content lifetime',
          (tester) async {
            var mounts = 0, disposals = 0;
            final controller = SeedOverlayController();
            addTearDown(controller.dispose);
            await tester.pumpWidget(
              seedApp(
                SeedPopoverTrigger(
                  controller: controller,
                  lazyMount: lazy,
                  unmountOnExit: unmount,
                  triggerBuilder: (_, _, toggle) =>
                      TextButton(onPressed: toggle, child: const Text('open')),
                  builder: (ctx) => SeedPopover(
                    body: Probe(
                      onMount: () => mounts++,
                      onDispose: () => disposals++,
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(mounts, lazy ? 0 : 1);
            expect(find.text('메모'), findsNothing);
            controller.open();
            await tester.pumpAndSettle();
            expect(mounts, 1);
            await tester.tap(find.byType(EditableText));
            await tester.pumpAndSettle();
            expect(
              tester
                  .widget<EditableText>(find.byType(EditableText))
                  .focusNode
                  .canRequestFocus,
              isTrue,
              reason: 'eager content must become focusable when opened',
            );
            expect(
              tester
                  .widget<EditableText>(find.byType(EditableText))
                  .focusNode
                  .hasFocus,
              isTrue,
            );
            await tester.enterText(find.byType(EditableText), 'keep me');
            expect(
              tester
                  .widget<EditableText>(find.byType(EditableText))
                  .controller
                  .text,
              'keep me',
              reason: 'entered before close',
            );
            controller.close();
            await tester.pumpAndSettle();
            expect(disposals, unmount ? 1 : 0);
            expect(find.text('메모'), findsNothing);
            controller.open();
            await tester.pumpAndSettle();
            expect(mounts, unmount ? 2 : 1);
            expect(controller.isOpen, isTrue, reason: 'reopened');
            expect(find.text('메모'), findsOneWidget, reason: 'visible again');
            expect(
              find.text('keep me'),
              unmount ? findsNothing : findsOneWidget,
            );
            await tester.pumpWidget(const SizedBox());
          },
        );
      }
    }
  });

  group('structure', () {
    Widget seedApp(Widget child, {bool isDark = false}) {
      return MaterialApp(
        theme: (isDark ? SeedThemeData.dark() : SeedThemeData.light())
            .toThemeData(),
        home: Scaffold(body: Center(child: child)),
      );
    }

    testWidgets(
      'SeedPopover renders structured Header, Body, Footer, and 52px close button',
      (tester) async {
        var closed = false;
        await tester.pumpWidget(
          seedApp(
            SeedPopover(
              titleText: '알림',
              descriptionText: '자세한 내용입니다.',
              body: const Text('본문 내용'),
              footer: const Text('하단 액션'),
              onClose: () => closed = true,
            ),
          ),
        );

        expect(find.text('알림'), findsOneWidget);
        expect(find.text('자세한 내용입니다.'), findsOneWidget);
        expect(find.text('본문 내용'), findsOneWidget);
        expect(find.text('하단 액션'), findsOneWidget);

        final closeFinder = find.byIcon(Icons.close_rounded);
        expect(closeFinder, findsOneWidget);
        await tester.tap(closeFinder);
        expect(closed, isTrue);

        final animatedContainer = tester.widget<AnimatedContainer>(
          find
              .ancestor(
                of: closeFinder,
                matching: find.byType(AnimatedContainer),
              )
              .first,
        );
        expect(animatedContainer.constraints?.maxWidth, 52.0);
        expect(animatedContainer.constraints?.maxHeight, 52.0);
      },
    );
  });

  group('focus-out', () {
    setUpAll(loadSeedTestFonts);

    // React headless Popover.tsx:174-189 uses
    // closeOnFocusOut={api.closeOnInteractOutside}, so an explicitly persistent
    // popover must not disappear merely because another control gains focus.
    for (final viewport in [const Size(390, 844), const Size(800, 800)]) {
      testWidgets(
        'Popover outside interaction opt-out preserves content on focus-out $viewport',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = viewport;
          addTearDown(tester.view.reset);
          final outside = FocusNode(debugLabel: 'outside control');
          final controller = SeedOverlayController();
          addTearDown(outside.dispose);
          addTearDown(controller.dispose);
          final reasons = <SeedOverlayDismissReason>[];

          await tester.pumpWidget(
            MaterialApp(
              theme: SeedThemeData.light(fontFamily: seedTestFontFamily)
                  .toThemeData(),
              home: Scaffold(
                body: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 80),
                    SeedPopoverTrigger(
                      controller: controller,
                      closeOnInteractOutside: false,
                      onOpenChange: (open, reason) {
                        if (!open) reasons.add(reason);
                      },
                      triggerBuilder: (context, open, toggle) => TextButton(
                        onPressed: toggle,
                        child: const Text('Toggle persistent popover'),
                      ),
                      builder: (context) => const SeedPopover(
                        titleText: 'Persistent popup',
                        body: SizedBox(
                          height: 90,
                          child: Text('Popover body remains mounted'),
                        ),
                      ),
                    ),
                    TextButton(
                      focusNode: outside,
                      onPressed: () {},
                      child: const Text('Outside focusable'),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.tap(find.text('Toggle persistent popover'));
          await tester.pumpAndSettle();
          expect(controller.isOpen, isTrue);
          expect(find.text('Persistent popup'), findsOneWidget);

          outside.requestFocus();
          await tester.pumpAndSettle();
          expect(outside.hasFocus, isTrue);
          expect(controller.isOpen, isTrue);
          expect(find.text('Persistent popup'), findsOneWidget);
          expect(reasons, isEmpty);

          // The Escape path remains independently dismissible when focus returns
          // to the popup, without reusing the earlier Shift+Tab boundary fix.
          await tester.tap(find.text('Toggle persistent popover'));
          await tester.pumpAndSettle();
          expect(controller.isOpen, isFalse);
          expect(reasons.single, SeedOverlayDismissReason.trigger);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'Popover explicit focus-out override remains effective $viewport',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = viewport;
          addTearDown(tester.view.reset);
          final controller = SeedOverlayController();
          final outsider = FocusNode();
          addTearDown(controller.dispose);
          addTearDown(outsider.dispose);
          final reasons = <SeedOverlayDismissReason>[];
          await tester.pumpWidget(
            MaterialApp(
              theme: SeedThemeData.light(fontFamily: seedTestFontFamily)
                  .toThemeData(),
              home: Scaffold(
                body: Column(
                  children: [
                    SeedPopoverTrigger(
                      controller: controller,
                      closeOnInteractOutside: false,
                      closeOnFocusOut: true,
                      onOpenChange: (open, reason) {
                        if (!open) reasons.add(reason);
                      },
                      triggerBuilder: (context, open, toggle) => TextButton(
                        onPressed: toggle,
                        child: const Text('Explicit focus policy'),
                      ),
                      builder: (context) => const SeedPopover(
                        titleText: 'Explicit focus popup',
                        body: SizedBox(
                          height: 70,
                          child: Text('Keyboard content'),
                        ),
                      ),
                    ),
                    TextButton(
                      focusNode: outsider,
                      onPressed: () {},
                      child: const Text('Next focus'),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.tap(find.text('Explicit focus policy'));
          await tester.pumpAndSettle();
          expect(controller.isOpen, isTrue);
          outsider.requestFocus();
          await tester.pumpAndSettle();
          expect(controller.isOpen, isFalse);
          expect(reasons, [SeedOverlayDismissReason.focusOut]);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
  testWidgets('dialog name comes from the rendered title only', (tester) async {
    final semantics = tester.ensureSemantics();
    Widget build(SeedPopover popover) => MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      home: Scaffold(body: Center(child: popover)),
    );
    await tester.pumpWidget(
      build(const SeedPopover(title: Text('Visible'), titleText: 'Hidden')),
    );
    expect(find.text('Visible'), findsOneWidget);
    expect(find.bySemanticsLabel('Hidden'), findsNothing);

    await tester.pumpWidget(build(const SeedPopover(titleText: 'Shown')));
    final dialog = tester.getSemantics(find.byType(SeedPopover));
    expect(dialog.label, 'Shown');
    semantics.dispose();
  });

  group('programmatic open while focus is elsewhere', () {
    setUpAll(loadSeedTestFonts);

    // Regression: with autoFocus: false the overlay scope never takes focus,
    // so the focus-change notification fired when the scope becomes focusable
    // on open must not count as a focus-out while an outside TextField keeps
    // focus.
    testWidgets(
      'Popover autoFocus=false opened by controller stays open while an outside TextField keeps focus',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);
        final controller = SeedOverlayController();
        final outside = FocusNode(debugLabel: 'outside text field');
        addTearDown(controller.dispose);
        addTearDown(outside.dispose);
        final reasons = <SeedOverlayDismissReason>[];

        await tester.pumpWidget(
          MaterialApp(
            theme: SeedThemeData.light(fontFamily: seedTestFontFamily)
                .toThemeData(),
            home: Scaffold(
              body: Column(
                children: [
                  const SizedBox(height: 120),
                  SeedPopoverTrigger(
                    controller: controller,
                    autoFocus: false,
                    onOpenChange: (open, reason) {
                      if (!open) reasons.add(reason);
                    },
                    triggerBuilder: (context, open, toggle) => TextButton(
                      onPressed: toggle,
                      child: const Text('Programmatic popover'),
                    ),
                    builder: (context) => const SeedPopover(
                      titleText: 'Programmatic popup',
                      body: Text('Opened from the controller'),
                    ),
                  ),
                  const SizedBox(height: 200),
                  TextField(focusNode: outside),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (var cycle = 0; cycle < 3; cycle++) {
          outside.requestFocus();
          await tester.pump();
          expect(outside.hasFocus, isTrue, reason: 'cycle $cycle');

          controller.open();
          for (var i = 0; i < 32; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          expect(controller.isOpen, isTrue, reason: 'cycle $cycle');
          expect(
            find.text('Programmatic popup'),
            findsOneWidget,
            reason: 'cycle $cycle',
          );
          expect(outside.hasFocus, isTrue, reason: 'cycle $cycle');
          expect(reasons, isEmpty, reason: 'cycle $cycle');

          controller.close();
          await tester.pumpAndSettle();
          expect(controller.isOpen, isFalse, reason: 'cycle $cycle');
          expect(find.text('Programmatic popup'), findsNothing);
          reasons.clear();
        }
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('dialog description', () {
    testWidgets('popover dialog exposes the rendered description on entry', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        seedAppCentered(
          const SeedPopover(titleText: 'Title', descriptionText: 'Description'),
        ),
      );
      var data = tester
          .getSemantics(find.byType(SeedPopover))
          .getSemanticsData();
      expect(data.role, SemanticsRole.dialog);
      expect(data.label, 'Title');
      expect(data.hint, 'Description');
      await tester.pumpWidget(
        seedAppCentered(
          const SeedPopover(
            titleText: 'Title',
            description: Text('Rendered'),
            descriptionText: 'Hidden',
          ),
        ),
      );
      data = tester.getSemantics(find.byType(SeedPopover)).getSemanticsData();
      expect(data.hint, 'Rendered');
      handle.dispose();
    });
  });

  testWidgets('popover opened by touch restores trigger focus on Escape', (
    tester,
  ) async {
    final trigger = FocusNode();
    addTearDown(trigger.dispose);
    await tester.pumpWidget(
      seedAppCentered(
        SeedPopoverTrigger(
          triggerBuilder: (_, _, toggle) => SeedPressable(
            focusNode: trigger,
            onTap: toggle,
            child: const Text('Open'),
          ),
          builder: (_) => const SeedPopover(titleText: 'Popup'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(trigger.hasFocus, isFalse);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Popup'), findsOneWidget);
    expect(trigger.hasFocus, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Popup'), findsNothing);
    expect(trigger.hasPrimaryFocus, isTrue);
  });
}
