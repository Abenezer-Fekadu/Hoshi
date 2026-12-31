import 'dart:convert';

import 'package:source_api/source_api.dart' show MediaType;

import '../favourites.dart';
import '../media.dart';
import '../search.dart';

/// What a poster and its caption need.
const _card = '''
fragment card on Media {
  id
  idMal
  type
  title { english romaji native }
  coverImage { extraLarge }
  bannerImage
  format
  countryOfOrigin
  status(version: 2)
  episodes
  chapters
  volumes
  duration
  averageScore
  startDate { year }
  genres
  nextAiringEpisode { episode airingAt }
}''';

const _entry = '''
fragment entry on MediaList {
  id
  status
  progress
  progressVolumes
  score(format: POINT_100)
  repeat
  startedAt { year month day }
  completedAt { year month day }
  notes
  private
  updatedAt
}''';

const episodesQuery = r'''
query ($id: Int) {
  Media(id: $id) { episodes duration streamingEpisodes { title thumbnail } }
}''';

String shelvesQuery(List<(String name, String filter)> shelves) =>
    '''
query (\$type: MediaType) {
${[for (final (name, filter) in shelves) '  $name: Page(perPage: 15) { media(type: \$type, isAdult: false, $filter) { ...card } }'].join('\n')}
}
$_card''';

String shelfQuery(String filter) =>
    '''
query (\$type: MediaType, \$page: Int) {
  Page(page: \$page, perPage: 30) {
    pageInfo { hasNextPage }
    media(type: \$type, isAdult: false, $filter) { ...card }
  }
}
$_card''';

/// Titles by the numbers that [filter] names, in pages of up to 50. Includes what
/// is only for adults: these are titles somebody has on their list.
String byNumberQuery(String filter, List<List<int>> pages) =>
    '''
query (\$type: MediaType) {
${[for (final (i, ids) in pages.indexed) '  p$i: Page(perPage: 50) { media(type: \$type, $filter: $ids) { ...card } }'].join('\n')}
}
$_card''';

/// Several pages at once, because AniList allows few requests.
String airingQuery(Iterable<int> pages, {required bool only}) =>
    '''
query (\$from: Int, \$to: Int${only ? r', $only: [Int]' : ''}) {
${[for (final page in pages) '  p$page: Page(page: $page, perPage: 50) { pageInfo { hasNextPage } airingSchedules(airingAt_greater: \$from, airingAt_lesser: \$to${only ? r', mediaId_in: $only' : ''}, sort: TIME) { episode airingAt media { ...card isAdult } } }'].join('\n')}
}
$_card''';

String searchQuery(
  String arguments, {
  required bool hasWords,
  required bool without,
}) =>
    '''
query (\$type: MediaType, \$page: Int${hasWords ? r', $search: String' : ''}${without ? r', $without: [Int]' : ''}) {
  Page(page: \$page, perPage: 30) {
    pageInfo { hasNextPage }
    media(type: \$type, isAdult: false${hasWords ? r', search: $search' : ''}${without ? r', id_not_in: $without' : ''}, $arguments) {
      ...card
    }
  }
}
$_card''';

