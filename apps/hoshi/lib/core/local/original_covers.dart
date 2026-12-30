import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:source_api/source_api.dart';
import 'package:tracker_api/tracker_api.dart';

import '../tracking/title_match.dart';

/// The covers that titles were published with, for files that have none.
///
/// They are kept as files, because people read their own files where there is
/// no connection.
class OriginalCovers {
  OriginalCovers(this._folder, this._catalogue, this._client, this._pause);

  /// The catalogue allows about one request in two seconds.
  static const pace = Duration(milliseconds: 2200);

  /// How long to believe that the catalogue does not have a title.
  static const _nothingFor = Duration(days: 30);

  final Future<Directory> Function() _folder;
  final Catalogue _catalogue;
  final http.Client _client;
  final Future<void> Function(Duration) _pause;

  Map<String, _Known>? _known;

  Future<File> get _index async => File('${(await _folder()).path}/index.json');

  Future<Map<String, _Known>> _read() async {
    if (_known case final known?) return known;
    try {
      final json = jsonDecode(await (await _index).readAsString()) as Map;
      return _known = {
        for (final MapEntry(:key, :value) in json.entries)
          key as String: _Known.fromJson((value as Map).cast()),
      };
    } on Object {
      return _known = {}; // Nothing was looked up yet.
    }
  }

  Future<void> _write() async {
    final file = await _index;
    await file.parent.create(recursive: true);
    await file.writeAsString(
      jsonEncode({
        for (final MapEntry(:key, :value) in _known!.entries)
          key: value.toJson(),
      }),
      flush: true,
    );
  }

  /// What is there already. [links] are the titles that the person picked, by
  /// name.
  Future<Map<String, RemoteFile>> kept(
    Iterable<String> names,
    Map<String, int> links,
  ) async {
    final known = await _read();
    final folder = (await _folder()).path;
    return {
      for (final name in names)
        if (known[name] case _Known(:final file?, :final id)
            when id == (links[name] ?? id))
          if (File('$folder/$file') case final cover when await cover.exists())
            name: RemoteFile(cover.uri),
    };
  }

  /// Looks for the others, which go by their id, name and type, one after the other. Ends early when there is no
  /// connection, and goes on the next time.
  Stream<(String, RemoteFile)> find(
    Iterable<(String, String, MediaType)> titles,
    Map<String, int> links,
  ) async* {
    final known = await _read();
    final have = await kept(titles.map((title) => title.$1), links);
    final now = DateTime.now();
    var first = true;
    for (final (id, name, type) in titles) {
      final link = links[id];
      final last = known[id];
      if (have.containsKey(id) ||
          (last != null &&
              last.file == null &&
              last.id == link &&
              now.difference(last.at) < _nothingFor)) {
        continue;
      }
      if (!first) await _pause(pace);
      first = false;
      try {
        final media = await _lookUp(name, type, link);
        final file = media?.cover == null ? null : await _save(media!.cover!);
        known[id] = _Known(
          file == null ? link : media!.ids.anilist,
          file?.uri.pathSegments.last,
          now,
        );
        await _write();
        if (file != null) yield (id, RemoteFile(file.uri));
      } on Object catch (error) {
        debugPrint('Covers not looked up any further: $error');
        return;
      }
    }
  }

  Future<CatalogMedia?> _lookUp(String name, MediaType type, int? link) async {
    if (link != null) {
      return (await _catalogue.byIds(type, [link])).firstOrNull;
    }
    final query = plainName(name);
    if (query.isEmpty) return null;
    final page = await _catalogue.search(query, type, 1);
    CatalogMedia? best;
    var bestScore = .8; // Rather its own first page than a wrong cover.
    for (final media in page.media) {
      for (final title in media.titles.all) {
        final score = similarity(query, title);
        if (score > bestScore) (best, bestScore) = (media, score);
      }
    }
    return best;
  }

  Future<File> _save(RemoteFile cover) async {
    final response = await _client.get(cover.url, headers: cover.headers);
    if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
      throw HttpException('Status ${response.statusCode}', uri: cover.url);
    }
    final folder = await _folder();
    await folder.create(recursive: true);
    final name = '${sha1.convert(utf8.encode('${cover.url}'))}';
    final file = File('${folder.path}/$name');
    await file.writeAsBytes(response.bodyBytes, flush: true);
    return file;
  }
}

class _Known {
  const _Known(this.id, this.file, this.at);

  factory _Known.fromJson(Map<String, Object?> json) => _Known(
    json['id'] as int?,
    json['file'] as String?,
    DateTime.parse(json['at']! as String),
  );

  /// The title's number in the catalogue, or null when it was not found.
  final int? id;
  final String? file;
  final DateTime at;

  Map<String, Object?> toJson() => {
    'id': id,
    'file': file,
    'at': at.toIso8601String(),
  };
}

/// A folder's name without what people add to it, such as "(2003)",
/// "[Digital]" or "v01-12".
String plainName(String folder) => folder
    .replaceAll(RegExp(r'\[[^\]]*\]|\([^)]*\)|\{[^}]*\}'), ' ')
    .replaceAll(
      RegExp(
        r'\b(?:v|vol|vols|volumes?|c|ch|chapters?)\.?\s*\d+'
        r'(?:\s*-\s*\d+)?\s*$',
        caseSensitive: false,
      ),
      ' ',
    )
    .replaceAll('_', ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
