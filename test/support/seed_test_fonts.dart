import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import 'test_asset_io.dart' if (dart.library.js_interop) 'test_asset_web.dart';

const seedTestFontFamily = 'SeedTestWantedSans';
bool _loaded = false;

/// Bundled test-only font: independent of fonts installed on the host machine.
Future<void> loadSeedTestFonts({
  String fontDirectory = 'test/assets/fonts',
}) async {
  useTestFontFamily();
  if (_loaded) return;
  final loader = FontLoader(seedTestFontFamily)
    ..addFont(readTestAsset('$fontDirectory/WantedSansVariable.ttf'));
  await loader.load();
  if (!kIsWeb) {
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  }
  _loaded = true;
}
