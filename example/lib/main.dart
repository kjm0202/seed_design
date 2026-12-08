import 'package:flutter/widgets.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'stackflow_spa/stackflow_spa.dart';

/// Runs the SEED Design Stackflow SPA example.
void main() {
  // React's historySyncPlugin uses path URLs such as /accordion.
  setUrlStrategy(_ShowcaseUrlStrategy());
  runApp(const StackflowSpaApp());
}

class _ShowcaseUrlStrategy extends PathUrlStrategy {
  _ShowcaseUrlStrategy() : super(BrowserPlatformLocation(), true);

  @override
  String getPath() => canonicalizeShowcaseLocation(super.getPath(), (path) {
    // Rewrite the current entry before Router reports its canonical URL.
    // PathUrlStrategy applies the deployment base href when writing it back.
    replaceState(getState(), '', path);
  });
}

/// Upgrades an old hash route in the base-relative browser location.
String canonicalizeShowcaseLocation(
  String location,
  ValueChanged<String> replace,
) {
  final hashStart = location.indexOf('#');
  if (hashStart == -1) return location;

  final path = location.substring(0, hashStart);
  if (path != '/' && !path.startsWith('/?')) return path;

  final fragment = location.substring(hashStart + 1);
  if (!fragment.startsWith('/')) return path;
  final legacy = Uri.tryParse(fragment);
  if (legacy == null ||
      legacy.hasAuthority ||
      !legacy.path.startsWith('/') ||
      legacy.path.startsWith('//')) {
    return path;
  }

  final canonical = legacy.removeFragment().toString();
  replace(canonical);
  return canonical;
}
