import 'package:flutter/widgets.dart';

/// No browser history cursor on Flutter VM/native targets.
bool get supportsBrowserBack => false;

void goBack() {}

void reportLocation() {}

NavigatorObserver? createPreviewObserver() => null;
