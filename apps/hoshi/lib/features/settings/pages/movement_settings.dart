import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/card_style.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/widgets/floating.dart';
import '../settings_widgets.dart';
import 'haptics_section.dart';

/// All effects at once.
enum EffectLevel {
  all('All'),
  few('Few'),
  none('None');

  const EffectLevel(this.label);

  final String label;

  static const _each = [
    Settings.glow,
    Settings.flights,
    Settings.entrances,
    Settings.drift,
  ];

  /// Null for a mixture.
  static EffectLevel? of(AppPreferences preferences) {
    if (preferences.get(Settings.reduceMotion)) return none;
    final on = _each.where(preferences.get).length;
    return on == _each.length
        ? all
        : on == 0
        ? few
        : null;
  }

  void choose(WidgetRef ref) {
    ref.change(Settings.reduceMotion, this == none).ignore();
    for (final effect in _each) {
      ref.change(effect, this == all).ignore();
    }
  }
}

/// What moves, how fast, and what can be felt.
class MovementSettings extends ConsumerWidget {
  const MovementSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final level = ref.watch(preferencesProvider.select(EffectLevel.of));
    return SettingsPart([
      SettingsSection(
        'All at once',
        [
          ControlRow(
            title: 'Effects',
            icon: Icons.auto_awesome_rounded,
            child: PillSwitch<EffectLevel?>(
              options: {
                for (final level in EffectLevel.values) level: level.label,
              },
              value: level,
              onChanged: (level) => level?.choose(ref),
            ),
          ),
          if (level != EffectLevel.none)
            PillRow(Settings.pace, 'Speed', {
              for (final pace in Pace.values) pace: pace.label,
            }, icon: Icons.speed_rounded),
        ],
        note:
            'Few is for devices that stutter or run out of power: buttons and '
            'pages still move, without the effects below. None changes '
            'everything at once.',
      ),
      if (level != EffectLevel.none)
        const SettingsSection('One by one', [
          ToggleRow(
            Settings.glow,
            'Glow behind pages',
            icon: Icons.blur_circular_rounded,
            subtitle: 'The colours of a cover',
          ),
          ToggleRow(
            Settings.flights,
            'Covers fly to their page',
            icon: Icons.flight_takeoff_rounded,
          ),
          ToggleRow(
            Settings.entrances,
            'Posters arrive one by one',
            icon: Icons.view_carousel_rounded,
          ),
          ToggleRow(
            Settings.drift,
            'Pictures drift in large cards',
            icon: Icons.panorama_horizontal_rounded,
          ),
        ], icon: Icons.checklist_rounded),
      if (canVibrate) const HapticsSection(),
    ]);
  }
}
