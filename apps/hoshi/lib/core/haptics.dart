import 'package:flutter/services.dart';

/// How strongly the device answers to a touch.
enum HapticStrength {
  off('Off'),
  light('Light'),
  normal('Normal'),
  strong('Strong');

  const HapticStrength(this.label);

  final String label;
}

/// What the device lets the person feel. Everything goes through here, so that
/// it can be changed in one place. The app sets the values from its settings.
abstract final class Haptics {
  static var strength = HapticStrength.normal;

  /// With every choice: the dock, switches, chips.
  static var onChoices = true;

  /// With every page of a chapter.
  static var onPages = false;

  static const _steps = <Future<void> Function()>[
    HapticFeedback.selectionClick,
    HapticFeedback.lightImpact,
    HapticFeedback.mediumImpact,
    HapticFeedback.heavyImpact,
  ];

  /// Another option was chosen.
  static void choose() {
    if (onChoices) _give(0);
  }

  /// The page was turned.
  static void turn() {
    if (onPages) _give(0);
  }

  /// Something small was done, such as ticking off an episode.
  static void done() => _give(1);

  /// Something was grabbed, or a hidden menu opens.
  static void hold() => _give(2);

  /// That did not work.
  static void refuse() => _give(3);

  /// For trying a strength out.
  static void sample() => _give(1);

  static void _give(int step) {
    final at = switch (strength) {
      HapticStrength.off => null,
      HapticStrength.light => step - 1,
      HapticStrength.normal => step,
      HapticStrength.strong => step + 1,
    };
    if (at == null) return;
    _steps[at.clamp(0, _steps.length - 1)]().ignore();
  }
}
