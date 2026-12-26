import 'dart:convert';
import 'dart:math';

/// Every title has the same number of chapters or episodes, sharing artwork.
const unitCount = 3;
const _pagesPerChapter = 5;
const _perPage = 8;

extension type Title(Map<String, Object?> data) {
  String get slug => data['slug'] as String;
  String get title => data['title'] as String;
  String get author => data['author'] as String;
  String get synopsis => data['synopsis'] as String;
  String get status => data['status'] as String;
  String get updated => data['updated'] as String;
  List<String> get genres => (data['genres'] as List).cast<String>();
}

String _e(String text) => const HtmlEscape().convert(text);

String _layout(String title, String body) =>
    '''
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${_e(title)} | Tsukimi</title>
<style>
  body { font: 16px/1.5 system-ui, sans-serif; margin: 0 auto; max-width: 960px; padding: 16px; color: #1b2430; }
  nav a { margin-right: 16px; } a { color: #a8321a; }
  .grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(150px, 1fr)); gap: 16px; padding: 0; list-style: none; }
  img { max-width: 100%; } .reader img { display: block; margin: 0 auto 8px; min-height: 200px; }
  video { width: 100%; background: #000; }
</style>
</head>
<body>
<nav><a href="/"><b>Tsukimi</b></a> <a href="/anime">Anime</a> <a href="/manga">Manga</a>
<form action="/search" style="display:inline"><input name="q" placeholder="Search"><select name="type"><option>manga</option><option>anime</option></select><button>Search</button></form></nav>
$body
</body>
</html>''';

String _card(String type, Title t) =>
    '''
<li class="card">
  <a href="/$type/${t.slug}">
    <img src="/media/covers/${t.slug}.jpg" alt="">
    <h3 class="card-title">${_e(t.title)}</h3>
  </a>
</li>''';

String _grid(String type, Iterable<Title> titles) =>
    '<ul class="grid">${titles.map((t) => _card(type, t)).join()}</ul>';

String homeView(List<Title> anime, List<Title> manga) => _layout('Home', '''
<p>Welcome. Everything here is made up, and you are encouraged to scrape it.</p>
<h2>Anime</h2>${_grid('anime', anime.take(4))}
<h2>Manga</h2>${_grid('manga', manga.take(4))}''');

String notFoundView() => _layout('Not found', '<h1>Nothing here</h1>');

String listView(
  String type,
  String heading,
  List<Title> all,
  Map<String, List<String>> query, {
  required List<String> genres,
}) {
  final page = max(1, int.tryParse(query['page']?.last ?? '') ?? 1);
  final shown = all.skip((page - 1) * _perPage).take(_perPage);
  final path = query.containsKey('q') ? '/search' : '/$type';
  final next = Uri(
    path: path,
    queryParameters: {
      ...query,
      'page': ['${page + 1}'],
    },
  );
  return _layout(
    heading,
    '''
<h1>${_e(heading)}</h1>
<form class="narrow" action="/search">
<input type="hidden" name="type" value="${_e(type)}">
<fieldset><legend>Genres</legend>${[for (final genre in genres) '<label><input type="checkbox" name="genre" value="${_e(genre)}">${_e(genre)}</label>'].join(' ')}</fieldset>
<select name="status"><option value="">Any status</option><option value="ongoing">Ongoing</option><option value="completed">Completed</option></select>
<button>Narrow down</button></form>
${shown.isEmpty ? '<p class="empty">No titles found.</p>' : _grid(type, shown)}
<div class="pagination">Page $page
${all.length > page * _perPage ? '<a class="next" rel="next" href="${_e('$next')}">Next</a>' : ''}</div>''',
  );
}

/// The site's own words in the languages it speaks. Titles stay as they are.
const _words = {
  'en': {'anime': 'Episode', 'manga': 'Chapter'},
  'fr': {
    'anime': 'Épisode',
    'manga': 'Chapitre',
    'ongoing': 'En cours',
    'completed': 'Terminé',
  },
  'es': {
    'anime': 'Episodio',
    'manga': 'Capítulo',
    'ongoing': 'En curso',
    'completed': 'Finalizado',
  },
};

