import 'package:flutter/foundation.dart';

import 'seed_sheet_viewport_stub.dart'
    if (dart.library.js_interop) 'seed_sheet_viewport_web.dart';

/// Reports viewport offsets until the returned callback is invoked.
typedef SheetViewportObserver = VoidCallback Function(ValueChanged<double>);

/// Simulates browser viewport events in widget tests.
@visibleForTesting
SheetViewportObserver? debugObserveSheetViewport;

/// Only iOS web pans the visible viewport during keyboard lift.
SheetViewportObserver? get sheetViewportObserver {
  if (defaultTargetPlatform != TargetPlatform.iOS) return null;
  return debugObserveSheetViewport ?? (kIsWeb ? observeSheetViewport : null);
}
