import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

const _label = 'Choice number two';
const _width = 140.0;

void main() {
  const presets = {
    SeedButtonSize.xsmall: 32.0,
    SeedButtonSize.small: 36.0,
    SeedButtonSize.medium: 40.0,
    SeedButtonSize.large: 52.0,
  };
  for (final size in presets.keys) {
    testWidgets('$size icon-only surface includes its outline', (tester) async {
      const variants = [
        SeedButtonVariant.brandSolid,
        SeedButtonVariant.brandOutline,
        SeedButtonVariant.neutralOutline,
      ];
      await tester.pumpWidget(
        koreanAppCentered(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final variant in variants)
                SeedButton.iconOnly(
                  key: ValueKey(variant),
                  icon: const Icon(Icons.add),
                  onPressed: () {},
                  semanticsLabel: 'Add',
                  variant: variant,
                  size: size,
                ),
            ],
          ),
        ),
      );

      for (final variant in variants) {
        final button = find.byKey(ValueKey(variant));
        final surface = find.descendant(
          of: button,
          matching: find.byType(AnimatedContainer),
        );
        final icon = find.descendant(
          of: button,
          matching: find.byIcon(Icons.add),
        );
        final decoration =
            tester.widget<AnimatedContainer>(surface).decoration
                as BoxDecoration;
        expect(tester.getSize(surface), Size.square(presets[size]!));
        expect(tester.getSize(icon), Size.square(size.iconOnlySize));
        expect(tester.getCenter(icon), tester.getCenter(surface));
        expect(
          decoration.border?.dimensions,
          variant == SeedButtonVariant.brandSolid
              ? null
              : const EdgeInsets.all(1),
        );
      }
    });
  }

  final controls = <String, Widget Function(VoidCallback)>{
    'TextButton': (onTap) => SeedTextButton(
      label: _label,
      prefixIcon: const Icon(Icons.add),
      suffixIcon: const Icon(Icons.chevron_right),
      onPressed: onTap,
    ),
    'ToggleButton': (onTap) => SeedToggleButton(
      label: _label,
      prefixIcon: const Icon(Icons.add),
      suffixIcon: const Icon(Icons.chevron_right),
      selected: false,
      onSelectedChanged: (_) => onTap(),
    ),
    'ReactionButton': (onTap) => SeedReactionButton(
      label: _label,
      prefixIcon: const Icon(Icons.add),
      count: 123,
      isReacted: false,
      onReactedChanged: (_) => onTap(),
    ),
    'ContextualFloatingButton': (onTap) => SeedContextualFloatingButton(
      label: _label,
      icon: const Icon(Icons.add),
      onPressed: onTap,
      tone: SeedContextualFloatingButtonTone.layer,
    ),
    'Checkbox customLabel': (onTap) => SeedCheckbox(
      customLabel: const Text(_label),
      value: false,
      onChanged: (_) => onTap(),
    ),
  };
  for (final MapEntry(key: name, value: buildControl) in controls.entries) {
    testWidgets('$name fits label and icon at 140 dp and 2x', (tester) async {
      var taps = 0;
      final control = buildControl(() => taps++);
      await tester.pumpWidget(_scaledHost(control));

      expect(tester.takeException(), isNull);
      final controlRect = tester.getRect(find.byWidget(control));
      final labelRect = tester.getRect(find.text(_label));
      final icon = control is SeedCheckbox
          ? find.byType(SeedCheckmark)
          : find.byIcon(Icons.add);
      final iconRect = tester.getRect(icon);
      expect(controlRect.width, _width);
      expect(labelRect.width, greaterThan(0));
      expect(iconRect.width, greaterThan(0));
      expect(iconRect.left, greaterThanOrEqualTo(controlRect.left));
      expect(iconRect.right, lessThan(labelRect.left));
      expect(labelRect.right, lessThanOrEqualTo(controlRect.right));

      final suffix = find.byIcon(Icons.chevron_right);
      if (suffix.evaluate().isNotEmpty) {
        final suffixRect = tester.getRect(suffix);
        expect(suffixRect.left, greaterThan(labelRect.right));
        expect(suffixRect.right, lessThan(controlRect.right));
      }
      if (control is SeedReactionButton) {
        final countRect = tester.getRect(find.text('123'));
        expect(countRect.left, greaterThanOrEqualTo(labelRect.left));
        expect(countRect.right, lessThan(controlRect.right));
        expect(countRect.top, greaterThanOrEqualTo(labelRect.bottom));
      }
      if (control is SeedCheckbox) {
        expect(iconRect.center.dy, labelRect.center.dy);
      }

      expect(find.bySemanticsLabel(_label), findsOneWidget);
      await tester.tap(find.text(_label));
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(_scaledHost(control, width: 680));
      final wideLabel = tester.getRect(find.text(_label));
      expect(wideLabel.width, greaterThan(labelRect.width));
      if (control is SeedReactionButton || control is SeedToggleButton) {
        expect(wideLabel.height, labelRect.height);
      } else {
        expect(wideLabel.height, lessThan(labelRect.height));
      }
      if (control is SeedReactionButton) {
        final wideCount = tester.getRect(find.text('123'));
        expect(wideCount.left, greaterThan(wideLabel.right));
        expect(wideCount.center.dy, closeTo(wideLabel.center.dy, 0.01));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Checkbox still accepts an Expanded custom label', (
    tester,
  ) async {
    const control = SeedCheckbox(customLabel: Expanded(child: Text(_label)));
    await tester.pumpWidget(_scaledHost(control));

    final label = tester.getRect(find.text(_label));
    expect(label.right, tester.getRect(find.byWidget(control)).right);
    expect(tester.takeException(), isNull);
  });
}

Widget _scaledHost(Widget control, {double width = _width}) =>
    koreanAppCentered(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: SizedBox(width: width, child: control),
      ),
    );
