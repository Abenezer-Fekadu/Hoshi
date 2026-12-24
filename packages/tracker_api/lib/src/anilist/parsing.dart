import 'package:html/parser.dart' show parseFragment;
import 'package:source_api/json.dart';
import 'package:source_api/source_api.dart' show MediaType, RemoteFile;

import '../catalogue.dart';
import '../media.dart';
import '../tracker.dart';

CatalogPage parsePage(Object? value) {
  final page = asJson(value, 'page');
  final info = page['pageInfo'];
  return CatalogPage(
    [for (final media in page.list('media')) parseMedia(media)],
    hasNextPage:
        info != null && asJson(info, 'pageInfo')['hasNextPage'] == true,
  );
}

CatalogMedia parseMedia(Object? value) {
  final json = asJson(value, 'media');
  final type = MediaType.parse('${json['type']}'.toLowerCase());
  final title = _object(json, 'title');
  final next = json['nextAiringEpisode'];
  return CatalogMedia(
    ids: MediaIds(anilist: _number(json, 'id'), mal: _int(json, 'idMal')),
    type: type,
    titles: MediaTitles(
      english: title.stringOrNull('english'),
      romaji: title.stringOrNull('romaji'),
      native: title.stringOrNull('native'),
      synonyms: json.strings('synonyms'),
    ),
    cover: _file(_object(json, 'coverImage'), 'extraLarge'),
    banner: _file(json, 'bannerImage'),
    format: _words(json.stringOrNull('format')),
    status: switch (json['status']) {
      'RELEASING' => AiringStatus.releasing,
      'FINISHED' => AiringStatus.finished,
      'NOT_YET_RELEASED' => AiringStatus.upcoming,
      'HIATUS' => AiringStatus.hiatus,
      'CANCELLED' => AiringStatus.cancelled,
      _ => null,
    },
    unitCount: _unitCount(json),
    volumeCount: _int(json, 'volumes'),
    minutesPerUnit: _int(json, 'duration'),
    score: _int(json, 'averageScore'),
    year: _int(_object(json, 'startDate'), 'year'),
    genres: json.strings('genres'),
    next: next == null ? null : _next(asJson(next, 'nextAiringEpisode')),
  );
}

CatalogDetails parseDetails(Object? value) {
  final json = asJson(value, 'media');
  bool suitable(Object? media) =>
      media != null && asJson(media, 'media')['isAdult'] != true;
  final edges = [
    for (final edge in _object(json, 'relations').list('edges'))
      asJson(edge, 'relation'),
  ];
  final recommendations = [
    for (final node in _object(json, 'recommendations').list('nodes'))
      // Null when the title was deleted since.
      asJson(node, 'recommendation')['mediaRecommendation'],
  ];
  final studios = _object(json, 'studios').list('nodes');
  return CatalogDetails(
    media: parseMedia(json),
    description: _plain(json.stringOrNull('description')),
    studio: studios.isEmpty
        ? null
        : asJson(studios.first, 'studio').stringOrNull('name'),
    minutesPerEpisode: _int(json, 'duration'),
    webUrl: json.httpUriOrNull('siteUrl'),
    links: [
      for (final link in json.list('externalLinks'))
        ?_link(asJson(link, 'link')),
    ],
    related: [
      for (final edge in edges)
        if (suitable(edge['node']))
          RelatedMedia(
            _words(edge.stringOrNull('relationType')) ?? 'Related',
            parseMedia(edge['node']),
          ),
    ],
    recommended: [
      for (final media in recommendations)
        if (suitable(media)) parseMedia(media),
    ],
  );
}

/// Null for one that is gone or makes no sense: people type these in.
({String name, Uri url})? _link(Json json) {
  final url = Uri.tryParse('${json['url']}');
  if (json['isDisabled'] == true ||
      url == null ||
      !(url.isScheme('https') || url.isScheme('http')) ||
      url.host.isEmpty) {
    return null;
  }
  final language = json.stringOrNull('language');
  final site = json.stringOrNull('site') ?? url.host;
  return (name: language == null ? site : '$site ($language)', url: url);
}

