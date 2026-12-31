import 'package:html/parser.dart' show parseFragment;
import 'package:source_api/json.dart';
import 'package:source_api/source_api.dart' show MediaType, RemoteFile;

import '../catalogue.dart';
import '../community.dart';
import '../favourites.dart';
import '../media.dart';
import '../notices.dart';
import '../search.dart';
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

/// What is only for adults is left out, unless the person follows it.
({List<Airing> airings, bool more}) parseAirings(
  Map<String, Object?> data, {
  required bool withAdult,
}) {
  final pages = [for (final page in data.values) asJson(page, 'page')];
  return (
    airings: [
      for (final page in pages)
        for (final value in page.list('airingSchedules'))
          if (asJson(value, 'airing') case final json
              when json['media'] != null &&
                  (withAdult || (json['media'] as Map)['isAdult'] != true))
            Airing(
              parseMedia(json['media']),
              _number(json, 'episode'),
              DateTime.fromMillisecondsSinceEpoch(
                _number(json, 'airingAt') * 1000,
              ),
            ),
    ],
    more:
        pages.isNotEmpty &&
        asJson(pages.last['pageInfo'], 'pageInfo')['hasNextPage'] == true,
  );
}

List<Notice> parseNotices(Map<String, Object?> data) => [
  for (final value in asJson(data['Page'], 'page').list('notifications'))
    // Empty for a kind that did not exist when this was written.
    if (value is Map && value['id'] != null)
      ?_notice(asJson(value, 'notification')),
];

Notice? _notice(Json json) {
  final id = 'anilist:${_number(json, 'id')}';
  final at = DateTime.fromMillisecondsSinceEpoch(
    _number(json, 'createdAt') * 1000,
  );
  // Such as " liked your activity." after somebody's name.
  final context = (json.stringOrNull('context') ?? '').trim();
  if (json['user'] case final user?) {
    final by = asJson(user, 'user');
    final thread = json['thread'] == null
        ? null
        : asJson(json['thread'], 'thread');
    final activity = _int(json, 'activityId');
    return Notice(
      id: id,
      kind: NoticeKind.people,
      at: at,
      title: '${by.stringOrNull('name') ?? 'Somebody'} $context',
      text: thread?.stringOrNull('title') ?? '',
      picture: _file(_object(by, 'avatar'), 'large'),
      link: activity != null
          ? Uri.parse('https://anilist.co/activity/$activity')
          : (thread ?? by).httpUriOrNull('siteUrl'),
    );
  }
  final media = json['media'] == null ? null : parseMedia(json['media']);
  final gone = [
    ?json.stringOrNull('deletedMediaTitle'),
    ...json.strings('deletedMediaTitles'),
  ].join(', ');
  final title = media?.titles.of(TitleLanguage.english) ?? gone;
  if (title.isEmpty) return null;
  final reason = json.stringOrNull('reason')?.trim() ?? '';
  final text = [if (gone.isNotEmpty && media != null) gone, context].join(' ');
  return Notice(
    id: id,
    kind: NoticeKind.title,
    at: at,
    title: title,
    text: [
      if (text.isNotEmpty) '${text[0].toUpperCase()}${text.substring(1)}',
      if (reason.isNotEmpty) reason,
    ].join(' '),
    picture: media?.cover,
    link: json['media'] == null
        ? null
        : asJson(json['media'], 'media').httpUriOrNull('siteUrl'),
    media: media,
  );
}

List<TagInfo> parseTags(Map<String, Object?> data) => [
  for (final tag in data.list('MediaTagCollection'))
    if (asJson(tag, 'tag') case final tag when tag['isAdult'] != true)
      if (tag.stringOrNull('name') case final name?)
        (
          name: name,
          // Some are two levels deep, as in "Theme-Romance".
          group: (tag.stringOrNull('category') ?? 'Other').split('-').first,
          description: tag.stringOrNull('description'),
        ),
];

final _episodeTitle = RegExp(r'^Episode (\d+)(?:\s*[-:–]\s*(.+))?$');

