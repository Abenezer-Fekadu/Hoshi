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
    siteUrl
    externalLinks { site url language isDisabled }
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
