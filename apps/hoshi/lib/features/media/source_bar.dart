import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/preferences/preferences.dart';
import '../../core/sources/extension_service.dart';
import '../../core/sources/source_providers.dart';
import '../../core/tracking/links.dart';
import '../../core/tracking/source_match.dart';
import '../../core/widgets/floating_sheet.dart';
import '../../core/widgets/message_view.dart';
import '../extensions/extension_settings_list.dart';
import '../extensions/extension_widgets.dart';
import 'pick_title_sheet.dart';

/// Says where the episodes or chapters come from, and lets the person change
/// the extension or correct a wrong match.
class SourceBar extends ConsumerWidget {
  const SourceBar(
    this.media, {
    super.key,
    required this.sourceId,
    required this.match,
    required this.onSourceChosen,
    this.looking = false,
    this.insteadOf,
  });

  final CatalogMedia media;
  final String? sourceId;
  final AsyncValue<TitleKey?> match;
  final ValueChanged<String> onSourceChosen;

  /// Whether the other extensions are being asked.
  final bool looking;

  /// The extension that did not have the title.
  final String? insteadOf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sources = ref.watch(sourcesForProvider(media.type));
    final installed = sources.value;
    if (installed == null) return const SizedBox();
    final source = installed.where((s) => s.id == sourceId).firstOrNull;
    if (source == null) {
      return MessageView(
        icon: Icons.extension_rounded,
        title: 'No ${media.type.name} extension yet',
        message:
            'AniList knows about titles. An extension brings the '
            '${media.type == MediaType.anime ? 'episodes' : 'chapters'}.',
        action: FilledButton(
          onPressed: () => context.go(Routes.extensions),
          child: const Text('Get extensions'),
        ),
      );
    }

    final languages = source.manifest.languages.length;
    final titleKey = match.value;
    final found = titleKey == null
        ? null
        : ref.watch(detailsProvider(titleKey)).value?.entry.title;
    final error = match.isLoading || looking ? null : match.error;
    final missing = !match.isLoading && titleKey == null && !looking;
    final without = installed.where((s) => s.id == insteadOf).firstOrNull;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(gutter, 20, gutter, 0),
          child: Card(
            child: ListTile(
              contentPadding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
              leading: ExtensionBadge(source.manifest),
              title: Text(source.manifest.name),
              titleTextStyle: Theme.of(context).textTheme.titleMedium,
              subtitle: Text(
                looking
                    ? 'Not here. Asking the other extensions'
                    : match.isLoading
                    ? 'Looking for this title'
                    : missing
                    ? 'Not found here'
                    : ref.watch(
                        preferencesProvider.select(
                          (p) => p.isPrivate(source.id),
                        ),
                      )
                    ? '${found ?? 'Opening'}, incognito'
                    : found ?? 'Opening',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!missing && !looking)
                    TextButton(
                      onPressed: () => _pick(context, ref, source),
                      child: const Text('Wrong title?'),
                    ),
                  if (installed.length > 1 || languages > 1)
                    PopupMenuButton<VoidCallback>(
                      tooltip: 'Extension and language',
                      onSelected: (action) => action(),
                      itemBuilder: (_) => [
                        if (installed.length > 1)
                          PopupMenuItem(
                            value: () => _chooseSource(context, ref, installed),
                            child: const Text('Use another extension'),
                          ),
                        if (languages > 1)
                          PopupMenuItem(
                            value: () =>
                                chooseExtensionLanguage(context, ref, source),
                            child: Text(
                              'Language: ${languageName(source.language!)}',
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
        if (without != null && titleKey != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(gutter + 16, 8, gutter + 16, 0),
            child: Text(
              '${without.manifest.name} does not have it, so it comes from '
              'here.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        if (error != null)
          MessageView.error(
            error,
            onRetry: () => ref
              ..invalidate(sourceProvider(source.id))
              ..invalidate(
                sourceTitleProvider((
                  media: (type: media.type, id: media.ids.anilist),
                  sourceId: source.id,
                )),
              ),
          )
        else if (missing)
          MessageView(
            icon: Icons.travel_explore_rounded,
            title: 'Not found at ${source.manifest.name}',
            message:
                'It may have another name there. You can look for it yourself.',
            action: FilledButton(
              onPressed: () => _pick(context, ref, source),
              child: const Text('Search'),
            ),
          ),
      ],
    );
  }

  Future<void> _pick(
    BuildContext context,
    WidgetRef ref,
    InstalledExtension extension,
  ) async {
    final entry = await pickTitle<MediaEntry>(
      context,
      title: 'Find it at ${extension.manifest.name}',
      query: media.titles.all.firstOrNull ?? '',
      search: (query) async {
        final source = await ref.read(sourceProvider(extension.id).future);
        final page = await source.search(query, media.type, 1);
        return [
          for (final entry in page.entries)
            (value: entry, title: entry.title, note: '', cover: entry.cover),
        ];
      },
    );
    if (entry == null) return;
    await ref.read(linkRepositoryProvider).set((
      sourceId: extension.id,
      entryId: entry.id,
      type: entry.type,
    ), media.ids);
  }

  Future<void> _chooseSource(
    BuildContext context,
    WidgetRef ref,
    List<InstalledExtension> installed,
  ) async {
    final chosen = await showFloatingSheet<String>(
      context,
      title: 'Extension for this title',
      subtitle: 'Where the episodes or chapters come from',
      icon: Icons.extension_rounded,
      builder: (context) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          for (final extension in installed)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              leading: ExtensionBadge(extension.manifest, size: 38),
              title: Text(extension.manifest.name),
              trailing: extension.id == sourceId
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: () => Navigator.pop(context, extension.id),
            ),
        ],
      ),
    );
    if (chosen == null || chosen == sourceId) return;
    onSourceChosen(chosen);
    // Makes a source used before the first choice again.
    final key = (type: media.type, id: media.ids.anilist);
    final links = ref.read(linksOfProvider(key)).value ?? const [];
    for (final link in links) {
      if (link.sourceId == chosen) {
        await ref.read(linkRepositoryProvider).set(link.key, media.ids);
      }
    }
  }
}
