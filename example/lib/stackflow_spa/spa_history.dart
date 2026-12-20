import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'spa_paths.dart';
import 'spa_routes.dart';
import 'spa_types.dart';

/// Browser entries describe activities, excluding their unnamed sheet/dialog routes.
class SpaHistory {
  const SpaHistory(
    this.activities, {
    this.fromExternalUrl = false,
    this.sessionId,
    this.localActivityIds = const [],
    this.activityStateIds = const [],
  });
  final List<RouteSettings> activities;
  final String? sessionId;
  final List<int?> localActivityIds;

  /// Ephemeral UI owners, independent of browser-back provenance. Includes roots.
  final List<int?> activityStateIds;

  /// A platform URL visit without serialized SPA activity history. Unlike
  /// Stackflow's own PUSH/Back/Forward, this is a fresh address-navigation
  /// lifecycle, so page-global transient UI must not retain prior state.
  final bool fromExternalUrl;
}

String _normalizedActivityPath(Uri? uri) {
  final path = uri?.path ?? '/';
  return path.length > 1 && path.endsWith('/')
      ? path.substring(0, path.length - 1)
      : path;
}

String _stepRouteName(String name, Map<String, String> values) {
  final uri = Uri.parse(name);
  if (values.isEmpty) return uri.path;
  return uri.replace(queryParameters: values).toString();
}

String _activityStackSignature(Iterable<RouteSettings> activities) =>
    jsonEncode([
      for (final activity in activities)
        {'name': activity.name, 'arguments': activity.arguments},
    ]);

class SpaHistoryParser extends RouteInformationParser<SpaHistory> {
  const SpaHistoryParser();

  // WebAssembly can receive JS history numbers as doubles. Only exact
  // integers in the JS safe range can round-trip as activity identifiers.
  static int? _historyInt(Object? value) {
    if (value is num &&
        value.isFinite &&
        value.abs() <= 9007199254740991 &&
        value == value.truncateToDouble()) {
      return value.toInt();
    }
    return null;
  }

  static Map<String, String>? detailArguments(Object? values) {
    if (values is! Map) return null;
    final params = <String, String>{
      for (final key in const ['title', 'body', 'transitionStyle'])
        if (values[key] case final String value) key: value,
    };
    return params.isEmpty ? null : params;
  }

  static String? _parameter(String path) => switch (path) {
    '/' || '/transition-style' => 'transitionStyle',
    '/category-sheet' => 'defaultValue',
    _ => null,
  };

  static RouteSettings routeFromUri(Uri uri) {
    if (_normalizedActivityPath(uri) == '/detail') {
      return RouteSettings(
        name: '/detail',
        arguments: detailArguments(uri.queryParameters),
      );
    }
    // React's article route serializes the required Stackflow activity param
    // in the query string. Preserve all other queries (including step URLs).
    if (uri.path == '/demo/article-detail' ||
        uri.path == '/demo/article-detail/') {
      return RouteSettings(
        name: '/demo/article-detail',
        arguments: int.tryParse(uri.queryParameters['articleId'] ?? ''),
      );
    }
    final path = _normalizedActivityPath(uri);
    final key = _parameter(path);
    if (key != null) {
      final remaining = {...uri.queryParameters};
      final value = remaining.remove(key);
      return RouteSettings(
        name: _stepRouteName(path, remaining),
        arguments: value == null ? null : {key: value},
      );
    }
    return RouteSettings(name: uri.toString());
  }

  static Uri _uriForRoute(RouteSettings route) {
    final uri = Uri.parse(route.name ?? '/');
    if (_normalizedActivityPath(uri) == '/detail') {
      final params = detailArguments(route.arguments);
      if (params != null) {
        return uri.replace(
          queryParameters: {...uri.queryParameters, ...params},
        );
      }
    }
    if (uri.path == '/demo/article-detail' ||
        uri.path == '/demo/article-detail/') {
      final id = route.arguments is int
          ? route.arguments as int
          : int.tryParse(uri.queryParameters['articleId'] ?? '');
      if (id != null) {
        return uri.replace(
          path: '/demo/article-detail/',
          queryParameters: {...uri.queryParameters, 'articleId': '$id'},
        );
      }
    }
    final path = _normalizedActivityPath(uri);
    final key = _parameter(path);
    final args = route.arguments;
    if (key != null && args is Map && args[key] is String) {
      return uri.replace(
        path: path == '/' ? path : '$path/',
        queryParameters: {...uri.queryParameters, key: args[key] as String},
      );
    }
    return uri;
  }

