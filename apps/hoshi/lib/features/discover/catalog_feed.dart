import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../core/feed.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/load_more.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/title_tile.dart';
import '../media/media_tile.dart';

/// One shelf in full, or the results for [query].
typedef CatalogFeedKey = ({MediaType type, Shelf? shelf, String query});

final catalogFeedProvider = AsyncNotifierProvider.autoDispose
    .family<CatalogFeed, Feed<CatalogMedia>, CatalogFeedKey>(CatalogFeed.new);

class CatalogFeed extends FeedNotifier<CatalogMedia> {
  CatalogFeed(this.key);

  final CatalogFeedKey key;

  @override
  Object identify(CatalogMedia entry) => entry.ids.anilist;

  @override
  Future<FeedPage<CatalogMedia>> fetch(int page) async {
    final catalogue = ref.watch(catalogueProvider);
    final result = key.shelf == null
        ? await catalogue.search(key.query, key.type, page)
        : await catalogue.shelf(key.shelf!, key.type, page);
    return (entries: result.media, hasNextPage: result.hasNextPage);
  }
}

class CatalogGrid extends ConsumerWidget {
  const CatalogGrid(this.feedKey, {super.key});

  final CatalogFeedKey feedKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = catalogFeedProvider(feedKey);
    return AsyncView(
      value: ref.watch(provider),
      loading: const TitleGridSkeleton(),
      onRetry: () => ref.invalidate(provider),
      data: (feed) => feed.entries.isEmpty
          ? const MessageView(
              icon: Icons.search_off_rounded,
              title: 'Nothing found',
              message: 'Check the spelling or try fewer words.',
            )
          : CustomScrollView(
              slivers: [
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
