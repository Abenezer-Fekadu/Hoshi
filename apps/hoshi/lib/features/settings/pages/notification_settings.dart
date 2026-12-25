import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../../app/router.dart';
import '../../../core/downloads/downloads.dart' show knowsMobileData;
import '../../../core/format.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/releases/notifications.dart';
import '../../../core/releases/releases.dart';
import '../../../core/widgets/message_view.dart';
import '../../news/new_units_page.dart';
import '../settings_widgets.dart';

class NotificationSettingsPage extends ConsumerWidget {
  const NotificationSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = MediaType.values.any((t) => ref.setting(Settings.notify(t)));
    final last = CheckResult.parse(ref.setting(Settings.lastCheck));
    final checking = ref.watch(releasesProvider);

    Future<void> toggle(MediaType type, bool wanted) async {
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
            'under the bell on Home',
          );
        }
      }
      await ref.change(Settings.notify(type), wanted);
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
                onChanged: (wanted) => toggle(type, wanted),
              ),
          ],
          note:
              'For what you are watching and reading on your list. A manga has '
              'to be opened with an extension once, so that Hoshi knows where '
              'to look.',
        ),
        if (on) ...[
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
          SettingsSection(
            'Looking for them',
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
              LinkRow('What was found', onTap: () => context.push(Routes.news)),
            ],
            note: checksWhileClosed
                ? 'This also happens while Hoshi is closed. Android decides '
                      'the exact time to save battery, and some phones only '
                      'allow it when Hoshi is excluded from battery saving.'
                : 'On this device Hoshi looks while it is open.',
          ),
        ],
      ],
    );
  }
}