  @override
  Future<SpaHistory> parseRouteInformation(RouteInformation routeInformation) {
    final state = routeInformation.state;
    if (state is Map && state['seedActivities'] is List) {
      final entries = (state['seedActivities'] as List)
          .whereType<Map>()
          .where((entry) => entry['name'] is String)
          .map((entry) {
            final name = entry['name'] as String;
            final arguments = entry['arguments'];
            // Restore articleId before both URI validation and stack matching.
            final isArticle =
                _normalizedActivityPath(Uri.tryParse(name)) ==
                '/demo/article-detail';
            return RouteSettings(
              name: name,
              arguments: isArticle
                  ? _historyInt(arguments) ?? arguments
                  : arguments,
            );
          })
          .toList();
      if (entries.isNotEmpty &&
          _uriForRoute(entries.last).toString() ==
              routeInformation.uri.toString()) {
        final rawIds = state['seedLocalActivityIds'];
        final rawStateIds = state['seedActivityStateIds'];
        return SynchronousFuture(
          SpaHistory(
            entries,
            sessionId: state['seedSessionId'] is String
                ? state['seedSessionId'] as String
                : null,
            activityStateIds:
                rawStateIds is List && rawStateIds.length == entries.length
                ? rawStateIds.map(_historyInt).toList()
                : const [],
            localActivityIds: rawIds is List && rawIds.length == entries.length
                ? rawIds.map(_historyInt).toList()
                : const [],
          ),
        );
      }
    }
    return SynchronousFuture(
      // React history-sync starts with the URL's matching Activity as its
      // first (root) entry, unless the route defines its own defaultHistory.
      // These SPA routes have no defaultHistory entries.
      SpaHistory([routeFromUri(routeInformation.uri)], fromExternalUrl: true),
    );
  }

  @override
  RouteInformation restoreRouteInformation(SpaHistory configuration) =>
      RouteInformation(
        uri: _uriForRoute(configuration.activities.last),
        state: {
          'seedActivities': [
            for (final activity in configuration.activities)
              {'name': activity.name, 'arguments': activity.arguments},
          ],
          if (configuration.sessionId != null) ...{
            'seedSessionId': configuration.sessionId,
            'seedLocalActivityIds': configuration.localActivityIds,
            'seedActivityStateIds': configuration.activityStateIds,
          },
        },
      );
}

/// Retains the imperative Navigator and native transitions while Router owns
/// browser URL/history updates, including restoration on Back and Forward.
class SpaHistoryDelegate extends RouterDelegate<SpaHistory>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<SpaHistory> {
  SpaHistoryDelegate({
    required this.onGenerateRoute,
    this._onBrowserBack,
    this.onExternalUrlNavigation,
    this.previewObserver,
  }) {
    _observer = _HistoryObserver(
      _changed,
      onPushed: _observedPush,
      onPopped: _observedPop,
    );
  }

