import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tracker_api/tracker_api.dart';

import '../../core/feed.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/tracking/my_list.dart';
import 'search_memory.dart';

typedef SearchKey = ({SearchRequest search, bool hideMine});

final searchFeedProvider = AsyncNotifierProvider.autoDispose
    .family<SearchFeed, Feed<CatalogMedia>, SearchKey>(SearchFeed.new);

class SearchFeed extends FeedNotifier<CatalogMedia> {
  SearchFeed(this.key);

  final SearchKey key;

  /// As it was when the search began: a title that is added from the results
  /// should not make the next pages shift.
  List<int>? _mine;

  @override
  Object identify(CatalogMedia entry) => entry.ids.anilist;

  @override
  Future<Feed<CatalogMedia>> build() {
    _mine = null;
    return super.build();
  }

  @override
  Future<FeedPage<CatalogMedia>> fetch(int page) async {
    final catalogue = ref.watch(catalogueProvider);
    final (:search, :hideMine) = key;
    if (hideMine && _mine == null) {
      final list = await ref.read(myListProvider(search.type).future);
      _mine = [
        for (final item in list ?? const <ListItem>[]) item.media.ids.anilist,
      ];
    }
    final result = await catalogue.search(
      search.words,
      search.type,
      page,
      filters: search.filters,
      without: _mine ?? const [],
    );
    return (entries: result.media, hasNextPage: result.hasNextPage);
  }
}
