import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  for (final enableHaptics in [true, false]) {
    testWidgets('wheel settles with haptics ${enableHaptics ? 'on' : 'off'}', (
      tester,
    ) async {
      final haptics = <Object?>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method.startsWith('HapticFeedback.')) {
          haptics.add(call.arguments);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final events = <String>[];
      final columns = [
        SeedWheelColumn.value(
          items: const ['Morning', 'Afternoon', 'Evening'],
          onIndexChange: (index, value) => events.add('index $index $value'),
          onValueChange: (value, details) =>
              events.add('value $value ${details.stepDelta}'),
        ),
        SeedWheelColumn.typed(
          items: const ['Loop', 'Next'],
          looping: true,
          onChanged: (index) => events.add('loop index $index'),
          onStepChanged: (index, delta) =>
              events.add('loop step $index $delta'),
        ),
      ];
      await tester.pumpWidget(
        seedAppSized(
          enableHaptics
              ? SeedWheelPicker(columns: columns)
              : SeedWheelPicker(columns: columns, hapticFeedback: false),
        ),
      );
      expect(haptics, isEmpty);

      await tester.tap(find.text('Evening'));
      expect(events, isEmpty);
      expect(haptics, isEmpty);
      await tester.pumpAndSettle();
      expect(events, [
        'index 1 Afternoon',
        'index 2 Evening',
        'value Evening 2',
      ]);
      final wheels = find.byType(ListWheelScrollView);
      final scroller = tester.widget<ListWheelScrollView>(wheels.first);
      expect(
        (scroller.controller! as FixedExtentScrollController).selectedItem,
        2,
      );
      const selectionClick = 'HapticFeedbackType.selectionClick';
      expect(haptics, [if (enableHaptics) selectionClick]);

      final loop = wheels.last;
      final itemExtent = tester.widget<ListWheelScrollView>(loop).itemExtent;
      await tester.tapAt(tester.getCenter(loop) + Offset(0, 2 * itemExtent));
      await tester.pumpAndSettle();
      expect(events, [
        'index 1 Afternoon',
        'index 2 Evening',
        'value Evening 2',
        'loop step 0 2',
      ]);
      expect(haptics, [
        if (enableHaptics) ...[selectionClick, selectionClick],
      ]);
    });
  }

  for (final kind in [
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
  ]) {
    testWidgets('wheel item tap selects and follows $kind focus policy', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final editorFocus = FocusNode();
      addTearDown(editorFocus.dispose);
      final values = <String>[];
      await tester.pumpWidget(
        _editorAndWheel(editorFocus, (value, _) => values.add(value)),
      );
      await tester.tap(find.byType(EditableText));
      await tester.enterText(find.byType(EditableText), 'editing');
      await tester.pumpAndSettle();
      expect(editorFocus.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);

      final item = find.text('Afternoon');
      if (kind == PointerDeviceKind.trackpad) {
        // Flutter reserves trackpad-kind pointer events for pan/zoom. Exercise
        // the click policy at the tap callback for this kind.
        final detectors = tester.widgetList<GestureDetector>(
          find.ancestor(of: item, matching: find.byType(GestureDetector)),
        );
        final detector = detectors.singleWhere(
          (widget) => widget.onTapUp != null,
        );
        detector.onTapUp!(
          TapUpDetails(kind: kind, globalPosition: tester.getCenter(item)),
        );
      } else {
        await tester.tap(item, kind: kind);
      }
      await tester.pumpAndSettle();
      expect(values, ['Afternoon']);

      final desktopClick =
          kind == PointerDeviceKind.mouse || kind == PointerDeviceKind.trackpad;
      expect(editorFocus.hasPrimaryFocus, !desktopClick);
      expect(tester.testTextInput.isVisible, !desktopClick);
      if (desktopClick) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(values, ['Afternoon', 'Morning']);
      }
    });
  }

  for (final useSemantics in [false, true]) {
    testWidgets(
      'wheel takes focus via ${useSemantics ? 'the semantics action' : 'Tab'}',
      (tester) async {
        final editorFocus = FocusNode();
        addTearDown(editorFocus.dispose);
        final values = <String>[];
        await tester.pumpWidget(
          _editorAndWheel(editorFocus, (value, _) => values.add(value)),
        );
        editorFocus.requestFocus();
        await tester.pumpAndSettle();
        expect(editorFocus.hasPrimaryFocus, isTrue);

        if (useSemantics) {
          final semantics = tester.ensureSemantics();
          await tester.pump();
          final node = tester.getSemantics(
            find.bySemanticsLabel('Time of day'),
          );
          expect(
            node.getSemanticsData().hasAction(SemanticsAction.focus),
            true,
          );
          node.owner!.performAction(node.id, SemanticsAction.focus);
          semantics.dispose();
        } else {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        }
        await tester.pumpAndSettle();
        expect(editorFocus.hasFocus, isFalse);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(values, ['Afternoon']);
      },
    );
  }
}

Widget _editorAndWheel(
  FocusNode editorFocus,
  void Function(String value, SeedWheelPickerValueChangeDetails details)
  onValueChange,
) => seedAppSized(
  Row(
    children: [
      Expanded(child: SeedTextInput(focusNode: editorFocus)),
      Expanded(
        child: SeedWheelPicker(
          columns: [
            SeedWheelColumn.value(
              items: const ['Morning', 'Afternoon', 'Evening'],
              semanticsLabel: 'Time of day',
              onValueChange: onValueChange,
            ),
          ],
        ),
      ),
    ],
  ),
  width: 480,
);
