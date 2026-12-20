import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

Future<void> _open(
  WidgetTester tester, {
  required List<SeedMenuItemData> items,
  String? title,
  String? description,
  String? cancelLabel,
  bool showCancelButton = true,
  bool closeOnSelect = true,
  NavigatorObserver? observer,
  Map<SeedLabel, String> labels = const {},
  Locale locale = const Locale('en'),
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ko')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: SeedThemeData.light().toThemeData(),
      navigatorObservers: [?observer],
      home: Scaffold(
        body: SeedLocalizations(
          labels: labels,
          child: Builder(
            builder: (context) => TextButton(
              onPressed: () => showSeedMenuSheet<void>(
                context: context,
                title: title,
                description: description,
                groups: [SeedMenuGroupData(items: items)],
                cancelLabel: cancelLabel,
                showCancelButton: showCancelButton,
                closeOnSelect: closeOnSelect,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

class _PopObserver extends NavigatorObserver {
  _PopObserver(this.events);

  final List<String> events;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    events.add('pop');
  }
}

void main() {
  testWidgets(
    'Escape and outside press can be changed independently while open',
    (tester) async {
      final reasons = <SeedOverlayDismissReason>[];
      for (final (escape, outside) in [
        (false, true),
        (true, false),
        (false, false),
        (true, true),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SeedMenuSheetTrigger(
                open: true,
                skipAnimation: true,
                closeOnEscape: escape,
                closeOnInteractOutside: outside,
                onOpenChange: (open, reason) {
                  if (!open) reasons.add(reason);
                },
                triggerBuilder: (_, _, _) => const SizedBox(),
                builder: (_) => const SeedMenuSheet(
                  title: 'Actions',
                  groups: [
                    SeedMenuGroupData(items: [SeedMenuItemData(label: 'Edit')]),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final barrier = tester.widget<AnimatedModalBarrier>(
          find.byType(AnimatedModalBarrier).last,
        );
        expect(barrier.dismissible, outside);
        expect(barrier.barrierSemanticsDismissible, outside);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(18, 18));
        await tester.pumpAndSettle();
        expect(reasons, [
          if (escape) SeedOverlayDismissReason.escapeKey,
          if (outside) SeedOverlayDismissReason.outside,
        ]);
        expect(find.text('Actions'), findsOneWidget);
        reasons.clear();
      }
    },
  );

  testWidgets(
    'standalone handle needs movement after opening and resets canceled presses',
    (tester) async {
      final events = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          navigatorObservers: [_PopObserver(events)],
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  PageRouteBuilder<void>(
                    transitionDuration: Duration.zero,
                    pageBuilder: (_, _, _) => const Scaffold(
                      body: Align(
                        alignment: Alignment.bottomCenter,
                        child: SeedMenuSheet(
                          title: 'Actions',
                          groups: [
                            SeedMenuGroupData(
                              items: [SeedMenuItemData(label: 'Edit')],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final bar = find.byWidgetPredicate(
        (widget) =>
            widget is AnimatedContainer && widget.constraints?.maxWidth == 36,
      );
      final start = tester.getCenter(bar);
      final canceled = await tester.startGesture(start);
      await canceled.moveBy(const Offset(0, 100));
      await canceled.cancel();
      if (kIsWeb) {
        final early = await tester.startGesture(start);
        await early.moveBy(const Offset(0, 100));
        await early.up();
        await tester.pump();
        expect(events, isEmpty);
      }
      final held = await tester.startGesture(start);
      await tester.pump(const Duration(milliseconds: 150));
      await held.moveBy(const Offset(0, 100));
      await held.up();
      await tester.pumpAndSettle();
      expect(events, ['pop']);
      expect(find.text('Open'), findsOneWidget);
    },
  );

  for (final swipeable in [true, false]) {
    testWidgets(
      'controlled sheet honors drag policy and sends one request (swipeable=$swipeable)',
      (tester) async {
        final requests = <SeedOverlayDismissReason>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SeedMenuSheetTrigger(
                open: true,
                skipAnimation: true,
                onOpenChange: (open, reason) {
                  if (!open) requests.add(reason);
                },
                triggerBuilder: (_, _, _) => const SizedBox(),
                builder: (_) => SeedMenuSheet(
                  swipeable: swipeable,
                  title: 'Actions',
                  groups: const [
                    SeedMenuGroupData(items: [SeedMenuItemData(label: 'Edit')]),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final sheet = tester.getRect(find.byType(SeedMenuSheet));
        final start = swipeable
            ? sheet.topCenter + const Offset(0, 8)
            : tester.getCenter(find.text('Actions'));
        if (kIsWeb && swipeable) {
          await tester.timedDragFrom(
            start,
            const Offset(0, 60),
            const Duration(milliseconds: 100),
          );
          await tester.pumpAndSettle();
          expect(requests, isEmpty);
        }
        await tester.pump(const Duration(milliseconds: 550));
        await tester.timedDragFrom(
          start,
          const Offset(0, 112),
          const Duration(milliseconds: 250),
        );
        await tester.pumpAndSettle();
        expect(requests, [if (swipeable) SeedOverlayDismissReason.drag]);
        expect(find.text('Actions'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'dark handle follows hover and press and is opt-in for legacy sheets',
    (tester) async {
      final handle = find.byWidgetPredicate(
        (widget) =>
            widget is AnimatedContainer &&
            widget.constraints == BoxConstraints.tight(const Size(36, 4)),
      );
      Color? color() =>
          (tester.widget<AnimatedContainer>(handle).decoration as BoxDecoration)
              .color;
      Future<void> show(bool swipeable, {bool? showHandle}) =>
          tester.pumpWidget(
            MaterialApp(
              theme: SeedThemeData.dark().toThemeData(),
              home: Scaffold(
                body: SeedMenuSheet(
                  groups: const [],
                  swipeable: swipeable,
                  showHandle: showHandle,
                ),
              ),
            ),
          );
      await show(false);
      expect(handle, findsNothing);
      await show(false, showHandle: true);
      expect(handle, findsOneWidget);
      await show(true);
      expect(color(), SeedPalette.gray400Dark);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(handle));
      await tester.pumpAndSettle();
      expect(color(), SeedPalette.gray500Dark);
      await mouse.removePointer();
      await tester.pumpAndSettle();
      expect(color(), SeedPalette.gray400Dark);
      final touch = await tester.startGesture(tester.getCenter(handle));
      await tester.pumpAndSettle();
      expect(color(), SeedPalette.gray500Dark);
      await touch.cancel();
      await tester.pumpAndSettle();
      expect(color(), SeedPalette.gray400Dark);
    },
  );

  final sheet = find.byType(SeedMenuSheet);
  final scrollable = find.descendant(
    of: sheet,
    matching: find.byType(Scrollable),
  );

  for (final (height, inset) in [(280.0, 0.0), (440.0, 160.0), (720.0, 0.0)]) {
    testWidgets('long MenuSheet at height $height and IME inset $inset', (
      tester,
    ) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = Size(640, height)
        ..viewInsets = FakeViewPadding(bottom: inset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final calls = <int>[];
      await _open(
        tester,
        title: 'Options',
        description: List.filled(6, 'Help').join('\n'),
        closeOnSelect: false,
        items: [
          for (var i = 1; i <= 10; i++)
            SeedMenuItemData(label: 'Action $i', onTap: () => calls.add(i)),
        ],
      );

      expect(tester.takeException(), isNull);
      expect(tester.getSize(scrollable).height, greaterThanOrEqualTo(52));
      final title = find.text('Options');
      final titleTop = tester.getTopLeft(title).dy;
      final cancel = find.text('Close');
      final cancelTop = tester.getTopLeft(cancel).dy;
      expect(cancel.hitTestable(), findsOneWidget);
      expect(tester.getRect(cancel).bottom, lessThan(height - inset));

      for (final i in [1, 10]) {
        final action = find.text('Action $i');
        await tester.scrollUntilVisible(action, 120, scrollable: scrollable);
        await tester.pumpAndSettle();
        expect(action.hitTestable(), findsOneWidget);
        await tester.tap(action);
        await tester.pumpAndSettle();
      }

      expect(calls, [1, 10]);
      if (height == 720) {
        expect(tester.getTopLeft(title).dy, titleTop);
      } else {
        expect(tester.getTopLeft(title).dy, lessThan(titleTop));
      }
      expect(tester.getTopLeft(cancel).dy, cancelTop);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('tall custom cancel can also scroll into view', (tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 280);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final cancelLabel = List.filled(6, 'Cancel').join('\n');
    var calls = 0;
    await _open(
      tester,
      title: 'Options',
      cancelLabel: cancelLabel,
      closeOnSelect: false,
      items: [SeedMenuItemData(label: 'Action', onTap: () => calls++)],
    );

    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Action').hitTestable());
    expect(calls, 1);
    final cancel = find.widgetWithText(SeedPressable, cancelLabel);
    await tester.drag(scrollable, const Offset(0, -250));
    await tester.pumpAndSettle();
    expect(cancel.hitTestable(), findsOneWidget);
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
  });

  for (final outerScope in [false, true]) {
    testWidgets('exposed action closes only its menu below a non-modal sheet '
        '(outer scope: $outerScope)', (tester) async {
      final events = <String>[];
      final app = seedApp(const SizedBox());
      await tester.pumpWidget(
        outerScope
            ? SeedOverlayScope(
                side: SeedOverlaySide.bottom,
                close: (_) => events.add('outer'),
                child: app,
              )
            : app,
      );
      final context = tester.element(find.byType(Scaffold));
      showSeedMenuSheet<void>(
        context: context,
        groups: [
          SeedMenuGroupData(
            items: [
              for (var i = 0; i < 6; i++)
                SeedMenuItemData(
                  label: 'Action $i',
                  onTap: () => events.add('action $i'),
                ),
            ],
          ),
        ],
      ).then((_) => events.add('menu closed'));
      await tester.pumpAndSettle();
      showSeedBottomSheet<void>(
        context: context,
        modal: false,
        child: const SeedBottomSheet(
          title: 'Upper sheet',
          content: SizedBox(height: 60),
        ),
      ).then((_) => events.add('upper closed'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Action 0'));
      await tester.pumpAndSettle();
      expect(events, ['action 0', 'menu closed']);
      expect(find.byType(SeedMenuSheet), findsNothing);
      expect(find.text('Upper sheet'), findsOneWidget);
    });
  }

  testWidgets('localized close and repeated action keep their contract', (
    tester,
  ) async {
    final events = <String>[];
    final observer = _PopObserver(events);
    final items = [
      SeedMenuItemData(label: 'Action', onTap: () => events.add('action')),
    ];
    await _open(tester, items: items, closeOnSelect: false, observer: observer);
    expect(tester.widget<SeedMenuSheet>(sheet).cancelLabel, '닫기');
    expect(find.bySemanticsLabel('Close'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Action'));
      await tester.pumpAndSettle();
      expect(sheet, findsOneWidget);
    }
    expect(events, ['action', 'action']);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
    expect(events, ['action', 'action', 'pop']);

    events.clear();
    await _open(
      tester,
      items: items,
      observer: observer,
      showCancelButton: false,
      labels: const {SeedLabel.close: 'Dismiss options'},
    );
    expect(find.text('Dismiss options'), findsNothing);
    final hiddenClose = find.bySemanticsLabel('Dismiss options');
    expect(hiddenClose, findsOneWidget);
    expect(tester.widget<SeedMenuSheet>(sheet).cancelLabel, '닫기');
    final node = tester.getSemantics(hiddenClose);
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(events, ['pop']);
    expect(sheet, findsNothing);

    events.clear();
    await _open(tester, items: items, observer: observer);
    await tester.tap(find.text('Action'));
    await tester.pumpAndSettle();
    expect(events, ['pop', 'action']);
    expect(sheet, findsNothing);

    await _open(tester, items: items, locale: const Locale('ko'));
    expect(find.text('닫기').hitTestable(), findsOneWidget);
    expect(find.bySemanticsLabel('닫기'), findsOneWidget);
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    await _open(
      tester,
      items: items,
      cancelLabel: 'Custom close',
      labels: const {SeedLabel.close: 'Dismiss options'},
    );
    expect(find.text('Custom close').hitTestable(), findsOneWidget);
    expect(find.bySemanticsLabel('Custom close'), findsOneWidget);
    expect(tester.widget<SeedMenuSheet>(sheet).cancelLabel, 'Custom close');
  });

  group('Cancel button visibility', () {
    testWidgets(
      'cancel visibility follows drag dismissal unless overridden and defaults to visible standalone',
      (tester) async {
        const close = 'Cancel action';
        for (final (drag, dismissible, explicit, visible)
            in <(bool, bool, bool?, bool)>[
              (true, true, null, false),
              (true, false, null, true),
              (false, true, null, true),
              (false, false, null, true),
              (true, true, true, true),
              (false, false, false, false),
            ]) {
          await tester.pumpWidget(
            _menuSheetHost(
              Builder(
                builder: (context) => TextButton(
                  onPressed: () {
                    if (explicit == null) {
                      showSeedMenuSheet<void>(
                        context: context,
                        groups: const [],
                        cancelLabel: close,
                        enableDrag: drag,
                        isDismissible: dismissible,
                        showHandle: false,
                      );
                    } else {
                      showSeedMenuSheet<void>(
                        context: context,
                        groups: const [],
                        cancelLabel: close,
                        enableDrag: drag,
                        isDismissible: dismissible,
                        showCancelButton: explicit,
                      );
                    }
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          expect(find.text(close), visible ? findsOneWidget : findsNothing);
          if (!visible) expect(find.bySemanticsLabel(close), findsOneWidget);
          Navigator.pop(tester.element(find.byType(SeedMenuSheet)));
          await tester.pumpAndSettle();
        }
        await tester.pumpWidget(
          _menuSheetHost(const SeedMenuSheet(groups: [], cancelLabel: close)),
        );
        expect(find.text(close), findsOneWidget);
      },
    );
  });
}

Widget _menuSheetHost(Widget child) => seedApp(
  Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: false),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(width: 360, child: child),
        ),
      ),
    ),
  ),
);
