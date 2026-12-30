import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/database/database.dart';
import '../../core/library_repository.dart';
import '../../core/local/list_match.dart';
import '../../core/local/local_library.dart';
import '../../core/local/local_source.dart';
import '../../core/sources/episode_facts.dart';
import '../../core/sources/source_providers.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/links.dart';
import '../../core/tracking/my_list.dart';
import '../../core/tracking/tracked.dart';
import '../../core/widgets/cover_flight.dart';
import '../../core/widgets/expandable_text.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/title_scaffold.dart';
import '../media/pick_title_sheet.dart';
import '../notes/title_shelf.dart';
import '../web/web_page.dart';
import 'next_unit.dart';
import 'unit_list.dart';

/// A title as one source has it. This also works for titles that no catalogue
/// knows; others can be linked to their page in the catalogue from here.
class DetailsPage extends ConsumerWidget {
  const DetailsPage({super.key, required this.titleKey, this.flight});

  final TitleKey titleKey;
  final CoverFlight? flight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(detailsProvider(titleKey));
    final details = value.value;
    final link = ref.watch(linkProvider(titleKey)).value;
    final local = titleKey.sourceId == localSourceId;
    if (local) ref.watch(localMatcherProvider);
    final entry = link == null
        ? null
        : ref.watch(listEntryProvider((type: link.type, id: link.anilistId)));
    final tracked = trackedBy(entry);
    // Only a page with nothing at all to show is replaced by the error.
    final error = details == null && !value.isLoading ? value.error : null;
    final webUrl = details?.webUrl;

    return TitleScaffold(
      title: details?.entry.title ?? flight?.title ?? '',
      cover: details?.entry.cover ?? flight?.cover,
      flight: flight,
      replacement: error == null
          ? null
          : MessageView.error(
              error,
              onRetry: () => ref
                ..invalidate(sourceProvider(titleKey.sourceId))
                ..invalidate(detailsProvider(titleKey)),
            ),
      actions: [
        if (details != null)
          FloatingIconButton(
            icon: link == null ? Icons.add_link_rounded : Icons.stars_rounded,
            label: link == null ? 'Link to AniList' : 'Open its main page',
            onTap: () => link == null
                ? _link(context, ref, details)
                : context.push(Routes.media(link.type, link.anilistId)),
          ),
        if (webUrl != null)
          FloatingIconButton(
            icon: Icons.language_rounded,
            label: 'Open its web page',
            onTap: () =>
                openWebPage(context, webUrl, title: details!.entry.title),
          ),
        FloatingIconButton(
          icon: Icons.refresh_rounded,
          label: 'Refresh',
          onTap: () => local
              ? ref.read(localLibraryProvider.notifier).scan().ignore()
              : ref.invalidate(detailsProvider(titleKey)),
        ),
      ],
      slivers: [
        SliverToBoxAdapter(
          child: TitleHeader(
            title: details?.entry.title ?? flight?.title ?? '',
            isLoading: details == null,
            facts: [
              details?.author,
              switch (details?.status) {
                PublishStatus.ongoing => 'Ongoing',
                PublishStatus.completed => 'Completed',
                PublishStatus.hiatus => 'On hiatus',
                PublishStatus.unknown || null => null,
              },
            ],
            genres: details?.genres ?? const [],
            children: [
              if (details?.description != null) ...[
                const SizedBox(height: 18),
                ExpandableText(details!.description!),
              ],
              if (details != null) TitleShelf(titleKey, details.entry),
            ],
          ),
        ),
        if (local && details != null)
          SliverToBoxAdapter(
            child: _OnList(
              type: titleKey.type,
              link: link,
              entry: entry,
              onChoose: () => _link(context, ref, details),
              onRemove: () => ref
                  .read(localMatchesProvider)
                  .remove(titleKey.entryId)
                  .ignore(),
            ),
          ),
        if (details == null)
          const UnitListSkeleton()
        else
          UnitList(
            titleKey,
            details,
            tracked: tracked,
            next: link == null || link.type == MediaType.manga
                ? null
                : ref
                      .watch(catalogDetailsProvider(link.anilistId))
                      .value
                      ?.media
                      .next,
          ),
      ],
      bar: details == null ? null : _bar(context, ref, details, tracked),
    );
  }

  Widget _bar(
    BuildContext context,
    WidgetRef ref,
    MediaDetails details,
    Tracked tracked,
  ) {
    final next = nextUnit(
      titleKey.type,
      ref.pickUnits(titleKey, details.units),
      ref.watch(progressProvider(titleKey)).value ?? const {},
      tracked: tracked,
    );
    final saved =
        ref.watch(savedTitleProvider(titleKey)).value?.savedAt != null;
    return TitleBar(
      icon: unitIcon(titleKey.type),
      label: next?.label ?? 'Nothing to open yet',
      onPressed: next == null
          ? null
          : () => context.push(Routes.unit(titleKey, next.unit.id)),
      secondary: TitleBarButton(
        icon: saved ? Icons.bookmark_rounded : Icons.bookmark_add_outlined,
        label: saved ? 'Remove from this device' : 'Save on this device',
        selected: saved,
        onTap: () => ref
            .read(libraryRepositoryProvider)
            .setSaved(titleKey, details.entry, !saved),
      ),
    );
  }

  Future<void> _link(
    BuildContext context,
    WidgetRef ref,
    MediaDetails details,
  ) async {
    final nameOf = ref.read(titleOfProvider);
    final media = await pickTitle<CatalogMedia>(
      context,
      title: 'Which title is this?',
      query: details.entry.title,
      search: (query) async {
        final page = await ref
            .read(catalogueProvider)
            .search(query, titleKey.type, 1);
        return [
          for (final media in page.media)
            (
              value: media,
              title: nameOf(media),
              note: [?media.format, ?media.year].join(', '),
              cover: media.cover,
            ),
        ];
      },
    );
    if (media == null) return;
    await ref.read(linkRepositoryProvider).set(titleKey, media.ids);
    if (titleKey.sourceId == localSourceId) {
      ref.read(localLibraryProvider.notifier).lookForCovers().ignore();
    }
    if (context.mounted) {
      showMessage(context, 'Linked to ${nameOf(media)}');
    }
  }
}