/// [filters] the way AniList wants them. A filter that is not used has to be
/// absent: null would look for titles without a value.
String searchArguments(
  SearchFilters filters,
  MediaType type, {
  required bool hasWords,
}) {
  final SearchFilters(:fromYear, :toYear, :season, :minUnits, :maxUnits) =
      filters;
  final anime = type == MediaType.anime;
  final units = anime ? 'episodes' : 'chapters';
  // Winter shows can begin in December, so a season has a year of its own.
  final seasonYear = anime && season != null && fromYear == toYear
      ? fromYear
      : null;
  final formats = filters.formats.where((format) => format.type == type);
  String codes(Iterable<String> codes) => '[${codes.join(', ')}]';
  return {
    if (filters.genres.isNotEmpty) 'genre_in': jsonEncode([...filters.genres]),
    if (filters.withoutGenres.isNotEmpty)
      'genre_not_in': jsonEncode([...filters.withoutGenres]),
    if (filters.tags.isNotEmpty) 'tag_in': jsonEncode([...filters.tags]),
    if (filters.withoutTags.isNotEmpty)
      'tag_not_in': jsonEncode([...filters.withoutTags]),
    if (formats.isNotEmpty) 'format_in': codes(formats.map((f) => f.code)),
    if (filters.statuses.isNotEmpty)
      'status_in': codes(filters.statuses.map(_statusCode)),
    if (anime && filters.origins.isNotEmpty)
      'source_in': codes(filters.origins.map((o) => o.code)),
    if (anime && season != null) 'season': season.name.toUpperCase(),
    'seasonYear': ?seasonYear,
    if (seasonYear == null) ...{
      if (fromYear != null) 'startDate_greater': fromYear * 10000 - 1,
      if (toYear != null) 'startDate_lesser': (toYear + 1) * 10000,
    },
    if (filters.country != null)
      'countryOfOrigin': '"${filters.country!.code}"',
    if (filters.minScore != null) 'averageScore_greater': filters.minScore! - 1,
    if (minUnits != null) '${units}_greater': minUnits - 1,
    if (maxUnits != null) '${units}_lesser': maxUnits + 1,
    'sort': switch (filters.order) {
      SearchOrder.relevance when hasWords => '[SEARCH_MATCH]',
      SearchOrder.relevance || SearchOrder.popular => '[POPULARITY_DESC]',
      SearchOrder.trending => '[TRENDING_DESC]',
      SearchOrder.score => '[SCORE_DESC]',
      SearchOrder.loved => '[FAVOURITES_DESC]',
      SearchOrder.newest => '[START_DATE_DESC]',
      SearchOrder.oldest => '[START_DATE]',
      SearchOrder.name => '[TITLE_ROMAJI]',
    },
  }.entries.map((e) => '${e.key}: ${e.value}').join(', ');
}

String _statusCode(AiringStatus status) => switch (status) {
  AiringStatus.releasing => 'RELEASING',
  AiringStatus.finished => 'FINISHED',
  AiringStatus.upcoming => 'NOT_YET_RELEASED',
  AiringStatus.hiatus => 'HIATUS',
  AiringStatus.cancelled => 'CANCELLED',
};

/// Broadcasts are left out: Hoshi looks for those itself.
const noticesQuery = '''
query {
  Page(perPage: 40) {
    notifications(type_in: [RELATED_MEDIA_ADDITION, MEDIA_DATA_CHANGE, MEDIA_MERGE, MEDIA_DELETION, FOLLOWING, FOLLOW_REQUEST, FOLLOW_REQUEST_ACCEPTED, ACTIVITY_MESSAGE, ACTIVITY_MENTION, ACTIVITY_REPLY, ACTIVITY_REPLY_SUBSCRIBED, ACTIVITY_LIKE, ACTIVITY_REPLY_LIKE, THREAD_COMMENT_MENTION, THREAD_COMMENT_REPLY, THREAD_SUBSCRIBED, THREAD_COMMENT_LIKE, THREAD_LIKE]) {
      __typename
      ... on RelatedMediaAdditionNotification { id context createdAt media { ...card siteUrl } }
      ... on MediaDataChangeNotification { id context reason createdAt media { ...card siteUrl } }
      ... on MediaMergeNotification { id context reason createdAt deletedMediaTitles media { ...card siteUrl } }
      ... on MediaDeletionNotification { id context reason createdAt deletedMediaTitle }
      ... on FollowingNotification { id context createdAt user { ...by } }
      ... on FollowRequestNotification { id context createdAt user { ...by } }
      ... on FollowRequestAcceptedNotification { id context createdAt user { ...by } }
      ... on ActivityMessageNotification { id context createdAt activityId user { ...by } }
      ... on ActivityMentionNotification { id context createdAt activityId user { ...by } }
      ... on ActivityReplyNotification { id context createdAt activityId user { ...by } }
      ... on ActivityReplySubscribedNotification { id context createdAt activityId user { ...by } }
      ... on ActivityLikeNotification { id context createdAt activityId user { ...by } }
      ... on ActivityReplyLikeNotification { id context createdAt activityId user { ...by } }
      ... on ThreadCommentMentionNotification { id context createdAt thread { title siteUrl } user { ...by } }
      ... on ThreadCommentReplyNotification { id context createdAt thread { title siteUrl } user { ...by } }
      ... on ThreadCommentSubscribedNotification { id context createdAt thread { title siteUrl } user { ...by } }
      ... on ThreadCommentLikeNotification { id context createdAt thread { title siteUrl } user { ...by } }
      ... on ThreadLikeNotification { id context createdAt thread { title siteUrl } user { ...by } }
    }
  }
}
fragment by on User { name siteUrl avatar { large } }
$_card''';

