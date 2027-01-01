import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/downloads/downloads.dart';
import '../../../core/format.dart';
import '../../../core/net/data_saver.dart';
import '../../../core/preferences/preferences.dart';
import '../../about/help.dart';
import '../../downloads/download_place.dart';
import '../settings_topic.dart';
import '../settings_widgets.dart';
import 'network_settings.dart';

class DownloadSettingsPage extends ConsumerWidget {
  const DownloadSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(downloadsProvider).value ?? const <DownloadItem>[];
    final bytes = items.fold(0, (sum, item) => sum + item.row.bytes);
    return SettingsScaffold.parts(
      title: 'Downloads',
      help: HelpTopic.downloads,
      parts: {
        'Downloads': [
          SettingsSection(null, [
            LinkRow(
              'On this device',
              icon: Icons.download_done_rounded,
              subtitle: items.isEmpty
                  ? 'Nothing yet'
                  : '${items.length} episodes and chapters, '
                        '${formatBytes(bytes)}',
              onTap: () => context.push(Routes.downloads),
            ),
            const DownloadPlaceCard(),
          ]),
          SettingsSection('Quality', [
            const ToggleRow(
              Settings.askQuality,
              'Ask each time',
              icon: Icons.question_answer_rounded,
              subtitle: 'With what the site has to choose from',
            ),
            PillRow(
              Settings.downloadQuality,
              'Otherwise',
              {
                for (final quality in VideoQuality.values)
                  quality: quality.label,
              },
              icon: Icons.high_quality_rounded,
              width: 62,
            ),
          ]),
          SettingsSection(
            'How fast',
            [
              if (knowsMobileData)
                const ToggleRow(
                  Settings.wifiOnly,
                  'Only on Wi-Fi',
                  icon: Icons.wifi_rounded,
                ),
              PillRow(
                Settings.downloadSpeed,
                'At most',
                {
                  for (final speed in Settings.downloadSpeed.options)
                    speed: speed == 0
                        ? 'No limit'
                        : '${plainNumber(speed)} MB/s',
                },
                icon: Icons.speed_rounded,
                width: 72,
              ),
              PillRow(
                Settings.atOnce,
                'Downloads at once',
                {
                  for (final count in Settings.atOnce.options)
                    count: plainNumber(count),
                },
                icon: Icons.dynamic_feed_rounded,
                width: 48,
              ),
              PillRow(
                Settings.pagesAtOnce,
                'Pages of a chapter at once',
                {
                  for (final count in Settings.pagesAtOnce.options)
                    count: plainNumber(count),
                },
                icon: Icons.auto_stories_rounded,
                width: 48,
              ),
              PillRow(
                Settings.piecesAtOnce,
                'Pieces of an episode at once',
                {
                  for (final count in Settings.piecesAtOnce.options)
                    count: plainNumber(count),
                },
                icon: Icons.movie_filter_rounded,
                width: 48,
              ),
            ],
            note:
                'Hoshi downloads while it is open. It goes on where it '
                'stopped the next time you open it. Many sites send an episode '
                'in pieces; when one refuses, take fewer at once. The limit is '
                'for all downloads together.',
          ),
          SettingsSection(
            'Without asking',
            [
              PillRow(
                Settings.downloadAhead,
                'Download ahead',
                {
                  for (final count in Settings.downloadAhead.options)
                    count: count == 0 ? 'Off' : plainNumber(count),
                },
                icon: Icons.playlist_add_rounded,
                width: 52,
              ),
              PillRow(
                Settings.deleteFinished,
                'After finishing',
                {for (final wish in DeleteFinished.values) wish: wish.label},
                icon: Icons.auto_delete_rounded,
                width: 92,
              ),
            ],
            note:
                'Download ahead keeps the next ones ready when you open an '
                'episode or chapter.',
          ),
          SettingsSection(
            'With another app',
            const [DownloadAppRow()],
            note:
                'A download manager can be faster, and goes on while Hoshi is '
                'closed. It gets the link of one episode at a time. What it '
                'downloads does not appear in Hoshi. Chapters always stay here.',
            icon: Icons.app_shortcut_rounded,
          ),
          SettingsSection(null, [
            LinkRow(
              'Notifications',
              icon: Icons.notifications_rounded,
              subtitle: 'Progress, and when they are done',
              onTap: () => context.push(
                Routes.openSettings(SettingsTopic.notifications),
              ),
            ),
          ]),
        ],
        'Connection': const [NetworkSettings()],
      },
    );
  }
}
