import 'package:intl/intl.dart' show DateFormat, Intl;
import 'package:material_ui/material_ui.dart';

/// Resolves the requested picker locale to a name supported by Intl.
String resolveSeedPickerLocale(BuildContext context, Locale? locale) {
  const fallback = 'en_US';
  final requestedLocale = locale ?? Localizations.maybeLocaleOf(context);
  if (requestedLocale == null) return fallback;
  final requested = requestedLocale.toString();
  if (DateFormat.localeExists(requested)) return requested;

  final script = requestedLocale.scriptCode;
  if (script != null && requestedLocale.countryCode != null) {
    // Intl's next fallback drops the script, even if its data is available.
    final languageAndScript = '${requestedLocale.languageCode}_$script';
    if (DateFormat.localeExists(languageAndScript)) return languageAndScript;
  }

  return Intl.verifiedLocale(
    requested,
    DateFormat.localeExists,
    onFailure: (_) => fallback,
  )!;
}
