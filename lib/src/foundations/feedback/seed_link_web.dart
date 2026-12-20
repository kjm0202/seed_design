import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart' show VoidCallback;

extension type _Element(JSObject _) implements JSObject {
  external void addEventListener(String type, JSFunction handler, bool capture);
  external void removeEventListener(
    String type,
    JSFunction handler,
    bool capture,
  );
  external _Element? closest(String selector);
  external String? getAttribute(String name);
}

extension type _Click(JSObject _) implements JSObject {
  external _Element? get target;
  external void preventDefault();
}

final _hosts = <int, _LinkHost>{};
int _nextLink = 0;

class _LinkHost {
  _LinkHost(this.element);

  final _Element element;
  final ids = <String>{};
  late final listener = _handle.toJS;

  void _handle(_Click click) {
    // Semantics.identifier is exposed as flt-semantics-identifier on web.
    // Leave the event available to Flutter's semantic tap dispatch. Only
    // cancel the extra HTML navigation for links that we currently own.
    final anchor = click.target?.closest('a[flt-semantics-identifier]');
    if (ids.contains(anchor?.getAttribute('flt-semantics-identifier'))) {
      click.preventDefault();
    }
  }
}

/// Keeps a link's href available for accessibility and copying. The caller's
/// onTap owns navigation, including when it deliberately does nothing.
({String id, VoidCallback dispose})? registerSeedLink(int viewId) {
  final element = ui_web.views.getHostElement(viewId);
  if (element == null) return null;
  final host = _hosts.putIfAbsent(viewId, () {
    final result = _LinkHost(_Element(element as JSObject));
    result.element.addEventListener('click', result.listener, true);
    return result;
  });
  final id = 'seed-link-${_nextLink++}';
  host.ids.add(id);
  void dispose() {
    if (!host.ids.remove(id) || host.ids.isNotEmpty) return;
    host.element.removeEventListener('click', host.listener, true);
    _hosts.remove(viewId);
  }

  return (id: id, dispose: dispose);
}
