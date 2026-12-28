import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../../app/router.dart';
import '../../../core/downloads/download_notifier.dart';
import '../../../core/downloads/downloads.dart' show knowsMobileData;
import '../../../core/format.dart';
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
            for (final (type, title, subtitle) in const [
              (
                MediaType.anime,
                'New episodes',
                'When they are broadcast, as AniList has it',
              ),
              (
                MediaType.manga,
                'New chapters',
                'When your extensions have them',
              ),
            ])
              SwitchListTile(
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
        ),
        SettingsSection(
          'Announcements',
          [
            SwitchListTile(
              title: const Text('AniList: titles'),
              subtitle: const Text(
                'New seasons and other changes to what is on your list',
              ),
              value: ref.setting(Settings.notifyTitles),
              onChanged: (on) => change(Settings.notifyTitles, on, wanted: on),
            ),
            SwitchListTile(
              title: const Text('AniList: people'),
              subtitle: const Text('Replies, mentions, likes, followers'),
              value: ref.setting(Settings.notifyPeople),
              onChanged: (on) => change(Settings.notifyPeople, on, wanted: on),
            ),
            ControlRow(
              title: 'MyAnimeList news',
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
        ),
        SettingsSection('Downloads', [
          if (DownloadNotifier.showsProgress)
            const ToggleRow(
              Settings.notifyDownloads,
              'Show progress',
              subtitle: 'One quiet notification while something downloads',
            ),
          const ToggleRow(
            Settings.notifyDownloadsEnd,
            'When they are finished',
            subtitle: 'Or did not work. Once for all of them',
          ),
        ]),
        if (units)
          const SettingsSection('Also for', [
            ToggleRow(
              Settings.notifySaved,
              'Titles saved on this device',
              subtitle: 'Those with the bookmark, also without an account',
            ),
            ToggleRow(
              Settings.notifyPlanned,
              'Titles I only plan',
              subtitle: 'Not begun yet',
            ),
          ]),
        if (on)
          SettingsSection(
            'Looking for what is new',
            [
              PillRow(Settings.notifyEvery, 'Every', {
                3.0: '3 h',
                6.0: '6 h',
                12.0: '12 h',
                24.0: 'Day',
              }, width: 58),
              if (knowsMobileData)
                const ToggleRow(Settings.notifyWifiOnly, 'Only on Wi-Fi'),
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
                icon: Icons.refresh_rounded,
                onTap: checking ? null : () => checkNow(context, ref),
              ),
              LinkRow(
                'What was found',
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
