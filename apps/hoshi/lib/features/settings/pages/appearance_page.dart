import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tracker_api/tracker_api.dart' show TitleLanguage;

import '../../../app/theme.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/page_header.dart';
import '../settings_widgets.dart';
import 'card_settings.dart';
import 'movement_settings.dart';
import 'navigation_settings.dart';

class AppearancePage extends ConsumerWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.setting(Settings.accent);
    return SettingsScaffold.parts(
      title: 'Appearance',
      parts: {
        'Theme': [
          const SectionTitle('Theme'),
          const _Looks(),
          SettingsSection('Colours', [
            const PillRow(
              Settings.theme,
              'Mode',
              {
                ThemeMode.system: 'System',
                ThemeMode.light: 'Light',
                ThemeMode.dark: 'Dark',
              },
              icon: Icons.brightness_6_rounded,
              width: 76,
            ),
            const ToggleRow(
              Settings.pureBlack,
              'Pure black',
              icon: Icons.contrast_rounded,
              subtitle: 'In dark mode, saves power on OLED',
            ),
            ControlRow(
              title: 'Accent colour',
              icon: Icons.colorize_rounded,
              child: Wrap(
                children: [
                  for (final accent in Accent.values)
                    _AccentButton(
                      accent,
                      look: ref.setting(Settings.look),
                      selected: accent == chosen,
                      onTap: () => ref.change(Settings.accent, accent),
                    ),
                ],
              ),
            ),
          ]),
          SettingsSection('Text', [
            PillRow(
              Settings.textSize,
              'Size',
              {
                for (final size in Settings.textSize.options)
                  size: '${(size * 100).round()}%',
              },
              icon: Icons.format_size_rounded,
              width: 60,
            ),
            PillRow(Settings.titleLanguage, 'Names of titles', {
              for (final language in TitleLanguage.values)
                language: language.label,
            }, icon: Icons.translate_rounded),
          ]),
        ],
        'Cards': const [CardSettings()],
        'Bar': const [NavigationSettings()],
        'Movement': const [MovementSettings()],
      },
    );
  }
}

/// Every theme as a small picture of the app.
class _Looks extends ConsumerWidget {
  const _Looks();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.setting(Settings.look);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: gutter),
      child: LayoutBuilder(
        builder: (context, space) {
          const gap = 10.0;
          final columns = space.maxWidth < 640 ? 4 : 8;
          return Wrap(
            spacing: gap,
            runSpacing: 16,
            children: [
              for (final look in Look.values)
                SizedBox(
                  width: (space.maxWidth - gap * (columns - 1)) / columns - .01,
                  child: _LookCard(
                    look,
                    selected: look == chosen,
                    onTap: () {
                      ref.change(Settings.look, look);
                      // Its colours belong together. Another accent can be
                      // chosen after that.
                      ref.change(Settings.accent, Accent.own);
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _LookCard extends StatelessWidget {
  const _LookCard(this.look, {required this.selected, required this.onTap});

  final Look look;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = look.of(theme.brightness);
    Widget block(Color color, {double? width, double? height}) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: look.label,
      excludeSemantics: true,
      onTap: onTap,
      child: Pressable(
        onTap: onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: Motion.of(context, Motion.standard),
              height: 116,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected
                      ? theme.colorScheme.primary
                      : theme.colorScheme.outlineVariant,
                  width: selected ? 3 : 1,
                  strokeAlign: BorderSide.strokeAlignOutside,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  block(palette.accent, width: 28, height: 9),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 6,
                      children: [
                        Expanded(child: block(palette.panel)),
                        Expanded(child: block(palette.raised)),
                      ],
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: ShapeDecoration(
                        color: palette.panel,
                        shape: const StadiumBorder(),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 4,
                        children: [
                          block(palette.accent, width: 20, height: 8),
                          block(palette.raised, width: 8, height: 8),
                          block(palette.raised, width: 8, height: 8),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              look.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(
                color: selected ? theme.colorScheme.primary : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccentButton extends StatelessWidget {
  const _AccentButton(
    this.accent, {
    required this.look,
    required this.selected,
    required this.onTap,
  });

  final Accent accent;
  final Look look;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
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
            color: accent.of(look, brightness),
          ),
          child: selected
              ? Icon(Icons.star_rounded, size: 20, color: colors.onPrimary)
              // The one that follows the theme.
              : accent == Accent.own
              ? Icon(
                  Icons.auto_awesome_rounded,
                  size: 16,
                  color: brightness == Brightness.light
                      ? Colors.white
                      : Colors.black,
                )
              : null,
        ),
      ),
    );
  }
}