const tagsQuery =
    'query { MediaTagCollection { name category description isAdult } }';

const _named = 'id name { full } image { large }';

const _characters =
    '''
      edges {
        role
        node { $_named }
        voiceActors(language: JAPANESE, sort: [RELEVANCE, ID]) { $_named }
      }''';

const detailsQuery =
    '''
query (\$id: Int) {
  Media(id: \$id) {
    ...card
    synonyms
    description(asHtml: false)
    siteUrl
    source
    season
    seasonYear
    hashtag
    popularity
    favourites
    startDate { year month day }
    endDate { year month day }
    trailer { id site thumbnail }
    externalLinks { site url language isDisabled type }
    studios { edges { isMain node { name } } }
    tags { name rank description isGeneralSpoiler isMediaSpoiler }
    rankings { rank context allTime season year }
    stats {
      scoreDistribution { score amount }
      statusDistribution { status amount }
    }
    reviews(perPage: 4, sort: [RATING_DESC]) {
      nodes { summary score siteUrl user { name } }
    }
    characters(perPage: 12, sort: [ROLE, RELEVANCE, ID]) {
$_characters
    }
    staff(perPage: 12, sort: [RELEVANCE, ID]) {
      edges { role node { $_named } }
    }
    relations {
      edges { relationType(version: 2) node { ...card isAdult } }
    }
    recommendations(perPage: 12, sort: [RATING_DESC]) {
      nodes { mediaRecommendation { ...card isAdult } }
    }
  }
}
$_card''';

/// The titles with some numbers, and what each of them leads to.
const seriesQuery = '''
query (\$ids: [Int]) {
  Page(perPage: 50) {
    media(id_in: \$ids) {
      ...card
      isAdult
      startDate { year month day }
      relations { edges { relationType(version: 2) node { id type } } }
    }
  }
}
$_card''';

const charactersQuery =
    '''
query (\$id: Int, \$page: Int) {
  Media(id: \$id) {
    characters(page: \$page, perPage: 25, sort: [ROLE, RELEVANCE, ID]) {
      pageInfo { hasNextPage }
$_characters
    }
  }
}''';

const _person = '''
    id
    name { full native alternative }
    image { large }
    description(asHtml: false)
    gender
    age
    bloodType
    dateOfBirth { year month day }
    favourites
    siteUrl''';

const characterQuery =
    '''
query (\$id: Int) {
  Character(id: \$id) {
$_person
    media(perPage: 25, sort: [POPULARITY_DESC]) {
      edges {
        characterRole
        node { ...card isAdult }
        voiceActors(sort: [RELEVANCE, ID]) { $_named languageV2 }
      }
    }
  }
}
$_card''';

const staffQuery =
    '''
query (\$id: Int) {
  Staff(id: \$id) {
$_person
    homeTown
    yearsActive
    primaryOccupations
    dateOfDeath { year month day }
    characterMedia(perPage: 25, sort: [POPULARITY_DESC]) {
      edges {
        node { ...card isAdult }
        characters { $_named }
      }
    }
    staffMedia(perPage: 25, sort: [POPULARITY_DESC]) {
      edges { staffRole node { ...card isAdult } }
    }
  }
}
$_card''';

const accountQuery = 'query { Viewer { id name avatar { large } } }';

const listQuery =
    '''
query (\$user: Int, \$type: MediaType, \$chunk: Int) {
  MediaListCollection(
    userId: \$user, type: \$type, chunk: \$chunk, perChunk: 500
  ) {
    hasNextChunk
    lists { name isCustomList entries { ...entry media { ...card } } }
  }
}
$_entry
$_card''';

const stateQuery = '''
query (\$id: Int) {
  Media(id: \$id) {
    episodes
    chapters
    mediaListEntry { ...entry }
  }
}
$_entry''';

