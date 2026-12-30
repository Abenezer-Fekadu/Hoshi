/// The contract between the app and services that know about anime and manga
/// ([Catalogue]) and keep a person's list of them ([Tracker]).
///
/// AniList does both, MyAnimeList only the second. Another service is added by
/// implementing one or both of these; no screen needs to know which one it is
/// talking to.
library;

export 'src/anilist/anilist.dart';
export 'src/catalogue.dart';
export 'src/community.dart';
export 'src/exceptions.dart';
export 'src/favourites.dart';
export 'src/list_file.dart';
export 'src/media.dart';
export 'src/myanimelist/myanimelist.dart';
export 'src/myanimelist/news.dart' show MyAnimeListNews;
export 'src/myanimelist/pages.dart';
export 'src/notices.dart';
export 'src/progress_rules.dart';
export 'src/search.dart';
export 'src/tracker.dart';