String detailView(String type, Title t, {String? language}) {
  final words = _words[language] ?? _words['en']!;
  final word = words[type]!;
  final status =
      words[t.status] ?? '${t.status[0].toUpperCase()}${t.status.substring(1)}';
  // Newest first, as most sites do. A scraper has to put them back in order.
  final units = [
    for (var n = unitCount; n >= 1; n--)
      '<li class="unit"><a href="/$type/${t.slug}/$n">$word $n</a> '
          '<time datetime="2026-0${n + 5}-1$n">1$n/0${n + 5}/2026</time></li>',
  ];
  return _layout(t.title, '''
<article class="detail">
  <img class="cover" src="/media/covers/${t.slug}.jpg" width="240" alt="">
  <h1>${_e(t.title)}</h1>
  <dl class="facts">
    <dt>${type == 'anime' ? 'Studio' : 'Author'}</dt><dd class="by">${_e(t.author)}</dd>
    <dt>Status</dt><dd class="status">$status</dd>
    <dt>Genres</dt><dd>${t.genres.map((g) => '<a class="genre">${_e(g)}</a>').join(', ')}</dd>
  </dl>
  <p class="synopsis">${_e(t.synopsis)}</p>
  <ul class="units">${units.join()}</ul>
</article>''');
}

/// Images are lazy: `src` is a placeholder and the real address is in
/// `data-src`.
String readerView(Title t, int chapter) => _layout(
  '${t.title} $chapter',
  '''
<h1>${_e(t.title)}, chapter $chapter</h1>
<div class="reader">
${[for (var n = 1; n <= _pagesPerChapter; n++) '<img src="data:," data-src="/media/pages/$chapter/$n.jpg" alt="Page $n">'].join('\n')}
</div>
<script>for (const i of document.querySelectorAll('[data-src]')) i.src = i.dataset.src;</script>''',
);

/// Where an episode can be watched. The last one is always down, which happens
/// on real sites too.
const servers = [
  (id: 'moon', name: 'Moon', language: 'en', audio: 'sub', heights: [720, 360]),
  (id: 'star', name: 'Star', language: 'en', audio: 'dub', heights: [360]),
  (id: 'comet', name: 'Comet', language: 'fr', audio: 'sub', heights: <int>[]),
];

/// The page of an episode has only buttons. Each opens a player of its own.
String watchView(Title t, int episode) {
  String player(String server) => '/player/${t.slug}/$episode/$server';
  return _layout('${t.title} $episode', '''
<h1>${_e(t.title)}, episode $episode</h1>
<iframe id="player" src="${player(servers.first.id)}" width="100%" height="480" allowfullscreen></iframe>
<div class="servers">
${[for (final server in servers) '<button data-player="${player(server.id)}" data-audio="${server.audio}" data-lang="${server.language}">${server.name}</button>'].join('\n')}
</div>
<script>
  for (const button of document.querySelectorAll('.servers button')) {
    button.onclick = () => document.getElementById('player').src = button.dataset.player;
  }
</script>''');
}

/// The video address is not in the HTML, only in a script the player reads.
String playerView(Title t, int episode, List<int> heights) {
  final config = jsonEncode({
    'title': t.title,
    'sources': [
      for (final height in heights)
        {
          'file': '/media/videos/$episode-${height}p.mp4',
          'label': '${height}p',
        },
    ],
    'tracks': [
      {
        'file': '/media/videos/$episode-en.vtt',
        'label': 'English',
        'lang': 'en',
      },
      {
        'file': '/media/videos/$episode-fr.vtt',
        'label': 'Français',
        'lang': 'fr',
      },
    ],
  });
  return _layout('${t.title} $episode', '''
<h1>${_e(t.title)}, episode $episode</h1>
<video id="player" controls></video>
<script>
  window.playerConfig = $config;
  document.getElementById('player').src = playerConfig.sources[0].file;
</script>''');
}
