import 'package:flutter/widgets.dart' show BuildContext, TextInputType;

/// Native platforms use Flutter semantics directly.
class SeedEditableSemantics {
  /// Matches the web implementation's ownership check.
  SeedEditableSemantics(
    bool Function() hasFocus,
    String Function() text, {
    bool search = false,
    String? emptyMarker,
    void Function(bool)? onCompositionEnd,
  });

  /// Composition ranges come from TextEditingValue on native platforms.
  bool get composing => false;

  /// No DOM identifier is needed on native platforms.
  String? get id => null;

  /// No browser accessibility node to track.
  void attach(
    BuildContext context, {
    bool readOnly = false,
    TextInputType? inputMode,
    bool syncValue = true,
  }) {}

  /// No browser listeners to release.
  void dispose() {}
}
