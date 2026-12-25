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

const searchQuery = '''
query (\$type: MediaType, \$page: Int, \$search: String) {
  Page(page: \$page, perPage: 30) {
    pageInfo { hasNextPage }
    media(type: \$type, isAdult: false, search: \$search, sort: [SEARCH_MATCH]) {
      ...card
    }
  }
}
$_card''';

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
    lists { entries { ...entry media { ...card } } }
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
