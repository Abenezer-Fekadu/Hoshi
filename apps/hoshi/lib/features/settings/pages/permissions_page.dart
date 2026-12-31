import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/local/folders.dart';
import '../../../core/local/local_library.dart';
import '../../../core/permissions/permissions.dart';
import '../../../core/privacy/privacy.dart';
import '../../../core/releases/notifications.dart';
import '../../../core/widgets/message_view.dart';
import '../settings_topic.dart';
import '../settings_widgets.dart';

final _screenLockProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(deviceAuthProvider).isAvailable,
);

/// What the system lets Hoshi do, what each of that is for, and where to
/// change it.
class PermissionsPage extends ConsumerStatefulWidget {
  const PermissionsPage({super.key});

  @override
  ConsumerState<PermissionsPage> createState() => _PermissionsPageState();
}

class _PermissionsPageState extends ConsumerState<PermissionsPage> {
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    // The person may come back from the settings of the system.
    _life = AppLifecycleListener(
      onResume: () => ref
        ..invalidate(permissionsProvider)
        ..invalidate(_screenLockProvider),
    );
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  Future<void> _open(Future<void> Function(PermissionDesk desk) page) async {
    try {
      await page(ref.read(permissionDeskProvider));
    } on Object catch (error) {
      debugPrint('The settings did not open: $error');
      if (mounted) {
        showMessage(
          context,
          'Those settings did not open. Look for Hoshi in the settings of '
          'this device.',
        );
      }
    }
  }

  Future<void> _change(Permission permission, bool isOn) async {
    // The system can ask about this one right here, until it was refused.
    if (permission == Permission.notifications &&
        !isOn &&
        await ref.read(notificationsProvider).ask()) {
      ref.invalidate(permissionsProvider);
      return;
    }
    await _open((desk) => desk.open(permission));
  }

  @override
  Widget build(BuildContext context) {
    final found = ref.watch(permissionsProvider).value ?? const {};
    final folders =
        ref.watch(localLibraryProvider).value?.folders ?? const <String>[];
    final names = [
      for (final folder in folders) ref.watch(foldersProvider).nameOf(folder),
    ];
    final lock = ref.watch(_screenLockProvider).value ?? false;
    return SettingsScaffold(
      title: 'Permissions',
      children: [
        if (found.isNotEmpty)
          SettingsSection(
            'You decide',
            [
              for (final MapEntry(key: permission, value: isOn)
                  in found.entries)
                _PermissionRow(
                  permission,
                  isOn: isOn,
                  onTap: () => _change(permission, isOn),
                ),
            ],
            note:
                'Hoshi works without any of these. Tap one to change it in '
                'the settings of this device.',
          ),
        SettingsSection('Only when you use it', [
          _Row(
            icon: Icons.folder_rounded,
            title: 'Your folders',
            text: folders.isEmpty
                ? 'Hoshi sees no files until you choose a folder'
                : 'Reads ${names.join(' and ')}, and '
                      'nothing beside it',
            state: folders.isEmpty ? 'None' : 'Chosen',
            isOn: folders.isNotEmpty,
            onTap: () => context.push(Routes.files),
          ),
          if (lock || canHideContent)
            _Row(
              icon: Icons.fingerprint_rounded,
              title: 'Fingerprint, face or screen lock',
              text:
                  'For the app lock. The device only says yes or no, Hoshi '
                  'never sees your fingerprint',
              state: lock ? 'Ready' : 'Not set up',
              isOn: lock,
              onTap: () =>
                  context.push(Routes.openSettings(SettingsTopic.privacy)),
            ),
        ]),
        const SettingsSection('Always there', [
          _Row(
            icon: Icons.language_rounded,
            title: 'Internet',
            text: 'Covers, episodes, chapters and your lists',
          ),
          _Row(
            icon: Icons.cast_rounded,
            title: 'Your Wi-Fi',
            text: 'Finds a TV when you tap the TV button, and not before',
          ),
        ]),
        const SettingsSection('Never asked for', [
          _Row(
            icon: Icons.block_rounded,
            title: 'Location, camera, microphone, contacts',
            text: 'Nor your photos',
          ),
        ], note: 'Hoshi has no ads and sends nothing about you to its maker.'),
        if (found.isNotEmpty)
          SettingsSection(null, [
            LinkRow(
              'Everything about Hoshi',
              subtitle: 'In the settings of this device',
              icon: Icons.open_in_new_rounded,
              onTap: () => _open((desk) => desk.openAll()),
            ),
          ]),
      ],
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow(
    this.permission, {
    required this.isOn,
    required this.onTap,
  });

  final Permission permission;
  final bool isOn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, title, text) = switch (permission) {
      Permission.notifications => (
        Icons.notifications_rounded,
        'Notifications',
        'New episodes and chapters, and how far downloads are',
      ),
      Permission.background => (
        Icons.battery_saver_rounded,
        'Working in the background',
        isOn
            ? 'Hoshi can look for new episodes on time'
            : 'To save power, the device may look for new episodes late. '
                  'Choose Hoshi in the list to change that',
      ),
      Permission.install => (
        Icons.system_update_rounded,
        'Installing updates',
        'To open a new version of Hoshi once it is downloaded',
      ),
      Permission.links => (
        Icons.link_rounded,
        'Opening links',
        'Pages of AniList and MyAnimeList open here',
      ),
      Permission.files => (
        Icons.create_new_folder_rounded,
        'Downloads in any folder',
        'Only for a folder that Android protects. Android calls it access to '
            'all files. Hoshi uses it for the folder you choose, and nothing '
            'else',
      ),
    };
    return _Row(
      icon: icon,
      title: title,
      text: text,
      state: isOn ? 'Allowed' : 'Off',
      isOn: isOn,
      onTap: onTap,
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.text,
    this.state,
    this.isOn = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String text;
  final String? state;
  final bool isOn;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      leading: Icon(icon, color: colors.primary),
      title: Text(title),
      subtitle: Text(text),
      trailing: state == null
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                if (isOn)
                  Icon(Icons.check_rounded, size: 18, color: colors.primary),
                Text(
                  state!,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: isOn ? colors.primary : colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
      onTap: onTap,
    );
  }
}
