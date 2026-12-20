import 'dart:js_interop';

import 'package:flutter/widgets.dart';

import 'spa_paths.dart';

// Called only to return from entries owned by this SPA.
@JS('window.history')
external _BrowserHistory get _history;

extension type _BrowserHistory(JSObject _) implements JSObject {
  external void back();
}

bool get supportsBrowserBack => true;

void goBack() => _history.back();

@JS('window')
external _Window get _window;

extension type _Window(JSObject _) implements JSObject {
  external _Window get parent;
  external void postMessage(JSAny? data, String targetOrigin);
}

bool get _embedded => _window != _window.parent;

// URLs can carry form or detail parameters. Never send them to an arbitrary
// embedding site. The bundled preview and its host must share an origin.
void _post(Map<String, Object?> data) {
  if (!_embedded) return;
  final uri = Uri.base;
  if (uri.scheme != 'https' && uri.scheme != 'http') return;
  _window.parent.postMessage(data.jsify(), uri.origin);
}

void reportLocation() =>
    _post({'type': 'URL_CHANGE', 'url': Uri.base.toString()});

NavigatorObserver? createPreviewObserver() =>
    _embedded ? _PreviewStackObserver() : null;

/// Mirrors the four fields in StackSyncObserver. Dialog/sheet routes without
/// an activity name belong to their page and never add a phantom entry.
class _PreviewStackObserver extends NavigatorObserver {
  int _nextId = 0;
  final _ids = Expando<String>();
  final _routes = <Route<dynamic>>[];
  final _exiting = <Route<dynamic>>{};

  void _report() {
    final active = _routes.reversed
        .where((r) => !_exiting.contains(r))
        .firstOrNull;
    _post({
      'type': 'STACK_CHANGE',
      'stack': [
        for (final route in _routes)
          {
            'id': _ids[route] ??= (++_nextId).toString(),
            'name':
                spaPathActivities[Uri.parse(route.settings.name!).path] ??
                'ActivityNotFound',
            'isActive': route == active,
            'transitionState': _exiting.contains(route)
                ? 'exit-active'
                : route is TransitionRoute &&
                      route.animation?.isCompleted == false
                ? 'enter-active'
                : 'enter-done',
          },
      ],
    });
  }

  void _enter(Route<dynamic> route, int index) {
    if (route.settings.name == null) return;
    _routes.insert(index, route);
    _report();
    if (route is! TransitionRoute) return;
    final animation = route.animation;
    if (animation == null || animation.isCompleted) return;
    void listener(AnimationStatus status) {
      if (status != AnimationStatus.completed &&
          status != AnimationStatus.dismissed) {
        return;
      }
      animation.removeStatusListener(listener);
      if (status == AnimationStatus.completed && _routes.contains(route)) {
        _report();
      }
    }

    animation.addStatusListener(listener);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _enter(route, _routes.length);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (!_routes.contains(route)) return;
    if (route is TransitionRoute && route.animation?.isDismissed == false) {
      _exiting.add(route);
      _report();
      route.completed.then((_) => didRemove(route, previousRoute));
    } else {
      didRemove(route, previousRoute);
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _exiting.remove(route);
    if (_routes.remove(route)) _report();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (index >= 0) {
      _routes.removeAt(index);
      _exiting.remove(oldRoute);
    }
    if (newRoute?.settings.name != null) {
      _enter(newRoute!, index < 0 ? _routes.length : index);
    } else if (index >= 0) {
      _report();
    }
  }
}
