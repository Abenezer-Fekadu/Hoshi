import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../../app/theme.dart';
import '../../core/preferences/preferences.dart';
import '../../core/widgets/floating.dart';
import '../../core/widgets/page_header.dart';
import 'search_memory.dart';

/// What the search page shows before anything is searched for.
class SearchStart extends ConsumerWidget {
  const SearchStart(this.type, {super.key, required this.onOpen});

  final MediaType type;
  final ValueChanged<SearchRequest> onOpen;

  /// Searches that are tedious to put together by hand.
  static Map<String, SearchFilters> _ideas(MediaType type, DateTime now) {
    const good = SearchOrder.score;
    if (type == MediaType.manga) {
      return const {
        'Finished and well liked': SearchFilters(
          statuses: {AiringStatus.finished},
          minScore: 80,
          order: SearchOrder.popular,
        ),
        'Read in an evening': SearchFilters(maxUnits: 20, order: good),
        'Korean webtoons': SearchFilters(
          country: MediaCountry.korea,
          order: SearchOrder.popular,
        ),
        'One shots': SearchFilters(formats: {MediaFormat.oneShot}, order: good),
      };
    }
    final season = MediaSeason.values[(now.month - 1) ~/ 3];
    return {
      'This season': SearchFilters(
        season: season,
        fromYear: now.year,
        toYear: now.year,
        order: SearchOrder.popular,
      ),
      'Done in a weekend': const SearchFilters(
        formats: {MediaFormat.tv},
        statuses: {AiringStatus.finished},
        maxUnits: 13,
        minScore: 75,
        order: SearchOrder.popular,
      ),
      'Great films': const SearchFilters(
        formats: {MediaFormat.movie},
        order: good,
      ),
      'Original stories': const SearchFilters(
        origins: {MediaOrigin.original},
        minScore: 75,
        order: SearchOrder.popular,
      ),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kept = ref.searches(Settings.savedSearches);
    final recent = [
      for (final search in ref.searches(Settings.recentSearches))
        if (!kept.contains(search)) search,
    ];
    return ListView(
      padding: EdgeInsets.zero,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        if (kept.isNotEmpty) ...[
          const SectionTitle('Kept'),
          for (final search in kept)
            _SearchTile(
              search,
              icon: Icons.bookmark_rounded,
              onOpen: onOpen,
              onRemove: () => ref.keep(search, kept: false),
            ),
        ],
        if (recent.isNotEmpty) ...[
          SectionTitle(
            'Recent',
            trailing: TextButton(
              onPressed: () => ref.change(Settings.recentSearches, ''),
              child: const Text('Clear'),
            ),
          ),
          for (final search in recent.take(5))
            _SearchTile(
              search,
              icon: Icons.history_rounded,
              onOpen: onOpen,
              onRemove: () => ref.forget(Settings.recentSearches, search),
            ),
        ],
        const SectionTitle('Ideas'),
        _chips([
          for (final MapEntry(key: name, value: filters) in _ideas(
            type,
            DateTime.now(),
          ).entries)
            ActionChip(
              label: Text(name),
              onPressed: () => onOpen(SearchRequest(type, filters: filters)),
            ),
        ]),
        const SectionTitle('Genres'),
        _chips([
          for (final genre in knownGenres)
            ActionChip(
              label: Text(genre),
              onPressed: () => onOpen(
                SearchRequest(type, filters: SearchFilters(genres: {genre})),
              ),
            ),
        ]),
        const BottomClearance(),
      ],
    );
  }

  Widget _chips(List<Widget> chips) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: gutter),
    child: Wrap(spacing: 8, runSpacing: 8, children: chips),
  );
}

class _SearchTile extends StatelessWidget {
  const _SearchTile(
    this.search, {
    required this.icon,
    required this.onOpen,
    required this.onRemove,
  });

  final SearchRequest search;
  final IconData icon;
  final ValueChanged<SearchRequest> onOpen;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsetsDirectional.only(start: gutter, end: 12),
    leading: Icon(icon),
    title: Text(search.name, maxLines: 2, overflow: TextOverflow.ellipsis),
    subtitle: Text(search.type == MediaType.anime ? 'Anime' : 'Manga'),
    trailing: IconButton(
      tooltip: 'Remove',
      icon: const Icon(Icons.close_rounded, size: 20),
      onPressed: onRemove,
    ),
    onTap: () => onOpen(search),
  );
}
