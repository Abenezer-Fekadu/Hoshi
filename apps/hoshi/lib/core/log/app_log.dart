import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

enum LogLevel { problem, info, request }

class LogEntry {
  const LogEntry(this.at, this.level, this.text);

  final DateTime at;
  final LogLevel level;
  final String text;

  @override
  String toString() =>
      '${at.toIso8601String().substring(0, 23)} '
      '${level.name.padRight(7)} $text';
}

/// What the app was doing, for finding out why something went wrong.
///
/// The last lines are always in memory and gone when the app closes. They go
/// to a file only when the person asks for it. Nothing is ever sent anywhere.
class AppLog extends ChangeNotifier {
  AppLog({Future<Directory> Function()? folder})
    : _folder =
          folder ??
          (() async => Directory(
            '${(await getApplicationSupportDirectory()).path}/logs',
          ));

  static final instance = AppLog();

  static const _inMemory = 1000;
  static const _fileSize = 1000 * 1000;

  final Future<Directory> Function() _folder;
  final _entries = ListQueue<LogEntry>();
  final _waiting = StringBuffer();
  Timer? _timer;
  Future<void> _writing = Future.value();
  var _keep = false;

  /// Whether requests are written down too.
  bool requests = false;

  /// The oldest one first.
  List<LogEntry> get entries => List.unmodifiable(_entries);

  /// Whether to write to a file. What is in memory goes there first.
  bool get keep => _keep;
  set keep(bool on) {
    if (on == _keep) return;
    _keep = on;
    if (on) {
      _entries.forEach(_waiting.writeln);
      _later();
    } else {
      _waiting.clear();
    }
  }

  void add(LogLevel level, String text) {
    if (level == LogLevel.request && !requests) return;
    final entry = LogEntry(DateTime.now(), level, withoutSecrets(text));
    _entries.add(entry);
    if (_entries.length > _inMemory) _entries.removeFirst();
    if (_keep) {
      _waiting.writeln(entry);
      _later();
    }
    notifyListeners();
  }

  void problem(String what, Object error, [StackTrace? stack]) => add(
    LogLevel.problem,
    // The first lines say where it happened.
    [
      '$what: $error',
      ...?stack?.toString().trim().split('\n').take(12),
    ].join('\n    '),
  );

  /// Catches what the app and Flutter report from now on.
  void listen() {
    final print = debugPrint;
    debugPrint = _printing(print);
    final report = FlutterError.onError;
    FlutterError.onError = (details) {
      problem(
        'Error in ${details.library ?? 'the app'}',
        details.exceptionAsString(),
        details.stack,
      );
      // It prints as well, which would write it down twice.
      debugPrint = print;
      report?.call(details);
      debugPrint = _printing(print);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      problem('Not handled', error, stack);
      return false;
    };
  }

  DebugPrintCallback _printing(DebugPrintCallback print) =>
      (message, {wrapWidth}) {
        if (message != null) add(LogLevel.info, message);
        print(message, wrapWidth: wrapWidth);
      };

  // The file

  void _later() => _timer ??= Timer(const Duration(seconds: 2), () {
    _timer = null;
    flush().ignore();
  });

  Future<File> get _file async => File('${(await _folder()).path}/hoshi.log');

  /// Writes down what is still waiting.
  Future<void> flush() => _writing = _writing.then((_) async {
    final text = '$_waiting';
    _waiting.clear();
    if (text.isEmpty) return;
    try {
      final file = await _file;
      await file.parent.create(recursive: true);
      if (await file.exists() && await file.length() > _fileSize) {
        await file.rename('${file.path}.old');
      }
      await file.writeAsString(text, mode: FileMode.append, flush: true);
    } on Object {
      // There is nowhere to report that the log does not work.
    }
  });

  /// Everything there is: the files if they are kept, else what is in memory.
  Future<String> read() async {
    if (!_keep) return _entries.join('\n');
    await flush();
    final file = await _file;
    return [
      for (final part in [File('${file.path}.old'), file])
        if (await part.exists()) await part.readAsString(),
    ].join();
  }

  Future<int> size() async {
    var bytes = 0;
    final file = await _file;
    for (final part in [File('${file.path}.old'), file]) {
      if (await part.exists()) bytes += await part.length();
    }
    return bytes;
  }

  Future<void> clear() async {
    _entries.clear();
    _waiting.clear();
    await _writing;
    final folder = await _folder();
    if (await folder.exists()) await folder.delete(recursive: true);
    notifyListeners();
  }
}

/// A log is made to be shown to others, so what gives access to an account is
/// never part of it.
String withoutSecrets(String text) => text
    .replaceAllMapped(
      RegExp(
        r'((?:access_token|refresh_token|token|code|code_verifier|password|'
        r'client_secret|client_id|key|signature|sig|auth)'
        r'''["']?\s*[=:]\s*["']?)[^\s&"',}]+''',
        caseSensitive: false,
      ),
      (match) => '${match[1]}…',
    )
    .replaceAll(
      RegExp(r'bearer\s+[\w\-.~+/]+=*', caseSensitive: false),
      'Bearer …',
    )
    .replaceAll(RegExp(r'\beyJ[\w\-]+\.[\w\-]+\.?[\w\-]*'), '…');

/// Writes down where requests go and how they end, but not what they say.
class LoggingClient extends http.BaseClient {
  LoggingClient(this._inner, {this.name = 'Hoshi', AppLog? log})
    : _log = log ?? AppLog.instance;

  final http.Client _inner;

  /// Who asks.
  final String name;
  final AppLog _log;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!_log.requests) return _inner.send(request);
    final what =
        '[$name] ${request.method} ${request.url.host}${request.url.path}';
    final time = Stopwatch()..start();
    try {
      final response = await _inner.send(request);
      _log.add(
        LogLevel.request,
        '$what: ${response.statusCode} in ${time.elapsedMilliseconds} ms',
      );
      return response;
    } on Object catch (error) {
      _log.add(
        LogLevel.request,
        '$what: ${error.runtimeType} after ${time.elapsedMilliseconds} ms',
      );
      rethrow;
    }
  }

  @override
  void close() => _inner.close();
}
