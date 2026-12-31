import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tracker_api/tracker_api.dart' show TitleLanguage;

import '../../../app/card_style.dart';
import '../../../app/theme.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/page_header.dart';
import '../settings_widgets.dart';
import 'card_preview.dart';
import 'haptics_section.dart';

class AppearancePage extends ConsumerWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.setting(Settings.accent);
    return SettingsScaffold(
      title: 'Appearance',
      children: [
        const SectionTitle('Theme'),
        const _Looks(),
        SettingsSection('Colours', [
          const PillRow(Settings.theme, 'Mode', {
            ThemeMode.system: 'System',
            ThemeMode.light: 'Light',
            ThemeMode.dark: 'Dark',
          }, width: 76),
          const ToggleRow(
            Settings.pureBlack,
            'Pure black',
            subtitle: 'In dark mode. Saves power on OLED screens',
          ),
          ControlRow(
            title: 'Accent colour',
            child: Row(
              mainAxisSize: MainAxisSize.min,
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
        const SectionTitle('Cards'),
        const CardPreview(),
        SettingsSection(null, [
          const PosterStyleChoice(),
          PillRow(Settings.posterSize, 'Size', {
            for (final size in PosterSize.values) size: size.label,
          }),
          PillRow(Settings.corners, 'Corners', {
            for (final corners in Corners.values) corners: corners.label,
          }),
          PillRow(Settings.surface, 'Panels', {
            for (final surface in CardSurface.values) surface: surface.label,
          }),
          const ToggleRow(
            Settings.posterBadges,
            'Progress on posters',
            subtitle: 'How far you are and how much is out',
          ),
          const ToggleRow(Settings.posterHearts, 'A heart on favourites'),
        ]),
        SettingsSection('Names and text', [
          PillRow(Settings.textSize, 'Text', {
            for (final size in Settings.textSize.options)
              size: '${(size * 100).round()}%',
          }, width: 60),
          PillRow(Settings.titleLanguage, 'Names', {
            for (final language in TitleLanguage.values)
              language: language.label,
          }),
        ]),
        SettingsSection('Getting around', [
          PillRow(Settings.startPage, 'Open the app on', {
            for (final page in StartPage.values) page: page.label,
          }),
          const ToggleRow(
            Settings.dockLabel,
            'Name in the bar',
            subtitle: 'Next to the picture of the page you are on',
          ),
          const ToggleRow(
            Settings.dockHides,
            'Hide the bar while scrolling down',
          ),
          const ToggleRow(
            Settings.dockAgain,
            'Shortcuts in the bar',
            subtitle:
                'Tap the page you are on again: the last title in History, the '
                'search in Discover and Extensions, anime or manga on Home, '
                'incognito mode in Settings',
          ),
        ]),
        SettingsSection(
          'Movement',
          [
            const ToggleRow(
              Settings.reduceMotion,
              'Less movement',
              subtitle: 'Pages and buttons change without animation',
            ),
            const ToggleRow(
              Settings.glow,
              'Glow behind pages',
              subtitle: 'The colours of a cover, blurred',
            ),
            if (!ref.setting(Settings.reduceMotion)) ...const [
              ToggleRow(Settings.flights, 'Covers fly to their page'),
              ToggleRow(Settings.entrances, 'Posters arrive one by one'),
              ToggleRow(Settings.drift, 'Pictures drift in large cards'),
            ],
          ],
          note:
              'These ask most of a device. Turn some off if Hoshi stutters '
              'or the battery drains too fast.',
        ),
        if (canVibrate) const HapticsSection(),
      ],
    );
  }
}

/// Where the name of a title is on its poster.
class PosterStyleChoice extends ConsumerWidget {
  const PosterStyleChoice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => PictureChoice(
    options: PosterStyle.values,
    value: ref.setting(Settings.posterStyle),
    label: (style) => style.label,
    description: (style) => style.description,
    picture: _posterPicture,
    onChanged: (style) => ref.change(Settings.posterStyle, style),
  );
}

/// A poster in outline: where its title is.
Widget _posterPicture(PosterStyle style, Color color) {
  Widget line(double width, Color color) => Container(
    width: width,
    height: 4,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(2),
    ),
  );
  return SizedBox(
    height: 50,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 5,
      children: [
        Expanded(
          child: AspectRatio(
            aspectRatio: style == PosterStyle.below ? .84 : .7,
            child: Container(
              alignment: Alignment.bottomCenter,
              padding: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: .4),
                borderRadius: BorderRadius.circular(6),
              ),
              child: style == PosterStyle.over ? line(22, color) : null,
            ),
          ),
        ),
        if (style == PosterStyle.below) line(26, color),
      ],
    ),
  );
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
                  Center(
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
