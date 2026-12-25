import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_static/shelf_static.dart';

import 'anilist.dart';
import 'myanimelist.dart';
import 'views.dart';

/// Serves the site from [contentDir] and, when [extensionsDir] is given, the
/// extension repository under `/extensions/`.
Handler practiceSite({required String contentDir, String? extensionsDir}) {
  final titles =
      jsonDecode(File(p.join(contentDir, 'titles.json')).readAsStringSync())
          as Map<String, Object?>;
  final media = createStaticHandler(p.join(contentDir, 'media'));
  final extensions = extensionsDir == null
      ? null
      : createStaticHandler(extensionsDir);

  List<Title> catalog(String type) => (titles[type] as List)
      .cast<Map<String, Object?>>()
      .map(Title.new)
      .toList();

  final anilist = PracticeAniList(
    anime: catalog('anime'),
    manga: catalog('manga'),
  );

  final myAnimeList = PracticeMyAnimeList();

  Response page(String? html) => html == null
      ? Response.notFound(notFoundView(), headers: _html)
      : Response.ok(html, headers: _html);

  Title? find(String type, String slug) =>
      catalog(type).where((t) => t.slug == slug).firstOrNull;

  return (request) async {
    final query = request.url.queryParameters;
    switch (request.url.pathSegments) {
      case [] || ['']:
        return page(homeView(catalog('anime'), catalog('manga')));

      case ['media', ...]:
        return _needsReferer(request)
            ? Response.forbidden('Hotlinking is not allowed.')
            : media(request.change(path: 'media'));

      case ['extensions', ...] when extensions != null:
        return extensions(request.change(path: 'extensions'));

      case ['anilist', 'authorize']:
        return anilist.signIn();

      case ['anilist'] when request.method == 'POST':
        return anilist(request);

      case ['myanimelist', ...]:
        return myAnimeList(request.change(path: 'myanimelist'));

      case ['search']:
        final type = query['type'] == 'anime' ? 'anime' : 'manga';
        final words = (query['q'] ?? '').toLowerCase().trim();
        final found = catalog(
          type,
        ).where((t) => t.title.toLowerCase().contains(words)).toList();
        return page(listView(type, 'Results for “$words”', found, query));

      case [final type && ('anime' || 'manga')]:
        final all = catalog(type);
        if (query['sort'] == 'latest') {
          all.sort((a, b) => b.updated.compareTo(a.updated));
        }
        return page(listView(type, 'All $type', all, query));

      case [final type && ('anime' || 'manga'), final slug]:
        final title = find(type, slug);
        return page(
          title == null
              ? null
              : detailView(type, title, language: query['lang']),
        );

      case ['manga', final slug, final number]:
        final title = find('manga', slug);
        final chapter = int.tryParse(number) ?? 0;
        if (title == null || chapter < 1 || chapter > unitCount) {
          return page(null);
        }
        return page(readerView(title, chapter));

      case ['anime', final slug, final number]:
        final title = find('anime', slug);
        final episode = int.tryParse(number) ?? 0;
        if (title == null || episode < 1 || episode > unitCount) {
          return page(null);
        }
        return page(watchView(title, episode));

      case ['player', final slug, final number, final id]:
        final title = find('anime', slug);
        final server = servers.where((s) => s.id == id).firstOrNull;
        final episode = int.tryParse(number) ?? 0;
        if (title == null || server == null || episode < 1) return page(null);
        return server.heights.isEmpty
            ? Response.internalServerError(body: 'This server is down.')
            : page(playerView(title, episode, server.heights));
    }
    return page(null);
  };
}

/// Starts the site and returns the running server.
Future<HttpServer> servePracticeSite({
  required String contentDir,
  String? extensionsDir,
  Object address = 'localhost',
  int port = 0,
}) => shelf_io.serve(
  practiceSite(contentDir: contentDir, extensionsDir: extensionsDir),
  address,
  port,
);

const _html = {'content-type': 'text/html; charset=utf-8'};

/// Chapter pages and videos are only served to visitors who came from the site
/// itself, a common protection that a scraper has to deal with.
bool _needsReferer(Request request) {
  final kind = request.url.pathSegments.elementAtOrNull(1);
  if (kind != 'pages' && kind != 'videos') return false;
  final referer = Uri.tryParse(request.headers['referer'] ?? '');
  return referer == null || referer.host != request.requestedUri.host;
}
