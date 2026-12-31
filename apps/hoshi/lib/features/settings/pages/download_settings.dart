import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/downloads/download_notifier.dart';
import '../../../core/downloads/downloads.dart';
import '../../../core/format.dart';
import '../../../core/preferences/preferences.dart';
import '../../about/help.dart';
import '../../downloads/download_place.dart';
import '../settings_widgets.dart';

class DownloadSettingsPage extends ConsumerWidget {
  const DownloadSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(downloadsProvider).value ?? const <DownloadItem>[];
    final bytes = items.fold(0, (sum, item) => sum + item.row.bytes);
    return SettingsScaffold(
      title: 'Downloads',
      help: HelpTopic.downloads,
      children: [
        SettingsSection(null, [
          LinkRow(
            'On this device',
            subtitle: items.isEmpty
                ? 'Nothing yet'
                : '${items.length} episodes and chapters, '
                      '${formatBytes(bytes)}',
            onTap: () => context.push(Routes.downloads),
          ),
        ]),
        const SettingsSection('Where they are', [DownloadPlaceCard()]),
        SettingsSection(
          'With another app',
          const [DownloadAppRow()],
          note:
              'A download manager can be faster, and goes on while Hoshi is '
              'closed. It gets the link of one episode at a time. What it '
              'downloads does not appear in Hoshi. Chapters always stay here.',
        ),
        SettingsSection(
          'Downloading',
          [
            if (knowsMobileData)
              const ToggleRow(
                Settings.wifiOnly,
                'Only on Wi-Fi',
                subtitle: 'Waits instead of using mobile data',
              ),
            PillRow(Settings.atOnce, 'At the same time', {
              for (final count in Settings.atOnce.options)
                count: plainNumber(count),
            }, width: 48),
            PillRow(Settings.pagesAtOnce, 'Pages at the same time', {
              for (final count in Settings.pagesAtOnce.options)
                count: plainNumber(count),
            }, width: 48),
            PillRow(Settings.piecesAtOnce, 'Pieces of an episode', {
              for (final count in Settings.piecesAtOnce.options)
                count: plainNumber(count),
            }, width: 48),
            const ToggleRow(
              Settings.askQuality,
              'Ask for the quality of episodes',
              subtitle: 'With what the site has to choose from',
            ),
            PillRow(Settings.downloadQuality, 'Without asking, in', {
              for (final quality in VideoQuality.values) quality: quality.label,
            }, width: 62),
          ],
          note:
              'Hoshi downloads while it is open. It goes on where it '
              'stopped the next time you open it. Many sites send an episode '
              'in pieces; when one refuses, take fewer at once.',
        ),
        SettingsSection(
          'Without asking',
          [
            PillRow(Settings.downloadAhead, 'Download ahead', {
              for (final count in Settings.downloadAhead.options)
                count: count == 0 ? 'Off' : plainNumber(count),
            }, width: 52),
            PillRow(Settings.deleteFinished, 'After finishing', {
              for (final wish in DeleteFinished.values) wish: wish.label,
            }, width: 92),
          ],
          note:
              'Download ahead keeps the next ones ready when you open an '
              'episode or chapter.',
        ),
        SettingsSection('Notifications', [
          if (DownloadNotifier.showsProgress)
            const ToggleRow(Settings.notifyDownloads, 'Show progress'),
          const ToggleRow(
            Settings.notifyDownloadsEnd,
            'When they are finished',
            subtitle: 'Or did not work. Once for all of them',
          ),
        ]),
        SettingsSection(
          'Without a connection',
          [
            const ToggleRow(
              Settings.offline,
              'Offline mode',
              subtitle: 'Uses only what is on this device',
            ),
            if (knowsMobileData)
              const ToggleRow(
                Settings.offlineAlone,
                'Go offline by itself',
                subtitle: 'While there is no connection',
              ),
          ],
          note: 'What you finish offline goes to your list once you are back.',
        ),
      ],
    );
  }
}
