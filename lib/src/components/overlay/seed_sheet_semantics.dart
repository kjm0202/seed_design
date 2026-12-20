import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

/// Returns nonblank text for Web dialogs, which must name their own route.
String? webSheetText(String? text) =>
    kIsWeb && text != null && text.trim().isNotEmpty ? text : null;

/// Carries the responsive trigger's rendered header through a snapping sheet.
class SeedSheetSemantics extends InheritedWidget {
  /// Associates a responsive header with its sheet body.
  const SeedSheetSemantics({
    super.key,
    required this.content,
    required this.label,
    required this.hint,
    required super.child,
  });

  /// The sheet body preserved across snap changes.
  final Widget content;

  /// Accessible panel name, including an explicit override if supplied.
  final String? label;

  /// Description rendered by the responsive header.
  final String? hint;

  /// Finds the responsive header belonging to [content].
  static SeedSheetSemantics? of(BuildContext context, Widget content) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<SeedSheetSemantics>();
    // Snapping rebuilds the sheet but preserves its content. Nested sheets
    // should not inherit the outer panel's name.
    return identical(scope?.content, content) ? scope : null;
  }

  @override
  bool updateShouldNotify(SeedSheetSemantics oldWidget) =>
      content != oldWidget.content ||
      label != oldWidget.label ||
      hint != oldWidget.hint;
}
