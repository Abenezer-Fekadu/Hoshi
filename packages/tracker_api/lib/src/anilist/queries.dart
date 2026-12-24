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
  score(format: POINT_100)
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

const detailsQuery = '''
query (\$id: Int) {
  Media(id: \$id) {
    ...card
    synonyms
    description(asHtml: false)
    duration
    siteUrl
    studios(isMain: true) { nodes { name } }
    relations {
      edges { relationType(version: 2) node { ...card isAdult } }
    }
    recommendations(perPage: 12, sort: [RATING_DESC]) {
      nodes { mediaRecommendation { ...card isAdult } }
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
mutation (\$mediaId: Int, \$status: MediaListStatus, \$progress: Int, \$score: Int) {
  SaveMediaListEntry(
    mediaId: \$mediaId, status: \$status, progress: \$progress, scoreRaw: \$score
  ) { ...entry }
}
$_entry''';

const removeMutation =
    'mutation (\$id: Int) { DeleteMediaListEntry(id: \$id) { deleted } }';
