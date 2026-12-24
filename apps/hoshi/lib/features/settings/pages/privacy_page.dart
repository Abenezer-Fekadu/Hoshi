import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/preferences/preferences.dart';
import '../../../core/privacy/privacy.dart';
import '../../../core/widgets/message_view.dart';
import '../settings_widgets.dart';

final _canLockProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(deviceAuthProvider).isAvailable,
);

class PrivacyPage extends ConsumerWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canLock = ref.watch(_canLockProvider).value ?? false;
    final locks = ref.setting(Settings.appLock);
    return SettingsScaffold(
      title: 'Privacy',
      children: [
        const SettingsSection(
          'Incognito',
          [
            ToggleRow(
              Settings.incognito,
              'Incognito mode',
              subtitle: 'Until you turn it off again',
            ),
          ],
          note:
              'What you watch and read is not added to your history and not '
              'counted on your list. Changes you make by hand still are. '
              'The sites you visit can see you as always.',
        ),
        SettingsSection('App lock', [
          SwitchListTile(
            title: const Text('Lock Hoshi'),
            subtitle: Text(
              canLock || locks
                  ? 'Opens with your fingerprint, face or screen lock'
                  : 'Set up a screen lock on this device first',
            ),
            value: locks,
            // Turning it off asks too, or it would protect nothing.
            onChanged: !canLock && !locks
                ? null
                : (on) async {
                    final proven =
                        !canLock ||
                        await ref
                            .read(deviceAuthProvider)
                            .ask(on ? 'Lock Hoshi' : 'Stop locking Hoshi');
                    if (proven) {
                      await ref.change(Settings.appLock, on);
                    } else if (context.mounted) {
                      showMessage(context, 'Nothing was changed');
                    }
                  },
          ),
          if (locks)
            PillRow(Settings.lockAfter, 'After leaving for', {
              0.0: 'At once',
              1.0: '1 min',
              5.0: '5 min',
              15.0: '15 min',
            }, width: 68),
        ]),
        if (canHideContent)
          SettingsSection(
            'On screen',
            [
              PillRow(Settings.hideContent, 'Hide the app', {
                for (final when in HideContent.values) when: when.label,
              }),
            ],
            note:
                'Hides what is on screen in the list of open apps. On Android '
                'it also blocks screenshots.',
          ),
        const SettingsSection('Usage data', [
          ListTile(
            leading: Icon(Icons.verified_user_rounded),
            title: Text('Nothing is collected'),
            subtitle: Text('Hoshi sends no analytics and no crash reports.'),
          ),
        ]),
      ],
    );
  }
}
