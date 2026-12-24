import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;

import '../../../app/router.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/sources/source_providers.dart';
import '../../../core/tracking/source_match.dart';
import '../../extensions/extension_providers.dart';
import '../../extensions/repositories_dialog.dart';
import '../settings_widgets.dart';

class ExtensionSettingsPage extends ConsumerWidget {
  const ExtensionSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final installed = ref.watch(installedExtensionsProvider).value ?? const [];
    final repositories = ref.watch(repositoriesProvider).value ?? const [];
    final updates = ref.watch(availableUpdatesProvider).length;
    return SettingsScaffold(
      title: 'Extensions',
      children: [
        const SettingsSection(
          'Look here first',
          [_SourceChoice(MediaType.anime), _SourceChoice(MediaType.manga)],
          note:
              'For titles you have not opened before. On the page of a title '
              'you can choose another one.',
        ),
        SettingsSection('Manage', [
          LinkRow(
            'Installed',
            subtitle: updates > 0
                ? '$updates with an update'
                : '${installed.length} on this device',
            onTap: () => context.go(Routes.extensions),
          ),
          LinkRow(
            'Repositories',
            subtitle: repositories.isEmpty
                ? 'Where extensions come from'
                : repositories.map((r) => r.name).join(', '),
            onTap: () => showRepositoriesDialog(context),
          ),
          const ToggleRow(
            Settings.updateExtensions,
            'Update extensions automatically',
            subtitle:
                'One that wants to contact more sites than before '
                'waits for you',
          ),
        ]),
      ],
    );
  }
}

class _SourceChoice extends ConsumerWidget {
  const _SourceChoice(this.type);

  final MediaType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sources = ref.watch(sourcesForProvider(type)).value ?? const [];
    final preferred = ref.setting(Settings.source(type));
    final chosen =
        sources.where((s) => s.id == preferred).firstOrNull ??
        sources.firstOrNull;
    return ListTile(
      title: Text(type == MediaType.anime ? 'Anime' : 'Manga'),
      subtitle: Text(chosen?.manifest.name ?? 'None installed'),
      trailing: sources.isEmpty
          ? TextButton(
              onPressed: () => context.go(Routes.extensions),
              child: const Text('Get one'),
            )
          : sources.length == 1
          ? null
          : PopupMenuButton<String>(
              tooltip: 'Choose an extension',
              icon: const Icon(Icons.expand_more_rounded),
              onSelected: (id) => ref.change(Settings.source(type), id),
              itemBuilder: (_) => [
                for (final source in sources)
                  CheckedPopupMenuItem(
                    value: source.id,
                    checked: source.id == chosen?.id,
                    child: Text(source.manifest.name),
                  ),
              ],
            ),
    );
  }
}
