import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _trigger(BuildContext context, bool isOpen, VoidCallback open) =>
    TextButton(onPressed: open, child: const Text('Open'));

void main() {
  for (final explicit in [true, false]) {
    testWidgets(
      'lg responsive sheet preserves explicit insets (explicit=$explicit)',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(1024, 800);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SeedDialogTrigger(
                dialogBreakpoint: SeedBreakpoint.lg,
                triggerBuilder: _trigger,
                builder: (_) => explicit
                    ? const SeedDialog(
                        bodyPadding: EdgeInsets.symmetric(horizontal: 24),
                        content: Text('Body'),
                      )
                    : const SeedDialog(content: Text('Body')),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<SeedBottomSheet>(find.byType(SeedBottomSheet))
              .contentPadding,
          EdgeInsets.symmetric(horizontal: explicit ? 24 : 16),
        );
      },
    );
  }

  for (final width in [767.0, 768.0]) {
    testWidgets('description-only responsive Dialog at $width dp', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 700);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SeedDialogTrigger(
              triggerBuilder: _trigger,
              builder: (_) => const SeedDialog(
                description: 'Editing instructions',
                content: Text('Draft body'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.byType(width < 768 ? SeedBottomSheet : SeedDialog),
        findsOneWidget,
      );
      final description = find.text('Editing instructions');
      final body = find.text('Draft body');
      expect(description.hitTestable(), findsOneWidget);
      expect(body.hitTestable(), findsOneWidget);
      expect(
        tester.getBottomLeft(description).dy,
        lessThan(tester.getTopLeft(body).dy),
      );
    });
  }

  for (final allowBackdropAfterVeto in [false, true]) {
    testWidgets(
      'backdrop veto preserves draft before '
      '${allowBackdropAfterVeto ? 'an allowed backdrop tap' : 'a programmatic pop'}',
      (tester) async {
        final reasons = <SeedOverlayDismissReason>[];
        final popAttempts = <(bool, String?)>[];
        final canPop = ValueNotifier(false);
        addTearDown(canPop.dispose);
        late BuildContext dialogContext;
        var completed = false;
        String? result;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    result = await showSeedDialog<String>(
                      context: context,
                      onDismissed: reasons.add,
                      builder: (context) {
                        dialogContext = context;
                        return ValueListenableBuilder<bool>(
                          valueListenable: canPop,
                          builder: (_, allowed, child) => PopScope<String>(
                            canPop: allowed,
                            onPopInvokedWithResult: (didPop, result) =>
                                popAttempts.add((didPop, result)),
                            child: child!,
                          ),
                          child: const SeedDialog(
                            title: 'Edit draft',
                            content: TextField(),
                          ),
                        );
                      },
                    );
                    completed = true;
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Unsaved draft');

        expect(await Navigator.of(dialogContext).maybePop<String>(), isTrue);
        await tester.tapAt(const Offset(2, 2));
        await tester.pumpAndSettle();

        expect(popAttempts, [(false, null), (false, null)]);
        expect(find.text('Edit draft'), findsOneWidget);
        expect(find.text('Unsaved draft'), findsOneWidget);
        expect(reasons, isEmpty);
        expect(completed, isFalse);

        if (allowBackdropAfterVeto) {
          canPop.value = true;
          await tester.pump();
          await tester.tapAt(const Offset(2, 2));
        } else {
          Navigator.of(dialogContext).pop('saved');
        }
        await tester.pumpAndSettle();

        expect(find.text('Edit draft'), findsNothing);
        expect(popAttempts.last, (
          true,
          allowBackdropAfterVeto ? null : 'saved',
        ));
        expect(popAttempts, hasLength(3));
        expect(reasons, [
          allowBackdropAfterVeto
              ? SeedOverlayDismissReason.outside
              : SeedOverlayDismissReason.programmatic,
        ]);
        expect(completed, isTrue);
        expect(result, allowBackdropAfterVeto ? null : 'saved');
      },
    );
  }

  testWidgets('an async pop veto does not label a direct pop outside', (
    tester,
  ) async {
    final permission = Completer<bool>();
    final reasons = <SeedOverlayDismissReason>[];
    late BuildContext dialogContext;
    var requests = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showSeedDialog<void>(
                context: context,
                onDismissed: reasons.add,
                builder: (context) {
                  dialogContext = context;
                  // The legacy async veto is still used by existing callers.
                  // ignore: deprecated_member_use
                  return WillPopScope(
                    onWillPop: () {
                      requests++;
                      return permission.future;
                    },
                    child: const SeedDialog(content: Text('Draft body')),
                  );
                },
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();

    expect(requests, 1);
    expect(find.text('Draft body'), findsOneWidget);
    expect(reasons, isEmpty);

    Navigator.of(dialogContext).pop();
    permission.complete(false);
    await tester.pumpAndSettle();
    expect(find.text('Draft body'), findsNothing);
    expect(reasons, [SeedOverlayDismissReason.programmatic]);
  });

  for (final scrollBody in [false, true]) {
    testWidgets('explicit bodyPadding with scrollBody=$scrollBody', (
      tester,
    ) async {
      const bodyKey = Key('Padded body');
      await tester.pumpWidget(
        MaterialApp(
          home: SeedDialog(
            showCloseButton: false,
            scrollBody: scrollBody,
            bodyPadding: const EdgeInsets.fromLTRB(37, 7, 37, 11),
            content: const SizedBox(
              key: bodyKey,
              width: double.infinity,
              height: 20,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final surface = tester.getRect(
        find.descendant(
          of: find.byType(SeedDialog),
          matching: find.byType(Material),
        ),
      );
      final body = tester.getRect(find.byKey(bodyKey));
      expect(body.left - surface.left, 37);
      expect(surface.right - body.right, 37);
      expect(body.top - surface.top, 7);
      expect(surface.bottom - body.bottom, 11);
      expect(
        find.byType(SeedScrollArea),
        scrollBody ? findsOneWidget : findsNothing,
      );
    });
  }

  for (final useDefaultPadding in [false, true]) {
    testWidgets('responsive desktop non-scrolling Dialog with '
        '${useDefaultPadding ? 'omitted' : 'explicit 24 dp'} bodyPadding', (
      tester,
    ) async {
      const body = SizedBox(key: Key('Unscrolled body'), height: 20);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SeedDialogTrigger(
              triggerBuilder: _trigger,
              builder: (_) => useDefaultPadding
                  ? const SeedDialog(scrollBody: false, content: body)
                  : const SeedDialog(
                      scrollBody: false,
                      bodyPadding: EdgeInsets.symmetric(horizontal: 24),
                      content: body,
                    ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final surface = tester.getRect(
        find.descendant(
          of: find.byType(SeedDialog),
          matching: find.byType(Material),
        ),
      );
      final content = tester.getRect(find.byWidget(body));
      expect(content.left - surface.left, useDefaultPadding ? 0 : 24);
      expect(surface.right - content.right, useDefaultPadding ? 0 : 24);
    });
  }
}
