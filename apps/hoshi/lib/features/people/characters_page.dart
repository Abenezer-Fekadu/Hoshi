import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tracker_api/tracker_api.dart';

import '../../app/theme.dart';
import '../../core/feed.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/load_more.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/page_header.dart';
import 'credit_tile.dart';

/// The characters of the title with this number.
final charactersProvider = AsyncNotifierProvider.autoDispose
    .family<CharacterFeed, Feed<Credit>, int>(CharacterFeed.new);

class CharacterFeed extends FeedNotifier<Credit> {
  CharacterFeed(this.id);

  final int id;

  @override
  Object identify(Credit entry) => entry.person.id;

  @override
  Future<FeedPage<Credit>> fetch(int page) async {
    final result = await ref.watch(catalogueProvider).characters(id, page);
    return (entries: result.credits, hasNextPage: result.hasNextPage);
  }
}

/// Every character of a title.
class CharactersPage extends ConsumerWidget {
  const CharactersPage({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = charactersProvider(id);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const PageHeader(title: 'Characters', back: true),
            Expanded(
              child: AsyncView(
                value: ref.watch(provider),
                onRetry: () => ref.invalidate(provider),
                data: (feed) => LayoutBuilder(
                  builder: (context, space) {
                    const gap = 14.0;
                    final width = space.maxWidth - 2 * gutter;
                    final columns = ((width + gap) / 122).floor().clamp(2, 10);
                    final tile = (width - gap * (columns - 1)) / columns;
                    return CustomScrollView(
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(
                            gutter,
                            6,
                            gutter,
                            0,
                          ),
                          sliver: SliverGrid.builder(
                            itemCount: feed.entries.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  crossAxisSpacing: gap,
                                  mainAxisSpacing: gap,
                                  mainAxisExtent: CreditTile.heightFor(
                                    context,
                                    tile,
                                  ),
                                ),
                            itemBuilder: (_, index) =>
                                CreditTile(feed.entries[index], from: 'cast'),
                          ),
                        ),
                        if (feed.nextPage != null)
                          SliverToBoxAdapter(
                            child: LoadMore(
                              key: ValueKey(feed.nextPage),
                              error: feed.moreError,
                              onLoad: () =>
                                  ref.read(provider.notifier).loadMore(),
                            ),
                          ),
                        const SliverToBoxAdapter(child: BottomClearance()),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
