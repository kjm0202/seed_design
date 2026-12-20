import 'dart:js_interop';

import 'package:flutter/foundation.dart';

@JS('window.visualViewport')
external _VisualViewport? get _viewport;

extension type _VisualViewport(JSObject _) implements JSObject {
  external double get offsetTop;
  external double get scale;
  external void addEventListener(String type, JSFunction listener);
  external void removeEventListener(String type, JSFunction listener);
}

/// Reports the current unzoomed viewport pan and subsequent changes.
VoidCallback observeSheetViewport(ValueChanged<double> onChange) {
  final viewport = _viewport;
  if (viewport == null) return () {};

  void update() {
    final offset = viewport.offsetTop;
    onChange(viewport.scale == 1 && offset.isFinite ? offset : 0);
  }

  final listener = update.toJS;
  viewport.addEventListener('scroll', listener);
  viewport.addEventListener('resize', listener);
  update();
  return () {
    viewport.removeEventListener('scroll', listener);
    viewport.removeEventListener('resize', listener);
  };
}
