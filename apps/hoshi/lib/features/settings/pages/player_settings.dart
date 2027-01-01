import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show VideoAudio;

import '../../../core/preferences/preferences.dart';
import '../../cast/tv_sheet.dart';
import '../../player/desktop_engine.dart';
import '../settings_widgets.dart';

class PlayerSettingsPage extends StatelessWidget {
  const PlayerSettingsPage({super.key});

  @override
  Widget build(BuildContext context) => SettingsScaffold.parts(
    title: 'Player',
    parts: {
      'Playing': [
        SettingsSection('Playing', [
          const ToggleRow(
            Settings.autoplayNext,
            'Play the next episode',
            icon: Icons.skip_next_rounded,
          ),
          const ToggleRow(
            Settings.playInBackground,
            'Go on in the background',
            icon: Icons.headphones_rounded,
            subtitle: 'The sound, when you leave Hoshi',
          ),
          PillRow(
            Settings.videoQuality,
            'Quality',
            {for (final quality in VideoQuality.values) quality: quality.label},
            icon: Icons.high_quality_rounded,
            width: 62,
          ),
          const PillRow(
            Settings.audio,
            'Look first for',
            {VideoAudio.sub: 'Subtitled', VideoAudio.dub: 'Dubbed'},
            icon: Icons.record_voice_over_rounded,
            width: 96,
          ),
          PillRow(
            Settings.speed,
            'Speed',
            {
              for (final speed in Settings.speed.options)
                speed: '${plainNumber(speed)}×',
            },
            icon: Icons.speed_rounded,
            width: 56,
          ),
        ]),
        const SettingsSection(
          'Episodes',
          [
            PercentRow(
              Settings.watchedAt,
              'Watched after',
              icon: Icons.task_alt_rounded,
            ),
            ToggleRow(
              Settings.episodeNotes,
              'Pictures and descriptions',
              icon: Icons.image_search_rounded,
              subtitle: 'From AniList and ani.zip',
            ),
          ],
          note:
              'From there on an episode counts as finished, also on your list. '
              'Pictures and descriptions are looked up where the extension has '
              'none of its own. They can give something away.',
          icon: Icons.video_library_rounded,
        ),
        const SettingsSection(
          'TV',
          [TvRow()],
          note:
              'For Chromecast and for TVs that speak DLNA, in the same Wi-Fi. '
              'Hoshi passes the video on, so keep it open while you watch.',
          icon: Icons.cast_rounded,
        ),
      ],
      'Skipping': [
        const SettingsSection(
          'Skip without asking',
          [
            ToggleRow(
              Settings.skipOpenings,
              'Openings',
              icon: Icons.music_note_rounded,
            ),
            ToggleRow(
              Settings.skipEndings,
              'Endings',
              icon: Icons.queue_music_rounded,
            ),
            ToggleRow(
              Settings.skipRecaps,
              'Recaps',
              icon: Icons.replay_rounded,
            ),
            ToggleRow(
              Settings.skipFiller,
              'Filler episodes',
              icon: Icons.low_priority_rounded,
            ),
            ToggleRow(
              Settings.episodeFacts,
              'Look up where they are',
              icon: Icons.manage_search_rounded,
              subtitle: 'At AniSkip and MyAnimeList',
            ),
          ],
          note:
              'Volunteers collect this, so it is not there for every anime. '
              'You can also mark an opening yourself in the menu of the player. '
              'What is not skipped gets a button.',
        ),
        SettingsSection('Gestures', [
          const ToggleRow(
            Settings.doubleTapSeek,
            'Double tap to skip',
            icon: Icons.touch_app_rounded,
          ),
          PillRow(
            Settings.seekStep,
            'Seconds to skip',
            {
              for (final step in Settings.seekStep.options)
                step: plainNumber(step),
            },
            icon: Icons.fast_forward_rounded,
            width: 56,
          ),
          const ToggleRow(
            Settings.swipeControls,
            'Swipe for brightness and volume',
            icon: Icons.swipe_vertical_rounded,
          ),
          PillRow(
            Settings.holdSpeed,
            'Speed while holding',
            {
              for (final speed in Settings.holdSpeed.options)
                speed: speed == 0 ? 'Off' : '${plainNumber(speed)}×',
            },
            icon: Icons.front_hand_rounded,
            width: 60,
          ),
        ], icon: Icons.swipe_rounded),
      ],
      'Screen': [
        SettingsSection('On the screen', [
          PillRow(
            Settings.pictureFit,
            'Picture',
            {for (final fit in PictureFit.values) fit: fit.label},
            icon: Icons.fit_screen_rounded,
            width: 112,
          ),
          PillRow(
            Settings.hideControls,
            'Hide controls after',
            {
              for (final seconds in Settings.hideControls.options)
                seconds: '${plainNumber(seconds)} s',
            },
            icon: Icons.timer_rounded,
            width: 56,
          ),
          const ToggleRow(
            Settings.skipInMiddle,
            'Skip buttons in the middle',
            icon: Icons.forward_10_rounded,
            subtitle: 'Beside the one to play',
          ),
          const ToggleRow(
            Settings.ambient,
            'Light around the picture',
            icon: Icons.tv_rounded,
            subtitle: 'Off while saving battery',
          ),
        ]),
        SettingsSection('Subtitles', [
          const ToggleRow(
            Settings.subtitles,
            'Begin with subtitles',
            icon: Icons.subtitles_rounded,
          ),
          PillRow(Settings.subtitleStyle, 'Style', {
            for (final style in SubtitleStyle.values) style: style.label,
          }, icon: Icons.text_format_rounded),
          PillRow(
            Settings.subtitlePlace,
            'Height',
            <double, String>{
              .02: 'Lowest',
              .05: 'Low',
              .12: 'Higher',
              .2: 'High',
            },
            icon: Icons.vertical_align_bottom_rounded,
            width: 68,
          ),
        ]),
        if (DesktopEngine.isNeeded)
          SettingsSection(
            'This computer',
            [
              const ToggleRow(
                Settings.hardwareVideo,
                'Use the graphics card',
                icon: Icons.memory_rounded,
                subtitle: 'Turn off if the picture is broken',
              ),
              PillRow(
                Settings.videoBuffer,
                'Load ahead',
                {
                  for (final size in Settings.videoBuffer.options)
                    size: '${plainNumber(size)} MB',
                },
                icon: Icons.storage_rounded,
                width: 66,
              ),
            ],
            note:
                'Both count from the next episode you open. Loading more ahead '
                'helps on a connection that comes and goes, and takes memory.',
            icon: Icons.computer_rounded,
          ),
      ],
    },
  );
}
