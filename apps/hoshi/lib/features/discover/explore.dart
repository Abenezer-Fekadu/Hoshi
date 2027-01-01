import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/sources/source_providers.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/title_tile.dart';
import '../browse/browse_page.dart' show sourceTile;
import '../media/media_tile.dart';
import 'trending_carousel.dart';

const _most = 20;

/// The episodes that came out last, the newest first and each title once.
final newEpisodesProvider = FutureProvider.autoDispose<List<Airing>>((
  ref,
) async {
  final now = DateTime.now();
  final airings = await ref
      .watch(catalogueProvider)
      .airing(now.subtract(const Duration(hours: 36)), now);
  ref.keepFor(const Duration(minutes: 15));
  final seen = <int>{};
  return [
    for (final airing in airings.reversed)
      if (seen.add(airing.media.ids.anilist)) airing,
  ].take(_most).toList();
});

typedef SourceShelfKey = ({
  String sourceId,
  MediaType type,
  SourceListing listing,
});

/// The start of what an extension has under [SourceShelfKey.listing].
final sourceShelfProvider = FutureProvider.autoDispose
    .family<List<MediaEntry>, SourceShelfKey>((ref, key) async {
      final source = await ref.watch(sourceProvider(key.sourceId).future);
      final page = await source.browse(key.listing, key.type, 1);
      ref.keepFor(const Duration(minutes: 30));
      return page.entries.take(_most).toList();
    });

/// Asks for all of [exploreSlivers] again.
Future<void> refreshExplore(WidgetRef ref, MediaType type) {
  ref
    ..invalidate(newEpisodesProvider)
    ..invalidate(sourceShelfProvider);
  return ref.refresh(shelvesProvider(type).future);
}

/// What there is to find, from the catalogue and from the extension that the
/// person has first. A row is only asked for when it comes near. With [front]
/// nothing is above it, so it begins with large cards.
List<Widget> exploreSlivers(
  WidgetRef ref,
  MediaType type, {
  required bool front,
}) {
  final shelves = ref.watch(shelvesProvider(type));
  final found = shelves.value;
  final trending = found?[Shelf.trending] ?? const <CatalogMedia>[];
  Widget shelf(Shelf shelf) =>
      ShelfRow(type, shelf, found?[shelf] ?? const <CatalogMedia>[]);
  final rows = [
    if (type == MediaType.anime) const _NewEpisodes(),
    _SourceRow(type, SourceListing.latest),
    for (final one in Shelf.of(type))
      if (one != Shelf.trending) shelf(one),
    _SourceRow(type, SourceListing.popular),
  ];
  return [
    if (found == null)
      SliverToBoxAdapter(
        child: shelves.isLoading
            ? const Padding(
                padding: EdgeInsets.fromLTRB(gutter, 24, gutter, 0),
                child: Skeleton(height: 208, radius: 30),
              )
            : front
            ? MessageView.error(
                shelves.error!,
                onRetry: () => ref.invalidate(shelvesProvider(type)),
              )
            : null,
      )
    else if (trending.isNotEmpty)
      SliverToBoxAdapter(
        child: front
            ? Entrance(child: TrendingCarousel(type, trending))
            : shelf(Shelf.trending),
      ),
    SliverList.builder(
      itemCount: rows.length,
      itemBuilder: (_, index) => rows[index],
    ),
  ];
}

/// One shelf of the catalogue, or nothing while it is empty.
class ShelfRow extends StatelessWidget {
  const ShelfRow(this.type, this.shelf, this.media, {super.key});

  final MediaType type;
  final Shelf shelf;
  final List<CatalogMedia> media;

  @override
  Widget build(BuildContext context) => _Row(
    title: shelf.label(type),
    onAll: () => context.push(Routes.shelf(type, shelf)),
    count: media.length,
    tile: (index) => MediaTile(media[index], from: shelf.name),
  );
}

class _NewEpisodes extends ConsumerWidget {
  const _NewEpisodes();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final airings = ref.watch(newEpisodesProvider).value ?? const <Airing>[];
    return _Row(
      title: 'New episodes',
      all: 'Calendar',
      onAll: () => context.push(Routes.calendar),
      count: airings.length,
      tile: (index) => MediaTile(
        airings[index].media,
        from: 'new-episodes',
        caption: 'Ep ${airings[index].episode}',
      ),
    );
  }
}

class _SourceRow extends ConsumerWidget {
  const _SourceRow(this.type, this.listing);

  final MediaType type;
  final SourceListing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final extension = ref
        .watch(shownExtensionsProvider(type))
        .value
        ?.firstOrNull;
    if (extension == null) return const SizedBox.shrink();
    final id = extension.id;
    final latest = listing == SourceListing.latest;
    final entries =
        ref
            .watch(
              sourceShelfProvider((sourceId: id, type: type, listing: listing)),
            )
            .value ??
        const <MediaEntry>[];
    return _Row(
      title: '${latest ? 'Latest' : 'Popular'} at ${extension.manifest.name}',
      onAll: () => context.push(Routes.findIn(id, latest: latest)),
      count: entries.length,
      tile: (index) => sourceTile(
        context,
        id,
        entries[index],
        from: 'source-${listing.name}',
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.onAll,
    required this.count,
    required this.tile,
    this.all = 'Show all',
  });

  final String title;
  final String all;
  final VoidCallback onAll;
  final int count;
  final Widget Function(int index) tile;

  @override
  Widget build(BuildContext context) => count == 0
      ? const SizedBox.shrink()
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(
              title,
              trailing: TextButton(onPressed: onAll, child: Text(all)),
            ),
            TitleShelf(count: count, itemBuilder: tile),
          ],
        );
}