  final RouteFactory onGenerateRoute;
  final NavigatorObserver? previewObserver;
  final VoidCallback? _onBrowserBack;
  final VoidCallback? onExternalUrlNavigation;
  @override
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  final _gestures = SpaGestureObserver();
  final ValueNotifier<int> _stepRevision = ValueNotifier<int>(0);
  late final _HistoryObserver _observer;
  SpaHistory _initial = const SpaHistory([RouteSettings(name: '/')]);
  final Map<Route<dynamic>, Map<String, String>> _stepValues = {};
  // Only a Step explicitly pushed since this SPA started is known to have a
  // previous base entry in *this browser tab's* history. Never navigate off-
  // app merely because a direct URL initially contains ?key=open.
  final Map<Route<dynamic>, Set<String>> _locallyPushedSteps = {};
  // A real browser Back/Forward can reconstruct the named Activity route.
  // Remember which Activity-owned Steps were actually pushed by this live SPA session,
  // so the restored route can still history.back() rather than replaceState.
  final Set<String> _knownLocallyPushedStepSlots = {};
  // React keeps a controlled Step's local open=false state when its Activity
  // is covered by a pushed Detail and restored through browser Back. Flutter
  // Router may reconstruct that Activity's State, so retain this transient
  // (non-URL, non-serialized) value for that Activity owner in this SPA session.
  final Set<String> _locallyClosedStepSlots = {};
  // UI state must distinguish fresh pushes at the same stack depth/path.
  // Its ID also survives reconstruction of a root Activity, which has no
  // local-PUSH provenance ID. Keep the two ownership systems independent.
  int _nextActivityStateId = 0;
  final Map<Route<dynamic>, int> _activityStateIds = {};
  final Map<int, String> _knownActivityStateStacks = {};
  final List<int?> _restoredActivityStateIds = [];
  // A live Route is trusted only after a local PUSH or restoration of a
  // matching, session-owned browser entry.
  final Set<Route<dynamic>> _locallyPushedActivities = {};
  // IDs survive route reconstruction on browser Forward, but are accepted only
  // for PUSHes observed by this delegate in this live browser session.
  final String _sessionId =
      '${DateTime.now().microsecondsSinceEpoch}-${math.Random.secure().nextInt(1 << 30)}';
  int _nextLocalActivityId = 0;
  final Map<Route<dynamic>, int> _localActivityIds = {};
  final Set<int> _knownLocalActivityIds = {};
  final Map<int, String> _localActivityStacks = {};
  final List<int?> _restoredActivityIds = [];
  // Initial and browser-restored Navigator routes are not fresh browser pushes.
  int _restorePushesToIgnore = 0;
  Route<dynamic>? _lastPublishedRoute;
  bool _restoring = false;
  bool _pending = false;
  bool _replacePending = false;
  bool _sameUriActivityPushPending = false;
  bool _disposed = false;
  ({Route<dynamic> owner, String key, VoidCallback action})? _afterStepPop;

  String _stateStackSignature(Iterable<RouteSettings> activities) =>
      jsonEncode([
        for (final activity in activities)
          {
            'path': _normalizedActivityPath(Uri.tryParse(activity.name ?? '/')),
            'arguments': activity.arguments,
          },
      ]);

  int _activityStateId(Route<dynamic> route, {int? restoredId}) =>
      _activityStateIds.putIfAbsent(route, () {
        if (restoredId != null) return restoredId;
        final id = _nextActivityStateId++;
        final named = _observer.routes
            .where((route) => route.settings.name != null)
            .toList();
        _knownActivityStateStacks[id] = _stateStackSignature(
          named.take(named.indexOf(route) + 1).map((route) => route.settings),
        );
        return id;
      });

  void _observedPush(Route<dynamic> route, Route<dynamic>? previous) {
    if (route.settings.name == null) return;
    if (_restorePushesToIgnore > 0) {
      _restorePushesToIgnore--;
      final id = _restoredActivityIds.removeAt(0);
      final stateId = _restoredActivityStateIds.removeAt(0);
      _activityStateId(route, restoredId: stateId);
      if (id != null && _knownLocalActivityIds.contains(id)) {
        _localActivityIds[route] = id;
        _locallyPushedActivities.add(route);
        _lastPublishedRoute = route;
      }
      return;
    }
    _activityStateId(route);
    if (_restoring || previous == null) return;
    _locallyPushedActivities.add(route);
    final id = _nextLocalActivityId++;
    _localActivityIds[route] = id;
    _knownLocalActivityIds.add(id);
    _localActivityStacks[id] = _activityStackSignature(
      _observer.routes
          .where((candidate) => candidate.settings.name != null)
          .map(_settingsWithSteps),
    );
    // Flutter's default Router report *replaces* browser history when the
    // pathname is unchanged. An actual same-Activity PUSH must append a new
    // entry just like Stackflow historySyncPlugin.onPushed does, retaining the
    // distinct serialized Activity stack for browser Back/Forward.
    if (previous.settings.name == route.settings.name) {
      _sameUriActivityPushPending = true;
    }
  }

