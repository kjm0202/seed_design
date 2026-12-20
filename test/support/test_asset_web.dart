import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter_test/flutter_test.dart' show addTearDown;

// flutter test --platform chrome normally replaces every family with Ahem.
// Preserve the other browser-test defaults and restore them after this group.
void useTestFontFamily() {
  final original = ui_web.TestEnvironment.instance;
  if (!original.forceTestFonts) return;
  ui_web.TestEnvironment.setUp(
    ui_web.TestEnvironment(
      ignorePlatformMessages: original.ignorePlatformMessages,
      disableFontFallbacks: original.disableFontFallbacks,
      keepSemanticsDisabledOnUpdate: original.keepSemanticsDisabledOnUpdate,
      defaultToTestUrlStrategy: original.defaultToTestUrlStrategy,
    ),
  );
  addTearDown(() => ui_web.TestEnvironment.setUp(original));
}

// The browser test server exposes test/ at its root, independent of each
// suite's iframe URL. These fixtures are deliberately outside pubspec assets.
Future<ByteData> readTestAsset(String path) {
  final url = Uri.base.resolve('/${path.replaceFirst(RegExp(r"^test/"), "")}');
  return ui_web.assetManager.load(url.toString());
}
