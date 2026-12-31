import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/extension_service.dart';
import '../../core/sources/source_providers.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../web/web_page.dart' show openWebPage;
import 'extension_actions.dart';
import 'extension_providers.dart';
import 'extension_settings_list.dart';
import 'extension_standing.dart';
import 'extension_updates.dart';
import 'extension_widgets.dart';
import 'language_sheet.dart';

/// One installed extension: what it is, its settings, and how to remove it.
class ExtensionPage extends ConsumerWidget {
  const ExtensionPage({super.key, required this.id});

  final String id;

  static void _leave(BuildContext context) =>
      context.canPop() ? context.pop() : context.go(Routes.extensions);

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(leading: BackButton(onPressed: () => _leave(context))),
    body: AsyncView(
      value: ref.watch(installedExtensionProvider(id)),
      data: (extension) => extension == null
          ? const MessageView(
              icon: Icons.extension_off_outlined,
              title: 'This extension is not installed',
            )
          : _content(context, ref, extension),
    ),
  );

  Widget _content(
    BuildContext context,
    WidgetRef ref,
    InstalledExtension extension,
  ) {
    final theme = Theme.of(context);
    final manifest = extension.manifest;
    final service = ref.read(extensionServiceProvider);
    final standing = ref.watch(standingProvider(extension.id));
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        gutter,
        0,
        gutter,
        BottomClearance.of(context),
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 20,
            children: [
              Row(
                children: [
                  ExtensionBadge(manifest, size: 64),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          manifest.name,
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            VersionMark(
                              manifest.version,
                              next: ref
                                  .watch(availableUpdatesProvider)[id]
                                  ?.manifest
                                  .version,
                            ),
                            if (manifest.rating case final rating?
                                when rating != ContentRating.everyone)
                              RatingMark(rating),
                            if (standing != null) StandingMark(standing),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (ref.watch(availableUpdatesProvider)[id] case final update?)
                Card(
                  color: theme.colorScheme.primaryContainer,
                  child: ListTile(
                    textColor: theme.colorScheme.onPrimaryContainer,
                    title: Text('Version ${update.manifest.version} is here'),
                    subtitle: ref.watch(allNewUpdatesProvider).containsKey(id)
                        ? null
                        : Text('You kept version ${manifest.version}'),
                    trailing: FilledButton(
                      onPressed: () =>
                          showExtensionUpdate(context, extension, update),
                      child: const Text('See what changed'),
                    ),
                  ),
                ),
              // An update has a card of its own.
              if (standing != null && standing.kind != StandingKind.needsUpdate)
                StandingCard(standing),
              if (manifest.description != null)
                Text(manifest.description!, style: theme.textTheme.bodyLarge),
              if (extension.enabled)
                FilledButton.icon(
                  onPressed: () {
                    final type = ref
                        .read(preferencesProvider)
                        .get(Settings.mediaType);
                    if (!manifest.types.contains(type)) {
                      ref.change(Settings.mediaType, manifest.types.first);
                    }
                    context.push(Routes.findIn(id));
                  },
                  icon: const Icon(Icons.travel_explore_rounded, size: 20),
                  label: Text(
                    'Find ${manifest.types.map((t) => t.name).join(' or ')} here',
                  ),
                ),
              if (manifest.site case final site?)
                OutlinedButton.icon(
                  onPressed: () => openWebPage(context, site),
                  icon: const Icon(Icons.public_rounded, size: 20),
                  label: Text('Open ${site.host}'),
                ),
              if (hasSettings(manifest))
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                        child: Text(
                          'Settings',
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      ExtensionSettingsList(id),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: ExtensionFacts(
                    manifest,
                    rating: ratingSaid(ref, id),
                    onRate: () => _rate(context, ref),
                    repository:
                        (ref.watch(repositoriesProvider).value ?? const [])
                            .where((r) => r.url == extension.row.repositoryUrl)
                            .firstOrNull
                            ?.name,
                  ),
                ),
              ),
              HostList(HostPolicy.forManifest(manifest, extension.settings)),
              Card(
                clipBehavior: Clip.antiAlias,
                child: ExtensionSwitches(extension),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                onPressed: () => _uninstall(context, service, manifest),
                child: const Text('Uninstall'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// For an extension that does not say who its titles are for.
  Future<void> _rate(BuildContext context, WidgetRef ref) async {
    final chosen = await pickFromList(
      context,
      title: 'Who are its titles for?',
      icon: Icons.family_restroom_rounded,
      hint: '',
      names: {
        '': 'I do not know',
        for (final rating in ContentRating.values)
          rating.name: rating.description,
      },
      current: ref.read(preferencesProvider).get(Settings.contentOf(id)),
    );
    if (chosen != null) await ref.change(Settings.contentOf(id), chosen);
  }

  Future<void> _uninstall(
    BuildContext context,
    ExtensionService service,
    SourceManifest manifest,
  ) async {
    final confirmed = await confirm(
      context,
      title: 'Uninstall ${manifest.name}?',
      message:
          'Its settings are removed. Titles in your library stay, and work '
          'again if you reinstall it.',
      action: 'Uninstall',
      icon: Icons.extension_off_rounded,
      danger: true,
    );
    if (!confirmed) return;
    if (context.mounted) _leave(context);
    await service.uninstall(id);
  }
}
