import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

Widget _trigger(BuildContext context, bool open, VoidCallback toggle) =>
    TextButton(onPressed: toggle, child: Text(open ? 'Opened' : 'Open'));

AnimatedModalBarrier _backdrop(WidgetTester tester) =>
    tester.widget<AnimatedModalBarrier>(find.byType(AnimatedModalBarrier));

void main() {
  testWidgets(
    'an alert action completes its own result beneath a sibling sheet',
    (tester) async {
      await tester.pumpWidget(seedApp(const Text('Home')));
      final home = tester.element(find.text('Home'));
      bool? result;
      showSeedDialog<bool>(
        context: home,
        child: const SeedAlertDialog(
          title: 'Underlying alert',
          cancelText: null,
          confirmText: 'Confirm',
        ),
      ).then((value) => result = value);
      await tester.pumpAndSettle();
      final confirm = tester
          .widget<SeedButton>(find.byType(SeedButton))
          .onPressed!;
      showSeedBottomSheet<void>(
        context: home,
        modal: false,
        child: const SeedBottomSheet(content: Text('Sibling')),
      );
      await tester.pumpAndSettle();
      confirm();
      await tester.pumpAndSettle();
      expect(result, isTrue);
      expect(find.text('Underlying alert'), findsNothing);
      expect(find.text('Sibling'), findsOneWidget);
    },
  );

  testWidgets('closing a parent reports one controlled child dismissal', (
    tester,
  ) async {
    final parent = SeedOverlayController();
    addTearDown(parent.dispose);
    final changes = <(bool, SeedOverlayDismissReason)>[];
    await tester.pumpWidget(
      seedApp(
        SeedDialogTrigger(
          controller: parent,
          responsive: false,
          skipAnimation: true,
          triggerBuilder: _trigger,
          builder: (_) => SeedDialog(
            title: 'Parent',
            content: SeedDialogTrigger(
              open: true,
              responsive: false,
              skipAnimation: true,
              triggerBuilder: _trigger,
              onOpenChange: (open, reason) => changes.add((open, reason)),
              builder: (_) => const SeedDialog(content: Text('Child')),
            ),
          ),
        ),
      ),
    );
    parent.open();
    await tester.pumpAndSettle();
    expect(find.text('Child'), findsOneWidget);
    parent.close();
    await tester.pumpAndSettle();
    expect(changes, [(false, SeedOverlayDismissReason.parentClosed)]);
    expect(find.byType(SeedDialog), findsNothing);
  });

  testWidgets('an external pop leaves the shadowed controller untouched', (
    tester,
  ) async {
    final controller = SeedOverlayController()..open();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      seedApp(
        SeedDialogTrigger(
          controller: controller,
          open: true,
          responsive: false,
          triggerBuilder: _trigger,
          builder: (_) => const SeedDialog(content: Text('Controlled')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Navigator.pop(tester.element(find.text('Controlled')));
    await tester.pumpAndSettle();
    expect(controller.isOpen, isTrue);
  });

  testWidgets('an open Dialog saves the latest record', (tester) async {
    var record = 1;
    late StateSetter update;
    final saved = <int>[];
    await tester.pumpWidget(
      seedApp(
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            final current = record;
            return SeedDialogTrigger(
              responsive: false,
              triggerBuilder: _trigger,
              builder: (_) => SeedDialog(
                title: 'Record $current',
                content: const TextField(),
                primaryAction: SeedDialogAction(
                  label: 'Save',
                  closeOnPressed: false,
                  onPressed: () => saved.add(current),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final originalRoute = ModalRoute.of(tester.element(find.text('Record 1')));
    await tester.enterText(find.byType(TextField), 'Draft');
    update(() => record = 2);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    expect(saved, [2]);
    expect(find.text('Record 1'), findsNothing);
    expect(ModalRoute.of(tester.element(find.text('Record 2'))), originalRoute);
    expect(find.text('Draft'), findsOneWidget);
  });

  testWidgets('an older pop cannot clear a replacement Dialog', (tester) async {
    final controller = SeedOverlayController();
    addTearDown(controller.dispose);
    final changes = <bool>[];
    await tester.pumpWidget(
      seedApp(
        SeedDialogTrigger(
          responsive: false,
          controller: controller,
          triggerBuilder: _trigger,
          onOpenChange: (open, _) => changes.add(open),
          builder: (_) => const SeedDialog(content: Text('Dialog')),
        ),
      ),
    );
    controller.open();
    await tester.pumpAndSettle();
    final oldRoute = ModalRoute.of(tester.element(find.text('Dialog')));

    controller.close();
    controller.open();
    await tester.pumpAndSettle();

    expect(controller.isOpen, isTrue);
    expect(changes, isEmpty);
    expect(find.text('Opened', skipOffstage: false), findsOneWidget);
    expect(find.text('Dialog'), findsOneWidget);
    expect(ModalRoute.of(tester.element(find.text('Dialog'))), isNot(oldRoute));
    controller.close();
    await tester.pumpAndSettle();
    expect(find.text('Dialog'), findsNothing);
    expect(find.text('Open'), findsOneWidget);
    expect(changes, isEmpty);
  });

  testWidgets('external pop and AlertDialog action report their causes', (
    tester,
  ) async {
    final controller = SeedOverlayController();
    addTearDown(controller.dispose);
    final changes = <(bool, SeedOverlayDismissReason)>[];
    await tester.pumpWidget(
      seedApp(
        SeedAlertDialogTrigger(
          controller: controller,
          triggerBuilder: _trigger,
          onOpenChange: (open, reason) => changes.add((open, reason)),
          builder: (_) =>
              const SeedAlertDialog(title: 'Alert', confirmText: 'Confirm'),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    Navigator.pop(tester.element(find.text('Alert')));
    await tester.pumpAndSettle();
    expect(controller.isOpen, isFalse);
    expect(controller.reason, SeedOverlayDismissReason.programmatic);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(controller.isOpen, isFalse);
    expect(controller.reason, SeedOverlayDismissReason.action);
    expect(changes, [
      (true, SeedOverlayDismissReason.trigger),
      (false, SeedOverlayDismissReason.programmatic),
      (true, SeedOverlayDismissReason.trigger),
      (false, SeedOverlayDismissReason.action),
    ]);
  });

  testWidgets('the current outside policy controls the open barrier', (
    tester,
  ) async {
    var outside = true;
    late StateSetter update;
    final changes = <(bool, SeedOverlayDismissReason)>[];
    await tester.pumpWidget(
      seedApp(
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return SeedDialogTrigger(
              responsive: false,
              closeOnInteractOutside: outside,
              triggerBuilder: _trigger,
              onOpenChange: (open, reason) => changes.add((open, reason)),
              builder: (_) => const SeedDialog(content: Text('Dialog')),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(_backdrop(tester).dismissible, isTrue);
    expect(_backdrop(tester).barrierSemanticsDismissible, isTrue);

    update(() => outside = false);
    await tester.pumpAndSettle();
    expect(_backdrop(tester).dismissible, isFalse);
    expect(_backdrop(tester).barrierSemanticsDismissible, isFalse);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Dialog'), findsOneWidget);
    expect(changes, [(true, SeedOverlayDismissReason.trigger)]);

    update(() => outside = true);
    await tester.pumpAndSettle();
    expect(_backdrop(tester).dismissible, isTrue);
    expect(_backdrop(tester).barrierSemanticsDismissible, isTrue);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Dialog'), findsNothing);
    expect(changes, [
      (true, SeedOverlayDismissReason.trigger),
      (false, SeedOverlayDismissReason.outside),
    ]);
  });

  testWidgets('helper reports the pop result during the exit animation', (
    tester,
  ) async {
    final events = <Object>[];
    late TransitionRoute<int> route;
    await tester.pumpWidget(
      seedApp(
        Builder(
          builder: (context) => TextButton(
            onPressed: () {
              showSeedDialog<int>(
                context: context,
                builder: (context) {
                  route = ModalRoute.of<int>(context)!;
                  return const SeedDialog(content: Text('Dialog'));
                },
                onDismissed: (reason) => events.add(reason),
              ).then((result) => events.add(result!));
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    route.completed.then((_) => events.add('removed'));
    Navigator.pop(tester.element(find.text('Dialog')), 42);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(events, [SeedOverlayDismissReason.programmatic, 42]);
    expect(route.animation!.status, AnimationStatus.reverse);
    expect(find.text('Dialog'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(events, [SeedOverlayDismissReason.programmatic, 42, 'removed']);
    expect(find.text('Dialog'), findsNothing);
  });

  for (final helper in [true, false]) {
    testWidgets(
      'dialog backdrop follows the entry and exit curves via ${helper ? 'helper' : 'trigger'}',
      (tester) async {
        const dialog = SeedDialog(content: Text('Dialog'));
        await tester.pumpWidget(
          seedApp(
            helper
                ? Builder(
                    builder: (context) => TextButton(
                      onPressed: () =>
                          showSeedDialog<void>(context: context, child: dialog),
                      child: const Text('Open'),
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
        await tester.pump();
        double alpha() => _backdrop(tester).color.value!.a;
        const halfBackdrop = Duration(milliseconds: 50);
        await tester.pump(halfBackdrop);
        final halfEntry = alpha();
        await tester.pump(halfBackdrop);
        final endEntry = alpha();
        double opacity() => tester
            .widgetList<FadeTransition>(
              find.ancestor(
                of: find.byType(SeedDialog),
                matching: find.byType(FadeTransition),
              ),
            )
            .first
            .opacity
            .value;
        expect(
          opacity(),
          closeTo(SeedCurves.enterExpressive.transform(.5), .01),
        );
        await tester.pumpAndSettle();
        final full = alpha();
        expect(full, greaterThan(0));
        expect(halfEntry / full, closeTo(SeedCurves.enter.transform(.5), .01));
        expect(endEntry / full, closeTo(1, .01));

        Navigator.pop(tester.element(find.text('Dialog')));
        await tester.pump();
        await tester.pump(halfBackdrop);
        expect(alpha() / full, closeTo(1 - SeedCurves.exit.transform(.5), .01));
        expect(opacity(), closeTo(1 - SeedCurves.exit.transform(.5), .01));
        await tester.pumpAndSettle();
        expect(find.text('Dialog'), findsNothing);
      },
    );
  }
}
