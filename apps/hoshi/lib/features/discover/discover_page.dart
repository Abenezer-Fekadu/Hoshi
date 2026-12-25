import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../app/links.dart';
import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/preferences/preferences.dart';
import '../../core/tracking/catalogue_providers.dart';
import '../../core/widgets/card_carousel.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/message_view.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/page_header.dart';
import '../../core/widgets/remote_image.dart';
import '../../core/widgets/title_tile.dart';
import '../media/media_tile.dart';
import 'catalog_feed.dart';

/// Search and shelves from the catalogue.
class DiscoverPage extends ConsumerStatefulWidget {
  const DiscoverPage({super.key});

  @override
  ConsumerState<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends ConsumerState<DiscoverPage> {
  /// Long enough not to search for half a word. AniList allows few requests.
  static const _pause = Duration(milliseconds: 600);

  final _search = TextEditingController();
  Timer? _typing;
  var _query = '';

  /// The card in front, which colours the page.
  CatalogMedia? _focused;

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _submit(String text) {
    _typing?.cancel();
    final link = pastedLink(text);
    if (link != null) {
      _search.clear();
      context.push(link);
    }
    setState(() => _query = link == null ? text.trim() : '');
  }

  @override
  Widget build(BuildContext context) {
    final type = ref.setting(Settings.mediaType);
    final shelves = ref.watch(shelvesProvider(type));
    final trending = shelves.value?[Shelf.trending];
    final focused = _focused?.type == type ? _focused : trending?.firstOrNull;
    return Stack(
      children: [
        PageWash(cover: _query.isEmpty ? focused?.cover : null),
        SafeArea(
          bottom: false,
          child: Column(
            children: [
              const PageHeader(title: 'Discover', trailing: MediaTypeSwitch()),
              Padding(
                padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 12),
                child: _searchField(type),
              ),
              Expanded(
                child: FadeSwitcher(
                  child: _query.isNotEmpty
                      ? CatalogGrid((
                          type: type,
                          shelf: null,
                          query: _query,
                        ), key: ValueKey((type, _query)))
                      : AsyncView(
                          key: ValueKey(type),
                          value: shelves,
                          loading: const _ShelvesSkeleton(),
                          onRetry: () => ref.invalidate(shelvesProvider(type)),
                          data: (shelves) => _shelves(type, shelves),
                        ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _searchField(MediaType type) => ValueListenableBuilder(
    valueListenable: _search,
    builder: (context, value, _) => TextField(
      controller: _search,
      textInputAction: TextInputAction.search,
      onSubmitted: _submit,
      onChanged: (text) {
        _typing?.cancel();
        _typing = Timer(_pause, () => _submit(text));
      },
      decoration: InputDecoration(
        hintText: 'Search all ${type.name}',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: value.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close_rounded),
                onPressed: () {
                  _search.clear();
                  _submit('');
                },
              ),
      ),
    ),
  );

  Widget _shelves(MediaType type, Map<Shelf, List<CatalogMedia>> shelves) {
    final trending = shelves[Shelf.trending]!.take(8).toList();
    return RefreshIndicator(
      onRefresh: () => ref.refresh(shelvesProvider(type).future),
      child: CustomScrollView(
        slivers: [
          if (trending.isNotEmpty) ...[
            SliverToBoxAdapter(child: _heading(type, Shelf.trending)),
            SliverToBoxAdapter(
              child: Entrance(
                child: CardCarousel(
                  count: trending.length,
                  onFocused: (index) =>
                      setState(() => _focused = trending[index]),
                  itemBuilder: (index, drift) =>
                      _TrendingCard(trending[index], drift),
                ),
              ),
            ),
          ],
          for (final MapEntry(key: shelf, value: media) in shelves.entries)
            if (shelf != Shelf.trending && media.isNotEmpty) ...[
              SliverToBoxAdapter(child: _heading(type, shelf)),
              SliverToBoxAdapter(
                child: TitleShelf(
                  count: media.length,
                  itemBuilder: (index) =>
                      MediaTile(media[index], from: shelf.name),
                ),
              ),
            ],
          const SliverToBoxAdapter(child: BottomClearance()),
        ],
      ),
    );
  }

  Widget _heading(MediaType type, Shelf shelf) => SectionTitle(
    shelf.label(type),
    trailing: TextButton(
      onPressed: () => context.push(Routes.shelf(type, shelf)),
      child: const Text('Show all'),
    ),
  );
}

class _TrendingCard extends ConsumerWidget {
  const _TrendingCard(this.media, this.drift);

  final CatalogMedia media;
  final double drift;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flight = flightOf(ref, media, 'trending');
    final genres = media.genres.take(2).join(', ');
    return FeatureCard(
      title: flight.title,
      subtitle: [?media.format, ?media.year].join(', '),
      cover: media.cover,
      banner: media.banner,
      heroTag: flight.tag,
      drift: drift,
      label: flight.title,
      onTap: () => context.push(
        Routes.media(media.type, media.ids.anilist),
        extra: flight,
      ),
      footer: Row(
        children: [
          if (media.score != null) ...[
            const Icon(Icons.favorite_rounded, size: 18, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              '${media.score}%',
              style: const TextStyle(
                color: FeatureCard.text,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              genres,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: FeatureCard.mutedText),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShelvesSkeleton extends StatelessWidget {
  const _ShelvesSkeleton();

  @override
  Widget build(BuildContext context) => ListView(
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(gutter, 60, gutter, 0),
    children: const [
      Skeleton(height: 208, radius: 30),
      SizedBox(height: 60),
      Skeleton(height: 198),
    ],
  );
}
