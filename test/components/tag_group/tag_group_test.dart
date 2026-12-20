import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

const _labels = ['광고', '끌올 3시간 전', '서초4동'];

Widget _host({
  required double width,
  SeedTagGroupSize size = SeedTagGroupSize.t2,
  double scale = 1,
  TextDirection direction = TextDirection.ltr,
  bool truncate = true,
  String? semanticsLabel,
}) => MaterialApp(
  theme: SeedThemeData.light(fontFamily: seedTestFontFamily).toThemeData(),
  home: Scaffold(
    body: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: Directionality(
        textDirection: direction,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: SeedTagGroup(
              size: size,
              truncate: truncate,
              items: [
                SeedTagItem(
                  label: _labels[0],
                  suffix: const Icon(Icons.campaign),
                  semanticsLabel: semanticsLabel,
                ),
                SeedTagItem(label: _labels[1]),
                SeedTagItem(
                  label: _labels[2],
                  icon: const Icon(Icons.location_on),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('rich labels keep their spans when truncated', (tester) async {
    const span = TextSpan(text: 'A rather long styled location name');
    const key = ValueKey('label');
    await tester.pumpWidget(
      seedAppSized(
        SeedTagGroup(
          truncate: true,
          items: [
            SeedTagItem(
              label: 'Location',
              labelWidget: RichText(key: key, text: span),
            ),
          ],
        ),
        width: 96,
      ),
    );
    final paragraph = tester.renderObject<RenderParagraph>(find.byKey(key));
    expect(paragraph.text, span);
    expect(paragraph.maxLines, 1);
    expect(paragraph.overflow, TextOverflow.ellipsis);
    expect(paragraph.didExceedMaxLines, true);
  });

  testWidgets(
    'custom text truncates to one line without repeating decorative icons',
    (tester) async {
      const text = 'A long location label with spaces';
      await tester.pumpWidget(
        seedAppSized(
          const SeedTagGroup(
            truncate: true,
            items: [
              SeedTagItem(
                label: 'Location',
                semanticsLabel: 'Location',
                labelWidget: Text(text),
                icon: Icon(Icons.place, semanticLabel: 'Location'),
                suffix: Icon(Icons.star, semanticLabel: 'Location'),
              ),
            ],
          ),
          width: 110,
        ),
      );
      final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
      expect(paragraph.maxLines, 1);
      expect(paragraph.overflow, TextOverflow.ellipsis);
      expect(paragraph.didExceedMaxLines, true);
      expect(find.bySemanticsLabel('Location'), findsOneWidget);
    },
  );

  setUpAll(loadSeedTestFonts);
  for (final size in SeedTagGroupSize.values) {
    for (final width in [220.0, 400.0]) {
      for (final direction in TextDirection.values) {
        testWidgets('TagGroup natural width $size $width $direction', (
          tester,
        ) async {
          await tester.pumpWidget(
            _host(width: width, size: size, direction: direction),
          );
          for (final label in _labels) {
            expect(
              tester
                  .renderObject<RenderParagraph>(find.text(label))
                  .didExceedMaxLines,
              isFalse,
              reason:
                  'The complete label fits inside the available group width.',
            );
          }
          expect(
            tester.getSize(find.byType(SeedTagGroup)).width,
            lessThanOrEqualTo(width),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
  testWidgets('TagGroup narrow truncation keeps labels in semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(
          _host(width: 90, scale: 2, direction: direction),
        );
        expect(
          tester.getSize(find.byType(SeedTagGroup)).width,
          lessThanOrEqualTo(90),
        );
        expect(
          _labels.any(
            (label) => tester
                .renderObject<RenderParagraph>(find.text(label))
                .didExceedMaxLines,
          ),
          isTrue,
          reason: 'Insufficient width still legitimately truncates.',
        );
        // Inspect the emitted tree: a zero-width RenderParagraph may still
        // have a local semantics node that is absent from this accessible tree.
        // The test binding exposes the pumped render view's semantics under
        // pipelineOwner; rootPipelineOwner owns no active semantics tree here.
        // Keep this actual accessibility-tree assertion instead of replacing
        // it with a detached, always-empty root.
        final tree =
            // ignore: deprecated_member_use
            tester.binding.pipelineOwner.semanticsOwner?.rootSemanticsNode
                ?.toStringDeep() ??
            '';
        for (final label in _labels) {
          expect(tree, contains(label));
        }
        expect(find.bySemanticsLabel('·'), findsNothing);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(
        _host(width: 90, scale: 2, semanticsLabel: '광고 메타데이터'),
      );
      expect(find.bySemanticsLabel('광고 메타데이터'), findsOneWidget);
    } finally {
      handle.dispose();
    }
  });
  testWidgets('TagGroup nontruncate still wraps without ellipsis', (
    tester,
  ) async {
    await tester.pumpWidget(_host(width: 90, scale: 2, truncate: false));
    for (final label in _labels) {
      expect(
        tester
            .renderObject<RenderParagraph>(find.text(label))
            .didExceedMaxLines,
        isFalse,
      );
    }
    expect(tester.takeException(), isNull);
  });
  group('semantics label', () {
    setUpAll(loadSeedTestFonts);

    testWidgets(
      'layout preserves each spoken label at narrow and scaled widths',
      (tester) async {
        for (final size in [SeedTagGroupSize.t2, SeedTagGroupSize.t4]) {
          for (final width in [96.0, 320.0, 600.0]) {
            for (final scale in [1.0, 2.0, 3.0]) {
              for (final label in [null, '광고 메타데이터']) {
                await tester.pumpWidget(
                  _host(
                    width: width,
                    size: size,
                    scale: scale,
                    semanticsLabel: label,
                  ),
                );
                final group = find.byType(SeedTagGroup);
                expect(
                  tester.getSize(group).width,
                  lessThanOrEqualTo(width + .1),
                );
                for (final name in [
                  label ?? _labels.first,
                  ..._labels.skip(1),
                ]) {
                  expect(
                    find.bySemanticsLabel(name),
                    findsOneWidget,
                    reason: '$size at width $width and scale $scale',
                  );
                }
                if (width == 600 && scale == 1) {
                  for (final text in _labels) {
                    expect(
                      tester
                          .renderObject<RenderParagraph>(find.text(text))
                          .didExceedMaxLines,
                      isFalse,
                    );
                  }
                }
              }
            }
          }
        }
      },
    );
  });

  group('wrapping', () {
    testWidgets('long tags wrap in a narrow container at 200 percent text', (
      tester,
    ) async {
      await tester.pumpWidget(
        koreanAppCentered(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: const SizedBox(
              width: 120,
              child: SeedTagGroup(
                items: [
                  SeedTagItem(label: '아주 긴 태그 정보입니다', icon: Icon(Icons.info)),
                  SeedTagItem(label: '다음 태그'),
                ],
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('separator layout', () {
    testWidgets('separator wraps with the following multiline tag', (
      tester,
    ) async {
      const label = 'Long label that wraps';
      await tester.pumpWidget(
        seedAppSized(
          const SeedTagGroup(
            separatorWidget: SizedBox(
              width: 10,
              height: 10,
              key: Key('marker'),
            ),
            items: [
              SeedTagItem(
                label: 'first',
                labelWidget: SizedBox(width: 64, height: 16),
              ),
              SeedTagItem(label: label),
            ],
          ),
          width: 80,
        ),
      );
      final marker = tester.getRect(find.byKey(const Key('marker')));
      final next = tester.getRect(find.text(label));
      expect(marker.center.dy, next.center.dy);
      expect(marker.right, next.left);
      expect(next.width, lessThanOrEqualTo(70));
      expect(next.height, greaterThan(20));
    });

    for (final truncate in [false, true]) {
      testWidgets(
        'separator spacing follows the rendered string or widget (truncate=$truncate)',
        (tester) async {
          const items = [SeedTagItem(label: 'A'), SeedTagItem(label: 'B')];
          Future<double> gap([String? separator, Widget? custom]) async {
            await tester.pumpWidget(
              seedAppSized(
                separator == null
                    ? SeedTagGroup(items: items, truncate: truncate)
                    : SeedTagGroup(
                        items: items,
                        truncate: truncate,
                        separator: separator,
                        separatorWidget: custom,
                      ),
              ),
            );
            return tester.getTopLeft(find.text('B')).dx -
                tester.getTopRight(find.text('A')).dx;
          }

          final defaultGap = await gap();
          expect(find.text(' · '), findsOneWidget);
          expect(defaultGap, tester.getSize(find.text(' · ')).width);
          final slash = await gap('/');
          expect(slash, tester.getSize(find.text('/')).width);
          expect(await gap(' / '), greaterThan(slash));
          expect(await gap(''), 0);
          expect(await gap('/', const SizedBox(width: 7)), 7);
        },
      );
    }
  });

  group('truncation', () {
    testWidgets(
      'tag truncation remeasures resized separators and preserves fixed tags',
      (tester) async {
        // The flexible tag must already be truncated before the separator grows.
        const longLabel =
            'A long label that needs truncation even at first layout';
        var separatorWidth = 20.0;
        late StateSetter update;
        await tester.pumpWidget(
          seedApp(
            StatefulBuilder(
              builder: (context, setState) {
                update = setState;
                return SizedBox(
                  width: 180,
                  child: SeedTagGroup(
                    truncate: true,
                    separatorWidget: SizedBox(width: separatorWidth),
                    items: const [
                      SeedTagItem(label: 'Fixed', flexShrink: 0),
                      SeedTagItem(label: longLabel),
                    ],
                  ),
                );
              },
            ),
          ),
        );
        final fixedWidth = tester.getSize(find.text('Fixed')).width;
        final longWidth = tester.getSize(find.text(longLabel)).width;
        expect(longWidth, closeTo(180 - fixedWidth - separatorWidth, .01));
        update(() => separatorWidth = 70);
        await tester.pump();
        expect(tester.getSize(find.text('Fixed')).width, fixedWidth);
        expect(
          tester.getSize(find.text(longLabel)).width,
          closeTo(longWidth - 50, .01),
        );
        expect(
          tester
              .state<ScrollableState>(find.byType(Scrollable))
              .position
              .maxScrollExtent,
          0,
        );
      },
    );
  });

  group('tag actions', () {
    Widget host(Widget child) => MaterialApp(
      theme: SeedThemeData.light().toThemeData(),
      home: Scaffold(
        body: Center(child: SizedBox(width: 350, child: child)),
      ),
    );

    testWidgets('tag suffix remains an independently accessible action', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var presses = 0;
      await tester.pumpWidget(
        host(
          SeedTagGroup(
            items: [
              SeedTagItem(
                label: 'Location',
                semanticsLabel: 'Place',
                suffix: IconButton(
                  onPressed: () => presses++,
                  tooltip: 'Edit place',
                  icon: const Icon(Icons.edit),
                ),
              ),
            ],
          ),
        ),
      );
      final nodes = tester.semantics.simulatedAccessibilityTraversal();
      expect(nodes.any((n) => n.label.contains('Place')), isTrue);
      final action = nodes.singleWhere(
        (n) => n.getSemanticsData().tooltip.contains('Edit place'),
      );
      expect(action.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
        action.id,
        SemanticsAction.tap,
      );
      await tester.pump();
      expect(presses, 1);
      semantics.dispose();
    });

    testWidgets('custom tag label retains an embedded action', (tester) async {
      final semantics = tester.ensureSemantics();
      var presses = 0;
      await tester.pumpWidget(
        host(
          SeedTagGroup(
            items: [
              SeedTagItem(
                label: 'Location',
                semanticsLabel: 'Place',
                labelWidget: TextButton(
                  onPressed: () => presses++,
                  child: const Text('Change place'),
                ),
              ),
            ],
          ),
        ),
      );
      final nodes = tester.semantics.simulatedAccessibilityTraversal();
      expect(nodes.any((n) => n.label.contains('Place')), isTrue);
      final action = nodes.singleWhere(
        (n) =>
            n.label.contains('Change place') &&
            n.getSemanticsData().hasAction(SemanticsAction.tap),
      );
      tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
        action.id,
        SemanticsAction.tap,
      );
      await tester.pump();
      expect(presses, 1);
      semantics.dispose();
    });
  });

  group('Suffix constraints', () {
    testWidgets('narrow custom tag suffixes share a row with a long label', (
      tester,
    ) async {
      const label = 'Long neighboring tag Long neighboring tag';
      const suffixKey = ValueKey('tag suffix');
      const separatorKey = ValueKey('tag separator');

      for (final suffixWidth in [0.0, 4.0, 12.0]) {
        await tester.pumpWidget(
          _tagGroupSuffixLayoutHost(
            SizedBox(
              width: 100,
              child: SeedTagGroup(
                truncate: true,
                separatorWidget: const SizedBox(width: 6, key: separatorKey),
                items: [
                  SeedTagItem(
                    label: '',
                    suffix: SizedBox(width: suffixWidth, key: suffixKey),
                  ),
                  const SeedTagItem(label: label),
                ],
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        final group = tester.getRect(find.byType(SeedTagGroup));
        final suffix = tester.getRect(find.byKey(suffixKey));
        final separator = tester.getRect(find.byKey(separatorKey));
        final neighbor = tester.getRect(find.text(label));
        expect(suffix.width, suffixWidth);
        expect(suffix.left, group.left + 2);
        expect(separator.left, closeTo(suffix.right, 0.01));
        expect(neighbor.left, closeTo(separator.right, 0.01));
        expect(neighbor.right, closeTo(group.right, 0.01));
        expect(
          tester.widget<Text>(find.text(label)).overflow,
          TextOverflow.ellipsis,
        );
      }
    });
  });
}

Widget _tagGroupSuffixLayoutHost(Widget child) => MaterialApp(
  theme: SeedThemeData.light().toThemeData(),
  home: Scaffold(
    body: Center(
      child: Directionality(textDirection: TextDirection.ltr, child: child),
    ),
  ),
);
