import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  for (final legacy in [false, true]) {
    for (final fieldset in [false, true]) {
      testWidgets(
        'open Select inherits disabled (legacy: $legacy, fieldset: $fieldset)',
        (tester) async {
          final changes = <List<int>>[];
          final openRequests = <bool>[];
          final disabled = ValueNotifier(false);
          final select = SeedSelect<int>(
            groups: const [
              SeedSelectGroup(items: [SeedSelectItem(value: 1, label: 'One')]),
            ],
            semanticsLabel: 'Choice trigger',
            open: true,
            menuAlignment: legacy
                ? Alignment.bottomLeft
                : AlignmentDirectional.bottomStart,
            onValueChange: changes.add,
            onOpenChange: (open, _) => openRequests.add(open),
          );
          await tester.pumpWidget(
            seedAppSized(
              ValueListenableBuilder(
                valueListenable: disabled,
                child: select,
                builder: (_, blocked, child) => fieldset
                    ? SeedFieldset(
                        enabled: !blocked,
                        child: SeedField(child: child!),
                      )
                    : SeedField(disabled: blocked, child: child!),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final option = find.bySemanticsLabel('One');
          final item = find.widgetWithText(MenuItemButton, 'One');
          expect(
            tester
                .getSemantics(option)
                .getSemanticsData()
                .hasAction(SemanticsAction.tap),
            isTrue,
          );
          tester.widget<MenuItemButton>(item).focusNode!.requestFocus();
          await tester.pumpAndSettle();

          disabled.value = true;
          await tester.pumpAndSettle();
          final trigger = tester.getSemantics(
            find.bySemanticsLabel('Choice trigger'),
          );
          expect(trigger.flagsCollection.isEnabled, Tristate.isFalse);
          expect(option, findsOneWidget);
          final optionNode = tester.getSemantics(option).getSemanticsData();
          expect(optionNode.flagsCollection.isEnabled, Tristate.isFalse);
          expect(optionNode.hasAction(SemanticsAction.tap), isFalse);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.tap(find.text('One'));
          await tester.pumpAndSettle();
          expect(changes, isEmpty);
          expect(openRequests, isEmpty);
          expect(option, findsOneWidget);

          disabled.value = false;
          await tester.pumpAndSettle();
          await tester.tap(find.text('One'));
          await tester.pumpAndSettle();
          expect(changes, [
            [1],
          ]);
          expect(openRequests, [false]);

          await tester.pumpWidget(const SizedBox());
          disabled.dispose();
        },
      );
    }
  }

  testWidgets('read-only Select announces its localized or explicit hint', (
    tester,
  ) async {
    for (final (locale, placeholder, expected) in [
      (const Locale('en'), null, 'Select an option'),
      (const Locale('ko'), null, '선택해주세요'),
      (const Locale('en'), 'Choose a fruit', 'Choose a fruit'),
    ]) {
      final select = SeedSelect<int>(
        groups: const [],
        readOnly: true,
        semanticsLabel: 'Readonly choices',
        placeholder: placeholder,
      );
      expect(select.placeholder, placeholder ?? '선택해주세요');
      await tester.pumpWidget(
        locale.languageCode == 'ko' ? koreanApp(select) : seedApp(select),
      );
      await tester.pumpAndSettle();
      expect(find.text(expected), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Readonly choices')).value,
        expected,
      );
    }
  });

  testWidgets('an unrelated semantics change skips custom Select labels', (
    tester,
  ) async {
    final unrelated = ValueNotifier('Before');
    final option = ValueNotifier('Custom');
    addTearDown(unrelated.dispose);
    addTearDown(option.dispose);
    var labelReads = 0;
    var otherLabelReads = 0;
    void countLabelRead() => labelReads++;
    void countOtherLabelRead() => otherLabelReads++;
    await tester.pumpWidget(
      seedAppSized(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ValueListenableBuilder(
              valueListenable: unrelated,
              builder: (_, label, _) => Semantics(
                container: true,
                label: label,
                child: const SizedBox(width: 30, height: 24),
              ),
            ),
            SeedSelect<int>(
              open: true,
              groups: [
                SeedSelectGroup(
                  items: [
                    SeedSelectItem(
                      value: 0,
                      label: 'Fallback',
                      description: 'Description',
                      labelWidget: Semantics(
                        container: true,
                        child: ValueListenableBuilder(
                          valueListenable: option,
                          builder: (_, label, _) =>
                              _CountedLabel(label, countLabelRead),
                        ),
                      ),
                    ),
                    for (var index = 1; index < 30; index++)
                      SeedSelectItem(
                        value: index,
                        label: 'Fallback $index',
                        labelWidget: _CountedLabel(
                          'Custom $index',
                          countOtherLabelRead,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNWidgets(30));
    String optionName() =>
        tester.getSemantics(find.text('Description')).getSemanticsData().label;
    expect(optionName(), 'Custom\nDescription');

    final owner = tester.binding.renderViews.single.owner!.semanticsOwner!;
    var updates = 0;
    void onUpdate() => updates++;
    labelReads = 0;
    otherLabelReads = 0;
    owner.addListener(onUpdate);
    try {
      unrelated.value = 'After';
      await tester.pump();
    } finally {
      owner.removeListener(onUpdate);
    }
    expect(updates, 1);
    expect([labelReads, otherLabelReads], [0, 0]);
    expect(find.bySemanticsLabel('After'), findsOneWidget);

    labelReads = 0;
    otherLabelReads = 0;
    option.value = '';
    await tester.pump();
    expect(labelReads, greaterThan(0));
    expect(otherLabelReads, 0);
    expect(optionName(), 'Fallback\nDescription');
    expect(tester.binding.hasScheduledFrame, isFalse);

    labelReads = 0;
    otherLabelReads = 0;
    option.value = 'Renamed';
    await tester.pump();
    expect(labelReads, greaterThan(0));
    expect(otherLabelReads, 0);
    expect(optionName(), 'Renamed\nDescription');
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}

class _CountedLabel extends LeafRenderObjectWidget {
  const _CountedLabel(this.label, this.onRead);

  final String label;
  final VoidCallback onRead;

  @override
  _RenderCountedLabel createRenderObject(BuildContext context) =>
      _RenderCountedLabel(label, onRead);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderCountedLabel renderObject,
  ) {
    renderObject.updateLabel(label);
  }
}

class _RenderCountedLabel extends RenderConstrainedBox {
  _RenderCountedLabel(this._label, this._onRead)
    : super(
        additionalConstraints: const BoxConstraints.tightFor(
          width: 24,
          height: 16,
        ),
      );

  String _label;
  final VoidCallback _onRead;

  void updateLabel(String label) {
    if (label == _label) return;
    _label = label;
    markNeedsSemanticsUpdate();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..textDirection = TextDirection.ltr
      ..attributedLabel = _MeasuredString(_label, _onRead);
  }
}

class _MeasuredString extends AttributedString {
  _MeasuredString(super.string, this._onRead);

  final VoidCallback _onRead;

  @override
  String get string {
    _onRead();
    return super.string;
  }
}
