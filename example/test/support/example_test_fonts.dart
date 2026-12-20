import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

Future<void>? _wantedSans;

/// Browser tests serve test/ without the app bundle and use Flutter test fonts.
Future<void> loadExampleTestFonts() {
  if (kIsWeb) return Future<void>.value();
  return _wantedSans ??= _loadWantedSans();
}

Future<void> _loadWantedSans() {
  final loader = FontLoader('WantedSans')
    ..addFont(rootBundle.load('assets/fonts/WantedSansVariable.ttf'));
  return loader.load();
}
