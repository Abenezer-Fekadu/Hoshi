import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../../app/router.dart';
import '../../../core/downloads/download_notifier.dart';
import '../../../core/format.dart';
import '../../../core/net/data_saver.dart' show knowsMobileData;
import '../../../core/preferences/preferences.dart';
import '../../../core/releases/notifications.dart';
import '../../../core/releases/releases.dart';
import '../../../core/widgets/floating.dart';
import '../../../core/widgets/message_view.dart';
import '../../news/new_units_page.dart';
import '../settings_widgets.dart';

class NotificationSettingsPage extends ConsumerWidget {
  const NotificationSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final units = MediaType.values.any((t) => ref.setting(Settings.notify(t)));
    final on = ref.watch(preferencesProvider.select(wantsChecks));
    final last = CheckResult.parse(ref.setting(Settings.lastCheck));
    final checking = ref.watch(releasesProvider);

    Future<void> change<T extends Object>(
      Setting<T> setting,
      T value, {
      required bool wanted,
    }) async {
      if (wanted) {
        bool allowed;
        try {
          allowed = await ref.read(notificationsProvider).ask();
        } on Object {
          allowed = false;
        }
        if (!allowed && context.mounted) {
          showMessage(
            context,
            'Notifications are blocked for Hoshi. You still find what is new '
            'under Updates, at the top of Home',
          );
        }
      }
      await ref.change(setting, value);
    }

    return SettingsScaffold(
      title: 'Notifications',
      children: [
        SettingsSection(
          'Tell me about',
          [
            for (final (type, icon, title, subtitle) in const [
              (
                MediaType.anime,
                Icons.smart_display_rounded,
                'New episodes',
                'When they are broadcast',
              ),
              (
                MediaType.manga,
                Icons.menu_book_rounded,
                'New chapters',
                'When your extensions have them',
              ),
            ])
              SwitchListTile(
                secondary: RowIcon(icon),
                title: Text(title),
                subtitle: Text(subtitle),
                value: ref.setting(Settings.notify(type)),
                onChanged: (on) =>
                    change(Settings.notify(type), on, wanted: on),
              ),
          ],
          note:
              'For what you are watching and reading on your list. A manga has '
              'to be opened with an extension once, so that Hoshi knows where '
              'to look.',
          icon: Icons.notifications_active_rounded,
        ),
        SettingsSection(
          'Announcements',
          [
            SwitchListTile(
              secondary: const RowIcon(Icons.campaign_rounded),
              title: const Text('AniList: titles'),
              subtitle: const Text('New seasons of what is on your list'),
              value: ref.setting(Settings.notifyTitles),
              onChanged: (on) => change(Settings.notifyTitles, on, wanted: on),
            ),
            SwitchListTile(
              secondary: const RowIcon(Icons.group_rounded),
              title: const Text('AniList: people'),
              subtitle: const Text('Replies, mentions, likes, followers'),
              value: ref.setting(Settings.notifyPeople),
              onChanged: (on) => change(Settings.notifyPeople, on, wanted: on),
            ),
            ControlRow(
              title: 'MyAnimeList news',
              icon: Icons.newspaper_rounded,
              child: PillSwitch(
                options: {
                  for (final news in NewsChoice.values) news: news.label,
                },
                value: ref.setting(Settings.notifyNews),
                onChanged: (news) => change(
                  Settings.notifyNews,
                  news,
                  wanted: news != NewsChoice.off,
                ),
              ),
            ),
          ],
          note:
              'AniList needs you to be signed in, and what you see here stays '
              'unread there. MyAnimeList does not let apps read your '
              'notifications, so Hoshi reads its public news instead.',
          icon: Icons.campaign_rounded,
        ),
        SettingsSection('Downloads', [
          if (DownloadNotifier.showsProgress)
            const ToggleRow(
              Settings.notifyDownloads,
              'Show progress',
              icon: Icons.downloading_rounded,
            ),
          const ToggleRow(
            Settings.notifyDownloadsEnd,
            'When they are finished',
            icon: Icons.download_done_rounded,
            subtitle: 'Or did not work',
          ),
        ], icon: Icons.download_rounded),
        if (units)
          const SettingsSection('Also for', [
            ToggleRow(
              Settings.notifySaved,
              'Titles saved on this device',
              icon: Icons.bookmark_rounded,
            ),
            ToggleRow(
              Settings.notifyPlanned,
              'Titles I only plan',
              icon: Icons.event_rounded,
            ),
          ]),
        if (on)
          SettingsSection(
            'Looking for what is new',
            [
              PillRow(
                Settings.notifyEvery,
                'Every',
                {3.0: '3 h', 6.0: '6 h', 12.0: '12 h', 24.0: 'Day'},
                icon: Icons.schedule_rounded,
                width: 58,
              ),
              if (knowsMobileData)
                const ToggleRow(
                  Settings.notifyWifiOnly,
                  'Only on Wi-Fi',
                  icon: Icons.wifi_rounded,
                ),
              LinkRow(
                checking ? 'Looking…' : 'Look now',
                subtitle: switch (last) {
                  null => 'Not done yet',
                  CheckResult(:final at, :final found, :final failed) => [
                    '${formatMoment(context, at)}: ',
                    if (found == 0) 'nothing new' else '$found new',
                    if (failed > 0) ', $failed could not be checked',
                  ].join(),
                },
                trailing: null,
                icon: Icons.refresh_rounded,
                onTap: checking ? null : () => checkNow(context, ref),
              ),
              LinkRow(
                'What was found',
                icon: Icons.inbox_rounded,
                onTap: () => context.push(Routes.latest),
              ),
            ],
            note: checksWhileClosed
                ? 'This also happens while Hoshi is closed. Android decides '
                      'the exact time to save battery, and some phones only '
                      'allow it when Hoshi is excluded from battery saving.'
                : 'On this device Hoshi looks while it is open.',
          ),
      ],
    );
  }
}
