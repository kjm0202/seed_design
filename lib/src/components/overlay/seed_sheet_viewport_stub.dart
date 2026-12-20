import 'package:flutter/foundation.dart';

/// Native platforms need no additional viewport observation.
VoidCallback observeSheetViewport(ValueChanged<double> onChange) => () {};