IconData unitIcon(MediaType type) => type == MediaType.manga
    ? Icons.menu_book_rounded
    : Icons.play_arrow_rounded;

/// Which title of the person's list some files are, because that decides which
/// chapters count as read.
class _OnList extends ConsumerWidget {
  const _OnList({
    required this.link,
    required this.entry,
    required this.onChoose,
    required this.onRemove,
    required this.type,
  });

  final TitleLink? link;
  final ListEntry? entry;
  final VoidCallback onChoose;
  final VoidCallback onRemove;

  final MediaType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final link = this.link, entry = this.entry;
    final anime = type == MediaType.anime;
    final colors = Theme.of(context).colorScheme;
    final name = link == null
        ? null
        : ref.watch(
            myListProvider(link.type).select((list) {
              final media = list.value
                  ?.where((item) => item.media.ids.anilist == link.anilistId)
                  .firstOrNull
                  ?.media;
              return media == null ? null : ref.read(titleOfProvider)(media);
            }),
          );
    final String title;
    final String subtitle;
    if (link == null) {
      title = 'Match with your list';
      subtitle = anime
          ? 'Then episodes you have watched there are grey here'
          : 'Then chapters you have read there are grey here';
    } else if (entry == null) {
      title = 'Linked, but not on your list';
      subtitle =
          '${anime ? 'Watching' : 'Reading'} here adds nothing until it is';
    } else {
      title = 'On your list as ${name ?? 'this title'}';
      subtitle = [
        if (entry.progress > 0)
          anime
              ? 'Watched up to episode ${entry.progress}'
              : 'Read up to chapter ${entry.progress}',
        if (entry.volumes > 0)
          '${entry.progress > 0 ? 'v' : 'Read up to v'}olume ${entry.volumes}',
        if (entry.progress == 0 && entry.volumes == 0)
          'Nothing ${anime ? 'watched' : 'read'} yet',
      ].join(', ');
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 22, gutter, 0),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.only(left: 20, right: 8),
          leading: Icon(
            link == null ? Icons.add_link_rounded : Icons.stars_rounded,
            color: colors.primary,
          ),
          title: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(subtitle),
          onTap: link == null
              ? onChoose
              : () => context.push(Routes.media(link.type, link.anilistId)),
          trailing: link == null
              ? null
              : PopupMenuButton<VoidCallback>(
                  tooltip: 'Change the match',
                  onSelected: (action) => action(),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: onChoose,
                      child: const Text('Choose another title'),
                    ),
                    PopupMenuItem(
                      value: onRemove,
                      child: const Text('It is none of them'),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