const saveMutation = '''
mutation (
  \$mediaId: Int, \$status: MediaListStatus, \$score: Int, \$progress: Int,
  \$progressVolumes: Int, \$repeat: Int, \$private: Boolean, \$notes: String,
  \$startedAt: FuzzyDateInput, \$completedAt: FuzzyDateInput
) {
  SaveMediaListEntry(
    mediaId: \$mediaId, status: \$status, scoreRaw: \$score,
    progress: \$progress, progressVolumes: \$progressVolumes,
    repeat: \$repeat, private: \$private, notes: \$notes,
    startedAt: \$startedAt, completedAt: \$completedAt
  ) { ...entry }
}
$_entry''';

const removeMutation =
    'mutation (\$id: Int) { DeleteMediaListEntry(id: \$id) { deleted } }';

const _user = 'id name avatar { large }';

String profileQuery({required bool own}) =>
    '''
query ${own ? '' : '(\$id: Int)'} {
  ${own ? 'Viewer' : 'User(id: \$id)'} {
    $_user
    about(asHtml: true)
    bannerImage
    siteUrl
    createdAt
    isFollowing
    isFollower
    statistics {
      anime {
        count
        episodesWatched
        minutesWatched
        meanScore
        genres(limit: 6, sort: [COUNT_DESC]) { genre count }
      }
      manga { count chaptersRead meanScore }
    }
    favourites {
      anime(perPage: 20) { nodes { ...card } }
      manga(perPage: 20) { nodes { ...card } }
    }
  }
}
$_card''';

/// [of] one person, or everybody the signed-in person follows.
String storiesQuery({required bool of}) =>
    '''
query (\$since: Int${of ? ', \$user: Int' : ''}) {
  Page(perPage: 50) {
    activities(
      ${of ? 'userId: \$user' : 'isFollowing: true'}
      createdAt_greater: \$since
      type_in: [TEXT, ANIME_LIST, MANGA_LIST]
      sort: [ID_DESC]
    ) {
      ... on ListActivity {
        id status progress createdAt siteUrl likeCount isLiked replyCount
        user { $_user }
        media { ...card isAdult }
      }
      ... on TextActivity {
        id text(asHtml: true) createdAt siteUrl likeCount isLiked replyCount
        user { $_user }
      }
    }
  }
}
$_card''';

const likeQuery = '''
mutation (\$id: Int) {
  ToggleLikeV2(id: \$id, type: ACTIVITY) {
    ... on ListActivity { isLiked likeCount }
    ... on TextActivity { isLiked likeCount }
  }
}''';

const followQuery =
    'mutation (\$id: Int) { ToggleFollow(userId: \$id) { id isFollowing } }';

String peopleQuery({required bool followers}) =>
    '''
query (\$id: Int!, \$page: Int) {
  Page(page: \$page, perPage: 50) {
    pageInfo { hasNextPage }
    ${followers ? 'followers' : 'following'}(userId: \$id, sort: [USERNAME]) { $_user }
  }
}''';

const favouritesQuery =
    '''
query (\$page: Int) {
  Viewer {
    id
    favourites {
      anime(page: \$page, perPage: 25) {
        pageInfo { hasNextPage }
        nodes { ...card }
      }
      manga(page: \$page, perPage: 25) {
        pageInfo { hasNextPage }
        nodes { ...card }
      }
      characters(page: \$page, perPage: 25) {
        pageInfo { hasNextPage }
        nodes { $_named }
      }
      staff(page: \$page, perPage: 25) {
        pageInfo { hasNextPage }
        nodes { $_named }
      }
    }
  }
}
$_card''';

String isFavouriteQuery(FavouriteKind kind) {
  final type = switch (kind) {
    FavouriteKind.anime || FavouriteKind.manga => 'Media',
    FavouriteKind.character => 'Character',
    FavouriteKind.staff => 'Staff',
  };
  return 'query (\$id: Int) { $type(id: \$id) { isFavourite } }';
}

String toggleFavouriteQuery(FavouriteKind kind) =>
    'mutation (\$id: Int) { ToggleFavourite(${kind.name}Id: \$id) '
    '{ anime(perPage: 1) { pageInfo { total } } } }';
