import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart';

import '../../core/feed.dart';
import '../../core/sources/source_providers.dart';

/// What a list of titles is a list of. A [query] or [filters] make it a search,
/// and [listing] is then ignored.
typedef FeedKey = ({
  String sourceId,
  MediaType type,
  SourceListing listing,
  String query,
  FilterChoices filters,
});

final feedProvider = AsyncNotifierProvider.autoDispose
    .family<SourceFeed, Feed<MediaEntry>, FeedKey>(SourceFeed.new);

class SourceFeed extends FeedNotifier<MediaEntry> {
  SourceFeed(this.key);

  final FeedKey key;

  @override
  Object identify(MediaEntry entry) => entry.id;

  @override
  Future<FeedPage<MediaEntry>> fetch(int page) async {
    final source = await ref.watch(sourceProvider(key.sourceId).future);
    final result = key.query.isEmpty && key.filters.isEmpty
        ? await source.browse(key.listing, key.type, page)
        : await source.search(key.query, key.type, page, filters: key.filters);
    return (entries: result.entries, hasNextPage: result.hasNextPage);
  }
}
