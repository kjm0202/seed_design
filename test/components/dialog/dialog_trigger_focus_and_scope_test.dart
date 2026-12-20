import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

Widget _trigger(BuildContext context, bool open, VoidCallback toggle) =>
    TextButton(onPressed: toggle, child: const Text('Open'));

void main() {
  for (final helper in [true, false]) {
    testWidgets('Escape respects composing text in a dialog (helper=$helper)', (
      tester,
    ) async {
      final editor = TextEditingController();
      addTearDown(editor.dispose);
      final dialog = SeedDialog(content: TextField(controller: editor));
      await tester.pumpWidget(
        seedApp(
          helper
              ? Builder(
                  builder: (context) => _trigger(
                    context,
                    false,
                    () => showSeedDialog<void>(context: context, child: dialog),
                  ),
                )
              : SeedDialogTrigger(
                  responsive: false,
                  triggerBuilder: _trigger,
                  builder: (_) => dialog,
                ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      editor.value = const TextEditingValue(
        text: '한',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange(start: 0, end: 1),
      );
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(SeedDialog), findsOneWidget);
      editor.clearComposing();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(SeedDialog), findsNothing);
    });
  }

  testWidgets(
    'non-modal sheet lets the background receive taps without dismissing',
    (tester) async {
      var taps = 0;
      final transitions = <bool>[];
      await tester.pumpWidget(
        seedApp(
          Column(
            children: [
              TextButton(
                onPressed: () => taps++,
                child: const Text('Background'),
              ),
              SeedBottomSheetTrigger(
                modal: false,
                triggerBuilder: _trigger,
                onAnimationEnd: transitions.add,
                builder: (_) =>
                    const SeedBottomSheet(content: Text('Sheet body')),
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(AnimatedModalBarrier), findsNothing);
      await tester.tap(find.text('Background'));
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(find.text('Sheet body'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Sheet body'), findsNothing);
      expect(transitions, [true, false]);
    },
  );

  testWidgets('a full snap respects the default sheet height cap', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      seedApp(
        SeedBottomSheetTrigger(
          triggerBuilder: _trigger,
          initialSnapIndex: 1,
          snapPoints: const [
            SeedSheetSnapPoint.fraction(.5),
            SeedSheetSnapPoint.fraction(1),
          ],
          builder: (_) =>
              const SeedBottomSheet(content: SizedBox(height: 1600)),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(SeedBottomSheet)).height,
      closeTo(720, .1),
    );
  });

  testWidgets('Tab wraps through the managed Dialog actions', (tester) async {
    final first = FocusNode();
    final second = FocusNode();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    await tester.pumpWidget(
      seedApp(
        SeedDialogTrigger(
          responsive: false,
          skipAnimation: true,
          triggerBuilder: _trigger,
          builder: (_) => SeedDialog(
            title: 'Dialog actions',
            showCloseButton: false,
            content: Row(
              children: [
                TextButton(
                  focusNode: first,
                  onPressed: () {},
                  child: const Text('First'),
                ),
                TextButton(
                  focusNode: second,
                  onPressed: () {},
                  child: const Text('Second'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    first.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(second.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(first.hasPrimaryFocus, isTrue);
  });

  for (final alert in [true, false]) {
    testWidgets(
      'modal toggles the active focus boundary in place (alert=$alert)',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final background = FocusNode();
        final inside = FocusNode();
        addTearDown(background.dispose);
        addTearDown(inside.dispose);
        final requests = <(bool, SeedOverlayDismissReason)>[];
        var modal = true;
        var backgroundTaps = 0;
        late StateSetter update;
        void changed(bool open, SeedOverlayDismissReason reason) =>
            requests.add((open, reason));
        await tester.pumpWidget(
          seedApp(
            StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                final field = TextField(focusNode: inside);
                return Column(
                  children: [
                    TextButton(
                      focusNode: background,
                      onPressed: () => backgroundTaps++,
                      child: const Text('Background'),
                    ),
                    if (alert)
                      SeedAlertDialogTrigger(
                        modal: modal,
                        onOpenChange: changed,
                        triggerBuilder: _trigger,
                        builder: (_) =>
                            SeedAlertDialog(title: 'Alert', body: field),
                      )
                    else
                      SeedDialogTrigger(
                        modal: modal,
                        responsive: false,
                        dismissible: false,
                        closeOnEscape: true,
                        onOpenChange: changed,
                        triggerBuilder: _trigger,
                        builder: (_) => SeedDialog(content: field),
                      ),
                  ],
                );
              },
            ),
          ),
        );
        final target = tester.getCenter(find.text('Background'));
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        final editor = find.byType(EditableText);
        final state = tester.state(editor);
        final route = ModalRoute.of(tester.element(editor))!;
        await tester.enterText(editor, 'draft');
        expect(find.semantics.byLabel('Background'), findsNothing);
        background.requestFocus();
        await tester.pumpAndSettle();
        expect(background.hasFocus, isFalse);
        update(() => modal = false);
        await tester.pumpAndSettle();
        expect(find.semantics.byLabel('Background'), findsOne);
        background.requestFocus();
        await tester.pumpAndSettle();
        expect(background.hasPrimaryFocus, isTrue);
        await tester.tapAt(target);
        await tester.pumpAndSettle();
        expect(backgroundTaps, 0);
        expect(route.isCurrent, isTrue);
        expect(tester.state(editor), same(state));
        update(() => modal = true);
        await tester.pumpAndSettle();
        expect(background.hasFocus, isFalse);
        expect(find.semantics.byLabel('Background'), findsNothing);
        expect(tester.state(editor), same(state));
        expect(tester.widget<EditableText>(editor).controller.text, 'draft');
        expect(requests, [(true, SeedOverlayDismissReason.trigger)]);
        update(() => modal = false);
        await tester.pumpAndSettle();
        background.requestFocus();
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(requests.last, (false, SeedOverlayDismissReason.escapeKey));
        expect(requests, hasLength(2));
        expect(editor, findsNothing);
        semantics.dispose();
      },
    );
  }

  for (final modal in [true, false]) {
    for (final root in [true, false]) {
      testWidgets('a dialog covers a sibling Navigator only from the root '
          '(modal=$modal, useRootNavigator=$root)', (tester) async {
        final sibling = FocusNode();
        addTearDown(sibling.dispose);
        Widget pane(Widget child) => Expanded(
          child: Navigator(
            onGenerateRoute: (_) =>
                MaterialPageRoute<void>(builder: (_) => Scaffold(body: child)),
          ),
        );
        await tester.pumpWidget(
          seedApp(
            Row(
              children: [
                pane(
                  SeedDialogTrigger(
                    modal: modal,
                    useRootNavigator: root,
                    responsive: false,
                    triggerBuilder: _trigger,
                    builder: (_) => const SeedDialog(content: Text('Body')),
                  ),
                ),
                pane(Focus(focusNode: sibling, child: const Text('Sibling'))),
              ],
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        sibling.requestFocus();
        await tester.pumpAndSettle();
        expect(find.text('Body'), findsOneWidget);
        expect(sibling.hasPrimaryFocus, !(root && modal));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Body'), root ? findsNothing : findsOneWidget);
      });
    }

    testWidgets(
      'an independent OverlayEntry keeps focus and handles Escape (modal=$modal)',
      (tester) async {
        final menu = FocusNode();
        addTearDown(menu.dispose);
        await tester.pumpWidget(
          seedApp(
            SeedDialogTrigger(
              modal: modal,
              responsive: false,
              triggerBuilder: _trigger,
              builder: (_) => const SeedDialog(content: Text('Body')),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        var escapes = 0;
        final entry = OverlayEntry(
          builder: (_) => Focus(
            focusNode: menu,
            onKeyEvent: (_, event) {
              if (event is! KeyDownEvent ||
                  event.logicalKey != LogicalKeyboardKey.escape) {
                return KeyEventResult.ignored;
              }
              escapes++;
              return KeyEventResult.handled;
            },
            child: const Text('Menu'),
          ),
        );
        Overlay.of(tester.element(find.text('Body'))).insert(entry);
        await tester.pump();
        menu.requestFocus();
        await tester.pumpAndSettle();
        expect(menu.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(escapes, 1);
        expect(find.text('Body'), findsOneWidget);
        entry.remove();
        entry.dispose();
      },
    );
  }

  for (final panel in [true, false]) {
    testWidgets(
      'background Escape closes the child ${panel ? "panel" : "popover"} '
      'before its non-modal dialog',
      (tester) async {
        final background = FocusNode();
        addTearDown(background.dispose);
        final dismissals = <SeedOverlayDismissReason>[];
        void changed(bool open, SeedOverlayDismissReason reason) {
          if (!open) dismissals.add(reason);
        }

        Widget trigger(BuildContext context, bool open, VoidCallback toggle) =>
            TextButton(onPressed: toggle, child: const Text('Show child'));
        await tester.pumpWidget(
          seedApp(
            Column(
              children: [
                Focus(focusNode: background, child: const Text('Background')),
                SeedDialogTrigger(
                  modal: false,
                  responsive: false,
                  triggerBuilder: _trigger,
                  onOpenChange: changed,
                  builder: (_) => SeedDialog(
                    content: panel
                        ? SeedSidePanelTrigger(
                            modal: false,
                            responsive: false,
                            triggerBuilder: trigger,
                            onOpenChange: changed,
                            builder: (_) => const SeedSidePanel(
                              title: 'Panel',
                              body: Text('Child'),
                            ),
                          )
                        : SeedPopoverTrigger(
                            closeOnFocusOut: false,
                            triggerBuilder: trigger,
                            onOpenChange: changed,
                            builder: (_) => const Text('Child'),
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Show child'));
        await tester.pumpAndSettle();
        background.requestFocus();
        await tester.pumpAndSettle();
        expect(background.hasPrimaryFocus, isTrue);
        expect(find.text('Child'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(dismissals, [SeedOverlayDismissReason.escapeKey]);
        expect(find.text('Child'), findsNothing);
        expect(find.text('Show child'), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(dismissals, List.filled(2, SeedOverlayDismissReason.escapeKey));
        expect(find.text('Show child'), findsNothing);
      },
    );
  }

  testWidgets(
    'non-modal dialog retains the outside tap policy and inner Tab loop',
    (tester) async {
      final button = FocusNode();
      addTearDown(button.dispose);
      final requests = <SeedOverlayDismissReason>[];
      await tester.pumpWidget(
        seedApp(
          SeedDialogTrigger(
            responsive: false,
            modal: false,
            onOpenChange: (open, reason) {
              if (!open) requests.add(reason);
            },
            triggerBuilder: _trigger,
            builder: (_) => SeedDialog(
              showCloseButton: false,
              content: TextButton(
                focusNode: button,
                onPressed: () {},
                child: const Text('Only action'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      button.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(button.hasPrimaryFocus, isTrue);
      await tester.tapAt(const Offset(16, 16));
      await tester.pumpAndSettle();
      expect(find.text('Only action'), findsNothing);
      expect(requests, [SeedOverlayDismissReason.outside]);
    },
  );

  testWidgets('scoped translations reach the Dialog close control', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedApp(
        SeedLocalizations(
          labels: const {SeedLabel.close: 'Fermer la fenêtre'},
          child: SeedLocalizations(
            labels: const {SeedLabel.cancel: 'Annuler'},
            child: SeedDialogTrigger(
              responsive: false,
              skipAnimation: true,
              triggerBuilder: _trigger,
              builder: (context) => SeedDialog(
                title: 'Scoped dialog',
                content: Text(
                  SeedLocalizations.label(context, SeedLabel.cancel),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Annuler'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Fermer la fenêtre'));
    await tester.pumpAndSettle();
    expect(find.text('Scoped dialog'), findsNothing);
  });

  for (final root in [true, false]) {
    testWidgets(
      'Dialog uses the selected Navigator when useRootNavigator=$root',
      (tester) async {
        final rootKey = GlobalKey<NavigatorState>();
        final localKey = GlobalKey<NavigatorState>();
        var shellTaps = 0;
        late NavigatorState owner;
        late ModalRoute<dynamic> route;
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: rootKey,
            theme: SeedThemeData.light().toThemeData(),
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  TextButton(
                    onPressed: () => shellTaps++,
                    child: const Text('Shell action'),
                  ),
                ],
              ),
              body: Center(
                child: SizedBox(
                  width: 500,
                  height: 360,
                  child: Navigator(
                    key: localKey,
                    onGenerateRoute: (_) => MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        body: SeedDialogTrigger(
                          useRootNavigator: root,
                          responsive: false,
                          closeOnInteractOutside: false,
                          skipAnimation: true,
                          triggerBuilder: _trigger,
                          builder: (context) {
                            owner = Navigator.of(context);
                            route = ModalRoute.of(context)!;
                            return const SeedDialog(
                              title: 'Nested dialog',
                              content: Text('Message'),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(owner, root ? rootKey.currentState : localKey.currentState);
        await tester.tapAt(tester.getCenter(find.text('Shell action')));
        await tester.pumpAndSettle();
        expect(shellTaps, root ? 0 : 1);
        expect(route.isCurrent, isTrue);
        owner.pop();
        await tester.pumpAndSettle();
        expect(find.text('Nested dialog'), findsNothing);
      },
    );
  }
}