/// Where they can be watched officially, AniList has them as "Episode 3 - Name".
EpisodeStills parseEpisodes(Object? value) {
  final json = asJson(value, 'media');
  final found = <int, EpisodeStill>{};
  for (final item in _objects(json, 'streamingEpisodes')) {
    final title = _episodeTitle.firstMatch(
      item.stringOrNull('title')?.trim() ?? '',
    );
    if (title == null) continue;
    final number = int.parse(title[1]!);
    found[number] ??= EpisodeStill(
      number,
      title: title[2]?.trim(),
      image: _file(item, 'thumbnail'),
    );
  }
  var numbers = found.keys.toList()..sort();
  // Some later seasons are counted on from the ones before.
  final before = numbers.isEmpty ? 0 : numbers.first - 1;
  final wholeSeason =
      numbers.length == _int(json, 'episodes') &&
      numbers.isNotEmpty &&
      numbers.last - before == numbers.length;
  return (
    minutes: _int(json, 'duration'),
    episodes: [
      for (final number in numbers)
        wholeSeason && before > 0
            ? EpisodeStill(
                number - before,
                title: found[number]!.title,
                image: found[number]!.image,
              )
            : found[number]!,
    ],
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
    country: json.stringOrNull('countryOfOrigin'),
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
  final studios = [
    for (final edge in _edges(json, 'studios'))
      (
        name: _object(edge, 'node').stringOrNull('name'),
        isMain: edge['isMain'] == true,
      ),
  ];
  final stats = _object(json, 'stats');
  final season = _words(json.stringOrNull('season'), short: 0);
  final year = _int(json, 'seasonYear');
  return CatalogDetails(
    media: parseMedia(json),
    description: _plain(json.stringOrNull('description')),
    webUrl: json.httpUriOrNull('siteUrl'),
    trailer: _trailer(_object(json, 'trailer')),
    studios: [
      for (final studio in studios)
        if (studio.isMain) ?studio.name,
    ],
    producers: [
      for (final studio in studios)
        if (!studio.isMain) ?studio.name,
    ],
    source: _words(json.stringOrNull('source')),
    season: season == null || year == null ? null : '$season $year',
    startedOn: _partial(json, 'startDate'),
    endedOn: _partial(json, 'endDate'),
    hashtag: json.stringOrNull('hashtag'),
    popularity: _int(json, 'popularity'),
    favourites: _int(json, 'favourites'),
    tags: [
      for (final tag in _objects(json, 'tags'))
        (
          name: tag.string('name'),
          match: _int(tag, 'rank') ?? 0,
          description: tag.stringOrNull('description'),
          isSpoiler:
              tag['isGeneralSpoiler'] == true || tag['isMediaSpoiler'] == true,
        ),
    ],
    rankings: _rankings(_objects(json, 'rankings')),
    scores: _scores(_objects(stats, 'scoreDistribution')),
    audience: {
      for (final row in _objects(stats, 'statusDistribution'))
        ?_status(row['status']): _int(row, 'amount') ?? 0,
    },
    characters: _credits(_object(json, 'characters')),
    staff: [
      for (final edge in _edges(json, 'staff'))
        Credit(
          _person(PersonKind.staff, edge['node']),
          edge.stringOrNull('role') ?? '',
        ),
    ],
    reviews: [
      for (final review in _objects(_object(json, 'reviews'), 'nodes'))
        if (review.stringOrNull('summary') case final summary?)
          (
            author: _object(review, 'user').stringOrNull('name') ?? 'Somebody',
            summary: summary,
            score: _int(review, 'score'),
            url: review.httpUriOrNull('siteUrl'),
          ),
    ],
    links: [for (final link in _objects(json, 'externalLinks')) ?_link(link)],
    related: [
      for (final edge in _edges(json, 'relations'))
        if (_isSuitable(edge['node']))
          RelatedMedia(
            _words(edge.stringOrNull('relationType')) ?? 'Related',
            parseMedia(edge['node']),
          ),
    ],
    recommended: [
      for (final node in _objects(_object(json, 'recommendations'), 'nodes'))
        // Null when the title was deleted since.
        if (_isSuitable(node['mediaRecommendation']))
          parseMedia(node['mediaRecommendation']),
    ],
  );
}

CreditPage parseCharacters(Object? value) {
  final characters = _object(asJson(value, 'media'), 'characters');
  return CreditPage(
    _credits(characters),
    hasNextPage: _object(characters, 'pageInfo')['hasNextPage'] == true,
  );
}

PersonDetails parsePerson(PersonKind kind, Object? value) {
  final json = asJson(value, 'person');
  final name = _object(json, 'name');
  final voices = <int, Credit>{};
  final roles = <int, Credit>{};
  final titles = <int, RelatedMedia>{};

  void addTitle(Object? node, String? role) {
    if (!_isSuitable(node)) return;
    final media = parseMedia(node);
    final before = titles[media.ids.anilist]?.relation;
    // Somebody can do several things for one title.
    titles[media.ids.anilist] = RelatedMedia(
      {?before, ?role}.join(', '),
      media,
    );
  }

  for (final edge in _edges(json, 'media')) {
    addTitle(edge['node'], _words(edge.stringOrNull('characterRole')));
    for (final voice in _objects(edge, 'voiceActors')) {
      final person = _person(PersonKind.staff, voice);
      voices[person.id] ??= Credit(
        person,
        voice.stringOrNull('languageV2') ?? '',
      );
    }
  }
  for (final edge in _edges(json, 'characterMedia')) {
    if (!_isSuitable(edge['node'])) continue;
    final titles = parseMedia(edge['node']).titles;
    // One that was deleted since is null.
    for (final character in edge.list('characters').nonNulls) {
      final person = _person(PersonKind.character, character);
      roles[person.id] ??= Credit(person, titles.of(TitleLanguage.english));
    }
  }
  for (final edge in _edges(json, 'staffMedia')) {
    addTitle(edge['node'], edge.stringOrNull('staffRole'));
  }

  final years = [
    for (final year
        in json['yearsActive'] == null
            ? const <Object?>[]
            : json.list('yearsActive'))
      if (year is num) '${year.round()}',
  ];
  return PersonDetails(
    person: _person(kind, json),
    nativeName: name.stringOrNull('native'),
    otherNames: [
      for (final other in name.strings('alternative'))
        if (other.trim().isNotEmpty) other.trim(),
    ],
    description: _plain(_unmarked(json.stringOrNull('description'))),
    facts: {
      'Known as': json.strings('primaryOccupations').join(', '),
      'Birthday': '${_partial(json, 'dateOfBirth') ?? ''}',
      'Died': '${_partial(json, 'dateOfDeath') ?? ''}',
      'Age': switch (json['age']) {
        final num age => '${age.round()}',
        // Written "17-" for somebody who gets older in the story.
        final String age => age.replaceFirst(RegExp(r'-$'), '+'),
        _ => '',
      },
      'Gender': json.stringOrNull('gender') ?? '',
      'Blood type': json.stringOrNull('bloodType') ?? '',
      'From': json.stringOrNull('homeTown') ?? '',
      'Active': switch (years) {
        [] => '',
        [final since] => 'Since $since',
        [final since, final until, ...] => '$since to $until',
      },
    }..removeWhere((_, value) => value.isEmpty),
    favourites: _int(json, 'favourites'),
    webUrl: json.httpUriOrNull('siteUrl'),
    voices: voices.values.toList(),
    roles: roles.values.toList(),
    titles: titles.values.toList(),
  );
}

List<Credit> _credits(Json characters) => [
  for (final edge in _objects(characters, 'edges'))
    Credit(
      _person(PersonKind.character, edge['node']),
      _words(edge.stringOrNull('role')) ?? '',
      voice: _objects(
        edge,
        'voiceActors',
      ).map((voice) => _person(PersonKind.staff, voice)).firstOrNull,
    ),
];

Person _person(PersonKind kind, Object? value) {
  final json = asJson(value, 'person');
  final picture = _file(_object(json, 'image'), 'large');
  return Person(
    kind,
    _number(json, 'id'),
    _object(json, 'name').stringOrNull('full')?.trim() ?? 'Unknown',
    // AniList has a grey stand-in, and the app has its own.
    picture: picture == null || picture.url.path.endsWith('/default.jpg')
        ? null
        : picture,
  );
}

bool _isSuitable(Object? media) =>
    media != null && asJson(media, 'media')['isAdult'] != true;

Trailer? _trailer(Json json) {
  final id = json.stringOrNull('id');
  if (id == null) return null;
  final (name, url) = switch (json['site']) {
    'youtube' => ('YouTube', Uri.https('www.youtube.com', 'watch', {'v': id})),
    'dailymotion' => (
      'Dailymotion',
      Uri.https('www.dailymotion.com', 'video/$id'),
    ),
    _ => (null, null),
  };
  return name == null
      ? null
      : (site: name, url: url!, picture: _file(json, 'thumbnail'));
}

/// Those of all time first, and nothing twice.
List<String> _rankings(List<Json> rankings) {
  String describe(Json json) => [
    '#${_int(json, 'rank')} ${json.stringOrNull('context') ?? ''}',
    if (json['allTime'] != true) ...[
      ?_words(json.stringOrNull('season'), short: 0),
      ?_int(json, 'year'),
    ],
  ].join(' ').trim();
  return {
    for (final json in rankings)
      if (json['allTime'] == true) describe(json),
    for (final json in rankings)
      if (json['allTime'] != true) describe(json),
  }.toList();
}

/// AniList counts them from 10 to 100.
List<int> _scores(List<Json> rows) {
  final counts = List.filled(10, 0);
  for (final row in rows) {
    final step = ((_int(row, 'score') ?? 0) / 10).ceil();
    if (step >= 1 && step <= 10) counts[step - 1] += _int(row, 'amount') ?? 0;
  }
  return counts.every((count) => count == 0) ? const [] : counts;
}

/// Null for one that is gone or makes no sense: people type these in.
OfficialLink? _link(Json json) {
  final url = Uri.tryParse('${json['url']}');
  if (json['isDisabled'] == true ||
      url == null ||
      !(url.isScheme('https') || url.isScheme('http')) ||
      url.host.isEmpty) {
    return null;
  }
  final language = json.stringOrNull('language');
  final site = json.stringOrNull('site') ?? url.host;
  return (
    name: language == null ? site : '$site ($language)',
    url: url,
    streams: json['type'] == 'STREAMING',
  );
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
  for (final value in json.list('lists')) {
    final list = asJson(value, 'list');
    final custom = list['isCustomList'] == true
        ? list.stringOrNull('name')
        : null;
    for (final row in list.list('entries')) {
      final entry = parseEntry(row);
      final known = items[entry.id];
      items[entry.id] = ListItem(
        known?.media ?? parseMedia(asJson(row, 'entry')['media']),
        known?.entry ?? entry,
        customLists: {...?known?.customLists, ?custom},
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
    status: _status(json['status']) ?? ListStatus.current,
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

ListStatus? _status(Object? value) =>
    ListStatus.values.asNameMap()['$value'.toLowerCase()];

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

PartialDate? _partial(Json json, String key) {
  final date = _object(json, key);
  final partial = PartialDate(
    year: _int(date, 'year'),
    month: _int(date, 'month'),
    day: _int(date, 'day'),
  );
  return partial.isEmpty ? null : partial;
}

DateTime _date(int seconds) =>
    DateTime.fromMillisecondsSinceEpoch(seconds * 1000);

int _number(Json json, String key) =>
    _int(json, key) ?? (throw FormatException('"$key" is missing'));

int? _int(Json json, String key) => json.numberOrNull(key)?.round();

/// Nested objects can be null anywhere in GraphQL.
Json _object(Json json, String key) =>
    json[key] == null ? const {} : asJson(json[key], key);

List<Json> _objects(Json json, String key) => [
  for (final value in json.list(key))
    if (value != null) asJson(value, key),
];

/// GraphQL calls the things something is connected to its edges.
List<Json> _edges(Json json, String key) =>
    _objects(_object(json, key), 'edges');

RemoteFile? _file(Json json, String key) {
  final url = json.httpUriOrNull(key);
  return url == null ? null : RemoteFile(url);
}

/// `SIDE_STORY` to "Side story", leaving short names such as "TV" alone.
String? _words(String? value, {int short = 3}) {
  if (value == null) return null;
  if (value.length <= short) return value;
  if (value == 'TV_SHORT') return 'TV short';
  final text = value.replaceAll('_', ' ').toLowerCase();
  return text[0].toUpperCase() + text.substring(1);
}

/// Takes the Markdown out of what people wrote about somebody. Keeps the line
/// breaks, which [_plain] only knows as HTML.
String? _unmarked(String? text) => text
    ?.replaceAllMapped(RegExp(r'!?\[([^\]]*)\]\([^)]*\)'), (match) => match[1]!)
    .replaceAllMapped(
      RegExp(r'(?<!\w)(__|\*\*|_|\*)(.+?)\1(?!\w)'),
      (match) => match[2]!,
    )
    .replaceAll('\n', '<br>');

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

Profile parseProfile(Object? value) {
  final json = asJson(value, 'profile');
  final statistics = asJson(json['statistics'], 'statistics');
  final favourites = _object(json, 'favourites');
  ProfileFigures figures(String type, String units) {
    final part = asJson(statistics[type], type);
    final mean = part.numberOrNull('meanScore');
    return ProfileFigures(
      titles: _number(part, 'count'),
      units: _number(part, units),
      minutes: part.numberOrNull('minutesWatched')?.round(),
      meanScore: mean == 0 ? null : mean,
    );
  }

  List<CatalogMedia> liked(String type) => [
    if (favourites[type] case final part?)
      for (final media in asJson(part, type).list('nodes')) parseMedia(media),
  ];

  final since = json.numberOrNull('createdAt');
  return Profile(
    account: parseAccount(json),
    about: _written(json['about']).text,
    banner: _file(json, 'bannerImage'),
    link: json.httpUriOrNull('siteUrl'),
    since: since == null || since == 0
        ? null
        : DateTime.fromMillisecondsSinceEpoch(since.round() * 1000),
    anime: figures('anime', 'episodesWatched'),
    manga: figures('manga', 'chaptersRead'),
    genres: [
      for (final value in asJson(statistics['anime'], 'anime').list('genres'))
        if (asJson(value, 'genre') case final genre)
          (name: genre.string('genre'), count: _number(genre, 'count')),
    ],
    favouriteAnime: liked('anime'),
    favouriteManga: liked('manga'),
    isFollowed: json['isFollowing'] == true,
    followsBack: json['isFollower'] == true,
  );
}

({List<Favourite> found, bool more}) parseFavourites(
  Map<String, Object?> data,
) {
  final favourites = _object(asJson(data['Viewer'], 'viewer'), 'favourites');
  final found = <Favourite>[];
  var more = false;
  for (final (kind, name) in const [
    (FavouriteKind.anime, 'anime'),
    (FavouriteKind.manga, 'manga'),
    (FavouriteKind.character, 'characters'),
    (FavouriteKind.staff, 'staff'),
  ]) {
    if (favourites[name] == null) continue;
    final part = asJson(favourites[name], name);
    more |= _object(part, 'pageInfo')['hasNextPage'] == true;
    for (final node in _objects(part, 'nodes')) {
      if (kind == FavouriteKind.anime || kind == FavouriteKind.manga) {
        final media = parseMedia(node);
        found.add(
          Favourite(
            kind: kind,
            id: media.ids.anilist,
            name: media.titles.of(TitleLanguage.english),
            picture: media.cover,
            media: media,
          ),
        );
      } else {
        final person = _person(
          kind == FavouriteKind.staff ? PersonKind.staff : PersonKind.character,
          node,
        );
        found.add(
          Favourite(
            kind: kind,
            id: person.id,
            name: person.name,
            picture: person.picture,
          ),
        );
      }
    }
  }
  return (found: found, more: more);
}

/// What is only for adults is left out.
List<Story> parseStories(Map<String, Object?> data) => [
  for (final value in asJson(data['Page'], 'page').list('activities'))
    if (value is Map && value['id'] != null) ?_story(asJson(value, 'activity')),
];

Story? _story(Json json) {
  final media = json['media'] == null ? null : _object(json, 'media');
  // A title that was removed since, or somebody who left.
  if (json['user'] == null ||
      (json['status'] != null && media == null) ||
      media?['isAdult'] == true) {
    return null;
  }
  final status = json.stringOrNull('status');
  final written = _written(json['text']);
  if (status == null && written.text.isEmpty && written.picture == null) {
    return null;
  }
  final progress = json.stringOrNull('progress');
  return Story(
    id: _number(json, 'id'),
    by: parseAccount(json['user']),
    at: DateTime.fromMillisecondsSinceEpoch(_number(json, 'createdAt') * 1000),
    text: status == null
        ? written.text
        // Such as "watched episode" and "3 - 4".
        : '${status[0].toUpperCase()}${status.substring(1)}'
              '${progress == null ? '' : ' $progress'}',
    media: media == null ? null : parseMedia(media),
    picture: written.picture,
    link: json.httpUriOrNull('siteUrl'),
    likes: json.numberOrNull('likeCount')?.round() ?? 0,
    isLiked: json['isLiked'] == true,
    replies: json.numberOrNull('replyCount')?.round() ?? 0,
  );
}

/// The words and the first picture of something a member wrote.
({String text, RemoteFile? picture}) _written(Object? html) {
  if (html is! String || html.isEmpty) return (text: '', picture: null);
  final content = parseFragment(
    html.replaceAll(RegExp(r'<br\s*/?>|</p>|</h\d>|</li>'), '\n'),
  );
  for (final hidden in content.querySelectorAll('.markdown_spoiler')) {
    hidden.text = '[spoiler]';
  }
  final source = content.querySelector('img')?.attributes['src'];
  final url = source == null ? null : Uri.tryParse(source);
  return (
    text: (content.text ?? '')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r' ?\n ?'), '\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim(),
    picture: url != null && (url.isScheme('https') || url.isScheme('http'))
        ? RemoteFile(url)
        : null,
  );
}

({List<Account> people, bool more}) parsePeople(Object? value) {
  final page = asJson(value, 'page');
  return (
    people: [
      for (final person in [
        ...page.list('followers'),
        ...page.list('following'),
      ])
        if (person != null) parseAccount(person),
    ],
    more: asJson(page['pageInfo'], 'pageInfo')['hasNextPage'] == true,
  );
}

/// Lead to other parts of the same story.
const _storyRelations = {'PREQUEL', 'SEQUEL', 'PARENT', 'SIDE_STORY'};

typedef SeriesNode = ({
  CatalogMedia media,
  PartialDate? startsOn,
  Set<int> next,

  /// Those of [next] that carry the story on.
  Set<int> main,
});

List<SeriesNode> parseSeries(Map<String, Object?> data) => [
  for (final value in asJson(data['Page'], 'page').list('media'))
    if (_isSuitable(value))
      if (asJson(value, 'media') case final json)
        (
          media: parseMedia(json),
          startsOn: _partial(json, 'startDate'),
          next: _leadsTo(json, _storyRelations),
          main: _leadsTo(json, const {'PREQUEL', 'SEQUEL'}),
        ),
];

Set<int> _leadsTo(Json json, Set<String> relations) => {
  for (final edge in _edges(json, 'relations'))
    if (relations.contains(edge['relationType']))
      if (edge['node'] case {
        'id': final int id,
        'type': final type,
      } when type == json['type'])
        id,
};
