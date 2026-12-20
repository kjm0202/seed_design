import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:seed_design/seed_design.dart';

import '../../support/seed_test_fonts.dart';
import '../../support/seed_test_host.dart';

void main() {
  setUpAll(loadSeedTestFonts);

  group('Text fitting', () {
    testWidgets('normal wrapping collapses line breaks before fitting', (
      tester,
    ) async {
      final reports = <bool>[];
      const original = 'A \r\n\t B';
      Widget host(double width) => seedAppCentered(
        SizedBox(
          width: width,
          child: SeedMiddleTruncate(
            original,
            // Keep A… narrower than A B even with proportional glyphs.
            style: _fittingStyle.copyWith(wordSpacing: 12),
            onTruncate: reports.add,
          ),
        ),
      );

      await tester.pumpWidget(host(60));
      expect(_truncatedText(tester), 'A B');
      expect(find.bySemanticsLabel(original), findsOneWidget);
      expect(reports, [false]);
      await tester.pumpWidget(host(25));
      expect(_truncatedText(tester), 'A…');
      expect(reports, [false, true]);
    });

    testWidgets('text that fits is unchanged and reported as not truncated', (
      tester,
    ) async {
      final reports = <bool>[];
      await tester.pumpWidget(
        _at(
          400,
          SeedMiddleTruncate(
            'short.pdf',
            style: _style,
            onTruncate: reports.add,
          ),
        ),
      );
      await tester.pump();
      expect(_onlyText(tester), 'short.pdf');
      expect(reports, [false]);
    });

    testWidgets('long text keeps its start and the last end characters', (
      tester,
    ) async {
      const name = 'quarterly-business-review-final-version-2026.pdf';
      final reports = <bool>[];
      await tester.pumpWidget(
        _at(
          160,
          SeedMiddleTruncate(
            name,
            end: 4,
            style: _style,
            onTruncate: reports.add,
          ),
        ),
      );
      await tester.pump();
      final shown = _onlyText(tester);
      expect(shown, contains('…'));
      expect(shown, endsWith('….pdf'));
      expect(name.startsWith(shown.substring(0, shown.indexOf('…'))), isTrue);
      expect(shown.length, lessThan(name.length));
      expect(reports, [true]);
      // Fits on the single line it is allowed.
      final paragraph = tester.renderObject<RenderParagraph>(
        find.byType(RichText),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
      // The full text is still spoken.
      expect(find.bySemanticsLabel(name), findsOneWidget);
    });

    testWidgets('the longest start that fits is kept', (tester) async {
      const name = 'abcdefghijklmnopqrstuvwxyz.txt';
      await tester.pumpWidget(
        _at(120, const SeedMiddleTruncate(name, end: 4, style: _style)),
      );
      final shown = _onlyText(tester);
      final start = shown.substring(0, shown.indexOf('…'));
      // One more start character would overflow, measured with the style the
      // widget actually painted.
      final paragraph = tester.renderObject<RenderParagraph>(
        find.byType(RichText),
      );
      final painter = TextPainter(
        text: TextSpan(
          text: '${name.substring(0, start.length + 1)}….txt',
          style: paragraph.text.style,
        ),
        textDirection: TextDirection.ltr,
        textScaler: paragraph.textScaler,
        maxLines: 1,
      )..layout(maxWidth: 120);
      expect(painter.didExceedMaxLines, isTrue);
      painter.dispose();
    });

    testWidgets('maxLines lets the text use more lines before shortening', (
      tester,
    ) async {
      const name = 'quarterly-business-review-final-version-2026.pdf';
      await tester.pumpWidget(
        _at(160, const SeedMiddleTruncate(name, end: 4, style: _style)),
      );
      final oneLine = _onlyText(tester);
      await tester.pumpWidget(
        _at(
          160,
          const SeedMiddleTruncate(name, end: 4, maxLines: 2, style: _style),
        ),
      );
      final twoLines = _onlyText(tester);
      expect(twoLines.length, greaterThan(oneLine.length));
      expect(twoLines, endsWith('.pdf'));
    });

    testWidgets('a kept end that alone overflows is shortened from its start', (
      tester,
    ) async {
      await tester.pumpWidget(
        _at(
          40,
          const SeedMiddleTruncate(
            'name.verylongextension',
            end: 18,
            style: _style,
          ),
        ),
      );
      final shown = _onlyText(tester);
      expect(shown, startsWith('…'));
      expect('.verylongextension'.endsWith(shown.substring(1)), isTrue);
    });

    testWidgets('emoji and Hangul are not split', (tester) async {
      const name = '가나다라마바사아자차카타파하👨‍👩‍👧‍👦가나다라마바사.png';
      await tester.pumpWidget(
        _at(120, const SeedMiddleTruncate(name, end: 4, style: _style)),
      );
      final shown = _onlyText(tester).characters;
      for (final character in shown) {
        expect(
          name.characters.contains(character) || character == '…',
          isTrue,
          reason: character,
        );
      }
    });

    testWidgets('keeps the last word visible in a width-unbounded Row', (
      tester,
    ) async {
      const original = 'first\nlast';
      final reports = <bool>[];
      Widget host(int maxLines) => seedAppCentered(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SeedMiddleTruncate(
              original,
              end: 4,
              maxLines: maxLines,
              style: _fittingStyle,
              onTruncate: reports.add,
            ),
          ],
        ),
      );

      await tester.pumpWidget(host(1));
      expect(_paragraph(tester).constraints.hasBoundedWidth, isFalse);
      expect(_truncatedText(tester), 'first…last');
      expect(_suffixBoxes(tester, 'last'), isNotEmpty);
      expect(_paragraph(tester).didExceedMaxLines, isFalse);
      expect(find.bySemanticsLabel(original), findsOneWidget);
      expect(reports, [true]);

      await tester.pumpWidget(host(2));
      expect(_truncatedText(tester), original);
      expect(_suffixBoxes(tester, 'last'), isNotEmpty);
      expect(reports, [true, false]);
    });

    testWidgets('keeps the suffix inside the clip with softWrap off', (
      tester,
    ) async {
      const name = 'abcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyz.pdf';
      final reports = <bool>[];
      Widget host(bool softWrap, {String text = name}) => seedAppCentered(
        SizedBox(
          width: 100,
          child: DefaultTextStyle(
            style: _fittingStyle,
            softWrap: softWrap,
            child: SeedMiddleTruncate(
              text,
              end: 4,
              maxLines: 2,
              onTruncate: reports.add,
            ),
          ),
        ),
      );

      await tester.pumpWidget(host(true));
      final wrapped = _truncatedText(tester);
      expect(wrapped, endsWith('….pdf'));
      expect(reports, [true]);
      final wrappedBox = _suffixBoxes(tester, '.pdf').last;
      expect(_paragraph(tester).softWrap, isTrue);
      expect(wrappedBox.right, lessThanOrEqualTo(100));

      await tester.pumpWidget(host(false));
      final unwrappedBox = _suffixBoxes(tester, '.pdf').single;
      expect(_paragraph(tester).softWrap, isFalse);
      expect(_truncatedText(tester).length, lessThan(wrapped.length));
      expect(unwrappedBox.top, lessThan(wrappedBox.top));
      expect(unwrappedBox.right, lessThanOrEqualTo(100));
      expect(_paragraph(tester).didExceedMaxLines, isFalse);
      expect(reports, [true]);

      const withBreak = 'first\nlast.pdf';
      await tester.pumpWidget(host(false, text: withBreak));
      expect(_truncatedText(tester), withBreak);
      expect(
        _suffixBoxes(tester, '.pdf').single.top,
        greaterThan(unwrappedBox.top),
      );
      expect(reports, [true, false]);
    });
  });

  group('Refitting after changes', () {
    testWidgets('refits when the width grows and reports the change', (
      tester,
    ) async {
      const name = 'quarterly-business-review.pdf';
      final reports = <bool>[];
      Widget at(double width) => _at(
        width,
        SeedMiddleTruncate(
          name,
          end: 4,
          style: _style,
          onTruncate: reports.add,
        ),
      );
      await tester.pumpWidget(at(100));
      await tester.pump();
      expect(_onlyText(tester), contains('…'));
      await tester.pumpWidget(at(600));
      await tester.pump();
      expect(_onlyText(tester), name);
      expect(reports, [true, false]);
    });

    testWidgets('refits when the platform toggles Bold Text', (tester) async {
      const name = 'quarterly-business-review.pdf';
      const suffix = '.pdf';
      const style = TextStyle(
        inherit: false,
        fontFamily: seedTestFontFamily,
        fontSize: 16,
        fontWeight: FontWeight.w400,
      );
      // Fit the file name at regular weight, but make bold weight overflow.
      final painter = TextPainter(
        text: const TextSpan(text: name, style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      final regularWidth = painter.width;
      painter.text = TextSpan(
        text: name,
        style: style.copyWith(fontWeight: FontWeight.w700),
      );
      painter.layout();
      final boldWidth = painter.width;
      painter.dispose();
      expect(boldWidth, greaterThan(regularWidth));
      final width = (regularWidth + boldWidth) / 2;

      final reports = <bool>[];
      final dispatcher = tester.platformDispatcher;
      const regularFeatures = FakeAccessibilityFeatures();
      dispatcher.accessibilityFeaturesTestValue = regularFeatures;
      addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);

      await tester.pumpWidget(
        _at(
          width,
          SeedMiddleTruncate(
            name,
            end: 4,
            style: style,
            onTruncate: reports.add,
          ),
        ),
      );
      final paragraphFinder = find.byType(RichText);
      final regular = tester.renderObject<RenderParagraph>(paragraphFinder);
      expect(regular.text.style?.fontWeight, FontWeight.w400);
      expect(regular.didExceedMaxLines, isFalse);
      expect(_onlyText(tester), name);
      expect(reports, [false]);

      dispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(boldText: true);
      await tester.pump();
      final bold = tester.renderObject<RenderParagraph>(paragraphFinder);
      expect(bold.text.style?.fontWeight, FontWeight.w700);
      final shown = _onlyText(tester);
      expect(
        bold.didExceedMaxLines,
        isFalse,
        reason: 'Displayed "$shown" with onTruncate reports $reports',
      );
      expect(shown, endsWith('…$suffix'));
      final suffixBox = bold
          .getBoxesForSelection(
            TextSelection(
              baseOffset: shown.length - suffix.length,
              extentOffset: shown.length,
            ),
          )
          .single;
      expect(suffixBox.left, greaterThanOrEqualTo(0));
      expect(suffixBox.right, lessThanOrEqualTo(bold.size.width));
      expect(find.bySemanticsLabel(name), findsOneWidget);
      await tester.pump();
      expect(reports, [false, true]);

      dispatcher.accessibilityFeaturesTestValue = regularFeatures;
      await tester.pump();
      expect(_onlyText(tester), name);
      expect(reports, [false, true, false]);
    });

    testWidgets('refits after accessibility spacing and scale change', (
      tester,
    ) async {
      const name = 'abcdefghijklmnopqrstuvwxyz.pdf';
      Widget host({
        double? spacing,
        TextScaler scaler = TextScaler.noScaling,
      }) => seedAppCentered(
        MediaQuery(
          data: MediaQueryData(
            textScaler: scaler,
            letterSpacingOverride: spacing,
          ),
          child: const SizedBox(
            width: 100,
            child: SeedMiddleTruncate(name, end: 4, style: _fittingStyle),
          ),
        ),
      );

      await tester.pumpWidget(host());
      final initial = _truncatedText(tester);
      await tester.pumpWidget(host(spacing: 5));
      final spaced = _truncatedText(tester);
      expect(spaced.length, lessThan(initial.length));
      expect(_suffixBoxes(tester, '.pdf').single.right, lessThanOrEqualTo(100));
      expect(_paragraph(tester).didExceedMaxLines, isFalse);

      await tester.pumpWidget(host(scaler: TextScaler.linear(1.5)));
      expect(_truncatedText(tester).length, lessThan(initial.length));
      expect(_suffixBoxes(tester, '.pdf').single.right, lessThanOrEqualTo(100));
      expect(_paragraph(tester).didExceedMaxLines, isFalse);
    });
  });

  group('Attachment names', () {
    testWidgets('attachment names keep their extension over two lines', (
      tester,
    ) async {
      const name = 'a-very-long-attachment-file-name-for-the-report.pdf';
      await tester.pumpWidget(
        koreanAppCentered(
          const SeedAttachmentInput(
            items: [
              SeedAttachmentItem(
                id: '1',
                name: name,
                type: SeedAttachmentType.file,
              ),
            ],
          ),
        ),
      );
      final truncate = tester.widget<SeedMiddleTruncate>(
        find.byType(SeedMiddleTruncate),
      );
      expect(truncate.text, name);
      expect(truncate.end, 4);
      expect(truncate.maxLines, 2);
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byType(SeedMiddleTruncate),
                matching: find.byType(Text),
              ),
            )
            .data,
        endsWith('….pdf'),
      );
    });

    testWidgets('reuses file-name fitting while upload progress changes', (
      tester,
    ) async {
      var fitCalls = 0;
      final measuring = <TextPainter>{};
      final scaler = _CountingTextScaler(() {
        if (measuring.isNotEmpty) fitCalls++;
      });
      void trackMeasurement(ObjectEvent event) {
        final object = event.object;
        if (object is! TextPainter) return;
        // The two-line fitter tries several candidates with one painter.
        // RenderParagraph already supplies its text at construction.
        if (event is ObjectCreated &&
            identical(object.textScaler, scaler) &&
            object.maxLines == 2 &&
            object.text == null) {
          measuring.add(object);
        } else if (event is ObjectDisposed) {
          measuring.remove(object);
        }
      }

      final allocations = FlutterMemoryAllocations.instance;
      allocations.addListener(trackMeasurement);
      addTearDown(() => allocations.removeListener(trackMeasurement));
      final upload = ValueNotifier<double>(0);
      addTearDown(upload.dispose);
      final name = '${List.filled(36, 'report-part-').join()}.pdf';
      await tester.pumpWidget(
        seedAppCentered(
          MediaQuery(
            data: MediaQueryData(textScaler: scaler),
            child: ValueListenableBuilder<double>(
              valueListenable: upload,
              builder: (_, progress, _) => SeedAttachmentInput(
                items: [
                  SeedAttachmentItem(
                    id: 'report',
                    name: name,
                    type: SeedAttachmentType.file,
                  ),
                  SeedAttachmentItem(
                    id: 'upload',
                    type: SeedAttachmentType.file,
                    status: SeedAttachmentStatus.loading,
                    progress: progress,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      final initial = _truncatedText(tester);
      expect(initial, endsWith('….pdf'));
      expect(fitCalls, greaterThan(1));
      expect(measuring, isEmpty);
      for (final progress in [0.25, 0.5, 0.75]) {
        fitCalls = 0;
        upload.value = progress;
        await tester.pump();
        expect(
          tester
              .widget<SeedProgressCircle>(find.byType(SeedProgressCircle))
              .value,
          progress,
        );
        expect(_truncatedText(tester), initial);
        expect(fitCalls, 0);
      }

      await PaintingBinding.instance.handleSystemMessage({
        'type': 'fontsChange',
      });
      await tester.pump();
      expect(fitCalls, greaterThan(1));
      expect(measuring, isEmpty);
      expect(_truncatedText(tester), initial);
    });
  });
}

const _style = TextStyle(fontSize: 14, height: 1.4);

String _onlyText(WidgetTester tester) =>
    tester.widget<Text>(find.byType(Text)).data!;

Widget _at(double width, Widget child) =>
    fontApp(SizedBox(width: width, child: child));

const _fittingStyle = TextStyle(
  inherit: false,
  fontFamily: seedTestFontFamily,
  fontSize: 12,
);

final _text = find.descendant(
  of: find.byType(SeedMiddleTruncate),
  matching: find.byType(Text),
);
final _richText = find.descendant(of: _text, matching: find.byType(RichText));

String _truncatedText(WidgetTester tester) => tester.widget<Text>(_text).data!;

RenderParagraph _paragraph(WidgetTester tester) =>
    tester.renderObject<RenderParagraph>(_richText);

List<Rect> _suffixBoxes(WidgetTester tester, String suffix) {
  final shown = _truncatedText(tester);
  expect(shown, endsWith(suffix));
  return _paragraph(tester)
      .getBoxesForSelection(
        TextSelection(
          baseOffset: shown.length - suffix.length,
          extentOffset: shown.length,
        ),
      )
      .map((box) => box.toRect())
      .toList();
}

class _CountingTextScaler extends TextScaler {
  const _CountingTextScaler(this.onScale);

  final VoidCallback onScale;

  @override
  double scale(double fontSize) {
    onScale();
    return fontSize;
  }

  @override
  double get textScaleFactor => 1;
}
