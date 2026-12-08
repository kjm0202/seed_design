import 'dart:ui' show CheckedState;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  group('Layout', () {
    for (final direction in TextDirection.values) {
      for (final variant in [
        SeedChipVariant.solid,
        SeedChipVariant.outlineStrong,
      ]) {
        testWidgets(
          'avatar and label insets in ${direction.name} ${variant.name}',
          (tester) async {
            const chipKey = ValueKey('chip');
            const avatarKey = ValueKey('avatar');
            await tester.pumpWidget(
              seedAppCentered(
                Directionality(
                  textDirection: direction,
                  child: SeedChip(
                    key: chipKey,
                    label: 'Topic',
                    prefixAvatar: const ColoredBox(
                      key: avatarKey,
                      color: Color(0xFF000000),
                    ),
                    variant: variant,
                  ),
                ),
              ),
            );

            final chip = tester.getRect(find.byKey(chipKey));
            final avatar = tester.getRect(find.byKey(avatarKey));
            final label = tester.getRect(find.text('Topic'));
            final rtl = direction == TextDirection.rtl;
            final leadingInset = rtl
                ? chip.right - avatar.right
                : avatar.left - chip.left;
            final trailingInset = rtl
                ? label.left - chip.left
                : chip.right - label.right;
            expect([leadingInset, trailingInset], [8, 14]);
          },
        );
      }
    }
  });

  group('Selection', () {
    for (final iconOnly in [false, true]) {
      final presentation = iconOnly ? 'Icon-only' : 'Labeled';
      for (final controlled in [false, true]) {
        final mode = controlled ? 'controlled' : 'uncontrolled';
        testWidgets(
          '$presentation $mode chips handle two taps before a rebuild',
          (tester) async {
            final calls = <bool>[];
            final checked = controlled ? false : null;
            await tester.pumpWidget(
              seedAppCentered(
                iconOnly
                    ? SeedChip.iconOnly(
                        icon: const Icon(Icons.add),
                        semanticsLabel: 'Topic',
                        checked: checked,
                        defaultChecked: controlled ? null : false,
                        onCheckedChange: calls.add,
                      )
                    : SeedChip(
                        label: 'Topic',
                        checked: checked,
                        defaultChecked: controlled ? null : false,
                        onCheckedChange: calls.add,
                      ),
              ),
            );

            final target = iconOnly
                ? find.byIcon(Icons.add)
                : find.text('Topic');
            CheckedState checkedState() => tester
                .getSemantics(find.bySemanticsLabel('Topic'))
                .flagsCollection
                .isChecked;
            expect(checkedState(), CheckedState.isFalse);
            await tester.tap(target);
            await tester.tap(target);
            expect(calls, controlled ? [true, true] : [true, false]);
            await tester.pumpAndSettle();
            expect(checkedState(), CheckedState.isFalse);

            await tester.tap(target);
            await tester.pumpAndSettle();
            expect(
              calls,
              controlled ? [true, true, true] : [true, false, true],
            );
            expect(
              checkedState(),
              controlled ? CheckedState.isFalse : CheckedState.isTrue,
            );
          },
        );
      }
    }
  });

  group('Semantics', () {
    for (final toggle in [false, true]) {
      final type = toggle ? 'toggle' : 'action';
      testWidgets(
        'deletable $type chips expose separate main and delete actions',
        (tester) async {
          final calls = <String>[];
          Widget chip({bool enabled = true}) => seedAppCentered(
            SeedChip(
              label: 'Topic',
              semanticsLabel: 'Topic filter',
              prefix: const Icon(
                Icons.add,
                semanticLabel: 'Prefix description',
              ),
              defaultChecked: toggle ? false : null,
              onCheckedChange: toggle
                  ? (checked) => calls.add('checked $checked')
                  : null,
              onPressed: () => calls.add('main'),
              onDeleted: () => calls.add('delete'),
              enabled: enabled,
            ),
          );
          await tester.pumpWidget(chip());

          final main = find.bySemanticsLabel('Topic filter');
          final delete = find.bySemanticsLabel('Delete Topic');
          expect(main, findsOneWidget);
          expect(delete, findsOneWidget);
          expect(find.bySemanticsLabel('Prefix description'), findsNothing);
          final mainNode = tester.getSemantics(main);
          final deleteNode = tester.getSemantics(delete);
          expect(mainNode.id, isNot(deleteNode.id));
          expect(mainNode.flagsCollection.isButton, !toggle);
          expect(
            mainNode.flagsCollection.isChecked,
            toggle ? CheckedState.isFalse : CheckedState.none,
          );
          expect(deleteNode.flagsCollection.isButton, isTrue);
          expect(
            mainNode.getSemanticsData().hasAction(SemanticsAction.tap),
            isTrue,
          );
          expect(
            deleteNode.getSemanticsData().hasAction(SemanticsAction.tap),
            isTrue,
          );

          deleteNode.owner!.performAction(deleteNode.id, SemanticsAction.tap);
          await tester.pump();
          expect(calls, ['delete']);
          mainNode.owner!.performAction(mainNode.id, SemanticsAction.tap);
          await tester.pumpAndSettle();
          expect(calls, ['delete', toggle ? 'checked true' : 'main']);
          if (toggle) {
            expect(
              tester.getSemantics(main).flagsCollection.isChecked,
              CheckedState.isTrue,
            );
          }

          calls.clear();
          await tester.tap(find.byIcon(Icons.close_rounded));
          await tester.pumpAndSettle();
          expect(calls, ['delete']);
          await tester.tap(find.text('Topic'));
          await tester.pumpAndSettle();
          expect(calls, ['delete', toggle ? 'checked false' : 'main']);

          await tester.pumpWidget(chip(enabled: false));
          for (final target in [main, delete]) {
            expect(
              tester
                  .getSemantics(target)
                  .getSemanticsData()
                  .hasAction(SemanticsAction.tap),
              isFalse,
            );
          }
        },
      );
    }

    testWidgets(
      'action chips expose button semantics and toggle chips expose checked state',
      (tester) async {
        await tester.pumpWidget(
          seedAppCentered(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SeedChip(label: 'Filter', defaultChecked: false),
                SeedChip(label: 'Action', onPressed: () {}),
              ],
            ),
          ),
        );
        final toggle = find.bySemanticsLabel('Filter');
        final flags = tester.getSemantics(toggle).flagsCollection;
        expect(flags.isButton, isFalse);
        expect(flags.isChecked, CheckedState.isFalse);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(toggle).flagsCollection.isChecked,
          CheckedState.isTrue,
        );
        expect(
          tester
              .getSemantics(find.bySemanticsLabel('Action'))
              .flagsCollection
              .isButton,
          isTrue,
        );
      },
    );
  });
}
