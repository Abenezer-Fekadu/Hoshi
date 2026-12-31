import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:jsf/jsf.dart';
import 'package:source_api/json.dart';
import 'package:source_api/source_api.dart';

import 'host_policy.dart';
import 'html_bridge.dart';
import 'http_bridge.dart';
import 'prelude.dart';

/// A [MediaSource] whose behaviour is written in JavaScript.
///
/// Each instance owns a separate QuickJS runtime. The script can compute, and
/// can call the functions in `prelude.dart`; it has no file system, no network
/// of its own, and cannot see other extensions.
class JsMediaSource implements MediaSource {
  JsMediaSource._(
    this.manifest,
    this._runtime,
    this._html,
    this._http,
    this._onPictures,
  );

  /// Loads [script]. Throws [SourceException] when it cannot be used.
  factory JsMediaSource.load({
    required SourceManifest manifest,
    required String script,
    Map<String, String> settings = const {},
    http.Client? client,
    void Function(String message)? onLog,
    void Function(Iterable<Uri> addresses)? onPictures,
  }) {
    if (!manifest.isSupported) {
      throw SourceException(
        '${manifest.name} needs a different version of Hoshi.',
      );
    }
    final values = manifest.settingsWith(settings);
    final httpClient = client ?? http.Client();
    final source = JsMediaSource._(
      manifest,
      JsRuntime(
        options: const JsRuntimeOptions(
          memoryLimitBytes: 64 * 1024 * 1024,
          maxStackSizeBytes: 1024 * 1024,
          timeout: Duration(seconds: 3),
        ),
      ),
      HtmlBridge(),
      HttpBridge(
        client: httpClient,
        policy: HostPolicy.forManifest(manifest, values),
        minInterval: Duration(milliseconds: manifest.minRequestIntervalMs),
      ),
      onPictures,
    );
    try {
      source._start(script, values, onLog);
    } on Object catch (error) {
      source.dispose();
      if (error is SourceException) rethrow;
      throw SourceException('${manifest.name} could not start.', cause: error);
    }
    return source;
  }

  static const _callTimeout = Duration(seconds: 60);

  @override
  final SourceManifest manifest;
  final JsRuntime _runtime;
  final HtmlBridge _html;
  final HttpBridge _http;

  /// Told where covers and pages are, whenever some are found.
  final void Function(Iterable<Uri> addresses)? _onPictures;

  final _disposed = Completer<Never>();
  var _callsInFlight = 0;

  /// Functions an extension may have or not.
  static const _optional = ['servers', 'filters', 'locate'];
  var _offered = const <String>{};

  /// Whether its episodes may be in several places.
  bool get hasServers => _offered.contains('servers');

  void _start(
    String script,
    Map<String, String> settings,
    void Function(String)? onLog,
  ) {
    _runtime.registerFunction('__host', (args) {
      final [name as String, ...rest] = args;
      return switch ((name, rest)) {
        ('http.send', [final Map<Object?, Object?> request]) => _send(request),
        ('html.parse', [final String text]) => _html.parse(text),
        ('html.select', [final int h, final String css]) => _html.select(
          h,
          css,
        ),
        ('html.selectOne', [final int h, final String css]) => _html.selectOne(
          h,
          css,
        ),
        ('html.text', [final int h]) => _html.text(h),
        ('html.rawText', [final int h]) => _html.rawText(h),
        ('html.html', [final int h]) => _html.html(h),
        ('html.attr', [final int h, final String name]) => _html.attribute(
          h,
          name,
        ),
        ('url.resolve', [final String base, final String path]) => Uri.parse(
          base,
        ).resolve(path.trim()).toString(),
        ('settings', _) => settings,
        ('log', [final String message]) => onLog?.call(message),
        _ => throw ArgumentError('Wrong arguments for $name'),
      };
    });
    _runtime.execInitScript(prelude);
    _runtime.execInitScript(script);

    final required = [
      'browse',
      'search',
      'details',
      if (manifest.types.contains(MediaType.manga)) 'pages',
      if (manifest.types.contains(MediaType.anime)) 'streams',
    ];
    final names = _missing(required);
    if (names == null) {
      throw const FormatException('The script never called registerSource()');
    }
    final absent = _missing(_optional)!;
    _offered = _optional.where((name) => !absent.contains(name)).toSet();
    if (names.isNotEmpty) {
      throw FormatException('Missing functions: ${names.join(', ')}');
    }
  }

  /// Those of [functions] that the script does not have. Null when it did not
  /// register at all.
  List<Object?>? _missing(List<String> functions) {
    final missing = _runtime.eval('__missing(${jsonEncode(functions)})');
    return missing is String ? jsonDecode(missing) as List<Object?> : null;
  }

  Future<Map<String, Object?>> _send(Map<Object?, Object?> request) =>
      _http.send(
        method: request['method'] as String,
        url: request['url'] as String,
        headers: {
          for (final MapEntry(:key, :value)
              in (request['headers'] as Map<Object?, Object?>).entries)
            '$key': '$value',
        },
        body: request['body'] as String?,
      );