  bool _observedPop(Route<dynamic> route, Route<dynamic>? previous) {
    final local = _locallyPushedActivities.remove(route);
    _localActivityIds.remove(route);
    _activityStateIds.remove(route);
    final canBrowserBack =
        local &&
        _onBrowserBack != null &&
        !_restoring &&
        !_pending &&
        identical(_lastPublishedRoute, route) &&
        route.settings.name != null &&
        previous?.settings.name != null &&
        (_stepValues[route]?.isEmpty ?? true);
    _stepValues.remove(route);
    _locallyPushedSteps.remove(route);
    if (canBrowserBack) {
      // A session-local, foreground Activity PUSH has a proven predecessor.
      // React's historySyncPlugin.onBeforePop queues history.back(), leaving the
      // child available for Forward; Router replacement would destroy it.
      _lastPublishedRoute = null;
      _onBrowserBack();
      return true;
    }
    return false;
  }

  /// Access the SPA Step bridge from any descendant Activity or modal.
  /// The inherited notifier rebuilds consumers when browser navigation
  /// changes step query parameters without replacing their Activity.
  static SpaHistoryDelegate of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_SpaStepScope>();
    assert(scope != null, 'SpaHistoryDelegate requires StackflowSpaApp');
    return scope!.history;
  }

  /// Standalone component previews can render example pages without a SPA
  /// Router; their overlay fallback must remain available in that case.
  static SpaHistoryDelegate? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SpaStepScope>()?.history;

  Route<dynamic>? get _activeNamedRoute {
    for (final route in _observer.routes.reversed) {
      if (route.settings.name != null) return route;
    }
    return null;
  }

  /// Unnamed overlays belong to the named Activity beneath them.
  bool isActiveActivity(BuildContext context) =>
      identical(ModalRoute.of(context), _activeNamedRoute);

  /// The preceding Activity's actual layer, skipping its transient overlays.
  /// The animation diagnostics can follow a normal page as well as another
  /// diagnostic, without putting non-serializable objects in browser history.
  ModalRoute<dynamic>? precedingActivity(Route<dynamic> current) {
    final index = _observer.routes.indexOf(current);
    for (var i = index - 1; i >= 0; i--) {
      final route = _observer.routes[i];
      if (route is ModalRoute<dynamic> && route.settings.name != null) {
        return route;
      }
    }
    return null;
  }

  /// Match the immediate named child of this particular Home instance.
  /// Depending on ModalRoute also updates the trigger on push and return.
  bool isPresentedFrom(BuildContext context, String activity) {
    final owner = ModalRoute.of(context);
    if (owner == null || owner.isCurrent) return false;
    final index = _observer.routes.indexOf(owner);
    if (index < 0) return false;
    for (final route in _observer.routes.skip(index + 1)) {
      final name = route.settings.name;
      if (name != null) {
        return Uri.tryParse(name)?.path == spaActivityPaths[activity];
      }
    }
    return false;
  }

  Map<String, String> _valuesFor(Route<dynamic> route) =>
      _stepValues[route] ??
      Uri.tryParse(route.settings.name ?? '/')?.queryParameters ??
      {};

  RouteSettings _settingsWithSteps(Route<dynamic> route) {
    final settings = route.settings;
    final values = _stepValues[route];
    if (values == null) return settings;
    return RouteSettings(
      name: _stepRouteName(settings.name!, values),
      arguments: settings.arguments,
    );
  }

  bool isStepOpen(String key) {
    final route = _activeNamedRoute;
    return route != null && _valuesFor(route)[key] == 'open';
  }

  String? _localStepSlot(String key) {
    final route = _activeNamedRoute;
    return route == null ? null : '${_activityStateId(route)}:$key';
  }

  bool wasStepClosedLocally(String key) {
    final slot = _localStepSlot(key);
    return slot != null && _locallyClosedStepSlots.contains(slot);
  }

  void setStepClosedLocally(String key, bool closed) {
    final slot = _localStepSlot(key);
    if (slot == null) return;
    if (closed) {
      _locallyClosedStepSlots.add(slot);
    } else {
      _locallyClosedStepSlots.remove(slot);
    }
  }

  void pushStep(String key, {String value = 'open'}) {
    final route = _activeNamedRoute;
    if (route == null) return;
    final next = {..._valuesFor(route), key: value};
    if (mapEquals(next, _valuesFor(route))) return;
    final slot = _localStepSlot(key);
    if (slot != null) _knownLocallyPushedStepSlots.add(slot);
    _stepValues[route] = next;
    (_locallyPushedSteps[route] ??= {}).add(key);
    _stepRevision.value++;
    _changed();
  }

  void popStep(String key, {VoidCallback? then}) {
    final route = _activeNamedRoute;
    if (route == null || !_valuesFor(route).containsKey(key)) {
      then?.call();
      return;
    }
    if (_onBrowserBack != null &&
        _locallyPushedSteps[route]?.contains(key) == true) {
      // Official historySyncPlugin.onBeforeStepPop calls history.back(),
      // rather than replacing the current entry, so browser Forward can
      // reopen this Step. setNewRoutePath handles the resulting popstate.
      // A subsequent Activity PUSH must wait for the popstate. Otherwise
      // that browser Back can remove the newly pushed Activity instead.
      if (then != null) _afterStepPop = (owner: route, key: key, action: then);
      _onBrowserBack();
      return;
    }
    // Direct-entry Step or native Flutter: no established in-app browser
    // predecessor exists; replacing the current URL is safer than leaving
    // the SPA. This is a documented deviation from the React browser plugin.
    final next = {..._valuesFor(route)}..remove(key);
    _stepValues[route] = next;
    _stepRevision.value++;
    _changed(replace: true);
    if (then != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed && identical(route, _activeNamedRoute)) then();
      });
    }
  }

  @override
  SpaHistory get currentConfiguration {
    final routes = _observer.routes
        .where((route) => route.settings.name != null)
        .toList();
    _activityStateIds.removeWhere((route, _) => !routes.contains(route));
    _stepValues.removeWhere((route, _) => !routes.contains(route));
    final activities = routes.map(_settingsWithSteps).toList();
    return activities.isEmpty
        ? _initial
        : SpaHistory(
            activities,
            sessionId: _sessionId,
            activityStateIds: [
              for (final route in routes) _activityStateId(route),
            ],
            localActivityIds: [
              for (final route in routes) _localActivityIds[route],
            ],
          );
  }

  void _changed({bool replace = false}) {
    if (_restoring || _disposed) return;
    if (_pending) {
      // A push and a pop in one frame must retain the new push entry.
      if (!replace) _replacePending = false;
      return;
    }
    _pending = true;
    _replacePending = replace;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (_disposed) return;
      _lastPublishedRoute = _activeNamedRoute;
      final sameUriPush = _sameUriActivityPushPending && !_replacePending;
      _sameUriActivityPushPending = false;
      if (_replacePending && navigatorKey.currentContext != null) {
        // A popped/replaced activity changes the foreground URL without
        // appending a new browser history entry that would reopen the child.
        Router.neglect(navigatorKey.currentContext!, notifyListeners);
      } else if (sameUriPush && navigatorKey.currentContext != null) {
        // Router.navigate explicitly emits replace:false even for equal URI;
        // ordinary notifyListeners would send replace:true for this case.
        Router.navigate(navigatorKey.currentContext!, notifyListeners);
      } else {
        notifyListeners();
      }
    });
  }

  @override
  Future<void> setNewRoutePath(SpaHistory configuration) async {
    final navigator = navigatorKey.currentState;
    if (navigator == null) {
      _initial = configuration;
      return;
    }
    final afterStepPop = _afterStepPop;
    _afterStepPop = null;
    if (configuration.fromExternalUrl) {
      _locallyClosedStepSlots.clear();
      _knownLocallyPushedStepSlots.clear();
      _stepValues.clear();
      _activityStateIds.clear();
      _knownActivityStateStacks.clear();
      // React's full-document /form/ → / → /form/ address navigation
      // remounts the root SnackbarProvider. Flutter hash navigation keeps
      // the Dart app alive, so reset only this incoming *unserialized* visit.
      // Session-local pushes and genuine serialized browser Back/Forward
      // retain their current provider and are never reset here.
      onExternalUrlNavigation?.call();
    }
    // Retained route identities keep their provenance. Recreated routes must
    // additionally match a session-owned PUSH ID and its entire saved stack;
    // direct URLs and foreign or altered browser states remain untrusted.
    // Steps follow their own rule until the restored Activity loses its Step.
    final restoredActivity = configuration.activities.last;
    final restoredHasStep =
        Uri.tryParse(restoredActivity.name ?? '/')?.queryParameters
            .containsValue('open') ==
        true;
    _sameUriActivityPushPending = false;
    _lastPublishedRoute = null;
    final named = _observer.routes
        .where((route) => route.settings.name != null)
        .toList();
    int? restoredStateId(int index) {
      if (configuration.fromExternalUrl ||
          configuration.sessionId != _sessionId ||
          index >= configuration.activityStateIds.length) {
        return null;
      }
      final id = configuration.activityStateIds[index];
      if (id == null) return null;
      // Query values are Steps, not new Activity identities. Require the same
      // session-owned path/argument stack before reusing transient UI state.
      final signature = _stateStackSignature(
        configuration.activities.take(index + 1),
      );
      return _knownActivityStateStacks[id] == signature ? id : null;
    }

    var common = 0;
    var stepChanged = false;
    while (common < named.length && common < configuration.activities.length) {
      final owner = restoredStateId(common);
      if (owner != null && _activityStateIds[named[common]] != owner) break;
      final before = named[common].settings;
      final after = configuration.activities[common];
      final sameArgs =
          jsonEncode(before.arguments) == jsonEncode(after.arguments);
      final beforeUri = Uri.tryParse(before.name ?? '/');
      final afterUri = Uri.tryParse(after.name ?? '/');
      final effectiveName = _settingsWithSteps(named[common]).name;
      if (sameArgs &&
          _normalizedActivityPath(beforeUri) ==
              _normalizedActivityPath(afterUri) &&
          common == configuration.activities.length - 1 &&
          effectiveName != after.name) {
        // A changed query with the same Activity/params is a Step transition.
        // Keep its StatefulWidget alive across browser Back and Forward.
        _stepValues[named[common]] = Map<String, String>.of(
          afterUri!.queryParameters,
        );
        stepChanged = true;
      } else if (effectiveName != after.name || !sameArgs) {
        break;
      }
      common++;
    }
    final retained = named.take(common).toSet();
    // A direct-entry sheet and an alert opened from it share one Activity.
    // Pushing the alert does not establish a predecessor for the sheet.
    _locallyPushedSteps.removeWhere((route, keys) {
      if (configuration.fromExternalUrl || !retained.contains(route)) {
        return true;
      }
      final values = _valuesFor(route);
      keys.removeWhere((key) => !values.containsKey(key));
      return keys.isEmpty;
    });
    _locallyPushedActivities.removeWhere(
      (route) => configuration.fromExternalUrl || !retained.contains(route),
    );
    _localActivityIds.removeWhere(
      (route, _) => configuration.fromExternalUrl || !retained.contains(route),
    );
    _activityStateIds.removeWhere(
      (route, _) => configuration.fromExternalUrl || !retained.contains(route),
    );
    int? restoredId(int index) {
      if (configuration.fromExternalUrl ||
          configuration.sessionId != _sessionId ||
          index >= configuration.localActivityIds.length) {
        return null;
      }
      final id = configuration.localActivityIds[index];
      if (id == null || !_knownLocalActivityIds.contains(id)) return null;
      final signature = _activityStackSignature(
        configuration.activities.take(index + 1),
      );
      return _localActivityStacks[id] == signature ? id : null;
    }

    void markRestoredPush(int index) {
      _restorePushesToIgnore++;
      _restoredActivityIds.add(restoredId(index));
      var stateId = restoredStateId(index);
      if (stateId == null) {
        stateId = _nextActivityStateId++;
        // A replacement root is pushed before the old root is removed.
        // Its owner belongs to the incoming stack, not that temporary stack.
        _knownActivityStateStacks[stateId] = _stateStackSignature(
          configuration.activities.take(index + 1),
        );
      }
      _restoredActivityStateIds.add(stateId);
    }

    _restoring = true;
    try {
      // Remove only the changed activity suffix and its modal routes. Unnamed
      // routes belonging to retained parent activities remain on the stack.
      final removed = common < named.length
          ? _observer.routes.sublist(_observer.routes.indexOf(named[common]))
          : <Route<dynamic>>[];
      // Keep a route present even when the browser replaces a direct-entry root.
      var pushedParent = false;
      if (common == 0) {
        final first = configuration.activities.first;
        markRestoredPush(0);
        navigator.pushNamed(first.name!, arguments: first.arguments);
        common = 1;
        pushedParent = true;
      }
      // Remove the Activity and give its widget tree time to unmount before
      // completing any modal future that belongs to the removed Activity.
      // CategorySheet's showSeedBottomSheet continuation calls Navigator.pop
      // while mounted; completing that modal in the same frame as a browser
      // Back can otherwise pop the retained Form as well.
      // Stackflow animates a pop that browser Back starts, so the top route
      // leaves with its own transition. Routes beneath it go without one.
      final animateTop =
          removed.isNotEmpty &&
          common == configuration.activities.length &&
          !configuration.fromExternalUrl &&
          !navigator.userGestureInProgress;
      final modalRoutes = <Route<dynamic>>[];
      for (final route in removed) {
        _locallyPushedSteps.remove(route);
        _stepValues.remove(route);
        if (route.settings.name == null) {
          modalRoutes.add(route);
        } else if (animateTop &&
            identical(route, removed.last) &&
            route.isCurrent) {
          navigator.pop();
        } else {
          navigator.removeRoute(route);
        }
      }
      if (modalRoutes.isNotEmpty) {
        await WidgetsBinding.instance.endOfFrame;
        if (_disposed || !navigator.mounted) return;
        for (final route in modalRoutes.reversed) {
          // A managed modal (e.g. ResponsiveDialog) can remove its own
          // route while the host Activity unmounts during the frame.
          if (route.navigator != navigator || !route.isActive) continue;
          if (animateTop && identical(route, removed.last) && route.isCurrent) {
            navigator.pop();
          } else {
            navigator.removeRoute(route);
          }
        }
      }
      for (
        var index = common;
        index < configuration.activities.length;
        index++
      ) {
        // A modal Activity opens its unnamed overlay after its first frame.
        // Mount it below the next child, including on a multi-entry Forward.
        if (pushedParent) {
          final parent = configuration.activities[index - 1];
          final path = _normalizedActivityPath(
            Uri.tryParse(parent.name ?? '/'),
          );
          if (spaModalActivities.contains(spaPathActivities[path])) {
            await WidgetsBinding.instance.endOfFrame;
            if (_disposed || !navigator.mounted) return;
          }
        }
        final activity = configuration.activities[index];
        markRestoredPush(index);
        pushedParent = true;
        navigator.pushNamed(activity.name!, arguments: activity.arguments);
      }
    } finally {
      _restoring = false;
    }
    // Popstate has already positioned the browser on this Activity's entry.
    // Retained or verified session-owned routes can later use browser Back.
    final restored = _activeNamedRoute;
    if (restored != null &&
        !configuration.fromExternalUrl &&
        configuration.sessionId == _sessionId &&
        restoredHasStep) {
      // Only trust a Step previously pushed in this same SPA session. An
      // externally entered ?key=open URL never acquires browser-back rights.
      final params = Uri.tryParse(restoredActivity.name ?? '/')
          ?.queryParameters;
      for (final key in params?.keys ?? <String>[]) {
        final slot = _localStepSlot(key);
        if (params?[key] == 'open' &&
            slot != null &&
            _knownLocallyPushedStepSlots.contains(slot)) {
          (_locallyPushedSteps[restored] ??= {}).add(key);
        }
      }
    }
    if (restored != null && _locallyPushedActivities.contains(restored)) {
      _lastPublishedRoute = restored;
    }
    if (stepChanged) _stepRevision.value++;
    if (afterStepPop != null &&
        !configuration.fromExternalUrl &&
        identical(afterStepPop.owner, restored) &&
        !isStepOpen(afterStepPop.key)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed && identical(restored, _activeNamedRoute)) {
          afterStepPop.action();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => _SpaStepScope(
    history: this,
    notifier: _stepRevision,
    child: Navigator(
      key: navigatorKey,
      observers: [_gestures, _observer, ?previewObserver],
      onGenerateRoute: onGenerateRoute,
      onGenerateInitialRoutes: (_, _) {
        final initial = [
          for (final activity in _initial.activities)
            onGenerateRoute(activity)!,
        ];
        _restorePushesToIgnore += initial.length;
        _restoredActivityIds.addAll(List<int?>.filled(initial.length, null));
        _restoredActivityStateIds.addAll(
          List<int?>.filled(initial.length, null),
        );
        return initial;
      },
    ),
  );

  @override
  void dispose() {
    _disposed = true;
    _afterStepPop = null;
    _stepValues.clear();
    _locallyPushedSteps.clear();
    _knownLocallyPushedStepSlots.clear();
    _locallyClosedStepSlots.clear();
    _locallyPushedActivities.clear();
    _localActivityIds.clear();
    _knownLocalActivityIds.clear();
    _localActivityStacks.clear();
    _restoredActivityIds.clear();
    _restoredActivityStateIds.clear();
    _activityStateIds.clear();
    _knownActivityStateStacks.clear();
    _stepRevision.dispose();
    super.dispose();
  }
}

class _SpaStepScope extends InheritedNotifier<ValueNotifier<int>> {
  const _SpaStepScope({
    required this.history,
    required super.notifier,
    required super.child,
  });

  final SpaHistoryDelegate history;
}

class _HistoryObserver extends NavigatorObserver {
  _HistoryObserver(
    this.changed, {
    required this.onPushed,
    required this.onPopped,
  });
  final void Function({bool replace}) changed;
  final void Function(Route<dynamic>, Route<dynamic>?) onPushed;
  final bool Function(Route<dynamic>, Route<dynamic>?) onPopped;
  final routes = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    routes.add(route);
    onPushed(route, previousRoute);
    // A modal sheet/dialog has no Activity URL of its own. Publishing its
    // Navigator push can accidentally replace a pending Activity history PUSH.
    if (route.settings.name != null) changed();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    routes.remove(route);
    // CategorySheet closes its unnamed bottom sheet immediately before the
    // named CategorySheet Activity pops. Publishing this intermediate modal
    // pop sets `_pending` and prevents the Activity's native history.back(),
    // silently discarding the browser Forward entry.
    if (route.settings.name == null) return;
    // A parent modal Activity keeps its unnamed sheet route mounted while a
    // child Activity is above it. That modal is Navigator's previousRoute,
    // but browser history belongs to the nearest named Activity underneath.
    // Keep the existing local-PUSH/provenance guards in onPopped intact.
    Route<dynamic>? previousActivity;
    for (final candidate in routes.reversed) {
      if (candidate.settings.name != null) {
        previousActivity = candidate;
        break;
      }
    }
    if (!onPopped(route, previousActivity)) changed(replace: true);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    routes.remove(route);
    if (route.settings.name != null) changed(replace: true);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = routes.indexOf(oldRoute!);
    if (index >= 0 && newRoute != null) routes[index] = newRoute;
    if (oldRoute.settings.name != null || newRoute?.settings.name != null) {
      changed(replace: true);
    }
  }
}
