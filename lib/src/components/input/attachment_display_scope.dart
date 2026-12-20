import 'package:flutter/widgets.dart';

import 'seed_attachment_input.dart' show SeedAttachmentItem;

/// Supplies trigger metadata independently of the default preview policy.
class AttachmentDisplayScope extends InheritedWidget {
  /// Wraps the default or custom attachment list.
  const AttachmentDisplayScope({
    required this.previewSemanticLabelBuilder,
    required this.useDisplayPreviews,
    required this.invalid,
    required this.triggerHint,
    required super.child,
    super.key,
  });

  /// Custom lists retain standalone input file inference and image labels.
  final bool useDisplayPreviews;

  /// Validation state announced on the file selection button.
  final bool invalid;

  /// Description and active error for the file selection button.
  final String? triggerHint;

  /// Optional name for each display image.
  final String? Function(SeedAttachmentItem)? previewSemanticLabelBuilder;

  /// The surrounding field's policy, if present.
  static AttachmentDisplayScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AttachmentDisplayScope>();

  @override
  bool updateShouldNotify(AttachmentDisplayScope oldWidget) =>
      useDisplayPreviews != oldWidget.useDisplayPreviews ||
      invalid != oldWidget.invalid ||
      triggerHint != oldWidget.triggerHint ||
      previewSemanticLabelBuilder != oldWidget.previewSemanticLabelBuilder;
}
