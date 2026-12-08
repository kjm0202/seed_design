import 'package:intl/intl.dart' show Intl, NumberFormat;
import 'package:intl/number_symbols.dart' show NumberSymbols;
import 'package:material_ui/material_ui.dart';

final _symbolsByLocale = <Locale, NumberSymbols>{};
final _numberCharacters = RegExp(r'[0-9.\-]');

/// Localizes the digits, decimal separator and minus sign of an ungrouped
/// number without changing its precision.
String localizeSeedNumber(BuildContext context, String asciiNumber) {
  final locale = Localizations.maybeLocaleOf(context);
  if (locale == null) return asciiNumber;
  final symbols = _symbolsByLocale.putIfAbsent(locale, () {
    final name = Intl.verifiedLocale(
      locale.toString(),
      NumberFormat.localeExists,
      onFailure: (_) => 'en_US',
    );
    return NumberFormat.decimalPattern(name).symbols;
  });
  if (symbols.ZERO_DIGIT == '0' &&
      symbols.DECIMAL_SEP == '.' &&
      symbols.MINUS_SIGN == '-') {
    return asciiNumber;
  }
  final zero = symbols.ZERO_DIGIT.runes.first;
  return asciiNumber.replaceAllMapped(_numberCharacters, (match) {
    final character = match[0]!;
    return switch (character) {
      '.' => symbols.DECIMAL_SEP,
      '-' => symbols.MINUS_SIGN,
      _ => String.fromCharCode(zero + character.codeUnitAt(0) - 0x30),
    };
  });
}
