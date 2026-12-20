import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  group('Keyboard activation', () {
    testWidgets(
      'press ends immediately when disabled while replacing the focus node',
      (tester) async {
        final first = FocusNode();
        final second = FocusNode();
        addTearDown(first.dispose);
        addTearDown(second.dispose);
        var activated = 0;
        Widget build(FocusNode node, {bool enabled = true}) => seedAppCentered(
          SeedPressable(
            focusNode: node,
            enabled: enabled,
            onTap: () => activated++,
            child: const SizedBox(
              width: 120,
              height: 48,
              child: Text('Action'),
            ),
          ),
        );
        double scale() => tester
            .widget<Transform>(
              find.descendant(
                of: find.byType(SeedPressable),
                matching: find.byType(Transform),
              ),
            )
            .transform
            .entry(0, 0);
        await tester.pumpWidget(build(first));
        first.requestFocus();
        await tester.pumpAndSettle();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(scale(), lessThan(1));

        await tester.pumpWidget(build(second, enabled: false));
        expect(scale(), 1);
        final state = SeedInteractionState.maybeOf(
          tester.element(find.text('Action')),
        )!;
        expect(state.pressed, isFalse);
        expect(state.focused, isFalse);
        expect(state.focusVisible, isFalse);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
        await tester.pumpWidget(build(second));
        second.requestFocus();
        await tester.pumpAndSettle();
        expect(second.hasPrimaryFocus, isTrue);
        final before = activated;
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(activated, before + 1);
      },
    );

    testWidgets('only the active button owns focus when controls are nested', (
      tester,
    ) async {
      final outer = FocusNode();
      final inner = FocusNode();
      addTearDown(outer.dispose);
      addTearDown(inner.dispose);
      final taps = <String>[];
      await tester.pumpWidget(
        seedAppCentered(
          SeedPressable(
            focusNode: outer,
            onTap: () => taps.add('row'),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Row'),
                SeedPressable(
                  focusNode: inner,
                  onTap: () => taps.add('action'),
                  child: const Text('Action'),
                ),
              ],
            ),
          ),
        ),
      );
      void check(String text, bool focused) {
        final label = find.text(text);
        final state = SeedInteractionState.maybeOf(tester.element(label))!;
        expect(state.focused, focused, reason: text);
        expect(state.focusVisible, focused, reason: text);
        final flags = tester
            .getSemantics(label)
            .getSemanticsData()
            .flagsCollection;
        expect(
          flags.isFocused,
          focused ? ui.Tristate.isTrue : ui.Tristate.isFalse,
          reason: text,
        );
      }

      for (final reverse in [false, true]) {
        if (reverse) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        } else {
          outer.requestFocus();
          await tester.pumpAndSettle();
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        }
        await tester.pumpAndSettle();
        expect(outer.hasPrimaryFocus, reverse);
        expect(inner.hasPrimaryFocus, !reverse);
        check('Row', reverse);
        check('Action', !reverse);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
      }
      expect(taps, ['action', 'row']);
    });

    final keyboardHost = kIsWeb ? 'Chrome' : 'macOS VM';

    testWidgets('activates once per key press on $keyboardHost', (
      tester,
    ) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      var activations = 0;
      var arrowRepeats = 0;
      await tester.pumpWidget(
        seedAppCentered(
          Focus(
            canRequestFocus: false,
            onKeyEvent: (_, event) {
              if (event is KeyRepeatEvent &&
                  event.logicalKey == LogicalKeyboardKey.arrowRight) {
                arrowRepeats++;
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: SeedPressable(
              focusNode: focusNode,
              onTap: () => activations++,
              builder: (_, pressed) => Text(pressed ? 'Pressed' : 'Idle'),
            ),
          ),
        ),
      );
      // Use the same FocusNode that was passed to SeedPressable.
      focusNode.requestFocus();
      await tester.pump();
      expect(focusNode.hasPrimaryFocus, isTrue);

      for (final key in [
        LogicalKeyboardKey.space,
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.numpadEnter,
      ]) {
        final before = activations;
        await tester.sendKeyDownEvent(key);
        await tester.pump();
        expect(activations, before + 1, reason: key.debugName);
        expect(find.text('Pressed'), findsOneWidget, reason: key.debugName);
        await tester.sendKeyRepeatEvent(key);
        await tester.sendKeyRepeatEvent(key);
        await tester.sendKeyUpEvent(key);
        await tester.pump();
        expect(activations, before + 1, reason: key.debugName);
        expect(find.text('Idle'), findsOneWidget, reason: key.debugName);

        await tester.sendKeyEvent(key);
        expect(activations, before + 2, reason: key.debugName);
      }

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      expect(arrowRepeats, 1);
      expect(activations, 6);
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

    testWidgets('checkbox accepts only Space on $keyboardHost', (tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final values = <bool>[];
      var checked = false;
      await tester.pumpWidget(
        seedAppCentered(
          StatefulBuilder(
            builder: (_, update) => SeedCheckbox(
              focusNode: focusNode,
              checked: checked,
              onCheckedChange: (value) {
                values.add(value);
                update(() => checked = value);
              },
            ),
          ),
        ),
      );
      focusNode.requestFocus();
      await tester.pump();
      expect(focusNode.hasPrimaryFocus, isTrue);

      for (final key in [
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.numpadEnter,
      ]) {
        await tester.sendKeyDownEvent(key);
        expect(values, isEmpty, reason: key.debugName);
        await tester.sendKeyRepeatEvent(key);
        await tester.sendKeyUpEvent(key);
        expect(values, isEmpty, reason: key.debugName);
      }
      await tester.pump();
      expect(values, isEmpty);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(values, [true]);
    }, variant: const TargetPlatformVariant({TargetPlatform.macOS}));

    final spaceTargets = <String, Widget Function(VoidCallback)>{
      'SeedButton': (activate) =>
          SeedButton(label: 'Target', onPressed: activate),
      'SeedChip': (activate) => SeedChip(label: 'Target', onPressed: activate),
      'SeedToggleButton': (activate) =>
          SeedToggleButton(label: 'Target', onPressedChange: (_) => activate()),
    };

    for (final entry in spaceTargets.entries) {
      testWidgets(
        '${entry.key} activates on Space keydown and clears its pressed state on blur',
        (tester) async {
          final firstFocus = FocusNode();
          final nextFocus = FocusNode();
          addTearDown(firstFocus.dispose);
          addTearDown(nextFocus.dispose);
          var activations = 0;
          var nextActivations = 0;
          await tester.pumpWidget(
            seedAppCentered(
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SeedButton(
                    label: 'First',
                    focusNode: firstFocus,
                    onPressed: () {},
                  ),
                  entry.value(() => activations++),
                  SeedButton(
                    label: 'Next',
                    focusNode: nextFocus,
                    onPressed: () => nextActivations++,
                  ),
                ],
              ),
            ),
          );
          firstFocus.requestFocus();
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          expect(firstFocus.hasPrimaryFocus, isFalse);
          expect(nextFocus.hasPrimaryFocus, isFalse);

          bool pressed() =>
              SeedInteractionState.maybeOf(tester.element(find.text('Target')))!
                  .pressed;

          await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
          await tester.pump();
          expect(activations, 1);
          expect(pressed(), isTrue);
          await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
          expect(activations, 1);

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          expect(nextFocus.hasPrimaryFocus, isTrue);
          expect(pressed(), isFalse);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
          expect(activations, 1);
          expect(nextActivations, 0);
        },
        variant: const TargetPlatformVariant({TargetPlatform.macOS}),
      );
    }
  });

  group('Pointer and focus', () {
    testWidgets('enabling shows hover under a stationary mouse', (
      tester,
    ) async {
      final enabled = ValueNotifier(false);
      addTearDown(enabled.dispose);
      await tester.pumpWidget(
        seedAppCentered(
          ValueListenableBuilder<bool>(
            valueListenable: enabled,
            builder: (_, value, _) => SeedPressable(
              enabled: value,
              onTap: () {},
              builder: (_, engaged) => SizedBox(
                width: 120,
                height: 48,
                child: Text(engaged ? 'Hovered' : 'Idle'),
              ),
            ),
          ),
        ),
      );
      const device = 3;
      final mouse = TestGesture(
        dispatcher: tester.sendEventToBinding,
        kind: PointerDeviceKind.mouse,
        device: device,
      );
      await mouse.addPointer(
        location: tester.getCenter(find.byType(SeedPressable)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Idle'), findsOneWidget);
      expect(
        tester.binding.mouseTracker.debugDeviceActiveCursor(device),
        SystemMouseCursors.basic,
      );

      enabled.value = true;
      await tester.pump();
      expect(find.text('Hovered'), findsOneWidget);
      expect(
        tester.binding.mouseTracker.debugDeviceActiveCursor(device),
        SystemMouseCursors.click,
      );
      enabled.value = false;
      await tester.pump();
      expect(find.text('Idle'), findsOneWidget);

      await mouse.moveTo(Offset.zero);
      enabled.value = true;
      await tester.pump();
      expect(find.text('Idle'), findsOneWidget);
      await mouse.removePointer();
    });

    testWidgets(
      'mouse clicks and semantic taps take focus while touch and pen preserve it',
      (tester) async {
        final previous = FocusNode();
        final target = FocusNode();
        addTearDown(previous.dispose);
        addTearDown(target.dispose);
        var calls = 0;
        await tester.pumpWidget(
          seedAppCentered(
            Column(
              children: [
                Focus(focusNode: previous, child: const Text('Previous')),
                SeedPressable(
                  focusNode: target,
                  onTap: () => calls++,
                  child: const Text('Action'),
                ),
              ],
            ),
          ),
        );
        var expectedCalls = 0;
        for (final kind in [
          PointerDeviceKind.mouse,
          PointerDeviceKind.touch,
          PointerDeviceKind.stylus,
          PointerDeviceKind.invertedStylus,
        ]) {
          previous.requestFocus();
          await tester.pump();
          final takesFocus = kind == PointerDeviceKind.mouse;
          await tester.tap(find.text('Action'), kind: kind);
          await tester.pumpAndSettle();
          expect(calls, ++expectedCalls, reason: kind.name);
          expect(target.hasPrimaryFocus, takesFocus, reason: kind.name);
          expect(previous.hasPrimaryFocus, !takesFocus, reason: kind.name);
        }
        final node = tester.getSemantics(find.text('Action'));
        tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
          node.id,
          SemanticsAction.tap,
        );
        await tester.pumpAndSettle();
        expect(target.hasPrimaryFocus, isTrue);
        expect(calls, ++expectedCalls);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(calls, ++expectedCalls);
      },
    );

    for (final inputButton in [false, true]) {
      final name = inputButton ? 'SeedInputButton' : 'SeedButton';
      testWidgets('disabled $name changes a stationary mouse cursor', (
        tester,
      ) async {
        late StateSetter update;
        var enabled = true;
        var readOnly = false;
        var activations = 0;
        void activate() => activations++;

        await tester.pumpWidget(
          seedAppSized(
            StatefulBuilder(
              builder: (_, setState) {
                update = setState;
                return inputButton
                    ? SeedInputButton(
                        value: 'Target',
                        enabled: enabled,
                        readOnly: readOnly,
                        onPressed: activate,
                      )
                    : SeedButton(
                        label: 'Target',
                        enabled: enabled,
                        onPressed: activate,
                      );
              },
            ),
          ),
        );

        final target = tester.getCenter(find.text('Target'));
        const device = 7;
        final mouse = TestGesture(
          dispatcher: tester.sendEventToBinding,
          kind: PointerDeviceKind.mouse,
          device: device,
        );
        final tracker = tester.binding.mouseTracker;
        await mouse.addPointer(location: target);
        await tester.pumpAndSettle();
        expect(
          tracker.debugDeviceActiveCursor(device),
          SystemMouseCursors.click,
        );

        update(() => enabled = false);
        await tester.pump();
        expect(
          tracker.debugDeviceActiveCursor(device),
          SystemMouseCursors.forbidden,
        );
        await mouse.down(target);
        await mouse.up();
        expect(activations, 0);

        if (inputButton) {
          update(() => readOnly = true);
          await tester.pump();
          expect(
            tracker.debugDeviceActiveCursor(device),
            SystemMouseCursors.forbidden,
          );
          update(() => enabled = true);
          await tester.pump();
          expect(
            tracker.debugDeviceActiveCursor(device),
            SystemMouseCursors.basic,
          );
        }

        update(() {
          enabled = true;
          readOnly = false;
        });
        await tester.pump();
        expect(
          tracker.debugDeviceActiveCursor(device),
          SystemMouseCursors.click,
        );
        await mouse.down(target);
        await mouse.up();
        expect(activations, 1);
        await mouse.removePointer();
      });
    }
  });

  group('Motion feedback', () {
    testWidgets('measurement and motion changes preserve child state', (
      tester,
    ) async {
      Widget host({bool reduced = false, bool scale = true}) => seedAppCentered(
        MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: SeedPressable(
            enableScale: scale,
            onTap: () {},
            child: StatefulBuilder(
              builder: (_, _) => const SizedBox.square(dimension: 48),
            ),
          ),
        ),
      );
      final child = find.descendant(
        of: find.byType(SeedPressable),
        matching: find.byType(StatefulBuilder),
      );
      await tester.pumpWidget(host());
      final initial = tester.state(child);
      await tester.pumpAndSettle();
      expect(tester.state(child), same(initial));
      for (final surface in [
        host(reduced: true),
        host(),
        host(scale: false),
        host(),
      ]) {
        await tester.pumpWidget(surface);
        expect(tester.state(child), same(initial));
      }
    });

    testWidgets(
      'feedback retains the local pointer until keyboard activation',
      (tester) async {
        var taps = 0;
        await tester.pumpWidget(
          seedAppCentered(
            SeedPressable(
              autofocus: true,
              onTap: () => taps++,
              child: const Text('Target'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final target = find.text('Target');
        SeedInteractionState interaction() =>
            SeedInteractionState.maybeOf(tester.element(target))!;
        final touch = await tester.startGesture(tester.getCenter(target));
        await tester.pump(const Duration(milliseconds: 120));
        expect(interaction().pointerKind, PointerDeviceKind.touch);
        await touch.cancel();
        await tester.pumpAndSettle();
        expect(interaction().pressed, isFalse);
        expect(interaction().pointerKind, PointerDeviceKind.touch);
        expect(taps, 0);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(interaction().pressed, isTrue);
        expect(interaction().pointerKind, isNull);
        expect(taps, 1);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
      },
    );

    testWidgets('a mouse press ends visually when the pointer leaves', (
      tester,
    ) async {
      var pressed = false;
      await tester.pumpWidget(
        seedAppCentered(
          SeedPressable(
            onTap: () {},
            builder: (context, _) {
              pressed = SeedInteractionState.maybeOf(context)!.pressed;
              return const SizedBox.square(dimension: 48);
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final edge =
          tester.getTopRight(find.byType(SeedPressable)) +
          const Offset(-0.25, 24);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: edge);
      await mouse.down(edge);
      await tester.pump(const Duration(milliseconds: 120));
      expect(pressed, isTrue);
      await mouse.moveBy(const Offset(0.5, 0));
      await tester.pump();
      expect(pressed, isFalse);
      await mouse.up();
      await mouse.removePointer();
    });

    testWidgets('disabled surface scale schedules no animation ticks', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        seedAppCentered(
          SeedPressable(
            enableScale: false,
            onTap: () => taps++,
            builder: (context, _) => SizedBox(
              width: 160,
              height: 60,
              child: Text(
                SeedInteractionState.maybeOf(context)!.pressed
                    ? 'Pressed'
                    : 'Idle',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final surface = find.byType(SeedPressable);
      final pointer = await tester.startGesture(tester.getCenter(surface));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.text('Pressed'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);
      expect(
        find.descendant(of: surface, matching: find.byType(Transform)),
        findsNothing,
      );

      await pointer.up();
      await tester.pump();
      expect(taps, 1);
      expect(find.text('Idle'), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('content can still scale independently of its surface', (
      tester,
    ) async {
      await tester.pumpWidget(
        seedAppCentered(
          SeedPressable(
            enableScale: false,
            onTap: () {},
            child: const SizedBox(
              width: 160,
              height: 60,
              child: Center(child: SeedContentScale(child: Text('Content'))),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      double scale() =>
          tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

      final pointer = await tester.startGesture(
        tester.getCenter(find.text('Content')),
      );
      await tester.pump(const Duration(milliseconds: 120));
      expect(scale(), closeTo((60 - 2) / 60, 0.0001));
      await pointer.up();
      await tester.pumpAndSettle();
      expect(scale(), 1);
    });

    testWidgets('only motion changes rebuild Pressables', (tester) async {
      final media = ValueNotifier(const MediaQueryData());
      addTearDown(media.dispose);
      var builds = 0;
      final surfaces = Column(
        children: List.generate(
          30,
          (_) => SeedPressable(
            onTap: () {},
            builder: (_, _) {
              builds++;
              return const SizedBox(width: 100, height: 12);
            },
          ),
        ),
      );
      await tester.pumpWidget(
        seedAppCentered(
          ValueListenableBuilder<MediaQueryData>(
            valueListenable: media,
            child: surfaces,
            builder: (_, data, child) => MediaQuery(data: data, child: child!),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final initialBuilds = builds;
      for (final inset in [40.0, 80.0, 120.0]) {
        media.value = media.value.copyWith(
          viewInsets: EdgeInsets.only(bottom: inset),
        );
        await tester.pump();
        expect(builds, initialBuilds);
      }

      final surface = find.byType(SeedPressable).first;
      final transform = find.descendant(
        of: surface,
        matching: find.byType(Transform),
      );
      final pointer = await tester.startGesture(tester.getCenter(surface));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        tester.widget<Transform>(transform).transform.entry(0, 0),
        lessThan(1),
      );
      expect(tester.binding.transientCallbackCount, greaterThan(0));

      final beforeReducedMotion = builds;
      media.value = media.value.copyWith(disableAnimations: true);
      await tester.pump();
      expect(builds - beforeReducedMotion, 30);
      expect(transform, findsNothing);
      expect(tester.binding.transientCallbackCount, 0);
      await pointer.up();
      await tester.pumpAndSettle();
    });
  });
}
