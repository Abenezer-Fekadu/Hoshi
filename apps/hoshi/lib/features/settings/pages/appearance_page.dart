import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tracker_api/tracker_api.dart' show TitleLanguage;

import '../../../app/theme.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/widgets/motion.dart';
import '../settings_widgets.dart';

class AppearancePage extends ConsumerWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.setting(Settings.accent);
    return SettingsScaffold(
      title: 'Appearance',
      children: [
        SettingsSection('Colours', [
          const PillRow(Settings.theme, 'Theme', {
            ThemeMode.system: 'System',
            ThemeMode.light: 'Light',
            ThemeMode.dark: 'Dark',
          }, width: 76),
          const ToggleRow(
            Settings.pureBlack,
            'Pure black',
            subtitle: 'In the dark theme. Saves power on OLED screens',
          ),
          ControlRow(
            title: 'Accent colour',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final accent in Accent.values)
                  _AccentButton(
                    accent,
                    selected: accent == chosen,
                    onTap: () => ref.change(Settings.accent, accent),
                  ),
              ],
            ),
          ),
        ]),
        SettingsSection('Titles', [
          PillRow(Settings.posterSize, 'Posters', {
            for (final size in PosterSize.values) size: size.label,
          }),
          PillRow(Settings.titleLanguage, 'Names', {
            for (final language in TitleLanguage.values)
              language: language.label,
          }),
        ]),
        SettingsSection('Movement', [
          PillRow(Settings.startPage, 'Open the app on', {
            for (final page in StartPage.values) page: page.label,
          }),
          const ToggleRow(
            Settings.reduceMotion,
            'Less movement',
            subtitle: 'Pages and buttons change without animation',
          ),
        ]),
      ],
    );
  }
}

class _AccentButton extends StatelessWidget {
  const _AccentButton(
    this.accent, {
    required this.selected,
    required this.onTap,
  });

  final Accent accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      child: IconButton(
        tooltip: accent.label,
        onPressed: onTap,
        icon: AnimatedContainer(
          duration: Motion.of(context, Motion.glide),
          curve: Motion.spring,
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(selected ? 10 : 15),
            color: accent.of(Theme.of(context).brightness),
          ),
          child: selected
              ? Icon(Icons.star_rounded, size: 20, color: colors.onPrimary)
              : null,
        ),
      ),
    );
  }
}
