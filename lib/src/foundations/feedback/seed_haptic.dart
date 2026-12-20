import 'package:flutter/services.dart';

/// A SEED haptic primitive with normalized sharpness and intensity.
///
/// These are design values for custom haptic engines. Flutter's platform
/// channel offers discrete effects through [SeedHapticPreset].
enum SeedHapticPrimitive {
  /// Soft pulse, low intensity.
  softWeak(.15, .30),

  /// Soft pulse, medium intensity.
  softMedium(.15, .60),

  /// Soft pulse, full intensity.
  softStrong(.15, 1),

  /// Regular pulse, low intensity.
  regularWeak(.50, .30),

  /// Regular pulse, medium intensity.
  regularMedium(.50, .60),

  /// Regular pulse, full intensity.
  regularStrong(.50, 1),

  /// Sharp pulse, low intensity.
  sharpWeak(.90, .30),

  /// Sharp pulse, medium intensity.
  sharpMedium(.90, .60),

  /// Sharp pulse, full intensity.
  sharpStrong(.90, 1);

  const SeedHapticPrimitive(this.sharpness, this.intensity);

  /// Pulse sharpness, from soft (0) to sharp (1).
  final double sharpness;

  /// Pulse intensity, from silent (0) to full strength (1).
  final double intensity;
}

/// SEED system haptics. Actual feedback depends on the device and OS.
enum SeedHapticPreset {
  /// A selection moved to a new value.
  selection,

  /// An operation succeeded.
  success,

  /// An operation failed.
  error;

  /// Requests the corresponding system haptic.
  Future<void> play() => switch (this) {
    selection => HapticFeedback.selectionClick(),
    success => HapticFeedback.successNotification(),
    error => HapticFeedback.errorNotification(),
  };
}
