import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

const _tooltipTitle = 'Tooltip content';
const _tooltipAnchor = Key('tooltip anchor');

void main() {
  for (final direction in TextDirection.values) {
    for (final side in [SeedOverlaySide.left, SeedOverlaySide.right]) {
      testWidgets('$direction HelpBubble $side points at its anchor', (
        tester,
      ) async {
        const anchorKey = Key('HelpBubble anchor');
        await tester.pumpWidget(
          _host(
            Center(
              child: Directionality(
                textDirection: direction,
                child: SeedHelpBubbleTrigger(
                  title: 'Card title',
                  showCloseButton: false,
                  defaultOpen: true,
                  side: side,
                  flip: false,
                  triggerBuilder: (_, _, toggle) => TextButton(
                    key: anchorKey,
                    onPressed: toggle,
                    child: const Text('Anchor'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final title = find.text('Card title');
        final bubble = find.byType(SeedHelpBubble);
        final arrow = find.descendant(
          of: bubble,
          matching: find.byType(RotatedBox),
        );
        final card = find.descendant(
          of: bubble,
          matching: find.byType(DecoratedBox),
        );
        final anchorRect = tester.getRect(find.byKey(anchorKey));
        final arrowRect = tester.getRect(arrow);
        final cardRect = tester.getRect(card);
        if (side == SeedOverlaySide.left) {
          expect(cardRect.right, closeTo(arrowRect.left, 0.01));
          expect(arrowRect.right, lessThan(anchorRect.left));
          expect(tester.widget<RotatedBox>(arrow).quarterTurns, 1);
        } else {
          expect(cardRect.left, closeTo(arrowRect.right, 0.01));
          expect(arrowRect.left, greaterThan(anchorRect.right));
          expect(tester.widget<RotatedBox>(arrow).quarterTurns, 3);
        }
        expect(
          tester.renderObject<RenderParagraph>(title).textDirection,
          direction,
        );
      });
    }
  }

  for (final inDialog in [false, true]) {
    testWidgets('default tooltip passes covered taps (dialog=$inDialog)', (
      tester,
    ) async {
      var backgroundTaps = 0;
      final dismissals = <SeedOverlayDismissReason>[];
      final content = SizedBox.expand(
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => backgroundTaps++,
              ),
            ),
            Center(
              child: SeedHelpBubbleTooltip(
                open: true,
                title: _tooltipTitle,
                onOpenChanged: (open, reason) {
                  if (!open) dismissals.add(reason);
                },
                child: const SizedBox(width: 60, height: 40),
              ),
            ),
          ],
        ),
      );
      if (inDialog) {
        await tester.pumpWidget(
          _host(
            Builder(
              builder: (context) => TextButton(
                onPressed: () =>
                    showSeedDialog<void>(context: context, child: content),
                child: const Text('Open dialog'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open dialog'));
      } else {
        await tester.pumpWidget(_host(content));
      }
      await tester.pumpAndSettle();

      final tooltip = find.text(_tooltipTitle);
      expect(tooltip, findsOneWidget);
      await tester.tapAt(tester.getCenter(tooltip));
      await tester.pumpAndSettle();

      expect(backgroundTaps, 1);
      expect(dismissals, [SeedOverlayDismissReason.outside]);
      expect(tooltip, findsOneWidget);
    });
  }

  for (final higherDialog in [false, true]) {
    testWidgets(
      'hover tooltip Escape follows route priority (dialog=$higherDialog)',
      (tester) async {
        final outsideFocus = FocusNode();
        addTearDown(outsideFocus.dispose);
        final changes = <(bool, SeedOverlayDismissReason)>[];
        final dialogDismissals = <SeedOverlayDismissReason>[];
        late BuildContext pageContext;
        await tester.pumpWidget(
          _host(
            Builder(
              builder: (context) {
                pageContext = context;
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        focusNode: outsideFocus,
                        onPressed: () {},
                        child: const Text('Outside focus'),
                      ),
                      SeedHelpBubbleTooltip(
                        title: _tooltipTitle,
                        side: SeedOverlaySide.bottom,
                        openDelay: Duration.zero,
                        closeDelay: const Duration(seconds: 1),
                        onOpenChanged: (open, reason) =>
                            changes.add((open, reason)),
                        child: const SizedBox(
                          key: _tooltipAnchor,
                          width: 60,
                          height: 40,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
        outsideFocus.requestFocus();
        await tester.pump();
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(
          location: tester.getCenter(find.byKey(_tooltipAnchor)),
        );
        await tester.pumpAndSettle();
        expect(outsideFocus.hasPrimaryFocus, isTrue);
        expect(changes, [(true, SeedOverlayDismissReason.trigger)]);

        if (higherDialog) {
          showSeedDialog<void>(
            context: pageContext,
            child: const Center(child: Text('Higher dialog')),
            onDismissed: dialogDismissals.add,
          );
          await tester.pumpAndSettle();
          expect(find.text('Higher dialog'), findsOneWidget);
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(find.text('Higher dialog'), findsNothing);
          expect(dialogDismissals, [SeedOverlayDismissReason.escapeKey]);
          expect(changes, [(true, SeedOverlayDismissReason.trigger)]);
        }

        expect(outsideFocus.hasPrimaryFocus, isTrue);
        expect(find.text(_tooltipTitle), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text(_tooltipTitle), findsNothing);
        expect(outsideFocus.hasPrimaryFocus, isTrue);
        expect(changes, [
          (true, SeedOverlayDismissReason.trigger),
          (false, SeedOverlayDismissReason.escapeKey),
        ]);
        await mouse.removePointer();
      },
    );
  }
}
