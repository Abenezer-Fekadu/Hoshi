import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../app/theme.dart';
import '../../core/feed.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/load_more.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/title_tile.dart';
import '../media/media_row.dart';
import '../media/media_tile.dart';

/// One shelf in full.
typedef ShelfKey = ({MediaType type, Shelf shelf});

final shelfFeedProvider = AsyncNotifierProvider.autoDispose
    .family<ShelfFeed, Feed<CatalogMedia>, ShelfKey>(ShelfFeed.new);

class ShelfFeed extends FeedNotifier<CatalogMedia> {
  ShelfFeed(this.key);

  final ShelfKey key;

  @override
  Object identify(CatalogMedia entry) => entry.ids.anilist;

  @override
  Future<FeedPage<CatalogMedia>> fetch(int page) async {
    final catalogue = ref.watch(catalogueProvider);
    final result = await catalogue.shelf(key.shelf, key.type, page);
    return (entries: result.media, hasNextPage: result.hasNextPage);
  }
}

typedef CatalogFeedProvider =
    AsyncNotifierProvider<FeedNotifier<CatalogMedia>, Feed<CatalogMedia>>;

/// The titles of a feed, which loads more at the end.
class CatalogFeedView extends ConsumerWidget {
  const CatalogFeedView(
    this.provider, {
    super.key,
    this.asRows = false,
    this.nothing = const MessageView(
      icon: Icons.search_off_rounded,
      title: 'Nothing found',
    ),
  });

  final CatalogFeedProvider provider;

  /// With more about each title than on a poster.
  final bool asRows;

  /// In place of titles when there are none.
  final Widget nothing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncView(
      value: ref.watch(provider),
      loading: const TitleGridSkeleton(),
      onRetry: () => ref.invalidate(provider),
      data: (feed) => feed.entries.isEmpty
          ? nothing
          : CustomScrollView(
              slivers: [
                if (asRows)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: gutter),
                    sliver: SliverList.builder(
                      itemCount: feed.entries.length,
                      itemBuilder: (_, index) =>
                          MediaRow(feed.entries[index], from: 'grid'),
                    ),
                  )
                else
                  TitleGrid(
                    count: feed.entries.length,
                    itemBuilder: (index) =>
                        MediaTile(feed.entries[index], from: 'grid'),
                  ),
                if (feed.nextPage != null)
                  SliverToBoxAdapter(
                    child: LoadMore(
                      // Rebuilt for each page, so it asks again if it is still
                      // on screen after the last page arrived.
                      key: ValueKey(feed.nextPage),
                      error: feed.moreError,
                      onLoad: () => ref.read(provider.notifier).loadMore(),
                    ),
                  ),
                const SliverToBoxAdapter(child: BottomClearance()),
              ],
            ),
    );
  }
}
