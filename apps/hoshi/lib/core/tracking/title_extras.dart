import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:source_api/source_api.dart' show MediaType;
import 'package:tracker_api/tracker_api.dart';

import '../providers.dart';
import '../sources/episode_facts.dart';
import 'catalogue_providers.dart';

/// Everything that belongs to the story of a title, in the order it came out.
final seriesProvider = FutureProvider.autoDispose.family<List<SeriesPart>, int>(
  (ref, id) async {
    final parts = await ref.watch(catalogueProvider).series(id);
    ref.keepFor(const Duration(minutes: 30));
    return parts;
  },
);

/// Whether there is more to a title than itself. Saves asking for a series of
/// one.
bool isPartOfSeries(CatalogDetails details) => details.related.any(
  (related) =>
      related.media.type == details.media.type &&
      const {
        'Prequel',
        'Sequel',
        'Parent',
        'Side story',
      }.contains(related.relation),
);

/// The pages of MyAnimeList, or of the stand-in at `MAL_URL`.
final malPagesProvider = Provider<MyAnimeListPages>(
  (ref) => MyAnimeListPages(ref.watch(httpClientProvider), site: malSite),
);

typedef MalTitle = ({MediaType type, int malId});

/// The songs of a title and its newest news. A part of the page is only there
/// when this has something for it, so nobody hears of it when it fails: it is
/// asked for again when the page is opened the next time.
final malTitleProvider = FutureProvider.autoDispose.family<TitlePage, MalTitle>(
  (ref, title) async {
    final page = await ref
        .watch(malPagesProvider)
        .title(title.type, title.malId);
    ref.keepFor(const Duration(hours: 1));
    return page;
  },
);

/// All news about a title.
final titleNewsProvider = FutureProvider.autoDispose
    .family<List<TitleNews>, MalTitle>((ref, title) async {
      final news = await ref
          .watch(malPagesProvider)
          .news(title.type, title.malId);
      ref.keepFor(const Duration(minutes: 30));
      return news;
    });
