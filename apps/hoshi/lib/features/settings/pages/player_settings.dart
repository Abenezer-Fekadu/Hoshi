import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show VideoAudio;

import '../../../core/preferences/preferences.dart';
import '../../cast/tv_sheet.dart';
import '../settings_widgets.dart';

class PlayerSettingsPage extends StatelessWidget {
  const PlayerSettingsPage({super.key});

  @override
  Widget build(BuildContext context) => SettingsScaffold(
    title: 'Player',
    children: [
      SettingsSection('Playing', [
        const ToggleRow(
          Settings.autoplayNext,
          'Play the next episode automatically',
        ),
        const ToggleRow(
          Settings.skipIntros,
          'Skip openings and endings',
          subtitle: 'Where they are marked, without asking',
        ),
        PillRow(Settings.speed, 'Speed', {
          for (final speed in Settings.speed.options)
            speed: '${plainNumber(speed)}×',
        }, width: 56),
        PillRow(Settings.videoQuality, 'Begin with quality', {
          for (final quality in VideoQuality.values) quality: quality.label,
        }, width: 62),
        const PillRow(Settings.audio, 'Look first for', {
          VideoAudio.sub: 'Subtitled',
          VideoAudio.dub: 'Dubbed',
        }, width: 96),
        PillRow(Settings.watchedAt, 'Finished after', {
          for (final part in Settings.watchedAt.options)
            part: '${(part * 100).round()}%',
        }, width: 60),
        const ToggleRow(
          Settings.playInBackground,
          'Keep playing in the background',
          subtitle: 'The sound goes on when you leave the app',
        ),
      ]),
      const SettingsSection(
        'TV',
        [TvRow()],
        note:
            'For Chromecast and for TVs that speak DLNA, in the same Wi-Fi. '
            'Hoshi passes the video on, so keep it open while you watch.',
      ),
      SettingsSection('Gestures', [
        PillRow(Settings.seekStep, 'Skip by seconds', {
          for (final step in Settings.seekStep.options) step: plainNumber(step),
        }, width: 56),
        const ToggleRow(Settings.doubleTapSeek, 'Double tap to skip'),
        const ToggleRow(
          Settings.swipeControls,
          'Swipe for brightness and volume',
          subtitle: 'Up and down, on the left and right half',
        ),
        PillRow(Settings.holdSpeed, 'Speed while holding', {
          for (final speed in Settings.holdSpeed.options)
            speed: speed == 0 ? 'Off' : '${plainNumber(speed)}×',
        }, width: 60),
      ]),
      SettingsSection('Subtitles', [
        const ToggleRow(Settings.subtitles, 'Begin with subtitles'),
        PillRow(Settings.subtitleStyle, 'Style', {
          for (final style in SubtitleStyle.values) style: style.label,
        }),
      ]),
    ],
  );
}
