import 'package:flutter/widgets.dart';

import 'seed_attachment_input.dart' show SeedAttachmentItem;

/// Supplies the accessibility names for the display field's built-in previews.
class AttachmentDisplayScope extends InheritedWidget {
  /// Wraps the default preview [child] built by the display field.
  const AttachmentDisplayScope({
    required this.previewSemanticLabelBuilder,
    required super.child,
    super.key,
  });

  /// Optional name for each display image.
  final String? Function(SeedAttachmentItem)? previewSemanticLabelBuilder;

  /// The built-in display list's policy, if present.
  static AttachmentDisplayScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AttachmentDisplayScope>();

  @override
  bool updateShouldNotify(AttachmentDisplayScope oldWidget) =>
      previewSemanticLabelBuilder != oldWidget.previewSemanticLabelBuilder;
}
