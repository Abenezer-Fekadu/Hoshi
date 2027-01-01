import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/preferences/preferences.dart';
import '../../../core/privacy/pin.dart';
import '../../../core/privacy/privacy.dart';
import '../../../core/widgets/floating.dart';
import '../../../core/widgets/message_view.dart';
import '../../about/help.dart';
import '../../privacy/pin_pad.dart';
import '../settings_widgets.dart';
import 'permission_list.dart';

final _canLockProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(deviceAuthProvider).isAvailable,
);

class PrivacyPage extends ConsumerWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canLock = ref.watch(_canLockProvider).value ?? false;
    final locks = ref.setting(Settings.appLock);
    final lockWith = ref.setting(Settings.lockWith);
    return SettingsScaffold.parts(
      title: 'Privacy',
      help: HelpTopic.incognito,
      parts: {
        'Privacy': [
          const SettingsSection(
            'Incognito',
            [
              ToggleRow(
                Settings.incognito,
                'Incognito mode',
                icon: Icons.visibility_off_rounded,
                subtitle: 'Until you turn it off again',
              ),
            ],
            noteShows: true,
            note:
                'What you watch and read is not added to your history and not '
                'counted on your list. Changes you make by hand still are. '
                'The sites you visit can see you as always.',
          ),
          SettingsSection(
            'App lock',
            [
              ControlRow(
                title: 'Lock Hoshi with',
                icon: Icons.lock_rounded,
                child: PillSwitch<LockWith?>(
                  options: {
                    null: 'Nothing',
                    for (final way in LockWith.values) way: way.label,
                  },
                  optionWidth: 100,
                  value: locks ? lockWith : null,
                  onChanged: (way) => _change(context, ref, way),
                ),
              ),
              if (locks && lockWith == LockWith.pin) ...[
                LinkRow(
                  'Change the PIN',
                  icon: Icons.password_rounded,
                  onTap: () => _change(context, ref, LockWith.pin),
                ),
                if (canLock)
                  const ToggleRow(
                    Settings.pinOrFinger,
                    'Fingerprint or face as well',
                    icon: Icons.fingerprint_rounded,
                    subtitle: 'Also the screen lock of this device',
                  ),
              ],
              if (locks)
                PillRow(
                  Settings.lockAfter,
                  'After leaving for',
                  {0.0: 'At once', 1.0: '1 min', 5.0: '5 min', 15.0: '15 min'},
                  icon: Icons.timer_rounded,
                  width: 68,
                ),
            ],
            noteShows: locks && lockWith == LockWith.pin,
            note: switch (locks ? lockWith : null) {
              null =>
                'The screen lock is your fingerprint, face or whatever opens '
                    'this device. A PIN is only for Hoshi.',
              LockWith.device =>
                'Opens with your fingerprint, face or screen lock.',
              LockWith.pin =>
                'After five wrong tries there is a pause that gets longer. '
                    'Nobody can tell you a forgotten PIN: you would have to '
                    'clear the data of Hoshi, or install it again.',
            },
          ),
          if (canHideContent)
            SettingsSection(
              'On screen',
              [
                PillRow(Settings.hideContent, 'Hide the app', {
                  for (final when in HideContent.values) when: when.label,
                }, icon: Icons.screenshot_rounded),
              ],
              note:
                  'Hides what is on screen in the list of open apps. On Android '
                  'it also blocks screenshots.',
            ),
          const SettingsSection('Usage data', [
            ListTile(
              leading: RowIcon(Icons.verified_user_rounded),
              title: Text('Nothing is collected'),
              subtitle: Text('Hoshi sends no analytics and no crash reports.'),
            ),
          ], icon: Icons.verified_user_rounded),
        ],
        'Permissions': const [PermissionList()],
      },
    );
  }

  Future<void> _change(
    BuildContext context,
    WidgetRef ref,
    LockWith? way,
  ) async {
    final auth = ref.read(deviceAuthProvider);
    final pin = ref.read(pinProvider);
    void say(String message) {
      if (context.mounted) showMessage(context, message);
    }

    try {
      final now = !ref.read(preferencesProvider).get(Settings.appLock)
          ? null
          : ref.read(preferencesProvider).get(Settings.lockWith);
      if (way == now && way != LockWith.pin) return;
      final canAsk = await auth.isAvailable;
      if (way == LockWith.device && !canAsk) {
        return say('Set up a screen lock on this device first');
      }
      // Taking it off asks too, or it would protect nothing.
      if (!context.mounted) return;
      final proven = now == LockWith.pin && await pin.isSet
          ? context.mounted && await askForPin(context, pin)
          : now == null || !canAsk || await auth.ask('Change the app lock');
      if (!proven) return say('Nothing was changed');
      if (way == LockWith.device && !await auth.ask('Lock Hoshi')) {
        return say('Nothing was changed');
      }
      if (way == LockWith.pin) {
        if (!context.mounted) return;
        final chosen = await askNewPin(context);
        if (chosen == null) return say('Nothing was changed');
        await pin.set(chosen);
      }
      final preferences = ref.read(preferencesProvider.notifier);
      if (way != null) await preferences.set(Settings.lockWith, way);
      await preferences.set(Settings.appLock, way != null);
      if (way != LockWith.pin) await pin.remove();
      if (way == LockWith.pin) say('Hoshi opens with this PIN from now on');
    } on Exception catch (error) {
      debugPrint('The app lock was not changed: $error');
      say('This device did not let Hoshi store that safely');
    }
  }
}
