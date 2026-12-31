import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../core/format.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/extension_service.dart';
import '../../core/sources/picture_sites.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import 'extension_settings_list.dart';
import 'playing_settings.dart';

/// What can be done with an installed extension, without leaving the list.
Future<void> showExtensionActions(
  BuildContext context,
  InstalledExtension extension,
) {
  // The row may go while the sheet is open, when it is pinned for one.
  final page = Navigator.of(context, rootNavigator: true).context;
  return showFloatingSheet<void>(
    context,
    title: extension.manifest.name,
    subtitle: 'Version ${extension.manifest.version}',
    icon: Icons.extension_rounded,
    builder: (_) => _Actions(extension.id, page),
  );
}

class _Actions extends ConsumerWidget {
  const _Actions(this.id, this.page);

  final String id;

  /// Below the sheet, which closes before anything else opens.
  final BuildContext page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final extension = ref.watch(installedExtensionProvider(id)).value;
    if (extension == null) return const SizedBox(height: 40);
    void leaveFor(VoidCallback next) {
      Navigator.pop(context);
      next();
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        children: [
          if (hasSettings(extension.manifest))
            ListTile(
              leading: const Icon(Icons.tune_rounded),
              title: const Text('Settings'),
              subtitle: Text(
                [
                  if (extension.manifest.languages.length > 1) 'Language',
                  for (final setting in extension.manifest.settings)
                    setting.title,
                  if (hasPlaying(extension.manifest)) 'Playing',
                ].join(', '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () =>
                  leaveFor(() => showExtensionSettings(page, extension)),
            ),
          ExtensionSwitches(extension),
          ListTile(
            leading: const Icon(Icons.info_outline_rounded),
            title: const Text('Everything about it'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => leaveFor(() => Routes.openExtension(page, id)),
          ),
        ],
      ),
    );
  }
}

/// Pins an extension, switches it on and off, and clears what it keeps.
class ExtensionSwitches extends ConsumerWidget {
  const ExtensionSwitches(this.extension, {super.key});

  final InstalledExtension extension;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = extension.id;
    Widget member(
      TextSetting setting,
      IconData icon,
      String title,
      String note,
    ) {
      final ids = idsIn(ref.setting(setting));
      return SwitchListTile(
        secondary: Icon(icon),
        title: Text(title),
        subtitle: Text(note),
        value: ids.contains(id),
        onChanged: (on) => _put(ref, setting, id, on),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.power_settings_new_rounded),
          title: const Text('Use this extension'),
          subtitle: const Text(
            'Look for titles here. What you already opened keeps working',
          ),
          value: extension.enabled,
          onChanged: (on) =>
              ref.read(extensionServiceProvider).setEnabled(id, on),
        ),
        member(
          Settings.pinnedExtensions,
          Icons.push_pin_rounded,
          'Pin to the top',
          'Listed and asked before the others',
        ),
        SwitchListTile(
          secondary: const Icon(Icons.playlist_add_check_rounded),
          title: const Text('Use on title pages'),
          subtitle: const Text(
            'Offered and asked for episodes and chapters. Off, you can still '
            'look in it directly',
          ),
          value: !idsIn(ref.setting(Settings.directExtensions)).contains(id),
          onChanged: (on) => _put(ref, Settings.directExtensions, id, !on),
        ),
        member(
          Settings.hiddenExtensions,
          Icons.hide_source_rounded,
          'Hide it',
          'Out of the list, title pages and searches. The filter “Hidden” '
              'finds it again',
        ),
        member(
          Settings.privateExtensions,
          Icons.visibility_off_rounded,
          'Always incognito',
          'What you open here stays out of your history, your statistics and '
              'your lists',
        ),
        _ClearCache(extension),
        _ForgetCookies(id),
      ],
    );
  }
}

/// Puts [id] into the list that [setting] keeps, or takes it out.
void _put(WidgetRef ref, TextSetting setting, String id, bool inside) =>
    ref.change(
      setting,
      [
        for (final other in idsIn(ref.read(preferencesProvider).get(setting)))
          if (other != id) other,
        if (inside) id,
      ].join(','),
    );

class _ClearCache extends ConsumerStatefulWidget {
  const _ClearCache(this.extension);

  final InstalledExtension extension;

  @override
  ConsumerState<_ClearCache> createState() => _ClearCacheState();
}

class _ClearCacheState extends ConsumerState<_ClearCache> {
  var _busy = false;
  var _isDone = false;

  Future<void> _clear() async {
    setState(() => _busy = true);
    try {
      final id = widget.extension.id;
      await ref.read(extensionCacheProvider).clear(id);
      if (!mounted) return;
      // Starts it anew, with nothing that it remembered.
      ref
        ..invalidate(sourceProvider(id))
        ..invalidate(extensionCacheUseProvider(id));
      _isDone = true;
    } on Exception catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final use = ref.watch(extensionCacheUseProvider(widget.extension.id)).value;
    return ListTile(
      leading: const Icon(Icons.cleaning_services_rounded),
      title: const Text('Clear its cache and cookies'),
      subtitle: Text(
        _busy
            ? 'Clearing…'
            : _isDone
            ? 'Cleared. It begins afresh'
            : use == null || use.count == 0
            ? 'No pictures are kept'
            : '${formatBytes(use.bytes)} in '
                  '${use.count} ${use.count == 1 ? 'picture' : 'pictures'}. '
                  'Downloads stay',
      ),
      onTap: _busy ? null : _clear,
    );
  }
}

/// Cookies live as long as the extension runs, so this starts it again.
class _ForgetCookies extends ConsumerStatefulWidget {
  const _ForgetCookies(this.id);

  final String id;

  @override
  ConsumerState<_ForgetCookies> createState() => _ForgetCookiesState();
}

class _ForgetCookiesState extends ConsumerState<_ForgetCookies> {
  var _isDone = false;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.cookie_outlined),
    title: const Text('Forget only its cookies'),
    subtitle: Text(
      _isDone
          ? 'Forgotten'
          : 'Helps when a site stops answering. Pictures stay',
    ),
    onTap: () {
      ref.invalidate(sourceProvider(widget.id));
      setState(() => _isDone = true);
    },
  );
}
