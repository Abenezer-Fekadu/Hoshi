import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart'
    show MediaType, knownLanguages, languageName;

import '../../../app/router.dart';
import '../../../core/preferences/preferences.dart';
import '../../../core/sources/source_providers.dart';
import '../../../core/tracking/source_match.dart';
import '../../about/help.dart';
import '../../extensions/arrange_extensions.dart';
import '../../extensions/extension_providers.dart';
import '../../extensions/language_sheet.dart';
import '../../extensions/repositories_sheet.dart';
import '../settings_widgets.dart';

class ExtensionSettingsPage extends ConsumerWidget {
  const ExtensionSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final installed = ref.watch(installedExtensionsProvider).value ?? const [];
    final repositories = ref.watch(repositoriesProvider).value ?? const [];
    final updates = ref.watch(newUpdatesProvider).length;
    final language = ref.setting(Settings.contentLanguage);
    return SettingsScaffold(
      title: 'Extensions',
      help: HelpTopic.extensions,
      children: [
        const SettingsSection(
          'Look here first',
          [
            _SourceChoice(MediaType.anime),
            _SourceChoice(MediaType.manga),
            ToggleRow(
              Settings.tryOtherSources,
              'Then ask the others',
              subtitle: 'When a title is not there, or has nothing to open',
            ),
          ],
          note:
              'For titles you have not opened before. On the page of a title '
              'you can choose another one.',
        ),
        SettingsSection(
          'Language',
          [
            LinkRow(
              'Begin with',
              subtitle: language.isEmpty
                  ? 'The language of this device'
                  : languageName(language),
              onTap: () async {
                final chosen = await pickLanguage(
                  context,
                  title: 'Begin with',
                  languages: ['', ...knownLanguages],
                  names: {'': 'The language of this device'},
                  current: language,
                );
                if (chosen != null) {
                  await ref.change(Settings.contentLanguage, chosen);
                }
              },
            ),
          ],
          note:
              'For extensions you install from now on, where they offer it. '
              'Each has its own choice on its page.',
        ),
        SettingsSection('Manage', [
          LinkRow(
            'Installed',
            subtitle: updates > 0
                ? '$updates with an update'
                : '${installed.length} on this device',
            onTap: () => context.go(Routes.extensions),
          ),
          for (final type in MediaType.values)
            if (ref.watch(orderedExtensionsProvider(type)).value case final all?
                when all.length > 1)
              LinkRow(
                'Order for ${type.name}',
                subtitle: all.map((e) => e.manifest.name).join(', '),
                onTap: () => arrangeExtensions(context, type),
              ),
          LinkRow(
            'Repositories',
            subtitle: repositories.isEmpty
                ? 'Where extensions come from'
                : repositories.map((r) => r.name).join(', '),
            onTap: () => showRepositories(context),
          ),
          const ToggleRow(
            Settings.updateExtensions,
            'Update extensions automatically',
            subtitle:
                'Off, Hoshi tells you and you decide. An update that wants to '
                'contact more sites always waits for you',
          ),
          const ToggleRow(
            Settings.showAdult,
            'Show extensions for adults',
            subtitle:
                'Those that say they are 18+. Those with some of it are always '
                'listed, and say so',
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
    final sources = ref.watch(titleSourcesProvider(type)).value ?? const [];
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
