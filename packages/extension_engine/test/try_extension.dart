import 'dart:io';

import 'package:extension_cli/bundle.dart';
import 'package:extension_engine/extension_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:source_api/source_api.dart';

/// Not a test of Hoshi: `tools/try_extension.sh` runs an extension against its
/// real site with this, and shows what the app would get.
void main() {
  // `flutter test` answers every request with an error unless told not to.
  HttpOverrides.global = null;
  final id = Platform.environment['HOSHI_EXTENSION'] ?? '';
  final words = Platform.environment['HOSHI_SEARCH'] ?? '';
  final language = Platform.environment['HOSHI_LANGUAGE'];
  final settings = Uri.splitQueryString(
    Platform.environment['HOSHI_SETTINGS'] ?? '',
  );

  test('try', skip: id.isEmpty, () async {
    final (:manifest, :script) = Bundler(
      Directory('../../extensions'),
    ).bundle(id);
    final source = JsMediaSource.load(
      manifest: manifest,
      script: script,
      settings: {...settings, SourceManifest.languageKey: ?language},
      onLog: (message) => _say('  log: $message'),
    );
    var failed = false;

    Future<T?> part<T>(String name, Future<T> Function() ask) async {
      try {
        return await ask();
      } on SourceException catch (error) {
        failed = true;
        _say('✗ $name: ${error.message}');
        if (error.cause != null) _say('  ${error.cause}');
        return null;
      }
    }

    for (final type in manifest.types) {
      _say('\n${type.name.toUpperCase()}');
      final lists = [
        for (final listing in SourceListing.values)
          await part(listing.name, () => source.browse(listing, type, 1)),
        if (words.isNotEmpty)
          await part('search', () => source.search(words, type, 1)),
      ];
      final names = [...SourceListing.values.map((l) => l.name), 'search'];
      for (final (index, page) in lists.indexed) {
        if (page == null) continue;
        _say(
          '${page.entries.isEmpty ? '✗' : '✓'} ${names[index]}: '
          '${page.entries.length} titles'
          '${page.hasNextPage ? ', and more pages' : ''}',
        );
        for (final entry in page.entries.take(3)) {
          _say(
            '    ${entry.title}  [${entry.id}]'
            '${entry.cover == null ? '  no cover' : ''}',
          );
        }
      }
      final filters = await part('filters', () => source.filters(type));
      for (final filter in filters ?? const <SourceFilter>[]) {
        _say(
          '✓ filter ${filter.title}: ${filter.kind.name}'
          '${filter.canExclude ? ', can exclude' : ''}  '
          '${filter.options.take(4).map((o) => o.label).join(', ')}',
        );
      }
      final entry = lists.nonNulls.expand((p) => p.entries).firstOrNull;
      if (entry == null) continue;
      final details = await part(
        'details',
        () => source.details(entry.id, type),
      );
      if (details == null) continue;
      _say('✓ details of ${details.entry.title}');
      if (details.webUrl case final url?) {
        final found = await part('locate', () => source.locate(url));
        _say(
          found?.id == entry.id
              ? '✓ opens links such as $url'
              : '    does not open links such as $url',
        );
      }
      _say(
        '    ${details.author ?? 'no author'}, ${details.status.name}, '
        '${details.genres.length} genres, '
        '${details.description?.length ?? 0} letters of description',
      );
      for (final unit in details.units.take(3)) {
        _say(
          '    ${unit.title}  [${unit.id}]  number ${unit.number ?? '?'}'
          '${unit.publishedAt == null ? '' : ', ${unit.publishedAt}'}',
        );
      }
      final unit = details.units.firstOrNull;
      if (unit == null) {
        _say('✗ no ${type == MediaType.anime ? 'episodes' : 'chapters'}');
        continue;
      }
      if (type == MediaType.manga) {
        final pages = await part('pages', () => source.pages(unit.id));
        if (pages != null) {
          _say('${pages.isEmpty ? '✗' : '✓'} pages: ${pages.length}');
          if (pages.isNotEmpty) _say('    ${pages.first.url}');
        }
        continue;
      }
      final servers = await part('servers', () => source.servers(unit.id));
      for (final server
          in servers == null || servers.isEmpty
              ? <VideoServer?>[null]
              : servers) {
        final name = server?.label ?? 'streams';
        final streams = await part(
          name,
          () => source.streams(unit.id, server: server?.id),
        );
        if (streams == null) continue;
        _say('${streams.isEmpty ? '✗' : '✓'} $name');
        for (final stream in streams) {
          _say(
            '    ${stream.label}, ${stream.subtitles.length} subtitles  '
            '${stream.file.url}',
          );
        }
      }
    }
    source.dispose();
    if (failed) _say('\nSome parts failed. See the lines with ✗.');
  }, timeout: const Timeout(Duration(minutes: 3)));
}

void _say(String line) => stdout.writeln(line);