Account parseAccount(Object? value) {
  final json = asJson(value, 'account');
  return Account(
    id: _number(json, 'id'),
    name: json.string('name'),
    avatar: _file(_object(json, 'avatar'), 'large'),
  );
}

/// Adds what is new to [items]. Says whether there is another chunk.
bool parseListChunk(Object? value, Map<int, ListItem> items) {
  final json = asJson(value, 'list');
  for (final list in json.list('lists')) {
    for (final row in asJson(list, 'list').list('entries')) {
      final entry = parseEntry(row);
      items[entry.id] ??= ListItem(
        parseMedia(asJson(row, 'entry')['media']),
        entry,
      );
    }
  }
  return json['hasNextChunk'] == true;
}

TrackedState parseState(Object? value) {
  final json = asJson(value, 'media');
  final entry = json['mediaListEntry'];
  return (
    entry: entry == null ? null : parseEntry(entry),
    unitCount: _unitCount(json),
  );
}

ListEntry parseEntry(Object? value) {
  final json = asJson(value, 'entry');
  final updated = _int(json, 'updatedAt');
  return ListEntry(
    id: _number(json, 'id'),
    status:
        ListStatus.values.asNameMap()['${json['status']}'.toLowerCase()] ??
        ListStatus.current,
    progress: _int(json, 'progress') ?? 0,
    volumes: _int(json, 'progressVolumes') ?? 0,
    score: _int(json, 'score') ?? 0,
    repeats: _int(json, 'repeat') ?? 0,
    startedOn: _day(_object(json, 'startedAt')),
    finishedOn: _day(_object(json, 'completedAt')),
    notes: json.stringOrNull('notes') ?? '',
    isPrivate: json['private'] == true,
    updatedAt: updated == null || updated == 0 ? null : _date(updated),
  );
}

/// Anime has episodes and manga has chapters; the other one is null.
int? _unitCount(Json json) => _int(json, 'episodes') ?? _int(json, 'chapters');

NextEpisode _next(Json json) =>
    NextEpisode(_number(json, 'episode'), _date(_number(json, 'airingAt')));

/// Parts of a date can be missing. A year alone is still worth showing.
DateTime? _day(Json json) {
  final year = _int(json, 'year');
  return year == null
      ? null
      : DateTime(year, _int(json, 'month') ?? 1, _int(json, 'day') ?? 1);
}

DateTime _date(int seconds) =>
    DateTime.fromMillisecondsSinceEpoch(seconds * 1000);

int _number(Json json, String key) =>
    _int(json, key) ?? (throw FormatException('"$key" is missing'));

int? _int(Json json, String key) => json.numberOrNull(key)?.round();

/// Nested objects can be null anywhere in GraphQL.
Json _object(Json json, String key) =>
    json[key] == null ? const {} : asJson(json[key], key);

RemoteFile? _file(Json json, String key) {
  final url = json.httpUriOrNull(key);
  return url == null ? null : RemoteFile(url);
}

/// `SIDE_STORY` to "Side story", leaving short names such as "TV" alone.
String? _words(String? value) {
  if (value == null) return null;
  if (value.length <= 3) return value;
  if (value == 'TV_SHORT') return 'TV short';
  final text = value.replaceAll('_', ' ').toLowerCase();
  return text[0].toUpperCase() + text.substring(1);
}

/// Descriptions are HTML, with spoilers between `~!` and `!~`.
String? _plain(String? html) {
  if (html == null) return null;
  final text =
      parseFragment(
        html
            .replaceAll(RegExp('~!.*?!~', dotAll: true), '')
            .replaceAll(RegExp(r'\s*\n\s*'), ' ')
            .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n'),
      ).text ??
      '';
  final tidy = text
      .split('\n')
      .map((line) => line.trim())
      .join('\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
  return tidy.isEmpty ? null : tidy;
}
