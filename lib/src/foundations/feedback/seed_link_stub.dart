import 'package:flutter/foundation.dart' show VoidCallback;

/// Native platforms have no HTML anchor default action.
({String id, VoidCallback dispose})? registerSeedLink(int viewId) => null;
