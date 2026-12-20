import 'package:material_ui/material_ui.dart';

/// The official headless `MiddleTruncate`: shortens text in the middle so that
/// it fits in [maxLines], keeping its start and the last [end] characters.
///
/// For file names, pass the extension length as [end] so that
/// `report-final-version.pdf` becomes `report-fi…on.pdf`. The text is fitted
/// again whenever the available width, the text or the style changes.
///
/// With a bounded width and normal wrapping, runs of spaces, tabs and
/// line breaks render as a single space. Unbounded layouts and explicit
/// no-wrap contexts retain hard line breaks.
///
/// Characters are counted as user-perceived characters (grapheme clusters),
/// so an emoji or a combined Hangul syllable is never split.
class SeedMiddleTruncate extends StatefulWidget {
  /// Creates a middle-truncated [text].
  ///
  /// [end] defaults to 0, [ellipsis] to `…`, and [maxLines] to 1.
  const SeedMiddleTruncate(
    this.text, {
    super.key,
    this.end = 0,
    this.ellipsis = '…',
    this.maxLines = 1,
    this.onTruncate,
    this.style,
    this.textAlign,
    this.semanticsLabel,
  }) : assert(maxLines > 0);

  /// The full text, the official `children`.
  final String text;

  /// Number of characters kept from the end. When even the ellipsis and
  /// these characters do not fit, the end is shortened too.
  final int end;

  /// Inserted where characters were removed.
  final String ellipsis;

  /// Number of lines the shortened text may use.
  final int maxLines;

  /// Reports whether the text had to be shortened, after each fitting whose
  /// result differs from the previous one.
  final ValueChanged<bool>? onTruncate;

  /// Text style, merged with the ambient [DefaultTextStyle].
  final TextStyle? style;

  /// Alignment of the lines.
  final TextAlign? textAlign;

  /// Spoken text. Defaults to the full [text], so a screen reader hears what
  /// was shortened on screen. This is a Flutter extension; the official
  /// element exposes only the shortened text.
  final String? semanticsLabel;

  @override
  State<SeedMiddleTruncate> createState() => _SeedMiddleTruncateState();
}

typedef _FitInputs = ({
  String text,
  int end,
  String ellipsis,
  int maxLines,
  double minWidth,
  double maxWidth,
  bool softWrap,
  TextStyle style,
  TextAlign textAlign,
  TextDirection textDirection,
  TextScaler textScaler,
  Locale? locale,
  TextWidthBasis textWidthBasis,
  TextHeightBehavior? textHeightBehavior,
});

typedef _FitResult = ({String text, bool truncated});

class _SeedMiddleTruncateState extends State<SeedMiddleTruncate> {
  ({_FitInputs inputs, _FitResult result})? _lastFit;
  bool? _reported;

  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_invalidateFit);
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_invalidateFit);
    super.dispose();
  }

  void _invalidateFit() {
    setState(() => _lastFit = null);
  }

  void _report(bool truncated) {
    if (widget.onTruncate == null || truncated == _reported) return;
    _reported = truncated;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onTruncate?.call(truncated);
    });
  }

  static final _collapsibleWhitespace = RegExp(r'[ \t\r\n]+');

  _FitResult _fit(_FitInputs inputs) {
    final text = inputs.text;
    if (text.isEmpty || inputs.maxWidth <= 0) {
      return (text: text, truncated: false);
    }
    // Collapse after slicing so end still counts original grapheme clusters.
    String display(String candidate) =>
        inputs.softWrap && inputs.maxWidth.isFinite
        ? candidate.replaceAll(_collapsibleWhitespace, ' ')
        : candidate;
    final painter = TextPainter(
      textDirection: inputs.textDirection,
      textScaler: inputs.textScaler,
      locale: inputs.locale,
      maxLines: inputs.maxLines,
      textAlign: inputs.textAlign,
      textWidthBasis: inputs.textWidthBasis,
      textHeightBehavior: inputs.textHeightBehavior,
    );
    // RenderParagraph lays out unwrapped text at its natural width, then clips
    // any excess at the box boundary.
    final layoutWidth = inputs.softWrap ? inputs.maxWidth : double.infinity;
    bool fits(String candidate) {
      painter.text = TextSpan(text: candidate, style: inputs.style);
      painter.layout(minWidth: inputs.minWidth, maxWidth: layoutWidth);
      return !painter.didExceedMaxLines && painter.width <= inputs.maxWidth;
    }

    try {
      final full = display(text);
      if (fits(full)) {
        return (text: full, truncated: false);
      }
      final characters = text.characters.toList();
      final keep = inputs.end.abs().clamp(0, characters.length);
      final endPart = characters.sublist(characters.length - keep);
      final startPart = characters.sublist(0, characters.length - keep);
      String join(List<String> start, List<String> end) =>
          display('${start.join()}${inputs.ellipsis}${end.join()}');

      // As in the official hook: when the ellipsis and the kept end alone
      // overflow, keep as much of the end as fits and drop the start.
      if (!fits(join(const [], endPart))) {
        var low = 0, high = endPart.length;
        while (low < high) {
          final mid = (low + high + 1) ~/ 2;
          if (fits(join(const [], endPart.sublist(endPart.length - mid)))) {
            low = mid;
          } else {
            high = mid - 1;
          }
        }
        return (
          text: join(const [], endPart.sublist(endPart.length - low)),
          truncated: true,
        );
      }
      var low = 0, high = startPart.length;
      while (low < high) {
        final mid = (low + high + 1) ~/ 2;
        if (fits(join(startPart.sublist(0, mid), endPart))) {
          low = mid;
        } else {
          high = mid - 1;
        }
      }
      return (text: join(startPart.sublist(0, low), endPart), truncated: true);
    } finally {
      painter.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final defaults = DefaultTextStyle.of(context);
      var style = defaults.style.merge(widget.style);
      if (MediaQuery.boldTextOf(context)) {
        style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
      }
      final lineHeight = MediaQuery.maybeLineHeightScaleFactorOverrideOf(
        context,
      );
      final letterSpacing = MediaQuery.maybeLetterSpacingOverrideOf(context);
      final wordSpacing = MediaQuery.maybeWordSpacingOverrideOf(context);
      if (lineHeight != null || letterSpacing != null || wordSpacing != null) {
        style = style.merge(
          TextStyle(
            height: lineHeight,
            letterSpacing: letterSpacing,
            wordSpacing: wordSpacing,
          ),
        );
      }
      final inputs = (
        text: widget.text,
        end: widget.end,
        ellipsis: widget.ellipsis,
        maxLines: widget.maxLines,
        minWidth: constraints.minWidth,
        maxWidth: constraints.maxWidth,
        softWrap: defaults.softWrap,
        style: style,
        textAlign: widget.textAlign ?? defaults.textAlign ?? TextAlign.start,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
        textWidthBasis: defaults.textWidthBasis,
        textHeightBehavior:
            defaults.textHeightBehavior ??
            DefaultTextHeightBehavior.maybeOf(context),
      );
      if (_lastFit?.inputs != inputs) {
        _lastFit = (inputs: inputs, result: _fit(inputs));
      }
      final result = _lastFit!.result;
      _report(result.truncated);

      return Text(
        result.text,
        style: widget.style,
        textAlign: widget.textAlign,
        softWrap: inputs.softWrap,
        maxLines: widget.maxLines,
        overflow: TextOverflow.clip,
        semanticsLabel: widget.semanticsLabel ?? widget.text,
      );
    },
  );
}
