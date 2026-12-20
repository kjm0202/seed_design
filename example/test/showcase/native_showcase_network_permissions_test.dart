@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final example = Directory('example').existsSync() ? 'example/' : '';

  test('the macOS showcase allows outbound connections in all builds', () {
    for (final configuration in ['DebugProfile', 'Release']) {
      final entitlements = File(
        '${example}macos/Runner/$configuration.entitlements',
      ).readAsStringSync();
      expect(
        entitlements,
        matches(
          r'<key>com\.apple\.security\.network\.client</key>\s*<true\s*/>',
        ),
        reason: '$configuration must allow remote images in the sandbox',
      );
    }
  });

  test(
    'the Android showcase declares internet access in the main manifest',
    () {
      final manifest = File(
        '${example}android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      expect(
        manifest,
        matches(
          r'<uses-permission\b[^>]*\bandroid:name="android\.permission\.INTERNET"',
        ),
      );
    },
  );
}
