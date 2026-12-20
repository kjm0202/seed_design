import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/rendering.dart' show RenderParagraph, SemanticsNode;
import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_host.dart';

void main() {
  testWidgets(
    'a replacement mark keeps the switch row as the only selection target',
    (tester) async {
      final changes = <bool>[];
      await tester.pumpWidget(
        seedAppSized(
          SeedSwitchListItem(
            title: 'Custom',
            showMark: false,
            suffix: const Icon(Icons.star),
            onCheckedChange: changes.add,
          ),
        ),
      );
      expect(find.byType(SeedSwitchMark), findsNothing);
      await tester.tap(find.byIcon(Icons.star));
      await tester.pumpAndSettle();
      expect(changes, [true]);
      expect(
        tester.getSemantics(find.text('Custom')).flagsCollection.isToggled,
        ui.Tristate.isTrue,
      );
    },
  );

  testWidgets(
    'controlled selection rows retain keyboard focus and validation without callbacks',
    (tester) async {
      await tester.pumpWidget(
        seedAppSized(
          const SeedList(
            children: [
              SeedCheckListItem(
                title: 'Check',
                checked: true,
                required: true,
                invalid: true,
              ),
              SeedSwitchListItem(
                title: 'Switch',
                checked: true,
                required: true,
                invalid: true,
              ),
            ],
          ),
        ),
      );
      expect(tester.getSize(find.byType(SeedCheckmark)), const Size.square(20));
      for (final label in ['Check', 'Switch']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        final data = find.semantics
            .byLabel(label)
            .evaluate()
            .single
            .getSemanticsData();
        expect(data.flagsCollection.isFocused, ui.Tristate.isTrue);
        expect(data.flagsCollection.isRequired, ui.Tristate.isTrue);
        expect(data.validationResult, ui.SemanticsValidationResult.invalid);
        if (label == 'Check') {
          expect(data.flagsCollection.isChecked, ui.CheckedState.isTrue);
        } else {
          expect(data.flagsCollection.isToggled, ui.Tristate.isTrue);
          final mark = tester.element(find.byType(SeedSwitchMark));
          expect(SeedInteractionState.maybeOf(mark)?.focusVisible, isFalse);
        }
      }
    },
  );

  testWidgets(
    'radio group disabled foreground reaches the row title and detail',
    (tester) async {
      await tester.pumpWidget(
        seedAppSized(
          const SeedRadioGroup<int>(
            enabled: false,
            value: 1,
            child: SeedRadioListItem<int>(
              value: 1,
              title: 'Option',
              detail: 'Detail',
              markAtStart: false,
            ),
          ),
        ),
      );
      final disabled = tester
          .element(find.text('Option'))
          .seedColor
          .fg
          .disabled;
      expect(_style(tester, 'Option').color, disabled);
      expect(_style(tester, 'Detail').color, disabled);
      expect(
        tester.widget<SeedListItem>(find.byType(SeedListItem)).suffix,
        isNotNull,
      );
    },
  );

  testWidgets(
    'leading ghost check supports highlighted top alignment and styled trailing text',
    (tester) async {
      await tester.pumpWidget(
        seedAppSized(
          const SeedCheckListItem(
            title: 'Option',
            detail: '',
            defaultChecked: true,
            markAtStart: true,
            size: SeedCheckboxSize.large,
            variant: SeedCheckboxVariant.ghost,
            highlighted: true,
            align: SeedListItemAlign.top,
            suffix: Text('Extra'),
          ),
        ),
      );
      final mark = find.byType(SeedCheckmark);
      expect(
        tester.widget<SeedCheckmark>(mark).variant,
        SeedCheckboxVariant.ghost,
      );
      expect(tester.getSize(mark), const Size.square(24));
      expect(
        tester.getCenter(mark).dx,
        lessThan(tester.getCenter(find.text('Option')).dx),
      );
      expect(find.text(''), findsNothing);
      final row = tester.widget<SeedListItem>(find.byType(SeedListItem));
      expect(row.highlighted, isTrue);
      expect(row.align, SeedListItemAlign.top);
      final context = tester.element(find.text('Extra'));
      expect(_style(tester, 'Extra').color, context.seedColor.fg.neutralSubtle);
      expect(
        _style(tester, 'Extra').fontSize,
        context.seedTypography.t5Regular.fontSize,
      );
    },
  );

  testWidgets('section labels can supply a heading level or opt out', (
    tester,
  ) async {
    await tester.pumpWidget(
      seedAppSized(const SeedListHeader(title: 'Heading', headingLevel: 2)),
    );
    expect(
      tester.getSemantics(find.text('Heading')).getSemanticsData().headingLevel,
      2,
    );
    await tester.pumpWidget(
      seedAppSized(const SeedListHeader(title: 'Label', headingLevel: 0)),
    );
    expect(
      tester.getSemantics(find.text('Label')).flagsCollection.isHeader,
      isFalse,
    );
  });

  group('Directional layout', () {
    for (final direction in TextDirection.values) {
      final rtl = direction == TextDirection.rtl;
      Widget host(Widget child) => seedAppSized(
        Directionality(textDirection: direction, child: child),
        width: 320,
      );

      testWidgets('list body leaves a gap before suffix in ${direction.name}', (
        tester,
      ) async {
        const titleKey = Key('List title');
        const suffixKey = Key('List suffix');
        await tester.pumpWidget(
          host(
            const SeedListItem(
              title: SizedBox(
                key: titleKey,
                width: double.infinity,
                height: 20,
              ),
              suffix: Icon(Icons.chevron_right, key: suffixKey),
            ),
          ),
        );
        final row = tester.getRect(find.byType(SeedListItem));
        final title = tester.getRect(find.byKey(titleKey));
        final suffix = tester.getRect(find.byKey(suffixKey));
        expect(rtl ? title.left - suffix.right : suffix.left - title.right, 10);
        expect(rtl ? row.right - title.right : title.left - row.left, 16);
        expect(rtl ? suffix.left - row.left : row.right - suffix.right, 16);
      });
    }
  });

  group('Selection controls', () {
    testWidgets('radio row has one named selection and activation node', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final changes = <int?>[];
      await tester.pumpWidget(
        seedAppSized(
          SeedRadioGroup<int>(
            defaultValue: 1,
            onValueChange: changes.add,
            child: const SeedList(
              showDividers: true,
              children: [
                SeedRadioListItem<int>(title: 'Row', value: 1),
                SeedRadioListItem<int>(
                  title: 'Other',
                  detail: 'More information',
                  value: 2,
                ),
                SeedRadioListItem<int>(
                  title: 'Unavailable',
                  value: 3,
                  enabled: false,
                ),
                SeedListItem(titleText: 'Info'),
                SeedListItem(titleText: 'Muted info', enabled: false),
              ],
            ),
          ),
        ),
      );

      final owner = tester.binding.renderViews.first.owner!.semanticsOwner!;
      SemanticsNode radio(String name) {
        final options = <SemanticsNode>[];
        void visit(SemanticsNode node) {
          if (node.flagsCollection.isInMutuallyExclusiveGroup) {
            options.add(node);
          }
          node.visitChildren((child) {
            visit(child);
            return true;
          });
        }

        visit(owner.rootSemanticsNode!);
        expect(options, hasLength(3));
        return options.singleWhere(
          (node) => node.label.split('\n').first == name,
        );
      }

      final selected = radio('Row');
      expect(selected.flagsCollection.isChecked, ui.CheckedState.isTrue);
      expect(
        selected.getSemanticsData().hasAction(ui.SemanticsAction.tap),
        isTrue,
      );

      final other = radio('Other');
      expect(other.label, contains('More information'));
      expect(other.flagsCollection.isChecked, ui.CheckedState.isFalse);
      expect(other.flagsCollection.isEnabled, ui.Tristate.isTrue);
      expect(
        other.getSemanticsData().hasAction(ui.SemanticsAction.tap),
        isTrue,
      );

      final unavailable = radio('Unavailable');
      expect(unavailable.flagsCollection.isChecked, ui.CheckedState.isFalse);
      expect(unavailable.flagsCollection.isEnabled, ui.Tristate.isFalse);
      expect(
        unavailable.getSemanticsData().hasAction(ui.SemanticsAction.tap),
        isFalse,
      );
      for (final label in ['Info', 'Muted info']) {
        final info = find.semantics.byLabel(label).evaluate().single;
        expect(info.flagsCollection.isEnabled, ui.Tristate.none);
        expect(
          info.getSemanticsData().hasAction(ui.SemanticsAction.tap),
          isFalse,
        );
      }
      expect(find.byType(SeedDivider), findsNWidgets(5));

      owner.performAction(other.id, ui.SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect(changes, [2]);
      expect(radio('Other').flagsCollection.isChecked, ui.CheckedState.isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(changes, [2, 1]);
      await tester.tap(find.text('Other'));
      await tester.pumpAndSettle();
      expect(changes, [2, 1, 2]);
      semantics.dispose();
    });

    for (final isSwitch in [false, true]) {
      final control = isSwitch ? 'Switch' : 'Check';
      testWidgets('$control row follows the outer Fieldset lock', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final changes = <bool>[];
        final row = isSwitch
            ? SeedSwitchListItem(title: control, onCheckedChange: changes.add)
            : SeedCheckListItem(title: control, onCheckedChange: changes.add);
        final label = find.text(control);
        final mark = isSwitch
            ? find.byType(SeedSwitchMark)
            : find.byType(SeedCheckmark);

        Future<void> pumpFieldset(bool enabled) async {
          await tester.pumpWidget(
            seedAppSized(
              SeedFieldset(
                enabled: enabled,
                child: SeedFieldset(child: row),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        SemanticsData rowData() => find.semantics
            .byLabel(control)
            .evaluate()
            .single
            .getSemanticsData();

        Future<void> focusRow() async {
          final node = find.semantics.byLabel(control).evaluate().single;
          node.owner!.performAction(node.id, ui.SemanticsAction.focus);
          await tester.pumpAndSettle();
          expect(rowData().flagsCollection.isFocused, ui.Tristate.isTrue);
        }

        void expectState({required bool enabled, required bool selected}) {
          final data = rowData();
          expect(
            data.flagsCollection.isEnabled,
            enabled ? ui.Tristate.isTrue : ui.Tristate.isFalse,
          );
          expect(data.hasAction(ui.SemanticsAction.tap), enabled);
          expect(data.hasAction(ui.SemanticsAction.focus), enabled);
          if (isSwitch) {
            expect(
              data.flagsCollection.isToggled,
              selected ? ui.Tristate.isTrue : ui.Tristate.isFalse,
            );
          } else {
            expect(
              data.flagsCollection.isChecked,
              selected ? ui.CheckedState.isTrue : ui.CheckedState.isFalse,
            );
          }
        }

        await pumpFieldset(true);
        expectState(enabled: true, selected: false);
        await tester.tap(label);
        await tester.pumpAndSettle();
        expect(changes, [true]);
        expectState(enabled: true, selected: true);
        await focusRow();

        await pumpFieldset(false);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.tapAt(tester.getCenter(mark));
        await tester.tap(label);
        await tester.pumpAndSettle();
        expect(changes, [true]);
        expectState(enabled: false, selected: true);
        final colors = tester.element(label).seedColor;
        expect(_style(tester, control).color, colors.fg.disabled);
        if (isSwitch) {
          final opacity = find.descendant(
            of: mark,
            matching: find.byType(Opacity),
          );
          expect(tester.widget<Opacity>(opacity).opacity, closeTo(0.38, 0.001));
        } else {
          expect(IconTheme.of(tester.element(mark)).color, colors.fg.disabled);
        }
        await pumpFieldset(true);
        expectState(enabled: true, selected: true);
        await focusRow();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(changes, [true, false]);
        expectState(enabled: true, selected: false);
        semantics.dispose();
      });
    }
  });

  group('Auxiliary and trailing slots', () {
    testWidgets('320dp auxiliary text fits at 1x and wraps in bounds at 2x', (
      tester,
    ) async {
      const value = '123456789012345';
      Rect bounds(String text) => tester.getRect(find.text(text));
      double suffixHeight = 0;
      for (final scale in [1.0, 2.0]) {
        await tester.pumpWidget(
          seedAppSized(
            MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: const SeedListItem(titleText: 'A', suffixText: value),
            ),
            width: 320,
          ),
        );
        expect(tester.takeException(), isNull);
        final row = tester.getRect(find.byType(SeedListItem));
        expect(bounds('A').width, greaterThanOrEqualTo(16 * scale));
        expect(bounds(value).right, row.right - 16);
        expect(bounds(value).left, greaterThan(bounds('A').right));
        if (scale == 1) {
          suffixHeight = bounds(value).height;
          expect(suffixHeight, bounds('A').height);
        } else {
          expect(bounds(value).height, greaterThan(2 * suffixHeight));
        }
      }
    });

    testWidgets(
      'long auxiliary text preserves the leading and trailing widgets',
      (tester) async {
        const value = '123456789012345';
        for (final direction in TextDirection.values) {
          var taps = 0;
          await tester.pumpWidget(
            seedAppSized(
              MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(2)),
                child: Directionality(
                  textDirection: direction,
                  child: SeedListItem(
                    titleText: 'A',
                    prefix: const Icon(Icons.info),
                    suffixText: value,
                    suffix: GestureDetector(
                      onTap: () => taps++,
                      child: const Icon(Icons.chevron_right),
                    ),
                    align: SeedListItemAlign.top,
                  ),
                ),
              ),
              width: 320,
            ),
          );
          expect(tester.takeException(), isNull);
          final leading = tester.getRect(find.byIcon(Icons.info));
          final title = tester.getRect(find.text('A'));
          final auxiliary = tester.getRect(find.text(value));
          final trailing = tester.getRect(find.byIcon(Icons.chevron_right));
          expect(title.width, greaterThanOrEqualTo(32));
          expect(leading.top, title.top);
          expect(title.top, auxiliary.top);
          expect(auxiliary.center.dy, trailing.center.dy);
          if (direction == TextDirection.ltr) {
            expect(leading.right, lessThan(title.left));
            expect(title.right, lessThan(auxiliary.left));
            expect(auxiliary.right, lessThan(trailing.left));
          } else {
            expect(leading.left, greaterThan(title.right));
            expect(title.left, greaterThan(auxiliary.right));
            expect(auxiliary.left, greaterThan(trailing.right));
          }
          await tester.tap(find.byIcon(Icons.chevron_right));
          expect(taps, 1);
        }
      },
    );

    testWidgets('changing auxiliary text preserves a stateful trailing slot', (
      tester,
    ) async {
      Widget row(String? suffixText) => seedAppSized(
        IntrinsicHeight(
          child: SeedListItem(
            titleText: 'A',
            suffixText: suffixText,
            suffix: const SizedBox(width: 72, child: TextField()),
          ),
        ),
        width: 320,
      );

      await tester.pumpWidget(row(null));
      await tester.enterText(find.byType(TextField), 'draft');
      await tester.pumpWidget(row('123456789012345'));
      expect(find.text('draft'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(row(null));
      expect(find.text('draft'), findsOneWidget);
    });
  });

  group('Slot typography', () {
    testWidgets(
      'widget title and detail inherit slot defaults with explicit overrides',
      (tester) async {
        const explicitColor = Color(0xff123456);
        const explicitStyle = TextStyle(fontSize: 30, color: explicitColor);
        for (final enabled in [true, false]) {
          await tester.pumpWidget(
            seedAppSized(
              DefaultTextStyle(
                style: const TextStyle(fontSize: 40, color: Color(0xff00ff00)),
                child: SeedList(
                  children: [
                    SeedListItem(
                      enabled: enabled,
                      titleText: 'String title',
                      detailText: 'String detail',
                    ),
                    SeedListItem(
                      enabled: enabled,
                      title: const Text('Widget title'),
                      detail: const Column(
                        children: [
                          Text('Widget detail'),
                          Text('Custom size', style: TextStyle(fontSize: 25)),
                        ],
                      ),
                    ),
                    SeedListItem(
                      enabled: enabled,
                      title: const Text('Custom title', style: explicitStyle),
                      detail: const Text('Custom detail', style: explicitStyle),
                    ),
                  ],
                ),
              ),
            ),
          );
          final colors = tester.element(find.text('Widget title')).seedColor;
          expect(
            _style(tester, 'Widget title'),
            _style(tester, 'String title'),
          );
          expect(
            _style(tester, 'Widget title').color,
            enabled ? colors.fg.neutral : colors.fg.disabled,
          );
          expect(
            _style(tester, 'Widget detail'),
            _style(tester, 'String detail'),
          );
          expect(
            _style(tester, 'Widget detail').color,
            enabled ? colors.fg.neutralSubtle : colors.fg.disabled,
          );
          expect(_style(tester, 'Custom size').fontSize, 25);
          expect(
            _style(tester, 'Custom size').color,
            _style(tester, 'String detail').color,
          );
          for (final label in ['Custom title', 'Custom detail']) {
            expect(_style(tester, label).fontSize, explicitStyle.fontSize);
            expect(_style(tester, label).color, explicitColor);
          }
        }
      },
    );

    testWidgets('header suffix inherits both variants and honors overrides', (
      tester,
    ) async {
      const customColor = Color(0xff563412);
      for (final dark in [false, true]) {
        for (final variant in SeedListHeaderVariant.values) {
          await tester.pumpWidget(
            scaledApp(
              SeedListHeader(
                title: 'Heading',
                variant: variant,
                suffix: const Column(
                  children: [
                    Text('Inherit'),
                    Text('Custom color', style: TextStyle(color: customColor)),
                    Text(
                      'Custom weight',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
              dark: dark,
            ),
          );
          final colors = tester.element(find.text('Heading')).seedColor;
          final isBold = variant == SeedListHeaderVariant.boldSolid;
          final color = isBold ? colors.fg.neutral : colors.fg.neutralSubtle;
          final weight = isBold ? FontWeight.w700 : FontWeight.w500;
          final heading = _style(tester, 'Heading');
          final inherited = _style(tester, 'Inherit');
          expect(heading.color, color);
          expect(heading.fontWeight, weight);
          expect(inherited.color, color);
          expect(inherited.fontWeight, weight);
          expect(inherited.fontSize, heading.fontSize);
          expect(_style(tester, 'Custom color').color, customColor);
          expect(_style(tester, 'Custom color').fontWeight, weight);
          expect(_style(tester, 'Custom weight').color, color);
          expect(_style(tester, 'Custom weight').fontWeight, FontWeight.w900);
        }
      }
    });

    testWidgets('disabled suffix text stays neutral subtle in both themes', (
      tester,
    ) async {
      for (final dark in [false, true]) {
        for (final enabled in [true, false]) {
          await tester.pumpWidget(
            scaledApp(
              SizedBox(
                width: 320,
                child: SeedListItem(
                  titleText: 'Title',
                  detailText: 'Detail',
                  suffixText: 'Auxiliary',
                  suffix: const Icon(Icons.chevron_right),
                  enabled: enabled,
                ),
              ),
              dark: dark,
            ),
          );
          final colors = tester.element(find.text('Title')).seedColor;
          expect(_style(tester, 'Auxiliary').color, colors.fg.neutralSubtle);
          expect(
            _style(tester, 'Title').color,
            enabled ? colors.fg.neutral : colors.fg.disabled,
          );
          expect(
            _style(tester, 'Detail').color,
            enabled ? colors.fg.neutralSubtle : colors.fg.disabled,
          );
          expect(
            IconTheme.of(tester.element(find.byIcon(Icons.chevron_right)))
                .color,
            enabled ? colors.fg.neutralSubtle : colors.fg.disabled,
          );
        }
      }
    });
  });

  group('Link accessibility', () {
    testWidgets('the link owns its name before and after its Avatar loads', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final uri = Uri.parse('https://example.com/profile');
      final provider = _PendingAvatarImage();
      var activations = 0;
      await tester.pumpWidget(
        seedAppSized(
          SeedList(
            children: [
              SeedListLinkItem(
                uri: uri,
                titleText: 'Profile destination',
                prefix: SeedAvatar(image: provider),
                onTap: () => activations++,
              ),
            ],
          ),
          width: 400,
        ),
      );

      final owner = tester.binding.renderViews.single.owner!.semanticsOwner!;
      Future<int> activateLink() async {
        final link = find.semantics
            .byPredicate((node) => node.flagsCollection.isLink)
            .evaluate()
            .single;
        expect(link.label, 'Profile destination');
        expect(link.getSemanticsData().linkUrl, uri);
        expect(
          link.getSemanticsData().hasAction(ui.SemanticsAction.tap),
          isTrue,
        );
        owner.performAction(link.id, ui.SemanticsAction.tap);
        await tester.pump();
        return link.id;
      }

      expect(find.byType(SeedIdentityPlaceholder), findsOneWidget);
      final pendingLink = await activateLink();
      expect(activations, 1);

      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawColor(const Color(0xff2266cc), ui.BlendMode.src);
      final picture = recorder.endRecording();
      final image = picture.toImageSync(8, 8);
      picture.dispose();
      provider.frame.complete(ImageInfo(image: image));
      await tester.pumpAndSettle();
      expect(find.byType(SeedIdentityPlaceholder), findsNothing);
      expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
      expect(await activateLink(), pendingLink);
      expect(activations, 2);
      final avatar = find.semantics
          .byPredicate((node) => node.flagsCollection.isImage)
          .evaluate()
          .single;
      expect(avatar.label, isNot(contains('Profile destination')));
      expect(avatar.rect.size, const Size.square(48));

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(activations, 3);
      await tester.tap(find.byType(SeedAvatar));
      await tester.pump();
      expect(activations, 4);
      semantics.dispose();
    });

    testWidgets('widget labels stay separate from link adornments', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        seedAppSized(
          SeedListLinkItem(
            uri: Uri.parse('https://example.com/profile'),
            title: const Text('Open profile'),
            detail: const Text('Profile settings'),
            prefix: const Icon(Icons.person, semanticLabel: 'Account'),
            suffixText: 'New',
            suffix: const Icon(Icons.chevron_right, semanticLabel: 'Trailing'),
            onTap: () {},
          ),
        ),
      );

      final link = find.semantics
          .byPredicate((node) => node.flagsCollection.isLink)
          .evaluate()
          .single;
      expect(link.label, 'Open profile\nProfile settings');
      for (final label in ['Account', 'New', 'Trailing']) {
        final accessory = find.semantics.byLabel(label).evaluate().single;
        expect(
          accessory.getSemanticsData().hasAction(ui.SemanticsAction.tap),
          isFalse,
        );
      }
      semantics.dispose();
    });
  });
}

TextStyle _style(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(find.text(text)).text.style!;

class _PendingAvatarImage extends ImageProvider<_PendingAvatarImage> {
  final frame = Completer<ImageInfo>();

  @override
  Future<_PendingAvatarImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _PendingAvatarImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(frame.future);
}
