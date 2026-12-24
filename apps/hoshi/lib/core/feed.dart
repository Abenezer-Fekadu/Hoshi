import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A list that grows page by page.
class Feed<T> {
  const Feed({
    required this.entries,
    required this.nextPage,
    this.isLoadingMore = false,
    this.moreError,
  });

  final List<T> entries;

  /// Null when everything has been loaded.
  final int? nextPage;
  final bool isLoadingMore;

  /// Why the last [FeedNotifier.loadMore] failed. The entries stay visible.
  final Object? moreError;
}

typedef FeedPage<T> = ({List<T> entries, bool hasNextPage});

abstract class FeedNotifier<T> extends AsyncNotifier<Feed<T>> {
  Future<FeedPage<T>> fetch(int page);

  /// Lists shift while we page through them, which repeats titles.
  Object identify(T entry);

  @override
  Future<Feed<T>> build() async {
    final first = await fetch(1);
    return Feed(entries: first.entries, nextPage: first.hasNextPage ? 2 : null);
  }

  Future<void> loadMore() async {
    final feed = state.value;
    final page = feed?.nextPage;
    if (feed == null || page == null || feed.isLoadingMore) return;
    state = AsyncData(
      Feed(entries: feed.entries, nextPage: page, isLoadingMore: true),
    );
    Feed<T> next;
    try {
      final result = await fetch(page);
      final known = feed.entries.map(identify).toSet();
      final fresh = result.entries
          .where((entry) => known.add(identify(entry)))
          .toList();
      next = Feed(
        entries: [...feed.entries, ...fresh],
        // A page with nothing new means the site is repeating itself.
        nextPage: result.hasNextPage && fresh.isNotEmpty ? page + 1 : null,
      );
    } on Exception catch (error) {
      next = Feed(entries: feed.entries, nextPage: page, moreError: error);
    }
    if (ref.mounted) state = AsyncData(next);
  }
}
