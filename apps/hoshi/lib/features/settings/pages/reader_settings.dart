import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/preferences/preferences.dart';
import '../../../core/widgets/motion.dart';
import '../settings_widgets.dart';

class ReaderSettingsPage extends StatelessWidget {
  const ReaderSettingsPage({super.key});

  @override
  Widget build(BuildContext context) =>
      const SettingsScaffold(title: 'Reader', children: [ReaderSettings()]);
}

/// Also opened from inside the reader.
class ReaderSettings extends ConsumerWidget {
  const ReaderSettings({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.setting(Settings.readingMode);
    final strip = chosen == ReadingMode.vertical;
    final phone = Platform.isAndroid || Platform.isIOS;
    return Column(
      children: [
        SettingsSection('Direction', [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
            child: Column(
              spacing: 12,
              children: [
                Row(
                  spacing: 10,
                  children: [
                    for (final mode in ReadingMode.values)
                      Expanded(
                        child: _ModeCard(
                          mode,
                          selected: mode == chosen,
                          onTap: () => ref.change(Settings.readingMode, mode),
                        ),
                      ),
                  ],
                ),
                Text(
                  chosen.description,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ]),
        if (strip)
          SettingsSection('Long strip', [
            PillRow(Settings.stripWidth, 'Width on large screens', const {
              600: 'Narrow',
              820: 'Normal',
              1100: 'Wide',
            }, width: 76),
            PillRow(Settings.stripGap, 'Space between pages', const {
              0: 'None',
              12: 'Small',
              32: 'Large',
            }, width: 76),
          ])
        else
          SettingsSection('Turning pages', [
            const ToggleRow(
              Settings.tapToTurn,
              'Tap the sides',
              subtitle: 'The middle shows the controls',
            ),
            if (ref.setting(Settings.tapToTurn))
              const ToggleRow(Settings.swapTaps, 'Swap the two sides'),
            const ToggleRow(Settings.animateTurns, 'Slide pages when tapping'),
          ]),
        SettingsSection('Auto scroll', [
          if (strip)
            PillRow(
              Settings.scrollSpeed,
              'Speed',
              const {
                25: 'Slow',
                60: 'Normal',
                115: 'Fast',
                200: 'Faster',
              }.map((k, v) => MapEntry(k.toDouble(), v)),
              width: 68,
            )
          else
            PillRow(Settings.turnEvery, 'Seconds for a page', {
              for (final seconds in const [5.0, 10.0, 20.0, 30.0])
                seconds: plainNumber(seconds),
            }, width: 52),
        ], note: 'Start it with the button at the top of the reader.'),
        SettingsSection('Pages', [
          if (!strip) ...[
            PillRow(Settings.pageFit, 'Size', {
              for (final fit in PageFit.values) fit: fit.label,
            }, width: 96),
            const ToggleRow(
              Settings.doubleTapZoom,
              'Double tap the middle to zoom',
            ),
          ],
          const ToggleRow(
            Settings.cropBorders,
            'Cut off empty borders',
            subtitle: 'Makes the drawings larger',
          ),
          PillRow(Settings.loadAhead, 'Load ahead', {
            for (final count in Settings.loadAhead.options)
              count: plainNumber(count),
          }, width: 48),
        ], note: 'Hold a page to save it as a picture.'),
        SettingsSection('Screen', [
          PillRow(Settings.paper, 'Around the pages', {
            for (final paper in Paper.values) paper: paper.label,
          }, width: 68),
          if (phone)
            PillRow(Settings.rotation, 'Rotation', {
              for (final way in ScreenRotation.values) way: way.label,
            }, width: 80),
          if (phone)
            const ToggleRow(
              Settings.fullScreen,
              'Full screen',
              subtitle: 'Hides the clock together with the controls',
            ),
          const ToggleRow(Settings.keepAwake, 'Keep the screen on'),
          const ToggleRow(Settings.pageNumber, 'Show the page number'),
          const ToggleRow(
            Settings.hideBars,
            'Begin without controls',
            subtitle: 'Tap the middle to bring them back',
          ),
          const ToggleRow(
            Settings.tapHint,
            'Show the tap areas',
            subtitle: 'For a moment when a chapter opens',
          ),
        ]),
        const SettingsSection('Going to the next chapter', [
          ToggleRow(Settings.skipFinished, 'Skip chapters you finished'),
          ToggleRow(
            Settings.skipDuplicates,
            'Skip duplicates',
            subtitle: 'Other versions of the same chapter',
          ),
        ]),
        if (Platform.isAndroid)
          SettingsSection('Volume keys', [
            const ToggleRow(Settings.volumeKeys, 'Turn pages with them'),
            if (ref.setting(Settings.volumeKeys))
              const ToggleRow(Settings.swapVolumeKeys, 'Swap up and down'),
          ]),
      ],
    );
  }
}

/// Shows with an arrow which way the pages move.
class _ModeCard extends StatelessWidget {
  const _ModeCard(this.mode, {required this.selected, required this.onTap});

  final ReadingMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Pressable(
      onTap: onTap,
      selected: selected,
      radius: 18,
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.standard),
        curve: Motion.settle,
        height: 116,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? colors.primary : colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Icon(
              switch (mode) {
                ReadingMode.rightToLeft => Icons.arrow_back_rounded,
                ReadingMode.leftToRight => Icons.arrow_forward_rounded,
                ReadingMode.vertical => Icons.arrow_downward_rounded,
              },
              size: 30,
              color: selected ? colors.onPrimary : colors.onSurfaceVariant,
            ),
            Text(
              mode.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: theme.textTheme.labelLarge?.copyWith(
                color: selected ? colors.onPrimary : colors.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