  @override
  Future<MediaPage> browse(SourceListing listing, MediaType type, int page) =>
      _call('browse', {
        'listing': listing.name,
        'type': type.name,
        'page': page,
      }, _page);

  @override
  Future<MediaPage> search(
    String query,
    MediaType type,
    int page, {
    FilterChoices filters = const FilterChoices.none(),
  }) => _call('search', {
    'query': query,
    'type': type.name,
    'page': page,
    'filters': filters.values,
  }, _page);

  @override
  Future<List<SourceFilter>> filters(MediaType type) async {
    if (!_offered.contains('filters')) return const [];
    final all = await _call('filters', {
      'type': type.name,
    }, _listOf(SourceFilter.fromJson));
    return all.where((filter) => filter.isUsable).toList();
  }

  @override
  Future<TitleAddress?> locate(Uri link) async => _offered.contains('locate')
      ? _call('locate', {'url': '$link'}, (value) {
          if (value == null) return null;
          final json = asJson(value, 'title');
          return (id: json.string('id'), type: MediaType.parse(json['type']));
        })
      : null;

  @override
  Future<MediaDetails> details(String entryId, MediaType type) => _call(
    'details',
    {'id': entryId, 'type': type.name},
    (value) => MediaDetails.fromJson(value).withEntry(_withReferer),
  );

  MediaPage _page(Object? value) {
    final page = MediaPage.fromJson(value);
    _onPictures?.call([for (final entry in page.entries) ?entry.cover?.url]);
    return MediaPage(
      entries: page.entries.map(_withReferer).toList(),
      hasNextPage: page.hasNextPage,
    );
  }

  /// Many sites give their pictures only to pages of their own. A cover whose
  /// extension says nothing about that is asked for as if from the site.
  MediaEntry _withReferer(MediaEntry entry) {
    final cover = entry.cover;
    final host = manifest.hosts
        .where((host) => !host.startsWith('*'))
        .firstOrNull;
    if (cover == null ||
        host == null ||
        cover.headers.keys.any((name) => name.toLowerCase() == 'referer')) {
      return entry;
    }
    return MediaEntry(
      id: entry.id,
      type: entry.type,
      title: entry.title,
      cover: RemoteFile(
        cover.url,
        headers: {...cover.headers, 'Referer': 'https://$host/'},
      ),
    );
  }

  @override
  Future<List<RemoteFile>> pages(String unitId) async {
    final pages = await _call('pages', {
      'id': unitId,
    }, _listOf(RemoteFile.fromJson));
    _onPictures?.call([for (final page in pages) page.url]);
    return pages;
  }

  @override
  Future<List<VideoServer>> servers(String unitId) =>
      _offered.contains('servers')
      ? _call('servers', {'id': unitId}, _listOf(VideoServer.fromJson))
      : Future.value(const []);

  @override
  Future<List<VideoStream>> streams(String unitId, {String? server}) => _call(
    'streams',
    {'id': unitId, 'server': ?server},
    _listOf(VideoStream.fromJson),
  );

  static List<T> Function(Object?) _listOf<T>(T Function(Object?) parse) =>
      (value) => value is List
      ? value.map(parse).toList()
      : throw FormatException('expected a list, got ${value.runtimeType}');

  Future<T> _call<T>(
    String method,
    Map<String, Object?> args,
    T Function(Object? json) parse,
  ) async {
    if (_disposed.isCompleted) throw _closed;
    _callsInFlight++;
    try {
      final result = await Future.any([
        _runtime.evalAsync(
          '__invoke(${jsonEncode(method)}, ${jsonEncode(args)})',
          timeout: _callTimeout,
        ),
        _disposed.future,
      ]);
      return parse(jsonDecode(result as String));
    } on SourceException {
      rethrow;
    } on FormatException catch (error) {
      throw SourceException(
        '${manifest.name} returned data Hoshi could not read.',
        cause: '$method: ${error.message}',
      );
    } on JsException catch (error) {
      throw _translate(method, error);
    } on TimeoutException catch (error) {
      throw SourceException(
        '${manifest.name} took too long to respond.',
        cause: error,
      );
    } finally {
      _callsInFlight--;
      if (_callsInFlight == 0) _html.clear();
    }
  }

  /// Messages an extension throws on purpose are shown as they are. Built-in
  /// error types mean a bug, nearly always because the site changed its HTML.
  SourceException _translate(String method, JsException error) {
    const bugs = {
      'TypeError',
      'ReferenceError',
      'SyntaxError',
      'RangeError',
      'InternalError',
    };
    return bugs.contains(error.name)
        ? SourceException(
            '${manifest.name} could not read this page. '
            'The site may have changed.',
            cause: '$method: $error',
          )
        : SourceException(error.message, cause: '$method: $error');
  }

  SourceException get _closed =>
      SourceException('${manifest.name} was closed.');

  @override
  void dispose() {
    if (_disposed.isCompleted) return;
    // Nobody may be waiting on this future, and that is fine.
    _disposed.future.ignore();
    _disposed.completeError(_closed);
    _runtime.dispose();
    _http.client.close();
  }
}
