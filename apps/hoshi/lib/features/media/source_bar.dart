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
import '../../core/widgets/motion.dart';
import '../extensions/extension_settings_list.dart';
import '../extensions/extension_standing.dart';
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
    final sources = ref.watch(titleSourcesProvider(media.type));
    final installed = sources.value;
    if (installed == null) return const SizedBox();
    final source = installed.where((s) => s.id == sourceId).firstOrNull;
    if (source == null) {
      return MessageView(
        icon: Icons.extension_rounded,
        title: 'No ${media.type.name} extension yet',
        message:
            (ref.watch(sourcesForProvider(media.type)).value ?? const [])
                .isNotEmpty
            ? 'The ones you have are left out of title pages. You can change '
                  'that on the page of each.'
            : 'AniList knows about titles. An extension brings the '
                  '${media.type == MediaType.anime ? 'episodes' : 'chapters'}.',
        action: FilledButton(
          onPressed: () => context.push(Routes.installed),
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
    final private = ref.watch(
      preferencesProvider.select((p) => p.isPrivate(source.id)),
    );
    final status = looking
        ? 'Not here. Asking the other extensions'
        : match.isLoading
        ? 'Looking for this title'
        : error != null
        ? 'It did not answer'
        : missing
        ? 'Not found here'
        : private
        ? '${found ?? 'Opening'}, incognito'
        : found ?? 'Opening';
    final change = installed.length > 1
        ? () => _chooseSource(context, ref, installed).ignore()
        : null;
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(gutter, 20, gutter, 0),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(14, 8, 8, 0),
                  leading: ExtensionBadge(source.manifest),
                  title: Text(source.manifest.name),
                  titleTextStyle: Theme.of(context).textTheme.titleMedium,
                  subtitle: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _Language(
                            source,
                            onTap: languages > 1
                                ? () => chooseExtensionLanguage(
                                    context,
                                    ref,
                                    source,
                                  )
                                : null,
                          ),
                          if (ref.watch(standingProvider(source.id))
                              case final standing?)
                            StandingMark(standing),
                        ],
                      ),
                    ),
                  ),
                  onTap: change,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (change != null)
                        IconButton(
                          tooltip: 'Use another extension',
                          icon: const Icon(Icons.unfold_more_rounded),
                          onPressed: change,
                        ),
                      if (hasSettings(source.manifest))
                        IconButton(
                          tooltip: 'Settings of ${source.manifest.name}',
                          icon: const Icon(Icons.tune_rounded),
                          onPressed: () =>
                              showExtensionSettings(context, source),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            status,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: error != null || missing
                                  ? colors.error
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                      if (!missing && !looking)
                        TextButton.icon(
                          onPressed: () => _pick(context, ref, source),
                          icon: const Icon(Icons.swap_horiz_rounded, size: 20),
                          label: const Text('Wrong title?'),
                        ),
                    ],
                  ),
                ),
              ],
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
              subtitle: switch (ref.read(standingProvider(extension.id))) {
                final standing? => Align(
                  alignment: Alignment.centerLeft,
                  child: StandingMark(standing),
                ),
                null => null,
              },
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

/// What an extension speaks, to change where it speaks several languages.
class _Language extends StatelessWidget {
  const _Language(this.extension, {required this.onTap});

  final InstalledExtension extension;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final name = languageName(
      extension.language ?? extension.manifest.language,
    );
    final mark = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: ShapeDecoration(
        shape: const StadiumBorder(),
        color: colors.secondaryContainer,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.onSecondaryContainer,
              ),
            ),
          ),
          if (onTap != null)
            Icon(
              Icons.expand_more_rounded,
              size: 16,
              color: colors.onSecondaryContainer,
            ),
        ],
      ),
    );
    final onTapped = onTap;
    return onTapped == null
        ? mark
        : Pressable(onTap: onTapped, label: 'Language: $name', child: mark);
  }
}
