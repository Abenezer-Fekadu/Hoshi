import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/widgets/floating.dart';
import '../settings_widgets.dart';

/// Whether this device has something that can be felt.
final canVibrate = Platform.isAndroid || Platform.isIOS;

class HapticsSection extends ConsumerWidget {
  const HapticsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strength = ref.setting(Settings.haptics);
    return SettingsSection(
      'Vibration',
      [
        ControlRow(
          title: 'Strength',
          icon: Icons.vibration_rounded,
          child: PillSwitch(
            options: {
              for (final strength in HapticStrength.values)
                strength: strength.label,
            },
            optionWidth: 72,
            value: strength,
            onChanged: (strength) {
              ref.change(Settings.haptics, strength).ignore();
              // Right away, so that the choice can be felt.
              Haptics.strength = strength;
              Haptics.sample();
            },
          ),
        ),
        if (strength != HapticStrength.off) ...const [
          ToggleRow(
            Settings.hapticChoices,
            'With choices',
            icon: Icons.toggle_on_rounded,
            subtitle: 'The bar at the bottom, switches and lists',
          ),
          ToggleRow(
            Settings.hapticPages,
            'With every page you turn',
            icon: Icons.auto_stories_rounded,
          ),
        ],
      ],
      note: strength == HapticStrength.off
          ? null
          : 'Whether you feel it also depends on the touch settings of this '
                'device.',
    );
  }
}
